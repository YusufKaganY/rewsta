import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:rewsta/features/dm/models/conversation.dart';
import 'package:rewsta/features/dm/models/dm_message.dart';

// conversations ve direct_messages tabloları ile DM Realtime kanallarının
// tek yeri. Giriş yapan kullanıcının id'si çağırandan gelir (oda
// repository'si gibi); testte sahtesi kolay yazılır.
class DmRepository {
  DmRepository(this.db);

  final SupabaseClient db;

  // Sohbet açılışında ve "eskileri yükle"de bir seferde gelen mesaj sayısı.
  static const pageSize = 50;

  // Konuşma + iki tarafın kullanıcı adı ve avatarı tek sorguda. profiles
  // tablosuna iki ayrı yabancı anahtar (user_a, user_b) gittiği için
  // PostgREST'e hangisinin kullanılacağı kısıt adıyla söylenir.
  // (Postgres satır içi "references" kısıtlarına <tablo>_<sütun>_fkey adını
  // verir.)
  static const _conversationSelect =
      'id, user_a, user_b, last_message_at, last_message_preview, '
      'user_a_profile:profiles!conversations_user_a_fkey(username, avatar_url), '
      'user_b_profile:profiles!conversations_user_b_fkey(username, avatar_url)';

  // İki kişi arasındaki konuşmayı bulur ya da açar, id'sini döner.
  // Konuşma tablosuna doğrudan ekleme izni yok; yalnızca bu RPC açabilir.
  Future<String> getOrCreateConversation(String otherUserId) async {
    final id = await db.rpc(
      'get_or_create_conversation',
      params: {'other_user': otherUserId},
    );
    return id as String;
  }

  // Kullanıcının konuşmaları, son mesajı en yeni olan üstte. Güvenlik
  // kuralı yalnızca taraf olduğu konuşmaları döndürür; ayrıca filtre
  // gerekmez. Hiç mesaj yazılmamış konuşma (biri "Mesaj at"a basıp vazgeçti)
  // listede gösterilmez.
  Future<List<Conversation>> fetchConversations(String myId) async {
    final rows = await db
        .from('conversations')
        .select(_conversationSelect)
        .not('last_message_preview', 'is', null)
        .order('last_message_at', ascending: false)
        .limit(100);

    // Okunmamış sayıları: karşı taraftan gelen ve read_at'i boş mesajlar.
    // Yine güvenlik kuralı sayesinde yalnızca kendi konuşmalarımız gelir.
    // Sayım istemcide yapılır; tek sütun çekildiği için yük küçük.
    final unreadRows = await db
        .from('direct_messages')
        .select('conversation_id')
        .neq('sender_id', myId)
        .isFilter('read_at', null);
    final unread = <String, int>{};
    for (final row in unreadRows) {
      final id = row['conversation_id'] as String;
      unread[id] = (unread[id] ?? 0) + 1;
    }

    return rows
        .map((row) => Conversation.fromMap(
              row,
              unreadCount: unread[row['id']] ?? 0,
            ))
        .toList();
  }

  // Tek konuşma. Taraf olmadığın konuşmada güvenlik kuralı satırı
  // göstermez; maybeSingle o zaman hata yerine null döner ("bulunamadı").
  Future<Conversation?> fetchConversation(String conversationId) async {
    final row = await db
        .from('conversations')
        .select(_conversationSelect)
        .eq('id', conversationId)
        .maybeSingle();
    return row == null ? null : Conversation.fromMap(row);
  }

  // Son [pageSize] mesaj. Sorgu en yeniden eskiye çeker (limit en yenileri
  // alsın diye), ekran eskiden yeniye gösterir; o yüzden ters çevrilir.
  Future<List<DmMessage>> fetchLatestMessages(String conversationId) async {
    final rows = await db
        .from('direct_messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(pageSize);
    return rows.map(DmMessage.fromMap).toList().reversed.toList();
  }

  // [oldest]'ten daha eski bir sayfa. "lte": aynı anda yazılmış mesajlar
  // kaçmasın; zaten bilinenleri notifier id ile eler.
  Future<List<DmMessage>> fetchOlderMessages(
    String conversationId,
    DmMessage oldest,
  ) async {
    final rows = await db
        .from('direct_messages')
        .select()
        .eq('conversation_id', conversationId)
        .lte('created_at', oldest.createdAt.toUtc().toIso8601String())
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(pageSize);
    return rows.map(DmMessage.fromMap).toList().reversed.toList();
  }

  // Bağlantı koptuğu sürede kaçan mesajlar: [newest]'ten bu yana yazılanlar.
  Future<List<DmMessage>> fetchMessagesSince(
    String conversationId,
    DmMessage newest,
  ) async {
    final rows = await db
        .from('direct_messages')
        .select()
        .eq('conversation_id', conversationId)
        .gte('created_at', newest.createdAt.toUtc().toIso8601String())
        .order('created_at')
        .order('id')
        .limit(200);
    return rows.map(DmMessage.fromMap).toList();
  }

  // Göndermek yalnızca tabloya eklemektir; mesaj ekrana kanaldan düşer.
  // created_at gönderilmez, sunucu atar.
  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String body,
  }) async {
    await db.from('direct_messages').insert({
      'conversation_id': conversationId,
      'sender_id': senderId,
      'body': body.trim(),
    });
  }

  // Konuşmada karşı taraftan gelen okunmamış mesajları okundu yapar.
  // Gövdede YALNIZCA read_at var: veritabanı alıcıya sütun düzeyinde
  // yalnızca read_at için güncelleme izni verdi; başka sütun gönderilirse
  // istek bütünüyle reddedilir. Saat istemciden gelir; sıralamada
  // kullanılmadığı için sahte saatin bir zararı yok.
  Future<void> markAsRead({
    required String conversationId,
    required String readerId,
  }) async {
    await db
        .from('direct_messages')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId)
        .neq('sender_id', readerId)
        .isFilter('read_at', null);
  }

  // Tek konuşmanın kanalı (sohbet ekranı): yeni mesajlar ve "okundu"
  // güncellemeleri, conversation_id filtresiyle.
  Stream<DmEvent> watchConversation(String conversationId) {
    return _watch(
      'dm:$conversationId',
      PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'conversation_id',
        value: conversationId,
      ),
    );
  }

  // Konuşma listesinin kanalı: kullanıcının bütün konuşmalarındaki yeni
  // mesajlar ve okundu güncellemeleri. Filtre yok; Realtime her olayı
  // güvenlik kuralına sorar ve yalnızca taraf olduğumuz konuşmaların
  // olaylarını iletir. Tek kanal yeter, konuşma başına kanal açılmaz.
  Stream<DmEvent> watchInbox(String myId) => _watch('dm-inbox:$myId', null);

  // İki kanalın ortak kurulumu. Dinlemeye başlanınca kanal açılır, dinleme
  // bırakılınca (ekran kapanınca) kanal kapatılır ve akış biter.
  // Durum: "subscribed" canlı demektir. Bağlantı koparsa istemci kanala
  // kendisi yeniden katılır ve "subscribed" yeniden gelir; dinleyen taraf
  // bunu duyunca arada kaçanları sorguyla çeker.
  Stream<DmEvent> _watch(String channelName, PostgresChangeFilter? filter) {
    final controller = StreamController<DmEvent>();
    RealtimeChannel? channel;

    // Kanal kapandıktan sonra gelebilecek geç olaylar kapalı akışa
    // eklenmeye çalışılmasın (hata fırlatır).
    void emit(DmEvent event) {
      if (!controller.isClosed) controller.add(event);
    }

    controller.onListen = () {
      channel = db
          .channel(channelName)
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'direct_messages',
            filter: filter,
            callback: (payload) =>
                emit(DmMessageInserted(DmMessage.fromMap(payload.newRecord))),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'direct_messages',
            filter: filter,
            callback: (payload) =>
                emit(DmMessageUpdated(DmMessage.fromMap(payload.newRecord))),
          )
          .subscribe((status, error) {
            if (status == RealtimeSubscribeStatus.subscribed) {
              emit(const DmChannelStatusChanged(live: true));
            } else if (status == RealtimeSubscribeStatus.channelError ||
                status == RealtimeSubscribeStatus.timedOut) {
              emit(const DmChannelStatusChanged(live: false));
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
        // istemcinin listesinden yine çıkar. (Yakalanmasaydı sahipsiz bir
        // async hata olurdu.)
      }
    };

    return controller.stream;
  }
}
