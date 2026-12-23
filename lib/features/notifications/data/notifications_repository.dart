import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/dm/models/dm_message.dart';
import 'package:rewsta/features/notifications/notification_rules.dart';

// Bildirimin ihtiyaç duyduğu odanın bilgisi.
class RoomInfo {
  const RoomInfo({required this.title, required this.ownerId});

  final String title;
  final String ownerId;
}

// Dinleyicinin veri kaynağı. Gerçeği aşağıdaki sınıf; testte sahtesi yazılır.
abstract class NotificationSource {
  // Bana gelen yeni DM'ler (kendi yazdıklarım da gelebilir; karar kurallarda).
  Stream<DmMessage> watchDirectMessages(String myId);

  // Beni yeni takip edenlerin kullanıcı id'leri.
  Stream<String> watchNewFollowers(String myId);

  // Bütün odalardaki yeni mesajlar (sahibi olup olmadığımıza dinleyici bakar).
  Stream<RoomMessageEvent> watchRoomMessages(String myId);

  // Realtime olaylarında ad gelmez; kullanıcı adı buradan alınır.
  Future<String?> fetchUsername(String userId);

  // Oda yoksa ya da okunamazsa null.
  Future<RoomInfo?> fetchRoomInfo(String roomId);
}

// Bildirim dinleyicisinin Supabase çağrılarının tek yeri. Kanal adları
// "notif-" ile başlar: ekranların kendi kanallarıyla (dm-inbox:..,
// room-messages:..) aynı ad iki kez açılmasın diye.
class NotificationsRepository implements NotificationSource {
  NotificationsRepository(this._getClient);

  // İstemci ilk kullanılırken alınır (oluşturulurken değil): uygulama
  // Supabase hazır olmadan bu sınıfı kurarsa hata ancak kullanımda çıkar.
  final SupabaseClient Function() _getClient;
  SupabaseClient get db => _getClient();

  // direct_messages: filtre yok. Realtime her olayı güvenlik kuralına sorar
  // ve yalnızca taraf olduğum konuşmaların olaylarını iletir (DM ekranındaki
  // gelen kutusu kanalıyla aynı mantık).
  @override
  Stream<DmMessage> watchDirectMessages(String myId) {
    return _watchInserts(
      channelName: 'notif-dm:$myId',
      table: 'direct_messages',
    ).map(DmMessage.fromMap);
  }

  // follows: yalnızca following_id'si ben olan satırlar.
  @override
  Stream<String> watchNewFollowers(String myId) {
    return _watchInserts(
      channelName: 'notif-follows:$myId',
      table: 'follows',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'following_id',
        value: myId,
      ),
    ).map((row) => row['follower_id'] as String);
  }

  // room_messages: filtre yok. "Sahibi olduğum odalar" için "room_id in (...)"
  // filtresi de yazılabilirdi ama oda listesi değişince (yeni oda açılınca)
  // kanalı yeniden kurmak gerekirdi. Filtresiz dinleyip sahipliği istemcide
  // kontrol etmek daha sade; bedeli: bütün odaların mesajları cihaza gelir.
  @override
  Stream<RoomMessageEvent> watchRoomMessages(String myId) {
    return _watchInserts(
      channelName: 'notif-rooms:$myId',
      table: 'room_messages',
    ).map(
      (row) => RoomMessageEvent(
        roomId: row['room_id'] as String,
        userId: row['user_id'] as String,
        body: row['body'] as String,
      ),
    );
  }

  @override
  Future<String?> fetchUsername(String userId) async {
    final row = await db
        .from('profiles')
        .select('username')
        .eq('id', userId)
        .maybeSingle();
    return row?['username'] as String?;
  }

  @override
  Future<RoomInfo?> fetchRoomInfo(String roomId) async {
    final row = await db
        .from('rooms')
        .select('title, owner_id')
        .eq('id', roomId)
        .maybeSingle();
    if (row == null) return null;
    return RoomInfo(
      title: row['title'] as String,
      ownerId: row['owner_id'] as String,
    );
  }

  // Bir tablonun INSERT olaylarını akış yapar. Dinlemeye başlanınca kanal
  // açılır, dinleme bırakılınca kanal kapatılır (DM ve oda repository'leriyle
  // aynı kalıp). Bağlantı kopup gelirse istemci kanala kendisi yeniden
  // katılır; koparken kaçan olaylar için bildirim geri getirilmez (bildirim
  // "o an" içindir).
  Stream<Map<String, dynamic>> _watchInserts({
    required String channelName,
    required String table,
    PostgresChangeFilter? filter,
  }) {
    final controller = StreamController<Map<String, dynamic>>();
    RealtimeChannel? channel;

    controller.onListen = () {
      // Kanal kurulamazsa (ör. Supabase hazır değil) hata akışa verilir;
      // dinleyici bunu yutar ve bildirimsiz devam eder.
      try {
        channel = db
            .channel(channelName)
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: table,
              filter: filter,
              callback: (payload) {
                if (!controller.isClosed) controller.add(payload.newRecord);
              },
            )
            .subscribe();
      } catch (error, stack) {
        controller.addError(error, stack);
      }
    };

    controller.onCancel = () async {
      unawaited(controller.close());
      final open = channel;
      if (open == null) return;
      try {
        await db.removeChannel(open);
      } catch (_) {
        // Bağlantı zaten kopuksa kapatma isteği hata verebilir; kanal
        // istemcinin listesinden yine çıkar.
      }
    };

    return controller.stream;
  }
}
