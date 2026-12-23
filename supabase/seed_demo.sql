-- =====================================================================
-- Rewsta: sunum için KURGUSAL demo verisi (seed_demo.sql)
-- =====================================================================
-- Ne yapar:
--   10 kurgusal kullanıcı hesabı açar ve onların adına puan, yorum, oda,
--   sohbet, gönderi, beğeni, takip ve özel mesaj ekler. Amaç, sunumda
--   ekranların dolu görünmesidir. Buradaki kişiler ve yazdıkları gerçek
--   değildir. Film/dizi adları, yılları ve afişleri TMDB'den alınmıştır.
--
-- Nasıl kullanılır:
--   1. 0001_init.sql daha önce çalıştırılmış olmalı.
--   2. Bu dosyanın tamamını Supabase > SQL Editor'e yapıştırın.
--   3. Aşağıdaki demo_sifre değerini SQL Editor'de değiştirin (en az 8
--      karakter, içinde tek tırnak olmasın). Şifreyi bu dosyaya kaydetmeyin.
--   4. Run'a basın. Panel "silme içeren sorgu" uyarısı verirse onaylayın;
--      silinenler yalnızca aşağıda anlatılan demo hesaplarıdır.
--   5. Uygulamaya deniz_izler@demo.example.com ve bu şifreyle girin.
--      On hesabın hepsinde aynı şifre geçerlidir.
--
-- Tekrar çalıştırma:
--   Betik önce @demo.example.com hesaplarını siler, sonra yeniden kurar.
--   Sunum sabahı yeniden çalıştırılırsa saatler tazelenir; "trend" ve
--   "aktif odalar" son 24 saate baktığı için bu gereklidir. Hesaplar
--   yenilendiğinden uygulamada çıkış yapıp yeniden giriş yapın.
--
-- Gerçek kullanıcılar:
--   Kendi hesapları, puanları, gönderileri ve odaları etkilenmez. Ancak
--   demo hesaplarına bağlı olanlar onlarla birlikte silinir: bir demo
--   odasına yazdıkları mesajlar, demo kullanıcısıyla özel konuşmaları,
--   demo gönderilerine beğenileri ve demo hesaplarıyla takip ilişkileri.
--
-- Betik tek bir "do" bloğudur: ortada hata olursa yaptığı her şey
-- (tetikleyici kapatma dahil) geri alınır, yarım veri kalmaz.
-- =====================================================================

do $seed$
declare
  demo_sifre text := 'BURAYA_SIFRE_YAZ';   -- <<< YALNIZCA BU SATIRI DEĞİŞTİRİN

  kisi        record;
  gonderi     record;
  yeni_id     uuid;
  yeni_gonderi bigint;
begin
  -- -------------------------------------------------------------------
  -- Ön kontroller
  -- -------------------------------------------------------------------
  if demo_sifre like 'BURAYA%YAZ' then
    raise exception 'Önce betiğin başındaki demo_sifre değerini kendi belirlediğiniz bir şifreyle değiştirin.';
  end if;
  if char_length(demo_sifre) < 8 then
    raise exception 'Demo şifresi en az 8 karakter olmalı.';
  end if;

  -- Önceki demo hesapları: profil ve ona bağlı her şey cascade ile gider.
  delete from auth.users where email like '%@demo.example.com';

  -- force_created_at her eklemede tarihi now() yapar. Demo verisi günlere
  -- yayılsın diye bu tetikleyiciler kısa süreliğine kapatılıyor; blok
  -- sonunda yeniden açılıyor.
  alter table public.ratings         disable trigger ratings_force_created_at;
  alter table public.room_messages   disable trigger room_messages_force_created_at;
  alter table public.direct_messages disable trigger direct_messages_force_created_at;
  alter table public.posts           disable trigger posts_force_created_at;
  alter table public.follows         disable trigger follows_force_created_at;

  -- -------------------------------------------------------------------
  -- 1. Hesaplar
  -- -------------------------------------------------------------------
  for kisi in
    select * from (values
      ('deniz_izler',     'Deniz',      'Bilim kurgu, biraz da gerilim. Bölüm bitince hemen teori okuyanlardanım.', 48),
      ('mertkaan_d',      'Mert Kaan',  'dizi > film. tartışmaya açığım', 45),
      ('elifsu_sahne',    'Elif Su',    'Tiyatro kulübünden. Oyunculuk iyiyse hikâyeyi affederim.', 41),
      ('animeci_burak',   'Burak',      'altyazı olmadan izlemem. sıradaki önerini yaz', 39),
      ('zeynoo94',        'Zeynep',     'Polisiye ve suç dizileri. Katili 3. bölümde bulurum (genelde yanlış).', 36),
      ('kaan_sinefil',    'Kaan',       'Herkesin sevdiğini sevmek zorunda değilim.', 34),
      ('selinizledi',     'Selin',      'İzledim, ağladım, puanladım.', 32),
      ('ozan_kumanda',    'Ozan',       'Kumanda bende. Nolan filmlerine zaafım var.', 30),
      ('nisanur_k',       'Nisanur',    'Ghibli, çay, battaniye.', 28),
      ('baris_dizikolik', 'Barış',      'günde bir bölüm kuralı koydum, tutmadı', 26)
    ) as v (kullanici_adi, ad, tanitim, gun_once)
  loop
    if exists (select 1 from public.profiles where username = kisi.kullanici_adi) then
      raise exception '"%" kullanıcı adını gerçek bir kullanıcı almış; betikte bu adı değiştirin.', kisi.kullanici_adi;
    end if;

    yeni_id := gen_random_uuid();

    -- Boş metin ('') verilen token sütunları null kalırsa Supabase
    -- girişte hata verir.
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change, email_change_token_new
    ) values (
      '00000000-0000-0000-0000-000000000000', yeni_id, 'authenticated', 'authenticated',
      kisi.kullanici_adi || '@demo.example.com',
      extensions.crypt(demo_sifre, extensions.gen_salt('bf')),
      now() - kisi.gun_once * interval '1 day',
      '{"provider": "email", "providers": ["email"]}'::jsonb,
      jsonb_build_object('username', kisi.kullanici_adi),
      now() - kisi.gun_once * interval '1 day',
      now() - kisi.gun_once * interval '1 day',
      '', '', '', ''
    );

    -- E-posta/şifre girişi için hesabın bir de "kimlik" satırı olmalı.
    insert into auth.identities (
      id, provider_id, user_id, identity_data, provider,
      last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), yeni_id::text, yeni_id,
      jsonb_build_object('sub', yeni_id::text,
                         'email', kisi.kullanici_adi || '@demo.example.com',
                         'email_verified', true, 'phone_verified', false),
      'email',
      now() - kisi.gun_once * interval '1 day',
      now() - kisi.gun_once * interval '1 day',
      now() - kisi.gun_once * interval '1 day'
    );

    -- Profil satırını handle_new_user tetikleyicisi açtı; ayrıntıları ekle.
    update public.profiles
       set display_name = kisi.ad,
           bio          = kisi.tanitim,
           created_at   = now() - kisi.gun_once * interval '1 day'
     where id = yeni_id and username = kisi.kullanici_adi;

    if not found then
      raise exception '"%" için profil açılamadı; 0001_init.sql çalıştırılmış mı?', kisi.kullanici_adi;
    end if;
  end loop;

  -- -------------------------------------------------------------------
  -- 2. İçerikler (TMDB id, Türkçe başlık, afiş ve yıl)
  -- İçerik tablosu ortaktır; satır zaten varsa TMDB bilgisi tazelenir.
  -- -------------------------------------------------------------------
  insert into public.contents (tmdb_id, media_type, is_anime, title, poster_path, release_year) values
    (27205,  'movie', false, 'Başlangıç',        '/xn0Kcg4e6p0mLxVS3nAWhNmW2Ni.jpg', 2010),
    (278,    'movie', false, 'Esaretin Bedeli',  '/bAEV6D3M4tRVGBZca69BMYtxxFv.jpg', 1994),
    (157336, 'movie', false, 'Yıldızlararası',   '/xbiycuc84TrieEWwkkuH2hoEa9S.jpg', 2014),
    (496243, 'movie', false, 'Parazit',          '/nx7TmJDMkgyBc09DVo5ze52Wt3F.jpg', 2019),
    (693134, 'movie', false, 'Dune: Çöl Gezegeni – Bölüm İki', '/tihf8Trht9zP3scmUQfvGlAY9FU.jpg', 2024),
    (129,    'movie', true,  'Ruhların Kaçışı',  '/xvOEOMCzfV8qXkd1n1btZ8q4Psd.jpg', 2001),
    (372058, 'movie', true,  'Senin Adın',       '/jkK6XdJqSCm7maDV8xgbE0JVNIP.jpg', 2016),
    (155,    'movie', false, 'Kara Şövalye',     '/7IPCEr7ifdH5CtU97QG7XgAAtOp.jpg', 2008),
    (244786, 'movie', false, 'Whiplash',         '/q3Ev5vIC3fklycV9kfpVIdbRe14.jpg', 2014),
    (13393,  'movie', false, 'Babam ve Oğlum',   '/hPRCaz9PEjUZOknzCdyWGaGUN3.jpg', 2005),
    (1396,   'tv',    false, 'Breaking Bad',     '/anFx9aTOOYqgS3v7x3R84Kz67ly.jpg', 2008),
    (70523,  'tv',    false, 'Dark',             '/iZjXCicy63skS2hov8ZcemRvGj0.jpg', 2017),
    (1429,   'tv',    true,  'Attack on Titan',  '/qlbcGr0EYKRICD0MTrIwnIztQna.jpg', 2013),
    (95396,  'tv',    false, 'Severance',        '/pPHpeI2X1qEd1CS1SeyrdhZ4qnT.jpg', 2022),
    (87108,  'tv',    false, 'Chernobyl',        '/vDwYRtmfBgM9zq4o0xbeUuVo3DL.jpg', 2019),
    (13916,  'tv',    true,  'Ölüm Defteri',     '/iigTJJskR1PcjjXqxdyJwVB3BoU.jpg', 2006),
    (209867, 'tv',    true,  'Frieren Yolculuğumuzun Ardından', '/dhzbCznEzU67RXWYb53fyPe9Keb.jpg', 2023),
    (77994,  'tv',    false, 'Şahsiyet',         '/vnAsH4kvVVQYQZZ4pf3rJKx1fcR.jpg', 2018)
  on conflict on constraint contents_tmdb_media_unique do update
     set is_anime     = excluded.is_anime,
         title        = excluded.title,
         poster_path  = excluded.poster_path,
         release_year = excluded.release_year;

  -- -------------------------------------------------------------------
  -- 3. Puanlar ve yorumlar
  -- Yorumlar içerik sayfasında herkese görünür, bu yüzden spoilersızdır.
  -- Zevk uyumu için: deniz_izler ile selinizledi benzer, kaan_sinefil
  -- zıt puan verir; nisanur_k ile yalnızca 2 ortak içerik vardır.
  -- -------------------------------------------------------------------
  insert into public.ratings (user_id, content_id, score, review, created_at, updated_at)
  select p.id, c.id, v.puan, v.yorum, now() - v.once::interval, now() - v.once::interval
    from (values
      -- deniz_izler (ana demo kullanıcısı)
      ('deniz_izler', 157336, 'movie', 10, 'Sinemada izlediğim için şanslıyım. Müzik hâlâ kulağımda.', '19 days'),
      ('deniz_izler', 1396,   'tv',    10, 'İlk sezon biraz ağır ilerliyor, sabredin. Sonrası zaten kendini izletiyor.', '16 days'),
      ('deniz_izler', 27205,  'movie',  9, 'Üçüncü izleyişim, hâlâ yeni bir detay yakalıyorum.', '14 days'),
      ('deniz_izler', 278,    'movie',  9, null, '12 days'),
      ('deniz_izler', 129,    'movie',  9, 'Çocukken korkmuştum, şimdi hayran kaldım.', '9 days'),
      ('deniz_izler', 496243, 'movie',  9, 'Komedi diye başladım, sonra koltukta dikleştim.', '7 days'),
      ('deniz_izler', 87108,  'tv',     8, 'Beş bölüm, tek oturuşta. İçim karardı ama değdi.', '5 days'),
      ('deniz_izler', 70523,  'tv',     9, 'Aile ağacını kâğıda çizerek izledim, pişman değilim.', '2 days'),
      ('deniz_izler', 693134, 'movie',  8, 'Ses tasarımı inanılmaz. Biraz kısa kesilebilirdi.', '8 hours'),
      ('deniz_izler', 95396,  'tv',     9, '2. sezonun başlarındayım, şimdilik 9. Final iyiyse 10 yaparım.', '3 hours'),

      -- mertkaan_d
      ('mertkaan_d', 1396,   'tv',    10, 'Karakter dönüşümü nasıl yazılır, ders niteliğinde.', '18 days'),
      ('mertkaan_d', 155,    'movie',  9, 'Joker sahneye her girdiğinde film başka bir şeye dönüşüyor.', '15 days'),
      ('mertkaan_d', 1429,   'tv',     8, null, '13 days'),
      ('mertkaan_d', 27205,  'movie',  8, 'fikir 10, duygusal taraf bende pek çalışmadı', '10 days'),
      ('mertkaan_d', 77994,  'tv',     9, 'Haluk Bilginer tek başına yeter.', '6 days'),
      ('mertkaan_d', 87108,  'tv',    10, 'Korku dizisi değil ama izlediğim en korkutucu şey.', '4 days'),
      ('mertkaan_d', 70523,  'tv',     8, null, '20 hours'),
      ('mertkaan_d', 95396,  'tv',     9, 'ofis asansörüne artık başka gözle bakıyorum', '7 hours'),

      -- elifsu_sahne
      ('elifsu_sahne', 13393,  'movie', 10, 'Çetin Tekindor''un bakışı yetiyor, replik bile gerekmiyor. Mendil hazır olsun.', '17 days'),
      ('elifsu_sahne', 278,    'movie',  8, 'Güzel film ama listelerde hep birinci olması bana fazla geliyor.', '14 days'),
      ('elifsu_sahne', 244786, 'movie', 10, 'Son on dakikada nefes almayı unuttum.', '11 days'),
      ('elifsu_sahne', 27205,  'movie',  7, 'Karakterler birbirine kuralları anlatıp duruyor, duyguya az yer kalmış.', '8 days'),
      ('elifsu_sahne', 77994,  'tv',     8, 'Oyunculuklar tiyatro sahnesi gibi, çok katmanlı.', '3 days'),
      ('elifsu_sahne', 129,    'movie',  9, null, '1 day 6 hours'),
      ('elifsu_sahne', 496243, 'movie', 10, 'Merdivenlerin bile bir anlamı var. Mizansen dersi.', '6 hours'),

      -- animeci_burak
      ('animeci_burak', 1429,   'tv',    10, 'Baştan planlanmış hikâye diye buna denir. İkinci izleyişte her şey yerine oturuyor.', '18 days'),
      ('animeci_burak', 13916,  'tv',     9, 'İlk yarı kusursuz, ikinci yarıda tempo düşüyor. Yine de klasik.', '16 days'),
      ('animeci_burak', 129,    'movie',  8, null, '12 days'),
      ('animeci_burak', 372058, 'movie',  7, 'Görsellik 10, hikâye biraz aceleye gelmiş', '9 days'),
      ('animeci_burak', 27205,  'movie',  8, 'Paprika seven bunu da sever.', '6 days'),
      ('animeci_burak', 70523,  'tv',     6, 'Kim kimin nesi takip edemedim, 1. sezonda bıraktım.', '18 hours'),
      ('animeci_burak', 209867, 'tv',    10, 'Dövüş beklerken zaman üzerine en güzel hikâyelerden birini izledim.', '5 hours'),

      -- zeynoo94
      ('zeynoo94', 13393,  'movie',  9, 'Annemle izledik, ikimiz de konuşamadık.', '20 days'),
      ('zeynoo94', 87108,  'tv',     9, null, '15 days'),
      ('zeynoo94', 496243, 'movie',  8, 'Nereye gideceğini kestiremedim, bu bende nadir olur.', '10 days'),
      ('zeynoo94', 693134, 'movie',  6, 'Görüntü çok iyi de ben karakterlere bağlanamadım.', '5 days'),
      ('zeynoo94', 77994,  'tv',    10, 'Yerli polisiyede çıta bu. Katili baştan bilip yine de merak etmek ilginç his.', '1 day 3 hours'),
      ('zeynoo94', 70523,  'tv',    10, 'Defter tutmadan izlemeyin. Ciddiyim.', '9 hours'),
      ('zeynoo94', 95396,  'tv',     8, 'Yavaş yanıyor ama yanınca tam yanıyor.', '4 hours'),

      -- kaan_sinefil
      ('kaan_sinefil', 244786, 'movie',  9, 'Gösterişsiz, sıkı kurgulanmış. Övgüyü hak eden az filmden biri.', '17 days'),
      ('kaan_sinefil', 155,    'movie',  8, 'Süper kahraman filmi sevmem, bunu severim.', '13 days'),
      ('kaan_sinefil', 278,    'movie',  6, 'Fazla düzgün. Her şey olması gerektiği anda oluyor.', '12 days'),
      ('kaan_sinefil', 13393,  'movie',  7, 'Ağlatmak için biraz zorluyor ama oyuncular kurtarıyor.', '10 days'),
      ('kaan_sinefil', 157336, 'movie',  3, 'Üç saat boyunca müzik bana ne hissedeceğimi söyledi.', '8 days'),
      ('kaan_sinefil', 27205,  'movie',  5, 'Rüyalar bu kadar düzenli olmaz.', '6 days'),
      ('kaan_sinefil', 1396,   'tv',     6, null, '4 days'),
      ('kaan_sinefil', 70523,  'tv',     3, 'Herkes fısıldıyor, sürekli yağmur yağıyor. 4 bölüm dayandım.', '1 day 1 hour'),
      ('kaan_sinefil', 693134, 'movie',  4, 'Kum. Çok kum.', '10 hours'),
      ('kaan_sinefil', 95396,  'tv',     4, 'fikir güzel de o koridorlarda yürüme sahneleri yarıya inse olurdu', '2 hours'),

      -- selinizledi
      ('selinizledi', 157336, 'movie', 10, 'Babamla izledim. Gerisini anlatmayayım, yine ağlarım.', '19 days'),
      ('selinizledi', 1396,   'tv',     9, null, '15 days'),
      ('selinizledi', 372058, 'movie',  9, 'Film bitince 10 dakika tavana baktım.', '11 days'),
      ('selinizledi', 27205,  'movie',  9, 'Bitince sevdiklerinle tartışmak için birebir.', '9 days'),
      ('selinizledi', 129,    'movie', 10, 'Her yaşta ayrı bir film.', '6 days'),
      ('selinizledi', 496243, 'movie',  9, null, '3 days'),
      ('selinizledi', 70523,  'tv',     9, 'Müzikleri için bile izlenir. Jenerik müziğini hiç atlamadım.', '11 hours'),
      ('selinizledi', 95396,  'tv',    10, 'Son zamanlarda beni bu kadar meraklandıran başka dizi olmadı!', '5 hours'),

      -- ozan_kumanda
      ('ozan_kumanda', 155,    'movie', 10, 'Tartışmaya kapalı.', '18 days'),
      ('ozan_kumanda', 278,    'movie', 10, 'Televizyonda denk gelirsem yarısından da olsa oturur izlerim.', '16 days'),
      ('ozan_kumanda', 244786, 'movie',  8, null, '13 days'),
      ('ozan_kumanda', 1396,   'tv',     9, 'İki kere bitirdim, üçüncüye bahane arıyorum.', '7 days'),
      ('ozan_kumanda', 209867, 'tv',     7, 'Anime izlemem, kuzen zorladı. Fena değilmiş ya.', '2 days'),
      ('ozan_kumanda', 157336, 'movie',  9, 'Bilimsel kısmı ne kadar doğru bilmem, etkisi doğru.', '12 hours'),
      ('ozan_kumanda', 27205,  'movie', 10, 'Dönen koridor sahnesini gerçek set kurup çekmişler, saygı.', '8 hours'),
      ('ozan_kumanda', 693134, 'movie',  9, 'En büyük ekran neredeyse orada izleyin.', '4 hours'),

      -- nisanur_k
      ('nisanur_k', 129,    'movie', 10, 'Yemek sahnelerini izlerken acıkmayan var mı?', '17 days'),
      ('nisanur_k', 372058, 'movie', 10, 'Gökyüzü çizimlerini duvar kâğıdı yaptım.', '13 days'),
      ('nisanur_k', 13916,  'tv',     8, 'Zekâ savaşı diye başladım, uykusuz kaldım.', '8 days'),
      ('nisanur_k', 13393,  'movie',  9, null, '5 days'),
      ('nisanur_k', 1429,   'tv',     9, 'Bu kadar karanlık bir şeyi bu kadar seveceğimi düşünmezdim.', '1 day 2 hours'),
      ('nisanur_k', 157336, 'movie',  8, 'Uzay kısmından çok baba kız kısmı için.', '13 hours'),
      ('nisanur_k', 209867, 'tv',    10, 'Sıcacık ve hüzünlü. Çayla iyi gidiyor.', '6 hours'),

      -- baris_dizikolik
      ('baris_dizikolik', 278,    'movie',  9, null, '16 days'),
      ('baris_dizikolik', 13916,  'tv',     6, 'başı efsane, sonlara doğru koptum', '14 days'),
      ('baris_dizikolik', 1429,   'tv',     7, 'güzel ama arada çok bağırıyorlar', '11 days'),
      ('baris_dizikolik', 87108,  'tv',     9, 'Duruşma bölümü mükemmel yazılmış.', '9 days'),
      ('baris_dizikolik', 1396,   'tv',     8, 'sinek bölümünü geçerseniz gerisi akıyor :)', '6 days'),
      ('baris_dizikolik', 77994,  'tv',     9, 'bizden de böyle iş çıkıyormuş', '2 days'),
      ('baris_dizikolik', 70523,  'tv',     7, 'Son sezonda beynim yandı ama toparladı.', '14 hours'),
      ('baris_dizikolik', 95396,  'tv',     7, null, '9 hours')
    ) as v (kullanici, tmdb, tur, puan, yorum, once)
    join public.profiles p on p.username = v.kullanici
    join public.contents c on c.tmdb_id = v.tmdb and c.media_type = v.tur;

  -- -------------------------------------------------------------------
  -- 4. İzleme ilerlemesi
  -- Spoiler uyarısı için: deniz_izler Severance'ta S2 B4'te (oda S2 B10,
  -- uyarı çıkar), Dark'ı bitirmiş (oda S1 B10, uyarı çıkmaz).
  -- -------------------------------------------------------------------
  insert into public.watch_progress (user_id, content_id, season, episode, updated_at)
  select p.id, c.id, v.sezon, v.bolum, now() - v.once::interval
    from (values
      ('deniz_izler',     95396,  2, 4,  '3 hours'),
      ('deniz_izler',     70523,  3, 8,  '2 days'),
      ('deniz_izler',     1396,   5, 16, '16 days'),
      ('deniz_izler',     87108,  1, 5,  '5 days'),
      ('deniz_izler',     1429,   1, 3,  '2 hours'),
      ('mertkaan_d',      95396,  2, 10, '7 hours'),
      ('mertkaan_d',      70523,  3, 8,  '20 hours'),
      ('mertkaan_d',      1396,   5, 16, '18 days'),
      ('mertkaan_d',      1429,   4, 28, '13 days'),
      ('mertkaan_d',      87108,  1, 5,  '4 days'),
      ('elifsu_sahne',    77994,  1, 12, '3 days'),
      ('animeci_burak',   1429,   4, 28, '18 days'),
      ('animeci_burak',   13916,  1, 37, '16 days'),
      ('animeci_burak',   70523,  1, 6,  '18 hours'),
      ('animeci_burak',   209867, 1, 38, '5 hours'),
      ('zeynoo94',        95396,  2, 10, '4 hours'),
      ('zeynoo94',        70523,  3, 8,  '9 hours'),
      ('zeynoo94',        77994,  1, 12, '1 day 3 hours'),
      ('zeynoo94',        87108,  1, 5,  '15 days'),
      ('kaan_sinefil',    70523,  1, 4,  '1 day 1 hour'),
      ('kaan_sinefil',    95396,  1, 5,  '2 hours'),
      ('kaan_sinefil',    1396,   3, 2,  '4 days'),
      ('selinizledi',     95396,  2, 10, '5 hours'),
      ('selinizledi',     70523,  3, 8,  '11 hours'),
      ('selinizledi',     1396,   5, 16, '15 days'),
      ('ozan_kumanda',    1396,   5, 16, '7 days'),
      ('ozan_kumanda',    209867, 1, 12, '2 days'),
      ('nisanur_k',       1429,   4, 28, '1 day 2 hours'),
      ('nisanur_k',       13916,  1, 37, '8 days'),
      ('nisanur_k',       209867, 1, 38, '6 hours'),
      ('baris_dizikolik', 95396,  2, 10, '9 hours'),
      ('baris_dizikolik', 70523,  3, 8,  '14 hours'),
      ('baris_dizikolik', 1396,   5, 16, '6 days'),
      ('baris_dizikolik', 1429,   4, 28, '11 days')
    ) as v (kullanici, tmdb, sezon, bolum, once)
    join public.profiles p on p.username = v.kullanici
    join public.contents c on c.tmdb_id = v.tmdb and c.media_type = 'tv';

  -- Puanladığı filmi izlemiş sayılır (filmde sezon 0, bölüm 1 = izledi).
  insert into public.watch_progress (user_id, content_id, season, episode, updated_at)
  select r.user_id, r.content_id, 0, 1, r.created_at
    from public.ratings r
    join public.contents c on c.id = r.content_id and c.media_type = 'movie'
    join auth.users u on u.id = r.user_id
   where u.email like '%@demo.example.com';

  -- -------------------------------------------------------------------
  -- 5. Odalar (sezon ve bölüm null ise oda spoilersızdır)
  -- -------------------------------------------------------------------
  insert into public.rooms (content_id, owner_id, title, spoiler_season, spoiler_episode, created_at, last_message_at)
  select c.id, p.id, v.baslik, v.sezon, v.bolum, now() - v.once::interval, now() - v.once::interval
    from (values
      ('mertkaan_d',    95396,  'tv',    'Severance 2. sezon finali',         2,    10,   '9 hours'),
      ('deniz_izler',   70523,  'tv',    'Dark 1. sezon: kim kimin nesi?',    1,    10,   '4 days'),
      ('ozan_kumanda',  1396,   'tv',    'Breaking Bad final tartışması',     5,    16,   '6 days'),
      ('ozan_kumanda',  27205,  'movie', 'Topaç düştü mü?',                   0,    1,    '10 hours'),
      ('selinizledi',   157336, 'movie', 'Kütüphane sahnesini konuşalım',     0,    1,    '3 days'),
      ('deniz_izler',   1429,   'tv',    'AoT''ye başlayayım mı? Spoilersız', null, null, '1 day 4 hours'),
      ('nisanur_k',     209867, 'tv',    'Frieren sevenler, spoilersız',      null, null, '8 hours'),
      ('kaan_sinefil',  693134, 'movie', 'Dune 2 abartılıyor mu?',            null, null, '7 hours'),
      ('zeynoo94',      77994,  'tv',    'Şahsiyet izlemeye değer mi?',       null, null, '5 days')
    ) as v (sahip, tmdb, tur, baslik, sezon, bolum, once)
    join public.profiles p on p.username = v.sahip
    join public.contents c on c.tmdb_id = v.tmdb and c.media_type = v.tur;

  -- -------------------------------------------------------------------
  -- 6. Oda mesajları
  -- Son sütun: kaç dakika önce yazıldı (60 = 1 saat, 1440 = 1 gün).
  -- "order by" en eskiden başlar; böylece id sırası da zaman sırasıdır ve
  -- tetikleyici odanın last_message_at'ini gerçekten son mesaja getirir.
  -- -------------------------------------------------------------------
  insert into public.room_messages (room_id, user_id, body, created_at)
  select r.id, p.id, v.mesaj, now() - v.dakika * interval '1 minute'
    from (values
      -- Severance, S2 B10'a kadar spoiler
      ('Severance 2. sezon finali', 'mertkaan_d',      'Finali bitiren var mı, konuşacak insan arıyorum', 530),
      ('Severance 2. sezon finali', 'zeynoo94',        'Bitirdim az önce. Gemma kapının öbür tarafında bağırırken içim parçalandı', 524),
      ('Severance 2. sezon finali', 'mertkaan_d',      'innie Mark''ın Helly''ye dönmesi doğru karardı bence', 519),
      ('Severance 2. sezon finali', 'zeynoo94',        'Doğru mu?? Kadın yıllardır orada kapalı!', 517),
      ('Severance 2. sezon finali', 'mertkaan_d',      'ama innie için o yabancı biri. kapıdan çıksa kendi hayatı bitecek', 512),
      ('Severance 2. sezon finali', 'baris_dizikolik', 'ikiniz de haklısınız, dizi de tam bunu istiyor zaten', 470),
      ('Severance 2. sezon finali', 'selinizledi',     'Kamerayla birbirlerine mesaj bıraktıkları sahne sezonun en iyisi olabilir. Aynı adam ama iki ayrı kişi izliyorsun', 415),
      ('Severance 2. sezon finali', 'baris_dizikolik', 'orada dış Mark''ın Helly''nin adını yanlış söylemesi :D', 409),
      ('Severance 2. sezon finali', 'selinizledi',     'Evet! Heleny dedi, iç Mark o an koptu zaten', 404),
      ('Severance 2. sezon finali', 'zeynoo94',        'Bando takımı peki? Milchick''in dansından sonra bunu da beklemiyordum', 290),
      ('Severance 2. sezon finali', 'mertkaan_d',      'keçi bölümünün sonunda bir işe yaraması beni bitirdi', 283),
      ('Severance 2. sezon finali', 'selinizledi',     '3. sezon için beklemek işkence olacak', 122),
      ('Severance 2. sezon finali', 'baris_dizikolik', 'baştan izleyelim o zaman, haftada iki bölüm?', 74),
      ('Severance 2. sezon finali', 'zeynoo94',        'Ben varım', 41),

      -- Dark, S1 B10'a kadar spoiler
      ('Dark 1. sezon: kim kimin nesi?', 'deniz_izler',     'Oda 1. sezon sonuna kadar, lütfen 2 ve 3''ten bir şey yazmayalım', 5700),
      ('Dark 1. sezon: kim kimin nesi?', 'selinizledi',     'Mikkel''in Jonas''ın babası çıktığı an ekranı durdurup odada tur attım', 5640),
      ('Dark 1. sezon: kim kimin nesi?', 'baris_dizikolik', 'ben o bölümden sonra kâğıt kalem aldım', 5610),
      ('Dark 1. sezon: kim kimin nesi?', 'deniz_izler',     'Benim çizdiğim ağaçta oklar birbirine giriyor, resmen metro haritası', 580),
      ('Dark 1. sezon: kim kimin nesi?', 'zeynoo94',        'Ulrich''in 1953''te küçük Helge''ye yaptığı şey... Oğlunu ararken neye dönüştü adam', 566),
      ('Dark 1. sezon: kim kimin nesi?', 'selinizledi',     'Orada hem anlıyorsun hem affedemiyorsun', 560),
      ('Dark 1. sezon: kim kimin nesi?', 'mertkaan_d',      '33 yıl döngüsünü anlatan sahneyi dün tekrar açtım, yine tam oturmadı', 395),
      ('Dark 1. sezon: kim kimin nesi?', 'deniz_izler',     'Kısaca 1953, 1986, 2019. Mağaradaki geçit bu üçünü bağlıyor diye düşün', 388),
      ('Dark 1. sezon: kim kimin nesi?', 'mertkaan_d',      'tamam şimdi oldu, eyvallah', 385),
      ('Dark 1. sezon: kim kimin nesi?', 'zeynoo94',        'Jonas''ın finalde uyandığı yer neresi diye ilk izleyişte gece uyuyamamıştım', 178),
      ('Dark 1. sezon: kim kimin nesi?', 'deniz_izler',     'Ben aynı gece 2. sezona geçtim, daha fazla bir şey demiyorum :)', 96),

      -- Breaking Bad, finale kadar spoiler
      ('Breaking Bad final tartışması', 'ozan_kumanda',    'Soru basit: Ozymandias mı daha iyi, final mi?', 8500),
      ('Breaking Bad final tartışması', 'mertkaan_d',      'Ozymandias. Çölde yere yığıldığı an dizi orada bitse olurdu', 8440),
      ('Breaking Bad final tartışması', 'selinizledi',     'Telefon konuşması sahnesi... polis dinliyor diye Skyler''ı aklamaya çalışıyor, çok sonra anladım', 8390),
      ('Breaking Bad final tartışması', 'deniz_izler',     'Finalde "kendim için yaptım" demesi bütün diziyi kapattı bence. Beş sezon beklediğim cümle oydu', 610),
      ('Breaking Bad final tartışması', 'ozan_kumanda',    'aynen, o cümle olmasa final eksik kalırdı', 598),
      ('Breaking Bad final tartışması', 'baris_dizikolik', 'bagajdaki makineli tüfek biraz fazla değil miydi ya', 455),
      ('Breaking Bad final tartışması', 'ozan_kumanda',    'Adam kimya öğretmeni, garaj kapısı motorundan düzenek kurmuş, sen buna mı takıldın :D', 449),
      ('Breaking Bad final tartışması', 'baris_dizikolik', 'haklısın sustum', 447),
      ('Breaking Bad final tartışması', 'selinizledi',     'Jesse''nin arabayla kaçarken hem ağlayıp hem gülmesi. Benim için final o.', 230),
      ('Breaking Bad final tartışması', 'deniz_izler',     'El Camino''yu izlediniz mi, oradan devam ediyor', 140),

      -- Başlangıç, filmin tamamı spoiler
      ('Topaç düştü mü?', 'ozan_kumanda',  'Klasik soruyla açıyorum. Düştü mü düşmedi mi?', 590),
      ('Topaç düştü mü?', 'deniz_izler',   'Sallanıyordu, düşecekti. Rüyada hiç sallanmıyor', 584),
      ('Topaç düştü mü?', 'kaan_sinefil',  'Önemi yok. Cobb dönüp bakmıyor bile, cevap o.', 571),
      ('Topaç düştü mü?', 'selinizledi',   'Kaan''la aynı fikirde olacağım günü de gördüm', 566),
      ('Topaç düştü mü?', 'elifsu_sahne',  'Alyansa dikkat eden oldu mu? Rüyalarda takıyor, gerçekte takmıyor. Son sahnede parmağı boş', 340),
      ('Topaç düştü mü?', 'ozan_kumanda',  'bunu bilmiyordum, şimdi gidip kare kare bakacağım', 334),
      ('Topaç düştü mü?', 'animeci_burak', 'çocukların kıyafetleri de aynı değilmiş diyorlar', 205),
      ('Topaç düştü mü?', 'ozan_kumanda',  'Baktım, Elif haklı. Yüzük yok. Benim için konu kapandı', 63),

      -- Yıldızlararası, filmin tamamı spoiler
      ('Kütüphane sahnesini konuşalım', 'selinizledi',  'Rafların arkasındakinin Cooper olduğunu önceden tahmin eden var mı gerçekten?', 4200),
      ('Kütüphane sahnesini konuşalım', 'ozan_kumanda', 'Ben "hayalet" lafından şüphelenmiştim ama bu kadarını değil', 4130),
      ('Kütüphane sahnesini konuşalım', 'nisanur_k',    'Saatin ibresiyle mesaj göndermesi çok ince düşünülmüş', 620),
      ('Kütüphane sahnesini konuşalım', 'kaan_sinefil', 'Kara deliğe düşüp kızının odasına çıkmak... orada filmden koptum', 480),
      ('Kütüphane sahnesini konuşalım', 'deniz_izler',  'Beni asıl 23 yıllık videoları izlediği sahne yıktı. Bir saatlik hata, çocukların büyümüş', 472),
      ('Kütüphane sahnesini konuşalım', 'selinizledi',  'O sahneyi atlayarak izliyorum artık, dayanamıyorum', 300),
      ('Kütüphane sahnesini konuşalım', 'ozan_kumanda', 'TARS''ı da unutmayalım, filmin en iyi karakteri', 155),

      -- Attack on Titan, spoilersız
      ('AoT''ye başlayayım mı? Spoilersız', 'deniz_izler',     'Anime konusunda acemiyim. Bununla başlanır mı?', 1650),
      ('AoT''ye başlayayım mı? Spoilersız', 'animeci_burak',   'Başlanır. İlk bölümü izle, devamı kendiliğinden gelir', 1630),
      ('AoT''ye başlayayım mı? Spoilersız', 'nisanur_k',       'Biraz sert ama, onu bil. Yemek yerken izleme derim', 1615),
      ('AoT''ye başlayayım mı? Spoilersız', 'baris_dizikolik', 'sakın yorumlara bakma, internet spoiler kaynıyor', 540),
      ('AoT''ye başlayayım mı? Spoilersız', 'deniz_izler',     'İlk üç bölümü izledim. Bu ne tempo ya', 118),
      ('AoT''ye başlayayım mı? Spoilersız', 'animeci_burak',   'demiştim :) müzikler de sardı mı', 104),
      ('AoT''ye başlayayım mı? Spoilersız', 'deniz_izler',     'Açılış şarkısı telefonun zil sesi oldu bile', 88),
      ('AoT''ye başlayayım mı? Spoilersız', 'nisanur_k',       'Bir kişi daha kazandık', 52),

      -- Frieren, spoilersız
      ('Frieren sevenler, spoilersız', 'nisanur_k',     'Macera bittikten sonra başlayan hikâye fikrine bayıldım. Siz nasıl buldunuz?', 470),
      ('Frieren sevenler, spoilersız', 'animeci_burak', 'son yılların en iyisi benim için. acele etmiyor, güzelliği orada', 462),
      ('Frieren sevenler, spoilersız', 'ozan_kumanda',  'Ben 12. bölümdeyim, kavga az diye söylenerek başladım, şimdi kimseye bırakmıyorum', 350),
      ('Frieren sevenler, spoilersız', 'nisanur_k',     'Hahah kuzenin kazanmış', 344),
      ('Frieren sevenler, spoilersız', 'selinizledi',   'Senin Adın''ı seven bunu da sever mi?', 215),
      ('Frieren sevenler, spoilersız', 'nisanur_k',     'Sever ama o kadar çabuk ağlatmıyor, sinsi sinsi ağlatıyor', 209),
      ('Frieren sevenler, spoilersız', 'animeci_burak', 'Stark''ın utangaçlığı için bile izlenir', 80),

      -- Dune 2, spoilersız
      ('Dune 2 abartılıyor mu?', 'kaan_sinefil', 'İlk filmi de sevmemiştim, ikincisi bana yine uzun geldi. Neyi kaçırıyorum?', 410),
      ('Dune 2 abartılıyor mu?', 'ozan_kumanda', 'Nerede izledin? Telefonda izlediysen konuşmayalım', 403),
      ('Dune 2 abartılıyor mu?', 'kaan_sinefil', 'Salonda izledim, en ortadan', 398),
      ('Dune 2 abartılıyor mu?', 'zeynoo94',     'Ben de bağlanamadım ama siyah beyaz arena kısmı çok iyiydi', 310),
      ('Dune 2 abartılıyor mu?', 'deniz_izler',  'Kitabı okuyan var mı? Önce onu okusam film daha mı oturur', 245),
      ('Dune 2 abartılıyor mu?', 'ozan_kumanda', 'İlk kitap yeter. Terimler sözlüğü arkada, bol bol bakacaksın', 238),
      ('Dune 2 abartılıyor mu?', 'kaan_sinefil', 'Kitabı deneyeceğim. Filme ikinci şans yok ama', 58),

      -- Şahsiyet, spoilersız
      ('Şahsiyet izlemeye değer mi?', 'zeynoo94',        'Yerli dizi izlemem diyenlere tek önerim bu. İzleyen el kaldırsın', 7000),
      ('Şahsiyet izlemeye değer mi?', 'mertkaan_d',      'el kaldırdım. ilk sezon 12 bölüm, hiç uzatmıyor', 6900),
      ('Şahsiyet izlemeye değer mi?', 'elifsu_sahne',    'Haluk Bilginer bu rolle Uluslararası Emmy aldı, boşuna değil', 640),
      ('Şahsiyet izlemeye değer mi?', 'deniz_izler',     'Listeme ekledim. Çok karanlık mı?', 260),
      ('Şahsiyet izlemeye değer mi?', 'zeynoo94',        'Karanlık ama arada gülüyorsun da. Hafta sonu başla', 251),
      ('Şahsiyet izlemeye değer mi?', 'baris_dizikolik', 'ben bir günde bitirdim, kuralım yine çöp oldu', 133)
    ) as v (oda, kullanici, mesaj, dakika)
    join public.profiles p on p.username = v.kullanici
    join public.rooms r on r.title = v.oda
    -- Aynı başlıkta gerçek bir kullanıcının odası varsa ona yazılmasın.
    join auth.users u on u.id = r.owner_id and u.email like '%@demo.example.com'
   order by v.dakika desc;

  -- -------------------------------------------------------------------
  -- 7. Gönderiler ve beğeniler
  -- tmdb boşsa gönderi içerik etiketi taşımaz.
  -- -------------------------------------------------------------------
  for gonderi in
    select * from (values
      ('ozan_kumanda',    155,    'movie', 'Kara Şövalye kaç yıllık film, hâlâ yaşlanmadı. Bu akşam yine açıyorum.', 24500,
        array['mertkaan_d', 'deniz_izler', 'kaan_sinefil']),
      ('selinizledi',     null,   null,    'İzleme listem 143 oldu. Listeye eklemek de bir hobi sayılır mı?', 20200,
        array['deniz_izler', 'baris_dizikolik', 'nisanur_k', 'zeynoo94', 'elifsu_sahne']),
      ('elifsu_sahne',    244786, 'movie', 'Kulüpte Whiplash gösterimi yaptık. Işıklar açıldığında kimse kalkmadı.', 15900,
        array['kaan_sinefil', 'selinizledi', 'ozan_kumanda']),
      ('baris_dizikolik', null,   null,    'günde bir bölüm izleme kuralı: 4. gün, 11 bölüm', 11600,
        array['mertkaan_d', 'selinizledi', 'zeynoo94', 'deniz_izler']),
      ('deniz_izler',     87108,  'tv',    'Chernobyl bitti. Podcast''i de varmış, bölüm bölüm nasıl çektiklerini anlatıyorlar. Sırada o var.', 7100,
        array['mertkaan_d', 'zeynoo94', 'selinizledi']),
      ('animeci_burak',   13916,  'tv',    'Ölüm Defteri''ni kardeşime izletiyorum. "Sen kimin tarafındasın" kavgası 2. bölümde başladı.', 4300,
        array['nisanur_k', 'baris_dizikolik']),
      ('deniz_izler',     70523,  'tv',    'Dark''ı sonunda bitirdim. Aile ağacı çizimim A4''e sığmadı, arkasına da taştı.', 2800,
        array['selinizledi', 'zeynoo94', 'baris_dizikolik', 'mertkaan_d', 'nisanur_k']),
      ('zeynoo94',        77994,  'tv',    'Babama Şahsiyet açtım, "bir bölüm bakarım" dedi. Şu an 5. bölümdeyiz ve çay bitti.', 1580,
        array['elifsu_sahne', 'mertkaan_d', 'deniz_izler', 'baris_dizikolik']),
      ('kaan_sinefil',    null,   null,    'Siyah beyaz film önerisi alırım. Çok bilinenleri yazmayın lütfen.', 1130,
        array['elifsu_sahne']),
      ('nisanur_k',       129,    'movie', 'Yağmur, battaniye, Ruhların Kaçışı. Kaçıncı kez saymayı bıraktım.', 780,
        array['selinizledi', 'animeci_burak', 'deniz_izler', 'elifsu_sahne']),
      ('mertkaan_d',      95396,  'tv',    'Severance finalini izledim. Spoiler vermiyorum ama odaya bekliyorum, konuşmamız lazım.', 535,
        array['zeynoo94', 'selinizledi', 'baris_dizikolik']),
      ('elifsu_sahne',    496243, 'movie', 'Parazit''i ikinci kez izleyince ilk yarının ne kadar gergin olduğunu fark ettim. İlkinde gülüyordum.', 365,
        array['deniz_izler', 'zeynoo94', 'selinizledi', 'kaan_sinefil']),
      ('animeci_burak',   209867, 'tv',    'Frieren izlemeyen arkadaşlarım için sunum hazırladım. 14 slayt. Şaka değil.', 300,
        array['nisanur_k', 'ozan_kumanda', 'selinizledi', 'deniz_izler', 'baris_dizikolik']),
      ('ozan_kumanda',    693134, 'movie', 'Dune''u bir daha sinemada oynatsalar bir daha giderim.', 235,
        array['deniz_izler', 'mertkaan_d']),
      ('deniz_izler',     95396,  'tv',    'Severance 2. sezon 4. bölümdeyim. Lütfen kimse bana bir şey anlatmasın!', 170,
        array['mertkaan_d', 'selinizledi', 'zeynoo94', 'ozan_kumanda', 'baris_dizikolik', 'nisanur_k']),
      ('selinizledi',     null,   null,    'Final haftası dizi izlememe sözü verdim. Tutma ihtimalime puan verin, 1-10.', 115,
        array['baris_dizikolik', 'deniz_izler', 'elifsu_sahne', 'nisanur_k']),
      ('deniz_izler',     1429,   'tv',    'Hayatımda ilk kez anime izliyorum ve gece 3''e kadar oturdum. Suçlu: animeci_burak', 85,
        array['animeci_burak', 'nisanur_k', 'selinizledi', 'mertkaan_d']),
      ('baris_dizikolik', null,   null,    'bölüm sonunda "sonraki bölüm 5 saniye içinde" yazısı insan haklarına aykırı', 34,
        array['selinizledi', 'zeynoo94', 'mertkaan_d', 'animeci_burak', 'deniz_izler'])
    ) as v (kullanici, tmdb, tur, metin, dakika, begenenler)
    order by v.dakika desc
  loop
    insert into public.posts (user_id, body, content_id, created_at)
    values (
      (select id from public.profiles where username = gonderi.kullanici),
      gonderi.metin,
      (select id from public.contents where tmdb_id = gonderi.tmdb and media_type = gonderi.tur),
      now() - gonderi.dakika * interval '1 minute'
    )
    returning id into yeni_gonderi;

    insert into public.post_likes (post_id, user_id)
    select yeni_gonderi, p.id
      from public.profiles p
     where p.username = any (gonderi.begenenler);
  end loop;

  -- -------------------------------------------------------------------
  -- 8. Takipler
  -- -------------------------------------------------------------------
  insert into public.follows (follower_id, following_id, created_at)
  select a.id, b.id, now() - v.once::interval
    from (values
      ('deniz_izler',     'selinizledi',     '20 days'),
      ('deniz_izler',     'mertkaan_d',      '19 days'),
      ('deniz_izler',     'zeynoo94',        '15 days'),
      ('deniz_izler',     'ozan_kumanda',    '12 days'),
      ('deniz_izler',     'animeci_burak',   '1 day 3 hours'),
      ('deniz_izler',     'kaan_sinefil',    '6 days'),
      ('selinizledi',     'deniz_izler',     '20 days'),
      ('mertkaan_d',      'deniz_izler',     '18 days'),
      ('zeynoo94',        'deniz_izler',     '14 days'),
      ('ozan_kumanda',    'deniz_izler',     '9 days'),
      ('baris_dizikolik', 'deniz_izler',     '4 days'),
      ('animeci_burak',   'deniz_izler',     '1 day 2 hours'),
      ('nisanur_k',       'deniz_izler',     '2 hours'),
      ('selinizledi',     'zeynoo94',        '17 days'),
      ('selinizledi',     'nisanur_k',       '13 days'),
      ('selinizledi',     'baris_dizikolik', '8 days'),
      ('mertkaan_d',      'zeynoo94',        '16 days'),
      ('mertkaan_d',      'baris_dizikolik', '11 days'),
      ('elifsu_sahne',    'kaan_sinefil',    '15 days'),
      ('elifsu_sahne',    'selinizledi',     '10 days'),
      ('animeci_burak',   'nisanur_k',       '18 days'),
      ('nisanur_k',       'animeci_burak',   '18 days'),
      ('nisanur_k',       'selinizledi',     '12 days'),
      ('zeynoo94',        'elifsu_sahne',    '7 days'),
      ('zeynoo94',        'mertkaan_d',      '16 days'),
      ('kaan_sinefil',    'elifsu_sahne',    '14 days'),
      ('ozan_kumanda',    'mertkaan_d',      '10 days'),
      ('ozan_kumanda',    'kaan_sinefil',    '5 days'),
      ('baris_dizikolik', 'mertkaan_d',      '11 days'),
      ('baris_dizikolik', 'selinizledi',     '3 days')
    ) as v (takip_eden, takip_edilen, once)
    join public.profiles a on a.username = v.takip_eden
    join public.profiles b on b.username = v.takip_edilen;

  -- -------------------------------------------------------------------
  -- 9. Özel mesajlar
  -- Konuşmada küçük id user_a, büyük id user_b olur.
  -- -------------------------------------------------------------------
  insert into public.conversations (user_a, user_b)
  select least(a.id, b.id), greatest(a.id, b.id)
    from (values
      ('deniz_izler', 'selinizledi'),
      ('deniz_izler', 'mertkaan_d'),
      ('deniz_izler', 'nisanur_k'),
      ('deniz_izler', 'kaan_sinefil'),
      ('selinizledi', 'zeynoo94')
    ) as v (kisi1, kisi2)
    join public.profiles a on a.username = v.kisi1
    join public.profiles b on b.username = v.kisi2;

  -- Son sütun: okundu mu. false olanlar alıcıda "okunmamış" görünür.
  insert into public.direct_messages (conversation_id, sender_id, body, created_at, read_at)
  select k.id, g.id, v.mesaj,
         now() - v.dakika * interval '1 minute',
         case when v.okundu then now() - (v.dakika - 1) * interval '1 minute' end
    from (values
      ('selinizledi',  'deniz_izler',  'Zevk uyumumuz kaç çıktı gördün mü, resmen aynı kişiyiz', 2950, true),
      ('deniz_izler',  'selinizledi',  'Gördüm :D bir tek Ruhların Kaçışı''na verdiğin 10''a yetişemedim', 2938, true),
      ('selinizledi',  'deniz_izler',  'Severance''ı bitirince ona 10 vereceksin, iddiaya var mısın', 2930, true),
      ('deniz_izler',  'selinizledi',  'Varım, kaybeden kahve ısmarlar', 2921, true),
      ('selinizledi',  'deniz_izler',  'Kaçıncı bölümdesin?', 47, false),
      ('selinizledi',  'deniz_izler',  'Bu arada cumartesi sinemaya gidiyoruz, gelsene', 45, false),

      ('mertkaan_d',   'deniz_izler',  'final odasını açtım ama sen girme daha', 520, true),
      ('deniz_izler',  'mertkaan_d',   'Uyarı çıktı zaten, girmedim. Hafta sonu bitiririm', 505, true),
      ('mertkaan_d',   'deniz_izler',  'bitirince haber ver, saatlerce konuşacağız', 26, false),

      ('deniz_izler',  'nisanur_k',    'Selam! AoT odasındaki uyarın için sağ ol, yemekte izlemedim', 112, true),
      ('nisanur_k',    'deniz_izler',  'Hahah iyi yapmışsın. Yanına daha sakin bir şey de lazım olursa Frieren''e bak', 101, true),
      ('deniz_izler',  'nisanur_k',    'Listeye ekledim bile', 98, true),

      ('kaan_sinefil', 'deniz_izler',  'Yıldızlararası''na 10 vermişsin. Konuşmamız lazım.', 1720, true),
      ('deniz_izler',  'kaan_sinefil', 'Sen 3 vermişsin, asıl seninle konuşmamız lazım', 1700, true),
      ('kaan_sinefil', 'deniz_izler',  'Whiplash''i izledin mi peki? Onda anlaşırız belki', 1690, true),
      ('deniz_izler',  'kaan_sinefil', 'İzlemedim, bu hafta bakayım', 1660, true),

      ('zeynoo94',     'selinizledi',  'Yeniden izleme işine gerçekten başlıyor muyuz', 36, true),
      ('selinizledi',  'zeynoo94',     'Pazar akşamı ilk iki bölüm, anlaştık mı?', 29, false)
    ) as v (gonderen, alici, mesaj, dakika, okundu)
    join public.profiles g on g.username = v.gonderen
    join public.profiles a on a.username = v.alici
    join public.conversations k on k.user_a = least(g.id, a.id) and k.user_b = greatest(g.id, a.id)
   order by v.dakika desc;

  -- -------------------------------------------------------------------
  -- Tarih tetikleyicilerini yeniden aç
  -- -------------------------------------------------------------------
  alter table public.ratings         enable trigger ratings_force_created_at;
  alter table public.room_messages   enable trigger room_messages_force_created_at;
  alter table public.direct_messages enable trigger direct_messages_force_created_at;
  alter table public.posts           enable trigger posts_force_created_at;
  alter table public.follows         enable trigger follows_force_created_at;
end;
$seed$;

-- Özet: demo hesaplarına ait satır sayıları
with demo as (
  select id from auth.users where email like '%@demo.example.com'
)
select 'kullanıcı' as tablo, count(*) as satir from demo
union all select 'puan',            count(*) from public.ratings         where user_id     in (select id from demo)
union all select 'yorumlu puan',    count(*) from public.ratings         where user_id     in (select id from demo) and review is not null
union all select 'izleme durumu',   count(*) from public.watch_progress  where user_id     in (select id from demo)
union all select 'oda',             count(*) from public.rooms           where owner_id    in (select id from demo)
union all select 'oda mesajı',      count(*) from public.room_messages   where user_id     in (select id from demo)
union all select 'gönderi',         count(*) from public.posts           where user_id     in (select id from demo)
union all select 'beğeni',          count(*) from public.post_likes      where user_id     in (select id from demo)
union all select 'takip',           count(*) from public.follows         where follower_id in (select id from demo)
union all select 'özel konuşma',    count(*) from public.conversations   where user_a      in (select id from demo)
union all select 'özel mesaj',      count(*) from public.direct_messages where sender_id   in (select id from demo);

-- =====================================================================
-- TEMİZLİK: yalnızca demo hesaplarını ve onlara bağlı verileri siler.
-- Gerekince aşağıdaki satırı (baştaki "--" olmadan) tek başına çalıştırın.
-- =====================================================================
-- delete from auth.users where email like '%@demo.example.com';
