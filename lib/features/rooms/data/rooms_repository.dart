import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/rooms/models/room.dart';
import 'package:rewsta/features/rooms/models/room_message.dart';

// rooms ve room_messages tabloları ile oda Realtime kanalının tek yeri.
// Giriş yapan kullanıcının id'si çağırandan gelir; sınıf oturuma bağlı
// kalmaz ve testte sahtesi kolay yazılır.
class RoomsRepository {
  RoomsRepository(this.db);

  final SupabaseClient db;

  // Sohbet açılışında ve "eskileri yükle"de bir seferde gelen mesaj sayısı.
  static const pageSize = 50;

  // Oda + sahibinin kullanıcı adı + içerik bilgisi tek sorguda.
  static const _roomSelect =
      '*, owner:profiles(username), '
      'content:contents(title, media_type, tmdb_id)';

  // Mesaj + yazarın kullanıcı adı ve avatarı tek sorguda.
  static const _messageSelect = '*, author:profiles(username, avatar_url)';

  // İçeriğin odaları, son mesajı en yeni olan üstte.
  Future<List<Room>> fetchRooms(int contentId) async {
    final rows = await db
        .from('rooms')
        .select(_roomSelect)
        .eq('content_id', contentId)
        .order('last_message_at', ascending: false)
        .limit(50);
    return rows.map(Room.fromMap).toList();
  }

  Future<Room> fetchRoom(String roomId) async {
    final row = await db
        .from('rooms')
        .select(_roomSelect)
        .eq('id', roomId)
        .single();
    return Room.fromMap(row);
  }

  // Yeni oda. created_at ve last_message_at gönderilmez; sunucu atar.
  // Eklenen satır geri istenir; ekran yeni odanın id'si ile odaya gider.
  Future<Room> createRoom({
    required int contentId,
    required String ownerId,
    required String title,
    int? spoilerSeason,
    int? spoilerEpisode,
  }) async {
    final row = await db
        .from('rooms')
        .insert({
          'content_id': contentId,
          'owner_id': ownerId,
          'title': title.trim(),
          'spoiler_season': spoilerSeason,
          'spoiler_episode': spoilerEpisode,
        })
        .select(_roomSelect)
        .single();
    return Room.fromMap(row);
  }

  // Güvenlik kuralı yalnızca oda sahibine izin verir; başkası denerse
  // satır güncellenmez.
  Future<void> updateRoomTitle(String roomId, String title) async {
    await db.from('rooms').update({'title': title.trim()}).eq('id', roomId);
  }

  // Odanın mesajları veritabanında "on delete cascade" ile birlikte silinir.
  Future<void> deleteRoom(String roomId) async {
    await db.from('rooms').delete().eq('id', roomId);
  }

  // Son [pageSize] mesaj. Sorgu en yeniden eskiye çeker (limit en yenileri
  // alsın diye), ekran ise eskiden yeniye gösterir; o yüzden ters çevrilir.
  Future<List<RoomMessage>> fetchLatestMessages(String roomId) async {
    final rows = await db
        .from('room_messages')
        .select(_messageSelect)
        .eq('room_id', roomId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(pageSize);
    return rows.map(RoomMessage.fromMap).toList().reversed.toList();
  }

  // [oldest]'ten daha eski bir sayfa. "lte" (küçük ya da eşit) kullanılır:
  // aynı anda yazılmış mesajlar kaçmasın; zaten bilinenleri ekran id ile eler.
  Future<List<RoomMessage>> fetchOlderMessages(
    String roomId,
    RoomMessage oldest,
  ) async {
    final rows = await db
        .from('room_messages')
        .select(_messageSelect)
        .eq('room_id', roomId)
        .lte('created_at', oldest.createdAt.toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(pageSize);
    return rows.map(RoomMessage.fromMap).toList().reversed.toList();
  }

  // Bağlantı koptuğu sürede kaçan mesajlar: [newest]'ten bu yana yazılanlar.
  // Yine "gte" (büyük ya da eşit) ve id ile eleme.
  Future<List<RoomMessage>> fetchMessagesSince(
    String roomId,
    RoomMessage newest,
  ) async {
    final rows = await db
        .from('room_messages')
        .select(_messageSelect)
        .eq('room_id', roomId)
        .gte('created_at', newest.createdAt.toUtc().toIso8601String())
        .order('created_at')
        .order('id')
        .limit(200);
    return rows.map(RoomMessage.fromMap).toList();
  }

  // Göndermek yalnızca tabloya eklemektir. Mesaj ekrana buradan değil,
  // Realtime kanalından düşer (gönderen dahil herkese aynı yol).
  Future<void> sendMessage({
    required String roomId,
    required String userId,
    required String body,
  }) async {
    await db.from('room_messages').insert({
      'room_id': roomId,
      'user_id': userId,
      'body': body.trim(),
    });
  }

  // Güvenlik kuralı: kendi mesajı ya da oda sahibiyse odadaki her mesaj.
  Future<void> deleteMessage(int messageId) async {
    await db.from('room_messages').delete().eq('id', messageId);
  }

  // Realtime mesajında yazarın yalnızca id'si olur; ad ve avatar buradan.
  Future<ChatAuthor> fetchAuthor(String userId) async {
    final row = await db
        .from('profiles')
        .select('username, avatar_url')
        .eq('id', userId)
        .single();
    return ChatAuthor(
      username: row['username'] as String? ?? '',
      avatarUrl: row['avatar_url'] as String?,
    );
  }

  // Odanın Realtime kanalı. Dinlemeye başlanınca kanal açılır, dinleme
  // bırakılınca (ekran kapanınca) kanal kapatılır ve akış biter.
  //
  // - INSERT: filtre room_id=eq.<oda> ile yalnızca bu odanın yeni mesajları.
  // - DELETE: Supabase DELETE olaylarında filtre çalışmaz ve eski satırdan
  //   yalnızca birincil anahtar (id) gelir. Bu yüzden filtresiz dinlenir;
  //   ekran id listesinde yoksa olayı yok sayar.
  // - Durum: "subscribed" canlı demektir. Bağlantı koparsa istemci kanala
  //   kendisi yeniden katılır ve "subscribed" yeniden gelir; ekran bunu
  //   duyunca arada kaçan mesajları sorguyla çeker.
  Stream<RoomChatEvent> watchRoom(String roomId) {
    final controller = StreamController<RoomChatEvent>();
    RealtimeChannel? channel;

    // Kanal kapandıktan sonra gelebilecek geç olaylar kapalı akışa
    // eklenmeye çalışılmasın (hata fırlatır).
    void emit(RoomChatEvent event) {
      if (!controller.isClosed) controller.add(event);
    }

    controller.onListen = () {
      channel = db
          .channel('room-messages:$roomId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'room_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: roomId,
            ),
            callback: (payload) =>
                emit(MessageInserted(RoomMessage.fromMap(payload.newRecord))),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: 'room_messages',
            callback: (payload) {
              final id = payload.oldRecord['id'];
              if (id is num) emit(MessageDeleted(id.toInt()));
            },
          )
          .subscribe((status, error) {
            if (status == RealtimeSubscribeStatus.subscribed) {
              emit(const ChannelStatusChanged(live: true));
            } else if (status == RealtimeSubscribeStatus.channelError ||
                status == RealtimeSubscribeStatus.timedOut) {
              emit(const ChannelStatusChanged(live: false));
            }
            // "closed" yalnızca biz kapatınca gelir; o sırada akış da kapanır.
          });
    };

    controller.onCancel = () async {
      // Önce akış kapatılır ki kapanış sırasındaki olaylar eklenmesin.
      unawaited(controller.close());
      final open = channel;
      if (open == null) return;
      try {
        await db.removeChannel(open);
      } catch (_) {
        // Bağlantı zaten kopuksa kapatma isteği hata verebilir; kanal
        // istemcinin listesinden yine çıkar, ekranın bilmesi gereken bir
        // şey yok. (Yakalanmasaydı sahipsiz bir async hata olurdu.)
      }
    };

    return controller.stream;
  }
}
