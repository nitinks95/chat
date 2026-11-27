import 'package:chat_mobile/core/network/proto/chat_protocol.pbenum.dart';
import 'package:drift/drift.dart';

/// Four-stage delivery lifecycle plus local failure state for outbox retries.
enum MessageStatus {
  pending,
  sent,
  delivered,
  read,
  failed,
}

/// Trust state for a contact's public identity key.
enum VerificationStatus {
  unverified,
  verified,
  keyChangedAlert,
}

/// Converts Protobuf [ReceiptType] values to and from SQLite text columns.
class ReceiptTypeConverter extends TypeConverter<ReceiptType, String> {
  const ReceiptTypeConverter();

  @override
  ReceiptType fromSql(String fromDb) {
    for (final value in ReceiptType.values) {
      if (value.name == fromDb) {
        return value;
      }
    }
    return ReceiptType.RECEIPT_TYPE_UNSPECIFIED;
  }

  @override
  String toSql(ReceiptType value) => value.name;
}

@DataClassName('MessageEntry')
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get chatId => text()();
  TextColumn get senderId => text()();
  TextColumn get content => text()();
  TextColumn get status => textEnum<MessageStatus>()();
  DateTimeColumn get timestamp => dateTime()();
  BoolColumn get isGroup => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ContactEntry')
class Contacts extends Table {
  TextColumn get userId => text()();
  TextColumn get displayName => text()();
  BlobColumn get identityKey => blob().nullable()();
  TextColumn get identityKeyFingerprint => text().nullable()();
  TextColumn get verificationStatus => textEnum<VerificationStatus>()
      .withDefault(Constant(VerificationStatus.unverified.name))();
  DateTimeColumn get updatedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}

@DataClassName('GroupEntry')
class Groups extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get adminIdsJson => text()();
  TextColumn get memberIdsJson => text()();
  IntColumn get epoch => integer().withDefault(const Constant(1))();
  BoolColumn get senderKeyStale =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('GroupReceiptEntry')
class GroupReceipts extends Table {
  TextColumn get messageId => text()();
  TextColumn get memberId => text()();
  TextColumn get receiptType => text().map(const ReceiptTypeConverter())();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {messageId, memberId};
}

@DataClassName('SignalSessionEntry')
class SignalSessions extends Table {
  TextColumn get address => text()();
  IntColumn get deviceId => integer().withDefault(const Constant(1))();
  BlobColumn get record => blob()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {address, deviceId};
}

@DataClassName('SignalPrekeyEntry')
class SignalPrekeys extends Table {
  IntColumn get prekeyId => integer()();
  BlobColumn get record => blob()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {prekeyId};
}

@DataClassName('SignalSignedPrekeyEntry')
class SignalSignedPrekeys extends Table {
  IntColumn get signedPrekeyId => integer()();
  BlobColumn get record => blob()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {signedPrekeyId};
}

@DataClassName('SignalSenderKeyEntry')
class SignalSenderKeys extends Table {
  TextColumn get groupId => text()();
  TextColumn get senderAddress => text()();
  IntColumn get deviceId => integer().withDefault(const Constant(1))();
  BlobColumn get record => blob()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {groupId, senderAddress, deviceId};
}
