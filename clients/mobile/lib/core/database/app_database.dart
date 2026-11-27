import 'dart:io';

import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pbenum.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

export 'package:drift/drift.dart' show Value;

part 'app_database.g.dart';

/// Opaque 1:1 Double Ratchet session store backed by local SQLite.
abstract interface class SessionStore {
  Future<Uint8List?> loadSession(String address, {int deviceId = 1});
  Future<void> storeSession(String address, Uint8List record,
      {int deviceId = 1});
  Future<bool> containsSession(String address, {int deviceId = 1});
  Future<void> deleteSession(String address, {int deviceId = 1});
  Future<List<int>> getSubDeviceSessions(String address);
}

/// Opaque one-time prekey record store backed by local SQLite.
abstract interface class PreKeyStore {
  Future<Uint8List?> loadPreKey(int preKeyId);
  Future<void> storePreKey(int preKeyId, Uint8List record);
  Future<bool> containsPreKey(int preKeyId);
  Future<void> removePreKey(int preKeyId);
}

/// Opaque signed prekey record store backed by local SQLite.
abstract interface class SignedPreKeyStore {
  Future<Uint8List?> loadSignedPreKey(int signedPreKeyId);
  Future<void> storeSignedPreKey(int signedPreKeyId, Uint8List record);
  Future<bool> containsSignedPreKey(int signedPreKeyId);
  Future<void> removeSignedPreKey(int signedPreKeyId);
}

/// Opaque Sender Key group state store backed by local SQLite.
abstract interface class SenderKeyStore {
  Future<Uint8List?> loadSenderKey(String groupId, String senderAddress,
      {int deviceId = 1});
  Future<void> storeSenderKey(
      String groupId, String senderAddress, Uint8List record,
      {int deviceId = 1});
  Future<void> deleteSenderKey(String groupId, String senderAddress,
      {int deviceId = 1});
  Future<void> deleteSenderKeysForGroup(String groupId);
}

@DriftDatabase(
  tables: [
    Messages,
    Contacts,
    Groups,
    GroupReceipts,
    SignalSessions,
    SignalPrekeys,
    SignalSignedPrekeys,
    SignalSenderKeys,
  ],
  daos: [
    MessageDao,
    OutboxDao,
    ReceiptDao,
    ContactDao,
    GroupDao,
  ],
)
class AppDatabase extends _$AppDatabase
    implements SessionStore, PreKeyStore, SignedPreKeyStore, SenderKeyStore {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Creates an isolated in-memory SQLite database for unit and widget tests.
  AppDatabase.forTesting() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_messages_chat_timestamp '
            'ON messages (chat_id, timestamp, id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_messages_status_timestamp '
            'ON messages (status, timestamp, id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_group_receipts_message '
            'ON group_receipts (message_id)',
          );
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA busy_timeout = 5000');
        },
      );

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'chat_client.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }

  // --- SessionStore ---

  @override
  Future<Uint8List?> loadSession(String address, {int deviceId = 1}) async {
    final row = await (select(signalSessions)
          ..where(
              (t) => t.address.equals(address) & t.deviceId.equals(deviceId)))
        .getSingleOrNull();
    return row?.record;
  }

  @override
  Future<void> storeSession(String address, Uint8List record,
      {int deviceId = 1}) async {
    await into(signalSessions).insertOnConflictUpdate(
      SignalSessionsCompanion.insert(
        address: address,
        deviceId: Value(deviceId),
        record: record,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<bool> containsSession(String address, {int deviceId = 1}) async {
    final row = await (select(signalSessions)
          ..where(
              (t) => t.address.equals(address) & t.deviceId.equals(deviceId)))
        .getSingleOrNull();
    return row != null;
  }

  @override
  Future<void> deleteSession(String address, {int deviceId = 1}) async {
    await (delete(signalSessions)
          ..where(
              (t) => t.address.equals(address) & t.deviceId.equals(deviceId)))
        .go();
  }

  @override
  Future<List<int>> getSubDeviceSessions(String address) async {
    final rows = await (select(signalSessions)
          ..where((t) => t.address.equals(address))
          ..orderBy([(t) => OrderingTerm.asc(t.deviceId)]))
        .get();
    return rows.map((r) => r.deviceId).toList(growable: false);
  }

  // --- PreKeyStore ---

  @override
  Future<Uint8List?> loadPreKey(int preKeyId) async {
    final row = await (select(signalPrekeys)
          ..where((t) => t.prekeyId.equals(preKeyId)))
        .getSingleOrNull();
    return row?.record;
  }

  @override
  Future<void> storePreKey(int preKeyId, Uint8List record) async {
    await into(signalPrekeys).insertOnConflictUpdate(
      SignalPrekeysCompanion.insert(
        prekeyId: Value(preKeyId),
        record: record,
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<bool> containsPreKey(int preKeyId) async {
    final row = await (select(signalPrekeys)
          ..where((t) => t.prekeyId.equals(preKeyId)))
        .getSingleOrNull();
    return row != null;
  }

  @override
  Future<void> removePreKey(int preKeyId) async {
    await (delete(signalPrekeys)..where((t) => t.prekeyId.equals(preKeyId)))
        .go();
  }

  // --- SignedPreKeyStore ---

  @override
  Future<Uint8List?> loadSignedPreKey(int signedPreKeyId) async {
    final row = await (select(signalSignedPrekeys)
          ..where((t) => t.signedPrekeyId.equals(signedPreKeyId)))
        .getSingleOrNull();
    return row?.record;
  }

  @override
  Future<void> storeSignedPreKey(int signedPreKeyId, Uint8List record) async {
    await into(signalSignedPrekeys).insertOnConflictUpdate(
      SignalSignedPrekeysCompanion.insert(
        signedPrekeyId: Value(signedPreKeyId),
        record: record,
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<bool> containsSignedPreKey(int signedPreKeyId) async {
    final row = await (select(signalSignedPrekeys)
          ..where((t) => t.signedPrekeyId.equals(signedPreKeyId)))
        .getSingleOrNull();
    return row != null;
  }

  @override
  Future<void> removeSignedPreKey(int signedPreKeyId) async {
    await (delete(signalSignedPrekeys)
          ..where((t) => t.signedPrekeyId.equals(signedPreKeyId)))
        .go();
  }

  // --- SenderKeyStore ---

  @override
  Future<Uint8List?> loadSenderKey(String groupId, String senderAddress,
      {int deviceId = 1}) async {
    final row = await (select(signalSenderKeys)
          ..where((t) =>
              t.groupId.equals(groupId) &
              t.senderAddress.equals(senderAddress) &
              t.deviceId.equals(deviceId)))
        .getSingleOrNull();
    return row?.record;
  }

  @override
  Future<void> storeSenderKey(
      String groupId, String senderAddress, Uint8List record,
      {int deviceId = 1}) async {
    await into(signalSenderKeys).insertOnConflictUpdate(
      SignalSenderKeysCompanion.insert(
        groupId: groupId,
        senderAddress: senderAddress,
        deviceId: Value(deviceId),
        record: record,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<void> deleteSenderKey(String groupId, String senderAddress,
      {int deviceId = 1}) async {
    await (delete(signalSenderKeys)
          ..where((t) =>
              t.groupId.equals(groupId) &
              t.senderAddress.equals(senderAddress) &
              t.deviceId.equals(deviceId)))
        .go();
  }

  @override
  Future<void> deleteSenderKeysForGroup(String groupId) async {
    await (delete(signalSenderKeys)..where((t) => t.groupId.equals(groupId)))
        .go();
  }
}

@DriftAccessor(tables: [Messages])
class MessageDao extends DatabaseAccessor<AppDatabase> with _$MessageDaoMixin {
  MessageDao(super.attachedDatabase);

  static int _deliveryRank(MessageStatus status) {
    switch (status) {
      case MessageStatus.pending:
      case MessageStatus.failed:
        return 0;
      case MessageStatus.sent:
        return 1;
      case MessageStatus.delivered:
        return 2;
      case MessageStatus.read:
        return 3;
    }
  }

  /// Inserts or updates a message entry in local storage.
  Future<void> insertMessage(Insertable<MessageEntry> entry) {
    return into(messages).insertOnConflictUpdate(entry);
  }

  /// Transitions message [id] to [status], preventing regressions across sent -> delivered -> read.
  Future<int> updateStatus(String id, MessageStatus status) {
    return transaction(() async {
      final existing = await findMessageById(id);
      if (existing == null) {
        return 0;
      }
      final currentRank = _deliveryRank(existing.status);
      final targetRank = _deliveryRank(status);
      if (currentRank > 0 && targetRank < currentRank) {
        return 0;
      }
      return (update(messages)..where((t) => t.id.equals(id)))
          .write(MessagesCompanion(status: Value(status)));
    });
  }

  Future<MessageEntry> getMessageById(String id) {
    return (select(messages)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<MessageEntry?> findMessageById(String id) {
    return (select(messages)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<List<MessageEntry>> watchMessagesForChat(String chatId) {
    return (select(messages)
          ..where((t) => t.chatId.equals(chatId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.timestamp),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Future<List<MessageEntry>> getMessagesForChat(String chatId) {
    return (select(messages)
          ..where((t) => t.chatId.equals(chatId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.timestamp),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }
}

@DriftAccessor(tables: [Messages])
class OutboxDao extends DatabaseAccessor<AppDatabase> with _$OutboxDaoMixin {
  OutboxDao(super.attachedDatabase);

  Future<List<MessageEntry>> getPendingMessages() {
    return (select(messages)
          ..where((t) => t.status.equalsValue(MessageStatus.pending))
          ..orderBy([
            (t) => OrderingTerm.asc(t.timestamp),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }

  Stream<List<MessageEntry>> watchPendingMessages() {
    return (select(messages)
          ..where((t) => t.status.equalsValue(MessageStatus.pending))
          ..orderBy([
            (t) => OrderingTerm.asc(t.timestamp),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  Future<int> markSent(String id) {
    return (update(messages)
          ..where((t) =>
              t.id.equals(id) &
              (t.status.equalsValue(MessageStatus.pending) |
                  t.status.equalsValue(MessageStatus.failed))))
        .write(const MessagesCompanion(status: Value(MessageStatus.sent)));
  }

  Future<int> markFailed(String id) {
    return (update(messages)
          ..where((t) =>
              t.id.equals(id) & t.status.equalsValue(MessageStatus.pending)))
        .write(const MessagesCompanion(status: Value(MessageStatus.failed)));
  }

  Future<int> markPending(String id) {
    return (update(messages)
          ..where((t) =>
              t.id.equals(id) & t.status.equalsValue(MessageStatus.failed)))
        .write(const MessagesCompanion(status: Value(MessageStatus.pending)));
  }
}

@DriftAccessor(tables: [GroupReceipts])
class ReceiptDao extends DatabaseAccessor<AppDatabase> with _$ReceiptDaoMixin {
  ReceiptDao(super.attachedDatabase);

  static int _receiptRank(ReceiptType type) {
    switch (type) {
      case ReceiptType.RECEIPT_TYPE_UNSPECIFIED:
        return 0;
      case ReceiptType.SENT:
        return 1;
      case ReceiptType.DELIVERED:
        return 2;
      case ReceiptType.READ:
        return 3;
      default:
        return 0;
    }
  }

  /// Records or upgrades a per-member receipt without downgrading READ to DELIVERED.
  Future<void> recordReceipt(
    String messageId,
    String memberId,
    ReceiptType type,
    DateTime timestamp,
  ) {
    if (type == ReceiptType.RECEIPT_TYPE_UNSPECIFIED) {
      throw ArgumentError.value(
          type, 'type', 'ReceiptType cannot be unspecified');
    }
    return transaction(() async {
      final existing = await (select(groupReceipts)
            ..where((t) =>
                t.messageId.equals(messageId) & t.memberId.equals(memberId)))
          .getSingleOrNull();
      if (existing != null &&
          _receiptRank(type) < _receiptRank(existing.receiptType)) {
        return;
      }
      await into(groupReceipts).insertOnConflictUpdate(
        GroupReceiptsCompanion.insert(
          messageId: messageId,
          memberId: memberId,
          receiptType: type,
          updatedAt: timestamp,
        ),
      );
    });
  }

  Future<List<GroupReceiptEntry>> getReceiptsForMessage(String messageId) {
    return (select(groupReceipts)
          ..where((t) => t.messageId.equals(messageId))
          ..orderBy([(t) => OrderingTerm.asc(t.memberId)]))
        .get();
  }

  Stream<List<GroupReceiptEntry>> watchReceiptsForMessage(String messageId) {
    return (select(groupReceipts)
          ..where((t) => t.messageId.equals(messageId))
          ..orderBy([(t) => OrderingTerm.asc(t.memberId)]))
        .watch();
  }
}

@DriftAccessor(tables: [Contacts])
class ContactDao extends DatabaseAccessor<AppDatabase> with _$ContactDaoMixin {
  ContactDao(super.attachedDatabase);

  Future<void> upsertContact(ContactsCompanion entry) {
    return into(contacts).insertOnConflictUpdate(entry);
  }

  Future<ContactEntry?> getContactById(String userId) {
    return (select(contacts)..where((t) => t.userId.equals(userId)))
        .getSingleOrNull();
  }

  Stream<List<ContactEntry>> watchContacts() {
    return (select(contacts)..orderBy([(t) => OrderingTerm.asc(t.displayName)]))
        .watch();
  }
}

@DriftAccessor(tables: [Groups])
class GroupDao extends DatabaseAccessor<AppDatabase> with _$GroupDaoMixin {
  GroupDao(super.attachedDatabase);

  Future<void> upsertGroup(GroupsCompanion entry) {
    return into(groups).insertOnConflictUpdate(entry);
  }

  Future<GroupEntry?> getGroupById(String id) {
    return (select(groups)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> setSenderKeyStale(String groupId, bool stale) {
    return (update(groups)..where((t) => t.id.equals(groupId))).write(
      GroupsCompanion(
        senderKeyStale: Value(stale),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Stream<List<GroupEntry>> watchGroups() {
    return (select(groups)..orderBy([(t) => OrderingTerm.asc(t.name)])).watch();
  }
}
