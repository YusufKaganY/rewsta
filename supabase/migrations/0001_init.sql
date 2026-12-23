-- =====================================================================
-- Rewsta: veritabanı kurulumu (0001_init.sql)
-- =====================================================================
-- Nasıl kullanılır:
--   Supabase panelinde SQL Editor > New query açın, bu dosyanın tamamını
--   yapıştırın ve Run'a basın. Dosya iki kez çalıştırılsa da hata vermez
--   (if not exists, create or replace, drop ... if exists kullanıldı).
--
-- Bölümler:
--   1. Tablolar ve kısıtlar
--   2. İndeksler
--   3. Tetikleyiciler (trigger)
--   4. Satır düzeyi güvenlik (RLS) kuralları
--   5. Tablo yetkileri (grant)
--   6. RPC fonksiyonları
--   7. Depolama (Storage) kovaları ve kuralları
--   8. Realtime yayını
--
-- Silme davranışı: bir kullanıcı silinirse (auth.users) profili ve ona
-- ait her şey cascade ile silinir. İçerikler (contents) ise ortak veridir,
-- kimseye ait değildir ve silinmez.
-- =====================================================================


-- =====================================================================
-- 1. TABLOLAR VE KISITLAR
-- =====================================================================

-- ---------------------------------------------------------------------
-- profiles: her kullanıcının herkese görünen bilgileri.
-- id, Supabase'in auth.users tablosundaki id ile aynıdır.
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  -- 3-20 karakter; yalnızca küçük harf, rakam ve alt çizgi
  username     text not null unique check (username ~ '^[a-z0-9_]{3,20}$'),
  display_name text,
  -- bio boş (null) olabilir; null değer check'ten geçer
  bio          text check (char_length(bio) <= 200),
  avatar_url   text,
  created_at   timestamptz not null default now()
);

-- display_name 1-40 karakter (null olabilir; null check'ten geçer).
-- Tablo önceki bir çalıştırmada oluşmuş olabileceği için kısıt
-- create table içine değil, ayrıca eklendi: önce varsa silinir, sonra
-- yeniden eklenir. Böylece dosya ikinci kez çalışınca hata vermez.
alter table public.profiles drop constraint if exists profiles_display_name_length;
alter table public.profiles add constraint profiles_display_name_length
  check (char_length(display_name) <= 40 and char_length(btrim(display_name)) >= 1);

-- ---------------------------------------------------------------------
-- contents: TMDB içeriklerinin yerel kopyası.
-- Trend ve profil listeleri TMDB'ye gitmeden bu tablodan çalışır.
-- ---------------------------------------------------------------------
create table if not exists public.contents (
  id           bigint generated always as identity primary key,
  tmdb_id      integer not null,
  media_type   text not null check (media_type in ('movie', 'tv')),
  is_anime     boolean not null default false,
  title        text not null,
  poster_path  text,
  release_year integer,
  created_at   timestamptz not null default now(),
  -- TMDB'de film ve dizi id'leri ayrı sayılır; aynı sayı hem film hem dizi
  -- olabilir. Bu yüzden benzersizlik iki sütunun birlikteliğindedir.
  constraint contents_tmdb_media_unique unique (tmdb_id, media_type)
);

-- ---------------------------------------------------------------------
-- ratings: puan ve yorum. Bir kullanıcı bir içeriğe tek puan verir.
-- ---------------------------------------------------------------------
create table if not exists public.ratings (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  -- restrict: puanı olan içerik silinemez (içerikler silinmez kuralı)
  content_id bigint not null references public.contents (id) on delete restrict,
  score      smallint not null check (score between 1 and 10),
  review     text check (char_length(review) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, content_id)
);

-- ---------------------------------------------------------------------
-- watch_progress: kullanıcının bir içerikte nereye kadar izlediği.
-- Film için season = 0; episode = 0 izlemedi, 1 izledi.
-- ---------------------------------------------------------------------
create table if not exists public.watch_progress (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  content_id bigint not null references public.contents (id) on delete restrict,
  season     integer not null default 0 check (season >= 0),
  episode    integer not null default 0 check (episode >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, content_id)
);

-- ---------------------------------------------------------------------
-- rooms: bir içeriğin altındaki tartışma odası.
-- spoiler_season / spoiler_episode null ise oda spoilersızdır.
-- ---------------------------------------------------------------------
create table if not exists public.rooms (
  id              uuid primary key default gen_random_uuid(),
  content_id      bigint not null references public.contents (id) on delete restrict,
  owner_id        uuid not null references public.profiles (id) on delete cascade,
  title           text not null check (char_length(btrim(title)) between 3 and 60),
  spoiler_season  integer check (spoiler_season >= 0),
  spoiler_episode integer check (spoiler_episode >= 0),
  created_at      timestamptz not null default now(),
  -- Tetikleyici her yeni mesajda günceller; oda listesi buna göre sıralanır.
  -- Yeni açılan oda da listede üstte görünsün diye başlangıç değeri now().
  last_message_at timestamptz not null default now(),
  -- Sezon ve bölüm ya ikisi birden dolu ya ikisi birden boş olmalı.
  constraint rooms_spoiler_pair check ((spoiler_season is null) = (spoiler_episode is null))
);

-- ---------------------------------------------------------------------
-- room_messages: oda sohbet mesajları (Realtime yayınında).
-- ---------------------------------------------------------------------
create table if not exists public.room_messages (
  id         bigint generated always as identity primary key,
  room_id    uuid not null references public.rooms (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  -- En çok 1000 karakter ve yalnızca boşluktan oluşamaz.
  body       text not null check (char_length(body) <= 1000 and char_length(btrim(body)) >= 1),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- conversations: iki kişilik özel konuşma.
-- user_a her zaman küçük id, user_b büyük id. Böylece (A,B) ve (B,A)
-- aynı satıra düşer ve iki kişi arasında tek konuşma olur.
-- ---------------------------------------------------------------------
create table if not exists public.conversations (
  id                   uuid primary key default gen_random_uuid(),
  user_a               uuid not null references public.profiles (id) on delete cascade,
  user_b               uuid not null references public.profiles (id) on delete cascade,
  last_message_at      timestamptz not null default now(),
  last_message_preview text,
  constraint conversations_pair_unique unique (user_a, user_b),
  constraint conversations_order check (user_a < user_b)
);

-- ---------------------------------------------------------------------
-- direct_messages: özel mesajlar (Realtime yayınında).
-- read_at null ise alıcı henüz okumamıştır.
-- ---------------------------------------------------------------------
create table if not exists public.direct_messages (
  id              bigint generated always as identity primary key,
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  sender_id       uuid not null references public.profiles (id) on delete cascade,
  body            text not null check (char_length(body) <= 1000 and char_length(btrim(body)) >= 1),
  created_at      timestamptz not null default now(),
  read_at         timestamptz
);

-- ---------------------------------------------------------------------
-- follows: takip ilişkisi (Realtime yayınında, yeni takipçi bildirimi).
-- ---------------------------------------------------------------------
create table if not exists public.follows (
  follower_id  uuid not null references public.profiles (id) on delete cascade,
  following_id uuid not null references public.profiles (id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, following_id),
  -- Kişi kendini takip edemez.
  constraint follows_not_self check (follower_id <> following_id)
);

-- ---------------------------------------------------------------------
-- posts: akıştaki gönderiler.
-- ---------------------------------------------------------------------
create table if not exists public.posts (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  body       text not null check (char_length(body) <= 500 and char_length(btrim(body)) >= 1),
  image_url  text,
  -- İsteğe bağlı içerik etiketi. İçerik silinmez ama yine de silinirse
  -- gönderi kaybolmasın, yalnızca etiket boşalsın.
  content_id bigint references public.contents (id) on delete set null,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- post_likes: beğeniler. Bir kullanıcı bir gönderiyi bir kez beğenir.
-- ---------------------------------------------------------------------
create table if not exists public.post_likes (
  post_id bigint not null references public.posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  primary key (post_id, user_id)
);


-- =====================================================================
-- 2. İNDEKSLER
-- =====================================================================
-- Sohbet ekranı "bu odanın son 50 mesajı" sorgusunu çok sık atar.
create index if not exists room_messages_room_created_idx
  on public.room_messages (room_id, created_at);

-- DM ekranı "bu konuşmanın son 50 mesajı".
create index if not exists direct_messages_conversation_created_idx
  on public.direct_messages (conversation_id, created_at);

-- "Beni kimler takip ediyor" (birincil anahtar follower_id ile başladığı
-- için bu yönü karşılamaz).
create index if not exists follows_following_idx
  on public.follows (following_id);

-- Profil sayfasındaki gönderiler ve akış.
create index if not exists posts_user_created_idx
  on public.posts (user_id, created_at);

-- İçerik sayfasındaki ortalama puan ve yorumlar.
create index if not exists ratings_content_idx
  on public.ratings (content_id);

-- İçerik sayfasındaki oda listesi.
create index if not exists rooms_content_idx
  on public.rooms (content_id);

-- Konuşma listesinde "user_b benim" araması (unique (user_a, user_b)
-- yalnızca user_a ile başlayan aramaları hızlandırır).
create index if not exists conversations_user_b_idx
  on public.conversations (user_b);


-- =====================================================================
-- 3. TETİKLEYİCİLER (TRIGGER)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 3.1 handle_new_user: yeni kayıt olan kullanıcıya profil satırı açar.
--
-- Bu fonksiyon hata verirse Supabase kaydı da geri alır ve kullanıcı
-- "Database error saving new user" görür. Bu yüzden her adım korunmuştur:
-- kullanıcı adı çakışırsa yeni ad denenir, en sonda bile hata olursa
-- yalnızca uyarı yazılır, kayıt bozulmaz.
--
-- security definer: tetikleyici Supabase'in kendi rolüyle (auth) çalışır;
-- profiles tablosuna yazabilmesi için tablonun sahibi yetkisiyle çalışır.
-- search_path = '': başka şemadaki aynı adlı bir tablo araya giremesin
-- diye tüm adlar şemasıyla (public.profiles) yazıldı.
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  wanted    text;  -- kayıt formundan gelen kullanıcı adı
  base_name text;  -- e-postanın @ öncesinden türetilen kök
  candidate text;  -- denenecek kullanıcı adı
begin
  wanted := lower(btrim(coalesce(new.raw_user_meta_data ->> 'username', '')));

  -- Yedek kök: e-postanın @ öncesi, izin verilmeyen karakterler atılır.
  -- 13 karakterle sınırlanır; '_' + 6 karakterlik ek ile en çok 20 olur.
  base_name := regexp_replace(lower(split_part(coalesce(new.email, ''), '@', 1)), '[^a-z0-9_]', '', 'g');
  if base_name = '' then
    base_name := 'user';
  end if;
  base_name := left(base_name, 13);

  if wanted ~ '^[a-z0-9_]{3,20}$' then
    candidate := wanted;
  else
    candidate := base_name || '_' || substr(md5(random()::text), 1, 6);
  end if;

  -- En çok 5 deneme: kullanıcı adı alınmışsa rastgele ekli yeni ad dene.
  for attempt in 1..5 loop
    begin
      insert into public.profiles (id, username, display_name)
      values (new.id, candidate, candidate)
      on conflict (id) do nothing;
      return new;
    exception when unique_violation then
      candidate := base_name || '_' || substr(md5(random()::text), 1, 6);
    end;
  end loop;

  -- Son çare: kullanıcının kendi id'sinden üretilen ad ('u_' + 18 karakter).
  insert into public.profiles (id, username, display_name)
  values (new.id,
          'u_' || substr(replace(new.id::text, '-', ''), 1, 18),
          'u_' || substr(replace(new.id::text, '-', ''), 1, 18))
  on conflict do nothing;
  return new;

exception when others then
  -- Ne olursa olsun kayıt başarısız olmasın; sorunu loglara yaz.
  raise warning 'handle_new_user: % için profil açılamadı: %', new.id, sqlerrm;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- 3.2 Oda listesinin "son mesaj zamanına göre" sıralanabilmesi için
-- her yeni oda mesajında rooms.last_message_at güncellenir.
--
-- security definer gerekli: mesajı yazan kişi çoğunlukla oda sahibi
-- değildir ve RLS ona rooms tablosunu güncelleme izni vermez.
-- ---------------------------------------------------------------------
create or replace function public.update_room_last_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.rooms
     set last_message_at = new.created_at
   where id = new.room_id;
  return new;
end;
$$;

drop trigger if exists room_messages_update_room on public.room_messages;
create trigger room_messages_update_room
  after insert on public.room_messages
  for each row execute function public.update_room_last_message();

-- ---------------------------------------------------------------------
-- 3.3 Konuşma listesinde son mesaj zamanı ve önizleme metni.
-- Liste ekranı her konuşma için mesajları ayrıca sorgulamak zorunda kalmaz.
-- security definer gerekli: conversations tablosuna doğrudan yazma izni
-- kimseye verilmedi.
-- ---------------------------------------------------------------------
create or replace function public.update_conversation_last_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
     set last_message_at      = new.created_at,
         last_message_preview = left(new.body, 100)
   where id = new.conversation_id;
  return new;
end;
$$;

drop trigger if exists direct_messages_update_conversation on public.direct_messages;
create trigger direct_messages_update_conversation
  after insert on public.direct_messages
  for each row execute function public.update_conversation_last_message();

-- ---------------------------------------------------------------------
-- 3.4 updated_at sütununu her güncellemede otomatik yeniler.
-- Uygulamanın bu alanı unutması mümkün olmasın diye veritabanında.
-- ---------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists ratings_set_updated_at on public.ratings;
create trigger ratings_set_updated_at
  before update on public.ratings
  for each row execute function public.set_updated_at();

drop trigger if exists watch_progress_set_updated_at on public.watch_progress;
create trigger watch_progress_set_updated_at
  before update on public.watch_progress
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------
-- 3.5 force_created_at: created_at istemciden gelen değere güvenilmez.
--
-- Uygulama insert'te created_at gönderebilir; biri eski ya da ileri bir
-- tarih yollarsa trend skorunu (son 24 saat) ve mesaj sırasını bozabilir.
-- Bu tetikleyici ekleme anında değeri her zaman sunucu saatine (now())
-- çeker; gönderilen değer ne olursa olsun yok sayılır.
-- ---------------------------------------------------------------------
create or replace function public.force_created_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.created_at := now();
  return new;
end;
$$;

drop trigger if exists ratings_force_created_at on public.ratings;
create trigger ratings_force_created_at
  before insert on public.ratings
  for each row execute function public.force_created_at();

drop trigger if exists room_messages_force_created_at on public.room_messages;
create trigger room_messages_force_created_at
  before insert on public.room_messages
  for each row execute function public.force_created_at();

drop trigger if exists direct_messages_force_created_at on public.direct_messages;
create trigger direct_messages_force_created_at
  before insert on public.direct_messages
  for each row execute function public.force_created_at();

drop trigger if exists posts_force_created_at on public.posts;
create trigger posts_force_created_at
  before insert on public.posts
  for each row execute function public.force_created_at();

drop trigger if exists follows_force_created_at on public.follows;
create trigger follows_force_created_at
  before insert on public.follows
  for each row execute function public.force_created_at();


-- =====================================================================
-- 4. SATIR DÜZEYİ GÜVENLİK (RLS)
-- =====================================================================
-- RLS açık bir tabloda, kural (policy) yazılmamış işlem yasaktır.
-- Bu yüzden "güncelleme yok" gibi yasaklar için ayrıca kural yazılmaz.
-- Tüm kurallar yalnızca "authenticated" (giriş yapmış) rolüne verilir;
-- anonim kullanıcı hiçbir satırı göremez.
-- auth.uid(): isteği yapan kullanıcının id'si (JWT'den gelir).
--
-- Sonsuz özyineleme olmasın diye hiçbir tablonun kuralı kendi tablosunu
-- sorgulamaz.

alter table public.profiles        enable row level security;
alter table public.contents        enable row level security;
alter table public.ratings         enable row level security;
alter table public.watch_progress  enable row level security;
alter table public.rooms           enable row level security;
alter table public.room_messages   enable row level security;
alter table public.conversations   enable row level security;
alter table public.direct_messages enable row level security;
alter table public.follows         enable row level security;
alter table public.posts           enable row level security;
alter table public.post_likes      enable row level security;

-- ---------------------------------------------------------------------
-- profiles: herkes okur, yalnızca kendi satırını günceller.
-- Ekleme tetikleyiciyle yapılır; silme auth.users silinince cascade ile.
-- ---------------------------------------------------------------------
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated
  using (true);

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- ---------------------------------------------------------------------
-- contents: herkes okur. Doğrudan ekleme/güncelleme/silme yok; içerik
-- yalnızca upsert_content RPC'si ile eklenir (girdiyi o denetler).
-- ---------------------------------------------------------------------
drop policy if exists contents_select on public.contents;
create policy contents_select on public.contents
  for select to authenticated
  using (true);

-- Eski sürümde doğrudan eklemeye izin veren kural vardı; dosya daha önce
-- çalıştırıldıysa kaldırılsın diye bu satır duruyor.
drop policy if exists contents_insert on public.contents;

-- ---------------------------------------------------------------------
-- ratings: herkes okur, yalnızca kendi satırını ekler/günceller/siler.
-- ---------------------------------------------------------------------
drop policy if exists ratings_select on public.ratings;
create policy ratings_select on public.ratings
  for select to authenticated
  using (true);

drop policy if exists ratings_insert_own on public.ratings;
create policy ratings_insert_own on public.ratings
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists ratings_update_own on public.ratings;
create policy ratings_update_own on public.ratings
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists ratings_delete_own on public.ratings;
create policy ratings_delete_own on public.ratings
  for delete to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- watch_progress: yalnızca sahibi okur ve yazar.
-- ---------------------------------------------------------------------
drop policy if exists watch_progress_select_own on public.watch_progress;
create policy watch_progress_select_own on public.watch_progress
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists watch_progress_insert_own on public.watch_progress;
create policy watch_progress_insert_own on public.watch_progress
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists watch_progress_update_own on public.watch_progress;
create policy watch_progress_update_own on public.watch_progress
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists watch_progress_delete_own on public.watch_progress;
create policy watch_progress_delete_own on public.watch_progress
  for delete to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- rooms: herkes okur, giriş yapan kendi adına açar, sahibi günceller/siler.
-- ---------------------------------------------------------------------
drop policy if exists rooms_select on public.rooms;
create policy rooms_select on public.rooms
  for select to authenticated
  using (true);

drop policy if exists rooms_insert_own on public.rooms;
create policy rooms_insert_own on public.rooms
  for insert to authenticated
  with check (owner_id = auth.uid());

drop policy if exists rooms_update_owner on public.rooms;
create policy rooms_update_owner on public.rooms
  for update to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

drop policy if exists rooms_delete_owner on public.rooms;
create policy rooms_delete_owner on public.rooms
  for delete to authenticated
  using (owner_id = auth.uid());

-- ---------------------------------------------------------------------
-- room_messages: herkes okur, kendi adına yazar.
-- Silme: kendi mesajı ya da oda sahibi ise odadaki herhangi bir mesaj.
-- (Kural rooms tablosuna bakar, kendi tablosuna değil: özyineleme yok.)
-- ---------------------------------------------------------------------
drop policy if exists room_messages_select on public.room_messages;
create policy room_messages_select on public.room_messages
  for select to authenticated
  using (true);

drop policy if exists room_messages_insert_own on public.room_messages;
create policy room_messages_insert_own on public.room_messages
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists room_messages_delete on public.room_messages;
create policy room_messages_delete on public.room_messages
  for delete to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1
        from public.rooms r
       where r.id = room_messages.room_id
         and r.owner_id = auth.uid()
    )
  );

-- ---------------------------------------------------------------------
-- conversations: yalnızca iki taraf okur.
-- Ekleme kuralı yok: konuşma yalnızca get_or_create_conversation ile açılır.
-- ---------------------------------------------------------------------
drop policy if exists conversations_select_party on public.conversations;
create policy conversations_select_party on public.conversations
  for select to authenticated
  using (auth.uid() = user_a or auth.uid() = user_b);

-- ---------------------------------------------------------------------
-- direct_messages: yalnızca konuşmanın iki tarafı okur.
-- Taraf denetimi conversations üzerinden ve basit tutuldu, çünkü Realtime
-- her yeni mesajı her dinleyici için bu kurala sorar.
-- ---------------------------------------------------------------------
drop policy if exists direct_messages_select_party on public.direct_messages;
create policy direct_messages_select_party on public.direct_messages
  for select to authenticated
  using (
    exists (
      select 1
        from public.conversations c
       where c.id = direct_messages.conversation_id
         and (c.user_a = auth.uid() or c.user_b = auth.uid())
    )
  );

-- Ekleme: konuşmanın tarafı olmalı ve yalnızca kendi adına yazmalı.
drop policy if exists direct_messages_insert_party on public.direct_messages;
create policy direct_messages_insert_party on public.direct_messages
  for insert to authenticated
  with check (
    sender_id = auth.uid()
    and exists (
      select 1
        from public.conversations c
       where c.id = direct_messages.conversation_id
         and (c.user_a = auth.uid() or c.user_b = auth.uid())
    )
  );

-- Güncelleme: yalnızca alıcı (konuşmanın tarafı olup göndereni olmayan).
-- Hangi sütunu değiştirebileceği 5. bölümdeki sütun yetkisiyle
-- read_at'e sınırlanır; mesaj gövdesini değiştiremez.
drop policy if exists direct_messages_update_recipient on public.direct_messages;
create policy direct_messages_update_recipient on public.direct_messages
  for update to authenticated
  using (
    sender_id <> auth.uid()
    and exists (
      select 1
        from public.conversations c
       where c.id = direct_messages.conversation_id
         and (c.user_a = auth.uid() or c.user_b = auth.uid())
    )
  )
  with check (
    sender_id <> auth.uid()
    and exists (
      select 1
        from public.conversations c
       where c.id = direct_messages.conversation_id
         and (c.user_a = auth.uid() or c.user_b = auth.uid())
    )
  );

-- ---------------------------------------------------------------------
-- follows: herkes okur; yalnızca follower_id = kendisi ekler/siler.
-- ---------------------------------------------------------------------
drop policy if exists follows_select on public.follows;
create policy follows_select on public.follows
  for select to authenticated
  using (true);

drop policy if exists follows_insert_own on public.follows;
create policy follows_insert_own on public.follows
  for insert to authenticated
  with check (follower_id = auth.uid());

drop policy if exists follows_delete_own on public.follows;
create policy follows_delete_own on public.follows
  for delete to authenticated
  using (follower_id = auth.uid());

-- ---------------------------------------------------------------------
-- posts: herkes okur, yalnızca kendi satırını ekler/günceller/siler.
-- ---------------------------------------------------------------------
drop policy if exists posts_select on public.posts;
create policy posts_select on public.posts
  for select to authenticated
  using (true);

drop policy if exists posts_insert_own on public.posts;
create policy posts_insert_own on public.posts
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists posts_update_own on public.posts;
create policy posts_update_own on public.posts
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists posts_delete_own on public.posts;
create policy posts_delete_own on public.posts
  for delete to authenticated
  using (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- post_likes: herkes okur, yalnızca kendi beğenisini ekler/siler.
-- ---------------------------------------------------------------------
drop policy if exists post_likes_select on public.post_likes;
create policy post_likes_select on public.post_likes
  for select to authenticated
  using (true);

drop policy if exists post_likes_insert_own on public.post_likes;
create policy post_likes_insert_own on public.post_likes
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists post_likes_delete_own on public.post_likes;
create policy post_likes_delete_own on public.post_likes
  for delete to authenticated
  using (user_id = auth.uid());


-- =====================================================================
-- 5. TABLO YETKİLERİ (GRANT)
-- =====================================================================
-- Postgres'te iki kapı vardır: önce rolün tabloya genel yetkisi (grant),
-- sonra satır kuralı (RLS). Supabase yeni tablolara bu yetkileri
-- genelde kendisi verir; burada açıkça yazıyoruz ki eksik kalmasın.
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- direct_messages: alıcı yalnızca read_at sütununu değiştirebilsin.
-- Tablo düzeyindeki update yetkisini geri alıp yalnızca tek sütuna veriyoruz.
-- Böylece RLS "hangi satır", sütun yetkisi "hangi sütun" sorusunu cevaplar.
-- (Sıra önemli: önce revoke, sonra sütun grant'i.)
revoke update on public.direct_messages from authenticated, anon;
grant update (read_at) on public.direct_messages to authenticated;

-- contents: yalnızca okunur. Ekleme security definer olan upsert_content
-- ile yapılır; o fonksiyon sahibin yetkisiyle çalıştığı için bu revoke'tan
-- etkilenmez. (Yukarıdaki toplu grant'ten sonra gelmeli.)
revoke insert, update, delete on public.contents from authenticated, anon;


-- =====================================================================
-- 6. RPC FONKSİYONLARI
-- =====================================================================
-- Uygulama bunları supabase.rpc('ad', params: {...}) ile çağırır.
-- Parametre adları uygulamadaki çağrılarla aynıdır, çünkü RPC çağrısı
-- parametreleri adlarıyla eşleştirir.
--
-- Yalnızca okuma yapan fonksiyonlar "security invoker"dır (varsayılan):
-- çağıranın yetkisiyle çalışır, RLS aynen uygulanır.
-- upsert_content ve get_or_create_conversation ise "security definer"dır;
-- nedenleri fonksiyonların üstünde yazıyor.

-- ---------------------------------------------------------------------
-- 6.1 upsert_content: içerik yoksa ekler, varsa bulur; contents.id döner.
--
-- security definer neden: içerik eklemenin tek ve denetimli yolu olsun;
-- ayrıca var olan satırda yalnızca BOŞ afiş/yıl alanlarını doldurabilmesi
-- için (kullanıcılara contents üzerinde update izni verilmedi).
-- Dolu alanların üstüne yazmaz: kimse başlığı ya da afişi bozamaz.
--
-- Parametre adları sütun adlarıyla aynı (tmdb_id, title ...). PL/pgSQL
-- bu durumda "belirsiz ad" hatası verir; bu yüzden:
--   #variable_conflict use_column -> yalın ad her zaman sütun demektir,
--   parametreler upsert_content.tmdb_id biçiminde yazılır.
-- ---------------------------------------------------------------------
create or replace function public.upsert_content(
  tmdb_id      integer,
  media_type   text,
  is_anime     boolean,
  title        text,
  poster_path  text,
  release_year integer
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  result_id bigint;
begin
  if auth.uid() is null then
    raise exception 'İçerik eklemek için giriş yapmalısınız';
  end if;

  if upsert_content.media_type is null or upsert_content.media_type not in ('movie', 'tv') then
    raise exception 'media_type movie ya da tv olmalı';
  end if;

  if upsert_content.title is null or btrim(upsert_content.title) = '' then
    raise exception 'Başlık boş olamaz';
  end if;

  insert into public.contents as c (tmdb_id, media_type, is_anime, title, poster_path, release_year)
  values (upsert_content.tmdb_id,
          upsert_content.media_type,
          coalesce(upsert_content.is_anime, false),
          upsert_content.title,
          upsert_content.poster_path,
          upsert_content.release_year)
  on conflict on constraint contents_tmdb_media_unique do update
     set poster_path  = coalesce(c.poster_path, excluded.poster_path),
         release_year = coalesce(c.release_year, excluded.release_year)
  returning c.id into result_id;

  return result_id;
end;
$$;

-- ---------------------------------------------------------------------
-- 6.2 get_or_create_conversation: iki kişi arasındaki konuşmayı bulur,
-- yoksa açar; konuşma id'sini döner.
--
-- security definer neden: conversations tablosuna ekleme kuralı yok
-- (kullanıcı başka iki kişi arasında konuşma açamasın diye). Fonksiyon
-- tarafları kendisi belirler: biri her zaman auth.uid()'dir.
-- least/greatest ile küçük id user_a'ya, büyük id user_b'ye yazılır.
-- ---------------------------------------------------------------------
create or replace function public.get_or_create_conversation(other_user uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  me          uuid := auth.uid();
  first_user  uuid;
  second_user uuid;
  conv_id     uuid;
begin
  if me is null then
    raise exception 'Konuşma açmak için giriş yapmalısınız';
  end if;

  if other_user is null or other_user = me then
    raise exception 'Kendinizle konuşma açamazsınız';
  end if;

  if not exists (select 1 from public.profiles p where p.id = other_user) then
    raise exception 'Kullanıcı bulunamadı';
  end if;

  first_user  := least(me, other_user);
  second_user := greatest(me, other_user);

  -- Konuşma varsa çakışma olur, hiçbir şey eklenmez ve conv_id boş kalır.
  insert into public.conversations (user_a, user_b)
  values (first_user, second_user)
  on conflict (user_a, user_b) do nothing
  returning id into conv_id;

  if conv_id is null then
    select c.id into conv_id
      from public.conversations c
     where c.user_a = first_user
       and c.user_b = second_user;
  end if;

  return conv_id;
end;
$$;

-- ---------------------------------------------------------------------
-- 6.3 trending_contents: son N saatteki etkinliğe göre popüler içerikler.
-- Skor = oda mesajı x 1 + puan x 3 + gönderi etiketi x 2
-- Her etkinlik bir satır olarak toplanır (union all), sonra içerik
-- başına puanlar toplanır.
-- ---------------------------------------------------------------------
create or replace function public.trending_contents(
  hours    integer default 24,
  max_rows integer default 20
)
returns table (
  id           bigint,
  tmdb_id      integer,
  media_type   text,
  is_anime     boolean,
  title        text,
  poster_path  text,
  release_year integer,
  score        integer
)
language sql
stable
set search_path = ''
as $$
  with activity as (
    -- her oda mesajı 1 puan
    select r.content_id, 1 as points
      from public.room_messages m
      join public.rooms r on r.id = m.room_id
     where m.created_at > now() - trending_contents.hours * interval '1 hour'

    union all

    -- her yeni puan 3 puan
    select ra.content_id, 3 as points
      from public.ratings ra
     where ra.created_at > now() - trending_contents.hours * interval '1 hour'

    union all

    -- içerik etiketli her gönderi 2 puan
    select p.content_id, 2 as points
      from public.posts p
     where p.content_id is not null
       and p.created_at > now() - trending_contents.hours * interval '1 hour'
  )
  select c.id, c.tmdb_id, c.media_type, c.is_anime, c.title, c.poster_path, c.release_year,
         sum(a.points)::integer as score
    from activity a
    join public.contents c on c.id = a.content_id
   group by c.id
   order by score desc, c.id desc
   limit trending_contents.max_rows;
$$;

-- ---------------------------------------------------------------------
-- 6.4 active_rooms: son 24 saatte en çok mesaj alan odalar.
-- İçeriğin başlığı, afişi ve TMDB bilgisi de döner; böylece Keşfet
-- ekranı ayrıca sorgu atmadan kartı çizebilir ve içerik sayfasına
-- (/content/:mediaType/:tmdbId) gidebilir.
-- ---------------------------------------------------------------------
create or replace function public.active_rooms(max_rows integer default 10)
returns table (
  id              uuid,
  content_id      bigint,
  owner_id        uuid,
  title           text,
  spoiler_season  integer,
  spoiler_episode integer,
  last_message_at timestamptz,
  message_count   integer,
  content_title   text,
  poster_path     text,
  media_type      text,
  tmdb_id         integer
)
language sql
stable
set search_path = ''
as $$
  select r.id, r.content_id, r.owner_id, r.title, r.spoiler_season, r.spoiler_episode,
         r.last_message_at,
         count(m.id)::integer as message_count,
         c.title, c.poster_path, c.media_type, c.tmdb_id
    from public.rooms r
    join public.room_messages m on m.room_id = r.id
    join public.contents c on c.id = r.content_id
   where m.created_at > now() - interval '24 hours'
   group by r.id, c.id
   order by message_count desc, r.last_message_at desc
   limit active_rooms.max_rows;
$$;

-- ---------------------------------------------------------------------
-- 6.5 taste_match: giriş yapan kullanıcı ile other_user'ın zevk uyumu.
-- İkisinin de puanladığı içeriklerde puan farklarının ortalaması alınır.
-- Puanlar 1-10 arası olduğundan en büyük fark 9'dur:
--   match_percent = 100 - ortalama_fark x 100 / 9
-- Ortak içerik 3'ten azsa yüzde anlamsız olacağı için null döner.
-- Toplama fonksiyonu (count/avg) group by olmadan her zaman tek satır döner.
-- ---------------------------------------------------------------------
create or replace function public.taste_match(other_user uuid)
returns table (common_count integer, match_percent integer)
language sql
stable
set search_path = ''
as $$
  select count(*)::integer as common_count,
         case
           when count(*) < 3 then null
           else round(100 - avg(abs(mine.score - theirs.score)) * 100 / 9.0)::integer
         end as match_percent
    from public.ratings mine
    join public.ratings theirs on theirs.content_id = mine.content_id
   where mine.user_id = auth.uid()
     and theirs.user_id = taste_match.other_user;
$$;

-- ---------------------------------------------------------------------
-- 6.6 content_stats: içeriğin ortalama puanı (1 ondalık) ve puan sayısı.
-- Parametre adı sütun adıyla aynı olduğu için content_stats.content_id
-- diye yazılır; yalın "content_id" sütun anlamına gelir.
-- ---------------------------------------------------------------------
create or replace function public.content_stats(content_id bigint)
returns table (avg_score numeric, rating_count integer)
language sql
stable
set search_path = ''
as $$
  select round(avg(r.score), 1) as avg_score,
         count(*)::integer      as rating_count
    from public.ratings r
   where r.content_id = content_stats.content_id;
$$;

-- ---------------------------------------------------------------------
-- 6.7 profile_stats: profil sayaçları.
-- Uygulamadan çağrı: rpc('profile_stats', params: {'user_id': id})
-- Parametre adı sütun adıyla (ratings.user_id, posts.user_id) aynı
-- olduğu için gövdede profile_stats.user_id diye yazılır.
--
-- Önce drop: eski sürümde parametrenin adı "user" idi. Postgres,
-- create or replace ile parametre adının değiştirilmesine izin vermez;
-- dosya eski sürümün üstüne çalıştırılırsa hata vermesin diye.
-- (Yetkiler 6.8'de yeniden verilir.)
-- ---------------------------------------------------------------------
drop function if exists public.profile_stats(uuid);
create or replace function public.profile_stats(user_id uuid)
returns table (followers integer, following integer, ratings integer, posts integer)
language sql
stable
set search_path = ''
as $$
  select
    (select count(*) from public.follows f where f.following_id = profile_stats.user_id)::integer,
    (select count(*) from public.follows f where f.follower_id  = profile_stats.user_id)::integer,
    (select count(*) from public.ratings r where r.user_id      = profile_stats.user_id)::integer,
    (select count(*) from public.posts   p where p.user_id      = profile_stats.user_id)::integer;
$$;

-- ---------------------------------------------------------------------
-- 6.8 Fonksiyon çalıştırma yetkileri.
-- Postgres yeni fonksiyonları varsayılan olarak herkese (public) açar;
-- Supabase ayrıca anon rolüne de verir. Anonim erişim olmadığı için
-- yalnızca giriş yapmış kullanıcıya bırakıyoruz.
-- ---------------------------------------------------------------------
revoke execute on function public.upsert_content(integer, text, boolean, text, text, integer) from public, anon;
grant  execute on function public.upsert_content(integer, text, boolean, text, text, integer) to authenticated;

revoke execute on function public.get_or_create_conversation(uuid) from public, anon;
grant  execute on function public.get_or_create_conversation(uuid) to authenticated;

revoke execute on function public.trending_contents(integer, integer) from public, anon;
grant  execute on function public.trending_contents(integer, integer) to authenticated;

revoke execute on function public.active_rooms(integer) from public, anon;
grant  execute on function public.active_rooms(integer) to authenticated;

revoke execute on function public.taste_match(uuid) from public, anon;
grant  execute on function public.taste_match(uuid) to authenticated;

revoke execute on function public.content_stats(bigint) from public, anon;
grant  execute on function public.content_stats(bigint) to authenticated;

revoke execute on function public.profile_stats(uuid) from public, anon;
grant  execute on function public.profile_stats(uuid) to authenticated;


-- =====================================================================
-- 7. DEPOLAMA (STORAGE)
-- =====================================================================
-- İki herkese açık kova: dosyalar herkese açık URL ile okunur.
-- Dosya yolu <user_id>/... biçimindedir; kullanıcı yalnızca kendi
-- klasörüne yazabilir. En çok 5 MB, yalnızca resim.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars',     'avatars',     true, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('post-images', 'post-images', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public             = excluded.public,
      file_size_limit    = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- storage.foldername(name) yolu klasörlere böler:
-- 'abc-123/avatar.jpg' -> {'abc-123'}; [1] ilk klasördür, yani user_id.

-- Okuma (listeleme ve aynı adla üzerine yazma için de gerekir).
drop policy if exists rewsta_images_select on storage.objects;
create policy rewsta_images_select on storage.objects
  for select to authenticated
  using (bucket_id in ('avatars', 'post-images'));

drop policy if exists rewsta_images_insert_own on storage.objects;
create policy rewsta_images_insert_own on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('avatars', 'post-images')
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists rewsta_images_update_own on storage.objects;
create policy rewsta_images_update_own on storage.objects
  for update to authenticated
  using (
    bucket_id in ('avatars', 'post-images')
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id in ('avatars', 'post-images')
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists rewsta_images_delete_own on storage.objects;
create policy rewsta_images_delete_own on storage.objects
  for delete to authenticated
  using (
    bucket_id in ('avatars', 'post-images')
    and (storage.foldername(name))[1] = auth.uid()::text
  );


-- =====================================================================
-- 8. REALTIME YAYINI
-- =====================================================================
-- Supabase Realtime yalnızca "supabase_realtime" yayınındaki tabloların
-- değişikliklerini gönderir. Aynı tabloyu iki kez eklemek hata verdiği
-- için önce ekli olup olmadığına bakıyoruz.
-- Realtime, her olayı dinleyicinin RLS okuma kuralına göre süzer;
-- yani kimse görmemesi gereken DM'i kanaldan da alamaz.
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'room_messages'
  ) then
    alter publication supabase_realtime add table public.room_messages;
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'direct_messages'
  ) then
    alter publication supabase_realtime add table public.direct_messages;
  end if;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'follows'
  ) then
    alter publication supabase_realtime add table public.follows;
  end if;
end;
$$;

-- Kurulum bitti.
