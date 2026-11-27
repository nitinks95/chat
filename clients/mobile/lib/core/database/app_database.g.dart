// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $MessagesTable extends Messages
    with TableInfo<$MessagesTable, MessageEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
      'chat_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _senderIdMeta =
      const VerificationMeta('senderId');
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
      'sender_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _contentMeta =
      const VerificationMeta('content');
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
      'content', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<MessageStatus, String> status =
      GeneratedColumn<String>('status', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<MessageStatus>($MessagesTable.$converterstatus);
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _isGroupMeta =
      const VerificationMeta('isGroup');
  @override
  late final GeneratedColumn<bool> isGroup = GeneratedColumn<bool>(
      'is_group', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_group" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns =>
      [id, chatId, senderId, content, status, timestamp, isGroup];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'messages';
  @override
  VerificationContext validateIntegrity(Insertable<MessageEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('chat_id')) {
      context.handle(_chatIdMeta,
          chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta));
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(_senderIdMeta,
          senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta));
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(_contentMeta,
          content.isAcceptableOrUnknown(data['content']!, _contentMeta));
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('is_group')) {
      context.handle(_isGroupMeta,
          isGroup.isAcceptableOrUnknown(data['is_group']!, _isGroupMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MessageEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MessageEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      chatId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}chat_id'])!,
      senderId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sender_id'])!,
      content: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}content'])!,
      status: $MessagesTable.$converterstatus.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!),
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      isGroup: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_group'])!,
    );
  }

  @override
  $MessagesTable createAlias(String alias) {
    return $MessagesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MessageStatus, String, String> $converterstatus =
      const EnumNameConverter<MessageStatus>(MessageStatus.values);
}

class MessageEntry extends DataClass implements Insertable<MessageEntry> {
  final String id;
  final String chatId;
  final String senderId;
  final String content;
  final MessageStatus status;
  final DateTime timestamp;
  final bool isGroup;
  const MessageEntry(
      {required this.id,
      required this.chatId,
      required this.senderId,
      required this.content,
      required this.status,
      required this.timestamp,
      required this.isGroup});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['chat_id'] = Variable<String>(chatId);
    map['sender_id'] = Variable<String>(senderId);
    map['content'] = Variable<String>(content);
    {
      map['status'] =
          Variable<String>($MessagesTable.$converterstatus.toSql(status));
    }
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['is_group'] = Variable<bool>(isGroup);
    return map;
  }

  MessagesCompanion toCompanion(bool nullToAbsent) {
    return MessagesCompanion(
      id: Value(id),
      chatId: Value(chatId),
      senderId: Value(senderId),
      content: Value(content),
      status: Value(status),
      timestamp: Value(timestamp),
      isGroup: Value(isGroup),
    );
  }

  factory MessageEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MessageEntry(
      id: serializer.fromJson<String>(json['id']),
      chatId: serializer.fromJson<String>(json['chatId']),
      senderId: serializer.fromJson<String>(json['senderId']),
      content: serializer.fromJson<String>(json['content']),
      status: $MessagesTable.$converterstatus
          .fromJson(serializer.fromJson<String>(json['status'])),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      isGroup: serializer.fromJson<bool>(json['isGroup']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'chatId': serializer.toJson<String>(chatId),
      'senderId': serializer.toJson<String>(senderId),
      'content': serializer.toJson<String>(content),
      'status': serializer
          .toJson<String>($MessagesTable.$converterstatus.toJson(status)),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'isGroup': serializer.toJson<bool>(isGroup),
    };
  }

  MessageEntry copyWith(
          {String? id,
          String? chatId,
          String? senderId,
          String? content,
          MessageStatus? status,
          DateTime? timestamp,
          bool? isGroup}) =>
      MessageEntry(
        id: id ?? this.id,
        chatId: chatId ?? this.chatId,
        senderId: senderId ?? this.senderId,
        content: content ?? this.content,
        status: status ?? this.status,
        timestamp: timestamp ?? this.timestamp,
        isGroup: isGroup ?? this.isGroup,
      );
  MessageEntry copyWithCompanion(MessagesCompanion data) {
    return MessageEntry(
      id: data.id.present ? data.id.value : this.id,
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      content: data.content.present ? data.content.value : this.content,
      status: data.status.present ? data.status.value : this.status,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      isGroup: data.isGroup.present ? data.isGroup.value : this.isGroup,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MessageEntry(')
          ..write('id: $id, ')
          ..write('chatId: $chatId, ')
          ..write('senderId: $senderId, ')
          ..write('content: $content, ')
          ..write('status: $status, ')
          ..write('timestamp: $timestamp, ')
          ..write('isGroup: $isGroup')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, chatId, senderId, content, status, timestamp, isGroup);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MessageEntry &&
          other.id == this.id &&
          other.chatId == this.chatId &&
          other.senderId == this.senderId &&
          other.content == this.content &&
          other.status == this.status &&
          other.timestamp == this.timestamp &&
          other.isGroup == this.isGroup);
}

class MessagesCompanion extends UpdateCompanion<MessageEntry> {
  final Value<String> id;
  final Value<String> chatId;
  final Value<String> senderId;
  final Value<String> content;
  final Value<MessageStatus> status;
  final Value<DateTime> timestamp;
  final Value<bool> isGroup;
  final Value<int> rowid;
  const MessagesCompanion({
    this.id = const Value.absent(),
    this.chatId = const Value.absent(),
    this.senderId = const Value.absent(),
    this.content = const Value.absent(),
    this.status = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.isGroup = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessagesCompanion.insert({
    required String id,
    required String chatId,
    required String senderId,
    required String content,
    required MessageStatus status,
    required DateTime timestamp,
    this.isGroup = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        chatId = Value(chatId),
        senderId = Value(senderId),
        content = Value(content),
        status = Value(status),
        timestamp = Value(timestamp);
  static Insertable<MessageEntry> custom({
    Expression<String>? id,
    Expression<String>? chatId,
    Expression<String>? senderId,
    Expression<String>? content,
    Expression<String>? status,
    Expression<DateTime>? timestamp,
    Expression<bool>? isGroup,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chatId != null) 'chat_id': chatId,
      if (senderId != null) 'sender_id': senderId,
      if (content != null) 'content': content,
      if (status != null) 'status': status,
      if (timestamp != null) 'timestamp': timestamp,
      if (isGroup != null) 'is_group': isGroup,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessagesCompanion copyWith(
      {Value<String>? id,
      Value<String>? chatId,
      Value<String>? senderId,
      Value<String>? content,
      Value<MessageStatus>? status,
      Value<DateTime>? timestamp,
      Value<bool>? isGroup,
      Value<int>? rowid}) {
    return MessagesCompanion(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      isGroup: isGroup ?? this.isGroup,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (status.present) {
      map['status'] =
          Variable<String>($MessagesTable.$converterstatus.toSql(status.value));
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (isGroup.present) {
      map['is_group'] = Variable<bool>(isGroup.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessagesCompanion(')
          ..write('id: $id, ')
          ..write('chatId: $chatId, ')
          ..write('senderId: $senderId, ')
          ..write('content: $content, ')
          ..write('status: $status, ')
          ..write('timestamp: $timestamp, ')
          ..write('isGroup: $isGroup, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ContactsTable extends Contacts
    with TableInfo<$ContactsTable, ContactEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ContactsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _displayNameMeta =
      const VerificationMeta('displayName');
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
      'display_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _identityKeyMeta =
      const VerificationMeta('identityKey');
  @override
  late final GeneratedColumn<Uint8List> identityKey =
      GeneratedColumn<Uint8List>('identity_key', aliasedName, true,
          type: DriftSqlType.blob, requiredDuringInsert: false);
  static const VerificationMeta _identityKeyFingerprintMeta =
      const VerificationMeta('identityKeyFingerprint');
  @override
  late final GeneratedColumn<String> identityKeyFingerprint =
      GeneratedColumn<String>('identity_key_fingerprint', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<VerificationStatus, String>
      verificationStatus = GeneratedColumn<String>(
              'verification_status', aliasedName, false,
              type: DriftSqlType.string,
              requiredDuringInsert: false,
              defaultValue: Constant(VerificationStatus.unverified.name))
          .withConverter<VerificationStatus>(
              $ContactsTable.$converterverificationStatus);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        userId,
        displayName,
        identityKey,
        identityKeyFingerprint,
        verificationStatus,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'contacts';
  @override
  VerificationContext validateIntegrity(Insertable<ContactEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
          _displayNameMeta,
          displayName.isAcceptableOrUnknown(
              data['display_name']!, _displayNameMeta));
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('identity_key')) {
      context.handle(
          _identityKeyMeta,
          identityKey.isAcceptableOrUnknown(
              data['identity_key']!, _identityKeyMeta));
    }
    if (data.containsKey('identity_key_fingerprint')) {
      context.handle(
          _identityKeyFingerprintMeta,
          identityKeyFingerprint.isAcceptableOrUnknown(
              data['identity_key_fingerprint']!, _identityKeyFingerprintMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  ContactEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ContactEntry(
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      displayName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}display_name'])!,
      identityKey: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}identity_key']),
      identityKeyFingerprint: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}identity_key_fingerprint']),
      verificationStatus: $ContactsTable.$converterverificationStatus.fromSql(
          attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}verification_status'])!),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at']),
    );
  }

  @override
  $ContactsTable createAlias(String alias) {
    return $ContactsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<VerificationStatus, String, String>
      $converterverificationStatus =
      const EnumNameConverter<VerificationStatus>(VerificationStatus.values);
}

class ContactEntry extends DataClass implements Insertable<ContactEntry> {
  final String userId;
  final String displayName;
  final Uint8List? identityKey;
  final String? identityKeyFingerprint;
  final VerificationStatus verificationStatus;
  final DateTime? updatedAt;
  const ContactEntry(
      {required this.userId,
      required this.displayName,
      this.identityKey,
      this.identityKeyFingerprint,
      required this.verificationStatus,
      this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['display_name'] = Variable<String>(displayName);
    if (!nullToAbsent || identityKey != null) {
      map['identity_key'] = Variable<Uint8List>(identityKey);
    }
    if (!nullToAbsent || identityKeyFingerprint != null) {
      map['identity_key_fingerprint'] =
          Variable<String>(identityKeyFingerprint);
    }
    {
      map['verification_status'] = Variable<String>($ContactsTable
          .$converterverificationStatus
          .toSql(verificationStatus));
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    return map;
  }

  ContactsCompanion toCompanion(bool nullToAbsent) {
    return ContactsCompanion(
      userId: Value(userId),
      displayName: Value(displayName),
      identityKey: identityKey == null && nullToAbsent
          ? const Value.absent()
          : Value(identityKey),
      identityKeyFingerprint: identityKeyFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(identityKeyFingerprint),
      verificationStatus: Value(verificationStatus),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
    );
  }

  factory ContactEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ContactEntry(
      userId: serializer.fromJson<String>(json['userId']),
      displayName: serializer.fromJson<String>(json['displayName']),
      identityKey: serializer.fromJson<Uint8List?>(json['identityKey']),
      identityKeyFingerprint:
          serializer.fromJson<String?>(json['identityKeyFingerprint']),
      verificationStatus: $ContactsTable.$converterverificationStatus
          .fromJson(serializer.fromJson<String>(json['verificationStatus'])),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'displayName': serializer.toJson<String>(displayName),
      'identityKey': serializer.toJson<Uint8List?>(identityKey),
      'identityKeyFingerprint':
          serializer.toJson<String?>(identityKeyFingerprint),
      'verificationStatus': serializer.toJson<String>($ContactsTable
          .$converterverificationStatus
          .toJson(verificationStatus)),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
    };
  }

  ContactEntry copyWith(
          {String? userId,
          String? displayName,
          Value<Uint8List?> identityKey = const Value.absent(),
          Value<String?> identityKeyFingerprint = const Value.absent(),
          VerificationStatus? verificationStatus,
          Value<DateTime?> updatedAt = const Value.absent()}) =>
      ContactEntry(
        userId: userId ?? this.userId,
        displayName: displayName ?? this.displayName,
        identityKey: identityKey.present ? identityKey.value : this.identityKey,
        identityKeyFingerprint: identityKeyFingerprint.present
            ? identityKeyFingerprint.value
            : this.identityKeyFingerprint,
        verificationStatus: verificationStatus ?? this.verificationStatus,
        updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
      );
  ContactEntry copyWithCompanion(ContactsCompanion data) {
    return ContactEntry(
      userId: data.userId.present ? data.userId.value : this.userId,
      displayName:
          data.displayName.present ? data.displayName.value : this.displayName,
      identityKey:
          data.identityKey.present ? data.identityKey.value : this.identityKey,
      identityKeyFingerprint: data.identityKeyFingerprint.present
          ? data.identityKeyFingerprint.value
          : this.identityKeyFingerprint,
      verificationStatus: data.verificationStatus.present
          ? data.verificationStatus.value
          : this.verificationStatus,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ContactEntry(')
          ..write('userId: $userId, ')
          ..write('displayName: $displayName, ')
          ..write('identityKey: $identityKey, ')
          ..write('identityKeyFingerprint: $identityKeyFingerprint, ')
          ..write('verificationStatus: $verificationStatus, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      userId,
      displayName,
      $driftBlobEquality.hash(identityKey),
      identityKeyFingerprint,
      verificationStatus,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ContactEntry &&
          other.userId == this.userId &&
          other.displayName == this.displayName &&
          $driftBlobEquality.equals(other.identityKey, this.identityKey) &&
          other.identityKeyFingerprint == this.identityKeyFingerprint &&
          other.verificationStatus == this.verificationStatus &&
          other.updatedAt == this.updatedAt);
}

class ContactsCompanion extends UpdateCompanion<ContactEntry> {
  final Value<String> userId;
  final Value<String> displayName;
  final Value<Uint8List?> identityKey;
  final Value<String?> identityKeyFingerprint;
  final Value<VerificationStatus> verificationStatus;
  final Value<DateTime?> updatedAt;
  final Value<int> rowid;
  const ContactsCompanion({
    this.userId = const Value.absent(),
    this.displayName = const Value.absent(),
    this.identityKey = const Value.absent(),
    this.identityKeyFingerprint = const Value.absent(),
    this.verificationStatus = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ContactsCompanion.insert({
    required String userId,
    required String displayName,
    this.identityKey = const Value.absent(),
    this.identityKeyFingerprint = const Value.absent(),
    this.verificationStatus = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : userId = Value(userId),
        displayName = Value(displayName);
  static Insertable<ContactEntry> custom({
    Expression<String>? userId,
    Expression<String>? displayName,
    Expression<Uint8List>? identityKey,
    Expression<String>? identityKeyFingerprint,
    Expression<String>? verificationStatus,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (displayName != null) 'display_name': displayName,
      if (identityKey != null) 'identity_key': identityKey,
      if (identityKeyFingerprint != null)
        'identity_key_fingerprint': identityKeyFingerprint,
      if (verificationStatus != null) 'verification_status': verificationStatus,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ContactsCompanion copyWith(
      {Value<String>? userId,
      Value<String>? displayName,
      Value<Uint8List?>? identityKey,
      Value<String?>? identityKeyFingerprint,
      Value<VerificationStatus>? verificationStatus,
      Value<DateTime?>? updatedAt,
      Value<int>? rowid}) {
    return ContactsCompanion(
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      identityKey: identityKey ?? this.identityKey,
      identityKeyFingerprint:
          identityKeyFingerprint ?? this.identityKeyFingerprint,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (identityKey.present) {
      map['identity_key'] = Variable<Uint8List>(identityKey.value);
    }
    if (identityKeyFingerprint.present) {
      map['identity_key_fingerprint'] =
          Variable<String>(identityKeyFingerprint.value);
    }
    if (verificationStatus.present) {
      map['verification_status'] = Variable<String>($ContactsTable
          .$converterverificationStatus
          .toSql(verificationStatus.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ContactsCompanion(')
          ..write('userId: $userId, ')
          ..write('displayName: $displayName, ')
          ..write('identityKey: $identityKey, ')
          ..write('identityKeyFingerprint: $identityKeyFingerprint, ')
          ..write('verificationStatus: $verificationStatus, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GroupsTable extends Groups with TableInfo<$GroupsTable, GroupEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _adminIdsJsonMeta =
      const VerificationMeta('adminIdsJson');
  @override
  late final GeneratedColumn<String> adminIdsJson = GeneratedColumn<String>(
      'admin_ids_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _memberIdsJsonMeta =
      const VerificationMeta('memberIdsJson');
  @override
  late final GeneratedColumn<String> memberIdsJson = GeneratedColumn<String>(
      'member_ids_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _epochMeta = const VerificationMeta('epoch');
  @override
  late final GeneratedColumn<int> epoch = GeneratedColumn<int>(
      'epoch', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _senderKeyStaleMeta =
      const VerificationMeta('senderKeyStale');
  @override
  late final GeneratedColumn<bool> senderKeyStale = GeneratedColumn<bool>(
      'sender_key_stale', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("sender_key_stale" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, adminIdsJson, memberIdsJson, epoch, senderKeyStale, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'groups';
  @override
  VerificationContext validateIntegrity(Insertable<GroupEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('admin_ids_json')) {
      context.handle(
          _adminIdsJsonMeta,
          adminIdsJson.isAcceptableOrUnknown(
              data['admin_ids_json']!, _adminIdsJsonMeta));
    } else if (isInserting) {
      context.missing(_adminIdsJsonMeta);
    }
    if (data.containsKey('member_ids_json')) {
      context.handle(
          _memberIdsJsonMeta,
          memberIdsJson.isAcceptableOrUnknown(
              data['member_ids_json']!, _memberIdsJsonMeta));
    } else if (isInserting) {
      context.missing(_memberIdsJsonMeta);
    }
    if (data.containsKey('epoch')) {
      context.handle(
          _epochMeta, epoch.isAcceptableOrUnknown(data['epoch']!, _epochMeta));
    }
    if (data.containsKey('sender_key_stale')) {
      context.handle(
          _senderKeyStaleMeta,
          senderKeyStale.isAcceptableOrUnknown(
              data['sender_key_stale']!, _senderKeyStaleMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GroupEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GroupEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      adminIdsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}admin_ids_json'])!,
      memberIdsJson: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}member_ids_json'])!,
      epoch: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}epoch'])!,
      senderKeyStale: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}sender_key_stale'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $GroupsTable createAlias(String alias) {
    return $GroupsTable(attachedDatabase, alias);
  }
}

class GroupEntry extends DataClass implements Insertable<GroupEntry> {
  final String id;
  final String name;
  final String adminIdsJson;
  final String memberIdsJson;
  final int epoch;
  final bool senderKeyStale;
  final DateTime updatedAt;
  const GroupEntry(
      {required this.id,
      required this.name,
      required this.adminIdsJson,
      required this.memberIdsJson,
      required this.epoch,
      required this.senderKeyStale,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['admin_ids_json'] = Variable<String>(adminIdsJson);
    map['member_ids_json'] = Variable<String>(memberIdsJson);
    map['epoch'] = Variable<int>(epoch);
    map['sender_key_stale'] = Variable<bool>(senderKeyStale);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  GroupsCompanion toCompanion(bool nullToAbsent) {
    return GroupsCompanion(
      id: Value(id),
      name: Value(name),
      adminIdsJson: Value(adminIdsJson),
      memberIdsJson: Value(memberIdsJson),
      epoch: Value(epoch),
      senderKeyStale: Value(senderKeyStale),
      updatedAt: Value(updatedAt),
    );
  }

  factory GroupEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GroupEntry(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      adminIdsJson: serializer.fromJson<String>(json['adminIdsJson']),
      memberIdsJson: serializer.fromJson<String>(json['memberIdsJson']),
      epoch: serializer.fromJson<int>(json['epoch']),
      senderKeyStale: serializer.fromJson<bool>(json['senderKeyStale']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'adminIdsJson': serializer.toJson<String>(adminIdsJson),
      'memberIdsJson': serializer.toJson<String>(memberIdsJson),
      'epoch': serializer.toJson<int>(epoch),
      'senderKeyStale': serializer.toJson<bool>(senderKeyStale),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  GroupEntry copyWith(
          {String? id,
          String? name,
          String? adminIdsJson,
          String? memberIdsJson,
          int? epoch,
          bool? senderKeyStale,
          DateTime? updatedAt}) =>
      GroupEntry(
        id: id ?? this.id,
        name: name ?? this.name,
        adminIdsJson: adminIdsJson ?? this.adminIdsJson,
        memberIdsJson: memberIdsJson ?? this.memberIdsJson,
        epoch: epoch ?? this.epoch,
        senderKeyStale: senderKeyStale ?? this.senderKeyStale,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  GroupEntry copyWithCompanion(GroupsCompanion data) {
    return GroupEntry(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      adminIdsJson: data.adminIdsJson.present
          ? data.adminIdsJson.value
          : this.adminIdsJson,
      memberIdsJson: data.memberIdsJson.present
          ? data.memberIdsJson.value
          : this.memberIdsJson,
      epoch: data.epoch.present ? data.epoch.value : this.epoch,
      senderKeyStale: data.senderKeyStale.present
          ? data.senderKeyStale.value
          : this.senderKeyStale,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GroupEntry(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('adminIdsJson: $adminIdsJson, ')
          ..write('memberIdsJson: $memberIdsJson, ')
          ..write('epoch: $epoch, ')
          ..write('senderKeyStale: $senderKeyStale, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, name, adminIdsJson, memberIdsJson, epoch, senderKeyStale, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GroupEntry &&
          other.id == this.id &&
          other.name == this.name &&
          other.adminIdsJson == this.adminIdsJson &&
          other.memberIdsJson == this.memberIdsJson &&
          other.epoch == this.epoch &&
          other.senderKeyStale == this.senderKeyStale &&
          other.updatedAt == this.updatedAt);
}

class GroupsCompanion extends UpdateCompanion<GroupEntry> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> adminIdsJson;
  final Value<String> memberIdsJson;
  final Value<int> epoch;
  final Value<bool> senderKeyStale;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const GroupsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.adminIdsJson = const Value.absent(),
    this.memberIdsJson = const Value.absent(),
    this.epoch = const Value.absent(),
    this.senderKeyStale = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GroupsCompanion.insert({
    required String id,
    required String name,
    required String adminIdsJson,
    required String memberIdsJson,
    this.epoch = const Value.absent(),
    this.senderKeyStale = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        adminIdsJson = Value(adminIdsJson),
        memberIdsJson = Value(memberIdsJson),
        updatedAt = Value(updatedAt);
  static Insertable<GroupEntry> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? adminIdsJson,
    Expression<String>? memberIdsJson,
    Expression<int>? epoch,
    Expression<bool>? senderKeyStale,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (adminIdsJson != null) 'admin_ids_json': adminIdsJson,
      if (memberIdsJson != null) 'member_ids_json': memberIdsJson,
      if (epoch != null) 'epoch': epoch,
      if (senderKeyStale != null) 'sender_key_stale': senderKeyStale,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GroupsCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? adminIdsJson,
      Value<String>? memberIdsJson,
      Value<int>? epoch,
      Value<bool>? senderKeyStale,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return GroupsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      adminIdsJson: adminIdsJson ?? this.adminIdsJson,
      memberIdsJson: memberIdsJson ?? this.memberIdsJson,
      epoch: epoch ?? this.epoch,
      senderKeyStale: senderKeyStale ?? this.senderKeyStale,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (adminIdsJson.present) {
      map['admin_ids_json'] = Variable<String>(adminIdsJson.value);
    }
    if (memberIdsJson.present) {
      map['member_ids_json'] = Variable<String>(memberIdsJson.value);
    }
    if (epoch.present) {
      map['epoch'] = Variable<int>(epoch.value);
    }
    if (senderKeyStale.present) {
      map['sender_key_stale'] = Variable<bool>(senderKeyStale.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GroupsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('adminIdsJson: $adminIdsJson, ')
          ..write('memberIdsJson: $memberIdsJson, ')
          ..write('epoch: $epoch, ')
          ..write('senderKeyStale: $senderKeyStale, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GroupReceiptsTable extends GroupReceipts
    with TableInfo<$GroupReceiptsTable, GroupReceiptEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GroupReceiptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _messageIdMeta =
      const VerificationMeta('messageId');
  @override
  late final GeneratedColumn<String> messageId = GeneratedColumn<String>(
      'message_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _memberIdMeta =
      const VerificationMeta('memberId');
  @override
  late final GeneratedColumn<String> memberId = GeneratedColumn<String>(
      'member_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<ReceiptType, String> receiptType =
      GeneratedColumn<String>('receipt_type', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<ReceiptType>(
              $GroupReceiptsTable.$converterreceiptType);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [messageId, memberId, receiptType, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'group_receipts';
  @override
  VerificationContext validateIntegrity(Insertable<GroupReceiptEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('message_id')) {
      context.handle(_messageIdMeta,
          messageId.isAcceptableOrUnknown(data['message_id']!, _messageIdMeta));
    } else if (isInserting) {
      context.missing(_messageIdMeta);
    }
    if (data.containsKey('member_id')) {
      context.handle(_memberIdMeta,
          memberId.isAcceptableOrUnknown(data['member_id']!, _memberIdMeta));
    } else if (isInserting) {
      context.missing(_memberIdMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {messageId, memberId};
  @override
  GroupReceiptEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GroupReceiptEntry(
      messageId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}message_id'])!,
      memberId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}member_id'])!,
      receiptType: $GroupReceiptsTable.$converterreceiptType.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}receipt_type'])!),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $GroupReceiptsTable createAlias(String alias) {
    return $GroupReceiptsTable(attachedDatabase, alias);
  }

  static TypeConverter<ReceiptType, String> $converterreceiptType =
      const ReceiptTypeConverter();
}

class GroupReceiptEntry extends DataClass
    implements Insertable<GroupReceiptEntry> {
  final String messageId;
  final String memberId;
  final ReceiptType receiptType;
  final DateTime updatedAt;
  const GroupReceiptEntry(
      {required this.messageId,
      required this.memberId,
      required this.receiptType,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['message_id'] = Variable<String>(messageId);
    map['member_id'] = Variable<String>(memberId);
    {
      map['receipt_type'] = Variable<String>(
          $GroupReceiptsTable.$converterreceiptType.toSql(receiptType));
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  GroupReceiptsCompanion toCompanion(bool nullToAbsent) {
    return GroupReceiptsCompanion(
      messageId: Value(messageId),
      memberId: Value(memberId),
      receiptType: Value(receiptType),
      updatedAt: Value(updatedAt),
    );
  }

  factory GroupReceiptEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GroupReceiptEntry(
      messageId: serializer.fromJson<String>(json['messageId']),
      memberId: serializer.fromJson<String>(json['memberId']),
      receiptType: serializer.fromJson<ReceiptType>(json['receiptType']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'messageId': serializer.toJson<String>(messageId),
      'memberId': serializer.toJson<String>(memberId),
      'receiptType': serializer.toJson<ReceiptType>(receiptType),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  GroupReceiptEntry copyWith(
          {String? messageId,
          String? memberId,
          ReceiptType? receiptType,
          DateTime? updatedAt}) =>
      GroupReceiptEntry(
        messageId: messageId ?? this.messageId,
        memberId: memberId ?? this.memberId,
        receiptType: receiptType ?? this.receiptType,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  GroupReceiptEntry copyWithCompanion(GroupReceiptsCompanion data) {
    return GroupReceiptEntry(
      messageId: data.messageId.present ? data.messageId.value : this.messageId,
      memberId: data.memberId.present ? data.memberId.value : this.memberId,
      receiptType:
          data.receiptType.present ? data.receiptType.value : this.receiptType,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GroupReceiptEntry(')
          ..write('messageId: $messageId, ')
          ..write('memberId: $memberId, ')
          ..write('receiptType: $receiptType, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(messageId, memberId, receiptType, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GroupReceiptEntry &&
          other.messageId == this.messageId &&
          other.memberId == this.memberId &&
          other.receiptType == this.receiptType &&
          other.updatedAt == this.updatedAt);
}

class GroupReceiptsCompanion extends UpdateCompanion<GroupReceiptEntry> {
  final Value<String> messageId;
  final Value<String> memberId;
  final Value<ReceiptType> receiptType;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const GroupReceiptsCompanion({
    this.messageId = const Value.absent(),
    this.memberId = const Value.absent(),
    this.receiptType = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GroupReceiptsCompanion.insert({
    required String messageId,
    required String memberId,
    required ReceiptType receiptType,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : messageId = Value(messageId),
        memberId = Value(memberId),
        receiptType = Value(receiptType),
        updatedAt = Value(updatedAt);
  static Insertable<GroupReceiptEntry> custom({
    Expression<String>? messageId,
    Expression<String>? memberId,
    Expression<String>? receiptType,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (messageId != null) 'message_id': messageId,
      if (memberId != null) 'member_id': memberId,
      if (receiptType != null) 'receipt_type': receiptType,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GroupReceiptsCompanion copyWith(
      {Value<String>? messageId,
      Value<String>? memberId,
      Value<ReceiptType>? receiptType,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return GroupReceiptsCompanion(
      messageId: messageId ?? this.messageId,
      memberId: memberId ?? this.memberId,
      receiptType: receiptType ?? this.receiptType,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (messageId.present) {
      map['message_id'] = Variable<String>(messageId.value);
    }
    if (memberId.present) {
      map['member_id'] = Variable<String>(memberId.value);
    }
    if (receiptType.present) {
      map['receipt_type'] = Variable<String>(
          $GroupReceiptsTable.$converterreceiptType.toSql(receiptType.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GroupReceiptsCompanion(')
          ..write('messageId: $messageId, ')
          ..write('memberId: $memberId, ')
          ..write('receiptType: $receiptType, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SignalSessionsTable extends SignalSessions
    with TableInfo<$SignalSessionsTable, SignalSessionEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SignalSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _addressMeta =
      const VerificationMeta('address');
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
      'address', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _deviceIdMeta =
      const VerificationMeta('deviceId');
  @override
  late final GeneratedColumn<int> deviceId = GeneratedColumn<int>(
      'device_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _recordMeta = const VerificationMeta('record');
  @override
  late final GeneratedColumn<Uint8List> record = GeneratedColumn<Uint8List>(
      'record', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [address, deviceId, record, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'signal_sessions';
  @override
  VerificationContext validateIntegrity(Insertable<SignalSessionEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('address')) {
      context.handle(_addressMeta,
          address.isAcceptableOrUnknown(data['address']!, _addressMeta));
    } else if (isInserting) {
      context.missing(_addressMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(_deviceIdMeta,
          deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta));
    }
    if (data.containsKey('record')) {
      context.handle(_recordMeta,
          record.isAcceptableOrUnknown(data['record']!, _recordMeta));
    } else if (isInserting) {
      context.missing(_recordMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {address, deviceId};
  @override
  SignalSessionEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SignalSessionEntry(
      address: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}address'])!,
      deviceId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}device_id'])!,
      record: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}record'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $SignalSessionsTable createAlias(String alias) {
    return $SignalSessionsTable(attachedDatabase, alias);
  }
}

class SignalSessionEntry extends DataClass
    implements Insertable<SignalSessionEntry> {
  final String address;
  final int deviceId;
  final Uint8List record;
  final DateTime updatedAt;
  const SignalSessionEntry(
      {required this.address,
      required this.deviceId,
      required this.record,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['address'] = Variable<String>(address);
    map['device_id'] = Variable<int>(deviceId);
    map['record'] = Variable<Uint8List>(record);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SignalSessionsCompanion toCompanion(bool nullToAbsent) {
    return SignalSessionsCompanion(
      address: Value(address),
      deviceId: Value(deviceId),
      record: Value(record),
      updatedAt: Value(updatedAt),
    );
  }

  factory SignalSessionEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SignalSessionEntry(
      address: serializer.fromJson<String>(json['address']),
      deviceId: serializer.fromJson<int>(json['deviceId']),
      record: serializer.fromJson<Uint8List>(json['record']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'address': serializer.toJson<String>(address),
      'deviceId': serializer.toJson<int>(deviceId),
      'record': serializer.toJson<Uint8List>(record),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SignalSessionEntry copyWith(
          {String? address,
          int? deviceId,
          Uint8List? record,
          DateTime? updatedAt}) =>
      SignalSessionEntry(
        address: address ?? this.address,
        deviceId: deviceId ?? this.deviceId,
        record: record ?? this.record,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SignalSessionEntry copyWithCompanion(SignalSessionsCompanion data) {
    return SignalSessionEntry(
      address: data.address.present ? data.address.value : this.address,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      record: data.record.present ? data.record.value : this.record,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SignalSessionEntry(')
          ..write('address: $address, ')
          ..write('deviceId: $deviceId, ')
          ..write('record: $record, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      address, deviceId, $driftBlobEquality.hash(record), updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SignalSessionEntry &&
          other.address == this.address &&
          other.deviceId == this.deviceId &&
          $driftBlobEquality.equals(other.record, this.record) &&
          other.updatedAt == this.updatedAt);
}

class SignalSessionsCompanion extends UpdateCompanion<SignalSessionEntry> {
  final Value<String> address;
  final Value<int> deviceId;
  final Value<Uint8List> record;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SignalSessionsCompanion({
    this.address = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.record = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SignalSessionsCompanion.insert({
    required String address,
    this.deviceId = const Value.absent(),
    required Uint8List record,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : address = Value(address),
        record = Value(record),
        updatedAt = Value(updatedAt);
  static Insertable<SignalSessionEntry> custom({
    Expression<String>? address,
    Expression<int>? deviceId,
    Expression<Uint8List>? record,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (address != null) 'address': address,
      if (deviceId != null) 'device_id': deviceId,
      if (record != null) 'record': record,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SignalSessionsCompanion copyWith(
      {Value<String>? address,
      Value<int>? deviceId,
      Value<Uint8List>? record,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return SignalSessionsCompanion(
      address: address ?? this.address,
      deviceId: deviceId ?? this.deviceId,
      record: record ?? this.record,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<int>(deviceId.value);
    }
    if (record.present) {
      map['record'] = Variable<Uint8List>(record.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SignalSessionsCompanion(')
          ..write('address: $address, ')
          ..write('deviceId: $deviceId, ')
          ..write('record: $record, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SignalPrekeysTable extends SignalPrekeys
    with TableInfo<$SignalPrekeysTable, SignalPrekeyEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SignalPrekeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _prekeyIdMeta =
      const VerificationMeta('prekeyId');
  @override
  late final GeneratedColumn<int> prekeyId = GeneratedColumn<int>(
      'prekey_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _recordMeta = const VerificationMeta('record');
  @override
  late final GeneratedColumn<Uint8List> record = GeneratedColumn<Uint8List>(
      'record', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [prekeyId, record, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'signal_prekeys';
  @override
  VerificationContext validateIntegrity(Insertable<SignalPrekeyEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('prekey_id')) {
      context.handle(_prekeyIdMeta,
          prekeyId.isAcceptableOrUnknown(data['prekey_id']!, _prekeyIdMeta));
    }
    if (data.containsKey('record')) {
      context.handle(_recordMeta,
          record.isAcceptableOrUnknown(data['record']!, _recordMeta));
    } else if (isInserting) {
      context.missing(_recordMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {prekeyId};
  @override
  SignalPrekeyEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SignalPrekeyEntry(
      prekeyId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}prekey_id'])!,
      record: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}record'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $SignalPrekeysTable createAlias(String alias) {
    return $SignalPrekeysTable(attachedDatabase, alias);
  }
}

class SignalPrekeyEntry extends DataClass
    implements Insertable<SignalPrekeyEntry> {
  final int prekeyId;
  final Uint8List record;
  final DateTime createdAt;
  const SignalPrekeyEntry(
      {required this.prekeyId, required this.record, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['prekey_id'] = Variable<int>(prekeyId);
    map['record'] = Variable<Uint8List>(record);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SignalPrekeysCompanion toCompanion(bool nullToAbsent) {
    return SignalPrekeysCompanion(
      prekeyId: Value(prekeyId),
      record: Value(record),
      createdAt: Value(createdAt),
    );
  }

  factory SignalPrekeyEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SignalPrekeyEntry(
      prekeyId: serializer.fromJson<int>(json['prekeyId']),
      record: serializer.fromJson<Uint8List>(json['record']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'prekeyId': serializer.toJson<int>(prekeyId),
      'record': serializer.toJson<Uint8List>(record),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SignalPrekeyEntry copyWith(
          {int? prekeyId, Uint8List? record, DateTime? createdAt}) =>
      SignalPrekeyEntry(
        prekeyId: prekeyId ?? this.prekeyId,
        record: record ?? this.record,
        createdAt: createdAt ?? this.createdAt,
      );
  SignalPrekeyEntry copyWithCompanion(SignalPrekeysCompanion data) {
    return SignalPrekeyEntry(
      prekeyId: data.prekeyId.present ? data.prekeyId.value : this.prekeyId,
      record: data.record.present ? data.record.value : this.record,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SignalPrekeyEntry(')
          ..write('prekeyId: $prekeyId, ')
          ..write('record: $record, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(prekeyId, $driftBlobEquality.hash(record), createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SignalPrekeyEntry &&
          other.prekeyId == this.prekeyId &&
          $driftBlobEquality.equals(other.record, this.record) &&
          other.createdAt == this.createdAt);
}

class SignalPrekeysCompanion extends UpdateCompanion<SignalPrekeyEntry> {
  final Value<int> prekeyId;
  final Value<Uint8List> record;
  final Value<DateTime> createdAt;
  const SignalPrekeysCompanion({
    this.prekeyId = const Value.absent(),
    this.record = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SignalPrekeysCompanion.insert({
    this.prekeyId = const Value.absent(),
    required Uint8List record,
    required DateTime createdAt,
  })  : record = Value(record),
        createdAt = Value(createdAt);
  static Insertable<SignalPrekeyEntry> custom({
    Expression<int>? prekeyId,
    Expression<Uint8List>? record,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (prekeyId != null) 'prekey_id': prekeyId,
      if (record != null) 'record': record,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SignalPrekeysCompanion copyWith(
      {Value<int>? prekeyId,
      Value<Uint8List>? record,
      Value<DateTime>? createdAt}) {
    return SignalPrekeysCompanion(
      prekeyId: prekeyId ?? this.prekeyId,
      record: record ?? this.record,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (prekeyId.present) {
      map['prekey_id'] = Variable<int>(prekeyId.value);
    }
    if (record.present) {
      map['record'] = Variable<Uint8List>(record.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SignalPrekeysCompanion(')
          ..write('prekeyId: $prekeyId, ')
          ..write('record: $record, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SignalSignedPrekeysTable extends SignalSignedPrekeys
    with TableInfo<$SignalSignedPrekeysTable, SignalSignedPrekeyEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SignalSignedPrekeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _signedPrekeyIdMeta =
      const VerificationMeta('signedPrekeyId');
  @override
  late final GeneratedColumn<int> signedPrekeyId = GeneratedColumn<int>(
      'signed_prekey_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _recordMeta = const VerificationMeta('record');
  @override
  late final GeneratedColumn<Uint8List> record = GeneratedColumn<Uint8List>(
      'record', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [signedPrekeyId, record, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'signal_signed_prekeys';
  @override
  VerificationContext validateIntegrity(
      Insertable<SignalSignedPrekeyEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('signed_prekey_id')) {
      context.handle(
          _signedPrekeyIdMeta,
          signedPrekeyId.isAcceptableOrUnknown(
              data['signed_prekey_id']!, _signedPrekeyIdMeta));
    }
    if (data.containsKey('record')) {
      context.handle(_recordMeta,
          record.isAcceptableOrUnknown(data['record']!, _recordMeta));
    } else if (isInserting) {
      context.missing(_recordMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {signedPrekeyId};
  @override
  SignalSignedPrekeyEntry map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SignalSignedPrekeyEntry(
      signedPrekeyId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}signed_prekey_id'])!,
      record: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}record'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $SignalSignedPrekeysTable createAlias(String alias) {
    return $SignalSignedPrekeysTable(attachedDatabase, alias);
  }
}

class SignalSignedPrekeyEntry extends DataClass
    implements Insertable<SignalSignedPrekeyEntry> {
  final int signedPrekeyId;
  final Uint8List record;
  final DateTime createdAt;
  const SignalSignedPrekeyEntry(
      {required this.signedPrekeyId,
      required this.record,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['signed_prekey_id'] = Variable<int>(signedPrekeyId);
    map['record'] = Variable<Uint8List>(record);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SignalSignedPrekeysCompanion toCompanion(bool nullToAbsent) {
    return SignalSignedPrekeysCompanion(
      signedPrekeyId: Value(signedPrekeyId),
      record: Value(record),
      createdAt: Value(createdAt),
    );
  }

  factory SignalSignedPrekeyEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SignalSignedPrekeyEntry(
      signedPrekeyId: serializer.fromJson<int>(json['signedPrekeyId']),
      record: serializer.fromJson<Uint8List>(json['record']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'signedPrekeyId': serializer.toJson<int>(signedPrekeyId),
      'record': serializer.toJson<Uint8List>(record),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SignalSignedPrekeyEntry copyWith(
          {int? signedPrekeyId, Uint8List? record, DateTime? createdAt}) =>
      SignalSignedPrekeyEntry(
        signedPrekeyId: signedPrekeyId ?? this.signedPrekeyId,
        record: record ?? this.record,
        createdAt: createdAt ?? this.createdAt,
      );
  SignalSignedPrekeyEntry copyWithCompanion(SignalSignedPrekeysCompanion data) {
    return SignalSignedPrekeyEntry(
      signedPrekeyId: data.signedPrekeyId.present
          ? data.signedPrekeyId.value
          : this.signedPrekeyId,
      record: data.record.present ? data.record.value : this.record,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SignalSignedPrekeyEntry(')
          ..write('signedPrekeyId: $signedPrekeyId, ')
          ..write('record: $record, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(signedPrekeyId, $driftBlobEquality.hash(record), createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SignalSignedPrekeyEntry &&
          other.signedPrekeyId == this.signedPrekeyId &&
          $driftBlobEquality.equals(other.record, this.record) &&
          other.createdAt == this.createdAt);
}

class SignalSignedPrekeysCompanion
    extends UpdateCompanion<SignalSignedPrekeyEntry> {
  final Value<int> signedPrekeyId;
  final Value<Uint8List> record;
  final Value<DateTime> createdAt;
  const SignalSignedPrekeysCompanion({
    this.signedPrekeyId = const Value.absent(),
    this.record = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SignalSignedPrekeysCompanion.insert({
    this.signedPrekeyId = const Value.absent(),
    required Uint8List record,
    required DateTime createdAt,
  })  : record = Value(record),
        createdAt = Value(createdAt);
  static Insertable<SignalSignedPrekeyEntry> custom({
    Expression<int>? signedPrekeyId,
    Expression<Uint8List>? record,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (signedPrekeyId != null) 'signed_prekey_id': signedPrekeyId,
      if (record != null) 'record': record,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SignalSignedPrekeysCompanion copyWith(
      {Value<int>? signedPrekeyId,
      Value<Uint8List>? record,
      Value<DateTime>? createdAt}) {
    return SignalSignedPrekeysCompanion(
      signedPrekeyId: signedPrekeyId ?? this.signedPrekeyId,
      record: record ?? this.record,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (signedPrekeyId.present) {
      map['signed_prekey_id'] = Variable<int>(signedPrekeyId.value);
    }
    if (record.present) {
      map['record'] = Variable<Uint8List>(record.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SignalSignedPrekeysCompanion(')
          ..write('signedPrekeyId: $signedPrekeyId, ')
          ..write('record: $record, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $SignalSenderKeysTable extends SignalSenderKeys
    with TableInfo<$SignalSenderKeysTable, SignalSenderKeyEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SignalSenderKeysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupIdMeta =
      const VerificationMeta('groupId');
  @override
  late final GeneratedColumn<String> groupId = GeneratedColumn<String>(
      'group_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _senderAddressMeta =
      const VerificationMeta('senderAddress');
  @override
  late final GeneratedColumn<String> senderAddress = GeneratedColumn<String>(
      'sender_address', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _deviceIdMeta =
      const VerificationMeta('deviceId');
  @override
  late final GeneratedColumn<int> deviceId = GeneratedColumn<int>(
      'device_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _recordMeta = const VerificationMeta('record');
  @override
  late final GeneratedColumn<Uint8List> record = GeneratedColumn<Uint8List>(
      'record', aliasedName, false,
      type: DriftSqlType.blob, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [groupId, senderAddress, deviceId, record, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'signal_sender_keys';
  @override
  VerificationContext validateIntegrity(
      Insertable<SignalSenderKeyEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_id')) {
      context.handle(_groupIdMeta,
          groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta));
    } else if (isInserting) {
      context.missing(_groupIdMeta);
    }
    if (data.containsKey('sender_address')) {
      context.handle(
          _senderAddressMeta,
          senderAddress.isAcceptableOrUnknown(
              data['sender_address']!, _senderAddressMeta));
    } else if (isInserting) {
      context.missing(_senderAddressMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(_deviceIdMeta,
          deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta));
    }
    if (data.containsKey('record')) {
      context.handle(_recordMeta,
          record.isAcceptableOrUnknown(data['record']!, _recordMeta));
    } else if (isInserting) {
      context.missing(_recordMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupId, senderAddress, deviceId};
  @override
  SignalSenderKeyEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SignalSenderKeyEntry(
      groupId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}group_id'])!,
      senderAddress: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sender_address'])!,
      deviceId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}device_id'])!,
      record: attachedDatabase.typeMapping
          .read(DriftSqlType.blob, data['${effectivePrefix}record'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $SignalSenderKeysTable createAlias(String alias) {
    return $SignalSenderKeysTable(attachedDatabase, alias);
  }
}

class SignalSenderKeyEntry extends DataClass
    implements Insertable<SignalSenderKeyEntry> {
  final String groupId;
  final String senderAddress;
  final int deviceId;
  final Uint8List record;
  final DateTime updatedAt;
  const SignalSenderKeyEntry(
      {required this.groupId,
      required this.senderAddress,
      required this.deviceId,
      required this.record,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_id'] = Variable<String>(groupId);
    map['sender_address'] = Variable<String>(senderAddress);
    map['device_id'] = Variable<int>(deviceId);
    map['record'] = Variable<Uint8List>(record);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SignalSenderKeysCompanion toCompanion(bool nullToAbsent) {
    return SignalSenderKeysCompanion(
      groupId: Value(groupId),
      senderAddress: Value(senderAddress),
      deviceId: Value(deviceId),
      record: Value(record),
      updatedAt: Value(updatedAt),
    );
  }

  factory SignalSenderKeyEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SignalSenderKeyEntry(
      groupId: serializer.fromJson<String>(json['groupId']),
      senderAddress: serializer.fromJson<String>(json['senderAddress']),
      deviceId: serializer.fromJson<int>(json['deviceId']),
      record: serializer.fromJson<Uint8List>(json['record']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupId': serializer.toJson<String>(groupId),
      'senderAddress': serializer.toJson<String>(senderAddress),
      'deviceId': serializer.toJson<int>(deviceId),
      'record': serializer.toJson<Uint8List>(record),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SignalSenderKeyEntry copyWith(
          {String? groupId,
          String? senderAddress,
          int? deviceId,
          Uint8List? record,
          DateTime? updatedAt}) =>
      SignalSenderKeyEntry(
        groupId: groupId ?? this.groupId,
        senderAddress: senderAddress ?? this.senderAddress,
        deviceId: deviceId ?? this.deviceId,
        record: record ?? this.record,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SignalSenderKeyEntry copyWithCompanion(SignalSenderKeysCompanion data) {
    return SignalSenderKeyEntry(
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      senderAddress: data.senderAddress.present
          ? data.senderAddress.value
          : this.senderAddress,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      record: data.record.present ? data.record.value : this.record,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SignalSenderKeyEntry(')
          ..write('groupId: $groupId, ')
          ..write('senderAddress: $senderAddress, ')
          ..write('deviceId: $deviceId, ')
          ..write('record: $record, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(groupId, senderAddress, deviceId,
      $driftBlobEquality.hash(record), updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SignalSenderKeyEntry &&
          other.groupId == this.groupId &&
          other.senderAddress == this.senderAddress &&
          other.deviceId == this.deviceId &&
          $driftBlobEquality.equals(other.record, this.record) &&
          other.updatedAt == this.updatedAt);
}

class SignalSenderKeysCompanion extends UpdateCompanion<SignalSenderKeyEntry> {
  final Value<String> groupId;
  final Value<String> senderAddress;
  final Value<int> deviceId;
  final Value<Uint8List> record;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SignalSenderKeysCompanion({
    this.groupId = const Value.absent(),
    this.senderAddress = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.record = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SignalSenderKeysCompanion.insert({
    required String groupId,
    required String senderAddress,
    this.deviceId = const Value.absent(),
    required Uint8List record,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : groupId = Value(groupId),
        senderAddress = Value(senderAddress),
        record = Value(record),
        updatedAt = Value(updatedAt);
  static Insertable<SignalSenderKeyEntry> custom({
    Expression<String>? groupId,
    Expression<String>? senderAddress,
    Expression<int>? deviceId,
    Expression<Uint8List>? record,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (groupId != null) 'group_id': groupId,
      if (senderAddress != null) 'sender_address': senderAddress,
      if (deviceId != null) 'device_id': deviceId,
      if (record != null) 'record': record,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SignalSenderKeysCompanion copyWith(
      {Value<String>? groupId,
      Value<String>? senderAddress,
      Value<int>? deviceId,
      Value<Uint8List>? record,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return SignalSenderKeysCompanion(
      groupId: groupId ?? this.groupId,
      senderAddress: senderAddress ?? this.senderAddress,
      deviceId: deviceId ?? this.deviceId,
      record: record ?? this.record,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupId.present) {
      map['group_id'] = Variable<String>(groupId.value);
    }
    if (senderAddress.present) {
      map['sender_address'] = Variable<String>(senderAddress.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<int>(deviceId.value);
    }
    if (record.present) {
      map['record'] = Variable<Uint8List>(record.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SignalSenderKeysCompanion(')
          ..write('groupId: $groupId, ')
          ..write('senderAddress: $senderAddress, ')
          ..write('deviceId: $deviceId, ')
          ..write('record: $record, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $MessagesTable messages = $MessagesTable(this);
  late final $ContactsTable contacts = $ContactsTable(this);
  late final $GroupsTable groups = $GroupsTable(this);
  late final $GroupReceiptsTable groupReceipts = $GroupReceiptsTable(this);
  late final $SignalSessionsTable signalSessions = $SignalSessionsTable(this);
  late final $SignalPrekeysTable signalPrekeys = $SignalPrekeysTable(this);
  late final $SignalSignedPrekeysTable signalSignedPrekeys =
      $SignalSignedPrekeysTable(this);
  late final $SignalSenderKeysTable signalSenderKeys =
      $SignalSenderKeysTable(this);
  late final MessageDao messageDao = MessageDao(this as AppDatabase);
  late final OutboxDao outboxDao = OutboxDao(this as AppDatabase);
  late final ReceiptDao receiptDao = ReceiptDao(this as AppDatabase);
  late final ContactDao contactDao = ContactDao(this as AppDatabase);
  late final GroupDao groupDao = GroupDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        messages,
        contacts,
        groups,
        groupReceipts,
        signalSessions,
        signalPrekeys,
        signalSignedPrekeys,
        signalSenderKeys
      ];
}

typedef $$MessagesTableCreateCompanionBuilder = MessagesCompanion Function({
  required String id,
  required String chatId,
  required String senderId,
  required String content,
  required MessageStatus status,
  required DateTime timestamp,
  Value<bool> isGroup,
  Value<int> rowid,
});
typedef $$MessagesTableUpdateCompanionBuilder = MessagesCompanion Function({
  Value<String> id,
  Value<String> chatId,
  Value<String> senderId,
  Value<String> content,
  Value<MessageStatus> status,
  Value<DateTime> timestamp,
  Value<bool> isGroup,
  Value<int> rowid,
});

class $$MessagesTableFilterComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get chatId => $composableBuilder(
      column: $table.chatId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get senderId => $composableBuilder(
      column: $table.senderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<MessageStatus, MessageStatus, String>
      get status => $composableBuilder(
          column: $table.status,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isGroup => $composableBuilder(
      column: $table.isGroup, builder: (column) => ColumnFilters(column));
}

class $$MessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get chatId => $composableBuilder(
      column: $table.chatId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get senderId => $composableBuilder(
      column: $table.senderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get content => $composableBuilder(
      column: $table.content, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isGroup => $composableBuilder(
      column: $table.isGroup, builder: (column) => ColumnOrderings(column));
}

class $$MessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get chatId =>
      $composableBuilder(column: $table.chatId, builder: (column) => column);

  GeneratedColumn<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MessageStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<bool> get isGroup =>
      $composableBuilder(column: $table.isGroup, builder: (column) => column);
}

class $$MessagesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MessagesTable,
    MessageEntry,
    $$MessagesTableFilterComposer,
    $$MessagesTableOrderingComposer,
    $$MessagesTableAnnotationComposer,
    $$MessagesTableCreateCompanionBuilder,
    $$MessagesTableUpdateCompanionBuilder,
    (MessageEntry, BaseReferences<_$AppDatabase, $MessagesTable, MessageEntry>),
    MessageEntry,
    PrefetchHooks Function()> {
  $$MessagesTableTableManager(_$AppDatabase db, $MessagesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> chatId = const Value.absent(),
            Value<String> senderId = const Value.absent(),
            Value<String> content = const Value.absent(),
            Value<MessageStatus> status = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<bool> isGroup = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MessagesCompanion(
            id: id,
            chatId: chatId,
            senderId: senderId,
            content: content,
            status: status,
            timestamp: timestamp,
            isGroup: isGroup,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String chatId,
            required String senderId,
            required String content,
            required MessageStatus status,
            required DateTime timestamp,
            Value<bool> isGroup = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MessagesCompanion.insert(
            id: id,
            chatId: chatId,
            senderId: senderId,
            content: content,
            status: status,
            timestamp: timestamp,
            isGroup: isGroup,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MessagesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MessagesTable,
    MessageEntry,
    $$MessagesTableFilterComposer,
    $$MessagesTableOrderingComposer,
    $$MessagesTableAnnotationComposer,
    $$MessagesTableCreateCompanionBuilder,
    $$MessagesTableUpdateCompanionBuilder,
    (MessageEntry, BaseReferences<_$AppDatabase, $MessagesTable, MessageEntry>),
    MessageEntry,
    PrefetchHooks Function()>;
typedef $$ContactsTableCreateCompanionBuilder = ContactsCompanion Function({
  required String userId,
  required String displayName,
  Value<Uint8List?> identityKey,
  Value<String?> identityKeyFingerprint,
  Value<VerificationStatus> verificationStatus,
  Value<DateTime?> updatedAt,
  Value<int> rowid,
});
typedef $$ContactsTableUpdateCompanionBuilder = ContactsCompanion Function({
  Value<String> userId,
  Value<String> displayName,
  Value<Uint8List?> identityKey,
  Value<String?> identityKeyFingerprint,
  Value<VerificationStatus> verificationStatus,
  Value<DateTime?> updatedAt,
  Value<int> rowid,
});

class $$ContactsTableFilterComposer
    extends Composer<_$AppDatabase, $ContactsTable> {
  $$ContactsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get identityKey => $composableBuilder(
      column: $table.identityKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get identityKeyFingerprint => $composableBuilder(
      column: $table.identityKeyFingerprint,
      builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<VerificationStatus, VerificationStatus, String>
      get verificationStatus => $composableBuilder(
          column: $table.verificationStatus,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ContactsTableOrderingComposer
    extends Composer<_$AppDatabase, $ContactsTable> {
  $$ContactsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get identityKey => $composableBuilder(
      column: $table.identityKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get identityKeyFingerprint => $composableBuilder(
      column: $table.identityKeyFingerprint,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get verificationStatus => $composableBuilder(
      column: $table.verificationStatus,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ContactsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ContactsTable> {
  $$ContactsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => column);

  GeneratedColumn<Uint8List> get identityKey => $composableBuilder(
      column: $table.identityKey, builder: (column) => column);

  GeneratedColumn<String> get identityKeyFingerprint => $composableBuilder(
      column: $table.identityKeyFingerprint, builder: (column) => column);

  GeneratedColumnWithTypeConverter<VerificationStatus, String>
      get verificationStatus => $composableBuilder(
          column: $table.verificationStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ContactsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ContactsTable,
    ContactEntry,
    $$ContactsTableFilterComposer,
    $$ContactsTableOrderingComposer,
    $$ContactsTableAnnotationComposer,
    $$ContactsTableCreateCompanionBuilder,
    $$ContactsTableUpdateCompanionBuilder,
    (ContactEntry, BaseReferences<_$AppDatabase, $ContactsTable, ContactEntry>),
    ContactEntry,
    PrefetchHooks Function()> {
  $$ContactsTableTableManager(_$AppDatabase db, $ContactsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ContactsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ContactsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ContactsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> userId = const Value.absent(),
            Value<String> displayName = const Value.absent(),
            Value<Uint8List?> identityKey = const Value.absent(),
            Value<String?> identityKeyFingerprint = const Value.absent(),
            Value<VerificationStatus> verificationStatus = const Value.absent(),
            Value<DateTime?> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ContactsCompanion(
            userId: userId,
            displayName: displayName,
            identityKey: identityKey,
            identityKeyFingerprint: identityKeyFingerprint,
            verificationStatus: verificationStatus,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String userId,
            required String displayName,
            Value<Uint8List?> identityKey = const Value.absent(),
            Value<String?> identityKeyFingerprint = const Value.absent(),
            Value<VerificationStatus> verificationStatus = const Value.absent(),
            Value<DateTime?> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              ContactsCompanion.insert(
            userId: userId,
            displayName: displayName,
            identityKey: identityKey,
            identityKeyFingerprint: identityKeyFingerprint,
            verificationStatus: verificationStatus,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ContactsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ContactsTable,
    ContactEntry,
    $$ContactsTableFilterComposer,
    $$ContactsTableOrderingComposer,
    $$ContactsTableAnnotationComposer,
    $$ContactsTableCreateCompanionBuilder,
    $$ContactsTableUpdateCompanionBuilder,
    (ContactEntry, BaseReferences<_$AppDatabase, $ContactsTable, ContactEntry>),
    ContactEntry,
    PrefetchHooks Function()>;
typedef $$GroupsTableCreateCompanionBuilder = GroupsCompanion Function({
  required String id,
  required String name,
  required String adminIdsJson,
  required String memberIdsJson,
  Value<int> epoch,
  Value<bool> senderKeyStale,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$GroupsTableUpdateCompanionBuilder = GroupsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> adminIdsJson,
  Value<String> memberIdsJson,
  Value<int> epoch,
  Value<bool> senderKeyStale,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$GroupsTableFilterComposer
    extends Composer<_$AppDatabase, $GroupsTable> {
  $$GroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get adminIdsJson => $composableBuilder(
      column: $table.adminIdsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get memberIdsJson => $composableBuilder(
      column: $table.memberIdsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get epoch => $composableBuilder(
      column: $table.epoch, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get senderKeyStale => $composableBuilder(
      column: $table.senderKeyStale,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$GroupsTableOrderingComposer
    extends Composer<_$AppDatabase, $GroupsTable> {
  $$GroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get adminIdsJson => $composableBuilder(
      column: $table.adminIdsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get memberIdsJson => $composableBuilder(
      column: $table.memberIdsJson,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get epoch => $composableBuilder(
      column: $table.epoch, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get senderKeyStale => $composableBuilder(
      column: $table.senderKeyStale,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$GroupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GroupsTable> {
  $$GroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get adminIdsJson => $composableBuilder(
      column: $table.adminIdsJson, builder: (column) => column);

  GeneratedColumn<String> get memberIdsJson => $composableBuilder(
      column: $table.memberIdsJson, builder: (column) => column);

  GeneratedColumn<int> get epoch =>
      $composableBuilder(column: $table.epoch, builder: (column) => column);

  GeneratedColumn<bool> get senderKeyStale => $composableBuilder(
      column: $table.senderKeyStale, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$GroupsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GroupsTable,
    GroupEntry,
    $$GroupsTableFilterComposer,
    $$GroupsTableOrderingComposer,
    $$GroupsTableAnnotationComposer,
    $$GroupsTableCreateCompanionBuilder,
    $$GroupsTableUpdateCompanionBuilder,
    (GroupEntry, BaseReferences<_$AppDatabase, $GroupsTable, GroupEntry>),
    GroupEntry,
    PrefetchHooks Function()> {
  $$GroupsTableTableManager(_$AppDatabase db, $GroupsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> adminIdsJson = const Value.absent(),
            Value<String> memberIdsJson = const Value.absent(),
            Value<int> epoch = const Value.absent(),
            Value<bool> senderKeyStale = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              GroupsCompanion(
            id: id,
            name: name,
            adminIdsJson: adminIdsJson,
            memberIdsJson: memberIdsJson,
            epoch: epoch,
            senderKeyStale: senderKeyStale,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required String adminIdsJson,
            required String memberIdsJson,
            Value<int> epoch = const Value.absent(),
            Value<bool> senderKeyStale = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              GroupsCompanion.insert(
            id: id,
            name: name,
            adminIdsJson: adminIdsJson,
            memberIdsJson: memberIdsJson,
            epoch: epoch,
            senderKeyStale: senderKeyStale,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GroupsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GroupsTable,
    GroupEntry,
    $$GroupsTableFilterComposer,
    $$GroupsTableOrderingComposer,
    $$GroupsTableAnnotationComposer,
    $$GroupsTableCreateCompanionBuilder,
    $$GroupsTableUpdateCompanionBuilder,
    (GroupEntry, BaseReferences<_$AppDatabase, $GroupsTable, GroupEntry>),
    GroupEntry,
    PrefetchHooks Function()>;
typedef $$GroupReceiptsTableCreateCompanionBuilder = GroupReceiptsCompanion
    Function({
  required String messageId,
  required String memberId,
  required ReceiptType receiptType,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$GroupReceiptsTableUpdateCompanionBuilder = GroupReceiptsCompanion
    Function({
  Value<String> messageId,
  Value<String> memberId,
  Value<ReceiptType> receiptType,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$GroupReceiptsTableFilterComposer
    extends Composer<_$AppDatabase, $GroupReceiptsTable> {
  $$GroupReceiptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get messageId => $composableBuilder(
      column: $table.messageId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get memberId => $composableBuilder(
      column: $table.memberId, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<ReceiptType, ReceiptType, String>
      get receiptType => $composableBuilder(
          column: $table.receiptType,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$GroupReceiptsTableOrderingComposer
    extends Composer<_$AppDatabase, $GroupReceiptsTable> {
  $$GroupReceiptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get messageId => $composableBuilder(
      column: $table.messageId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get memberId => $composableBuilder(
      column: $table.memberId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get receiptType => $composableBuilder(
      column: $table.receiptType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$GroupReceiptsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GroupReceiptsTable> {
  $$GroupReceiptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get messageId =>
      $composableBuilder(column: $table.messageId, builder: (column) => column);

  GeneratedColumn<String> get memberId =>
      $composableBuilder(column: $table.memberId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ReceiptType, String> get receiptType =>
      $composableBuilder(
          column: $table.receiptType, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$GroupReceiptsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GroupReceiptsTable,
    GroupReceiptEntry,
    $$GroupReceiptsTableFilterComposer,
    $$GroupReceiptsTableOrderingComposer,
    $$GroupReceiptsTableAnnotationComposer,
    $$GroupReceiptsTableCreateCompanionBuilder,
    $$GroupReceiptsTableUpdateCompanionBuilder,
    (
      GroupReceiptEntry,
      BaseReferences<_$AppDatabase, $GroupReceiptsTable, GroupReceiptEntry>
    ),
    GroupReceiptEntry,
    PrefetchHooks Function()> {
  $$GroupReceiptsTableTableManager(_$AppDatabase db, $GroupReceiptsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GroupReceiptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GroupReceiptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GroupReceiptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> messageId = const Value.absent(),
            Value<String> memberId = const Value.absent(),
            Value<ReceiptType> receiptType = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              GroupReceiptsCompanion(
            messageId: messageId,
            memberId: memberId,
            receiptType: receiptType,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String messageId,
            required String memberId,
            required ReceiptType receiptType,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              GroupReceiptsCompanion.insert(
            messageId: messageId,
            memberId: memberId,
            receiptType: receiptType,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$GroupReceiptsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GroupReceiptsTable,
    GroupReceiptEntry,
    $$GroupReceiptsTableFilterComposer,
    $$GroupReceiptsTableOrderingComposer,
    $$GroupReceiptsTableAnnotationComposer,
    $$GroupReceiptsTableCreateCompanionBuilder,
    $$GroupReceiptsTableUpdateCompanionBuilder,
    (
      GroupReceiptEntry,
      BaseReferences<_$AppDatabase, $GroupReceiptsTable, GroupReceiptEntry>
    ),
    GroupReceiptEntry,
    PrefetchHooks Function()>;
typedef $$SignalSessionsTableCreateCompanionBuilder = SignalSessionsCompanion
    Function({
  required String address,
  Value<int> deviceId,
  required Uint8List record,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$SignalSessionsTableUpdateCompanionBuilder = SignalSessionsCompanion
    Function({
  Value<String> address,
  Value<int> deviceId,
  Value<Uint8List> record,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$SignalSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SignalSessionsTable> {
  $$SignalSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get address => $composableBuilder(
      column: $table.address, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$SignalSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SignalSessionsTable> {
  $$SignalSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get address => $composableBuilder(
      column: $table.address, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$SignalSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SignalSessionsTable> {
  $$SignalSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<int> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<Uint8List> get record =>
      $composableBuilder(column: $table.record, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SignalSessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SignalSessionsTable,
    SignalSessionEntry,
    $$SignalSessionsTableFilterComposer,
    $$SignalSessionsTableOrderingComposer,
    $$SignalSessionsTableAnnotationComposer,
    $$SignalSessionsTableCreateCompanionBuilder,
    $$SignalSessionsTableUpdateCompanionBuilder,
    (
      SignalSessionEntry,
      BaseReferences<_$AppDatabase, $SignalSessionsTable, SignalSessionEntry>
    ),
    SignalSessionEntry,
    PrefetchHooks Function()> {
  $$SignalSessionsTableTableManager(
      _$AppDatabase db, $SignalSessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SignalSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SignalSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SignalSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> address = const Value.absent(),
            Value<int> deviceId = const Value.absent(),
            Value<Uint8List> record = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SignalSessionsCompanion(
            address: address,
            deviceId: deviceId,
            record: record,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String address,
            Value<int> deviceId = const Value.absent(),
            required Uint8List record,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              SignalSessionsCompanion.insert(
            address: address,
            deviceId: deviceId,
            record: record,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SignalSessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SignalSessionsTable,
    SignalSessionEntry,
    $$SignalSessionsTableFilterComposer,
    $$SignalSessionsTableOrderingComposer,
    $$SignalSessionsTableAnnotationComposer,
    $$SignalSessionsTableCreateCompanionBuilder,
    $$SignalSessionsTableUpdateCompanionBuilder,
    (
      SignalSessionEntry,
      BaseReferences<_$AppDatabase, $SignalSessionsTable, SignalSessionEntry>
    ),
    SignalSessionEntry,
    PrefetchHooks Function()>;
typedef $$SignalPrekeysTableCreateCompanionBuilder = SignalPrekeysCompanion
    Function({
  Value<int> prekeyId,
  required Uint8List record,
  required DateTime createdAt,
});
typedef $$SignalPrekeysTableUpdateCompanionBuilder = SignalPrekeysCompanion
    Function({
  Value<int> prekeyId,
  Value<Uint8List> record,
  Value<DateTime> createdAt,
});

class $$SignalPrekeysTableFilterComposer
    extends Composer<_$AppDatabase, $SignalPrekeysTable> {
  $$SignalPrekeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get prekeyId => $composableBuilder(
      column: $table.prekeyId, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$SignalPrekeysTableOrderingComposer
    extends Composer<_$AppDatabase, $SignalPrekeysTable> {
  $$SignalPrekeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get prekeyId => $composableBuilder(
      column: $table.prekeyId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SignalPrekeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $SignalPrekeysTable> {
  $$SignalPrekeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get prekeyId =>
      $composableBuilder(column: $table.prekeyId, builder: (column) => column);

  GeneratedColumn<Uint8List> get record =>
      $composableBuilder(column: $table.record, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SignalPrekeysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SignalPrekeysTable,
    SignalPrekeyEntry,
    $$SignalPrekeysTableFilterComposer,
    $$SignalPrekeysTableOrderingComposer,
    $$SignalPrekeysTableAnnotationComposer,
    $$SignalPrekeysTableCreateCompanionBuilder,
    $$SignalPrekeysTableUpdateCompanionBuilder,
    (
      SignalPrekeyEntry,
      BaseReferences<_$AppDatabase, $SignalPrekeysTable, SignalPrekeyEntry>
    ),
    SignalPrekeyEntry,
    PrefetchHooks Function()> {
  $$SignalPrekeysTableTableManager(_$AppDatabase db, $SignalPrekeysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SignalPrekeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SignalPrekeysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SignalPrekeysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> prekeyId = const Value.absent(),
            Value<Uint8List> record = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              SignalPrekeysCompanion(
            prekeyId: prekeyId,
            record: record,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> prekeyId = const Value.absent(),
            required Uint8List record,
            required DateTime createdAt,
          }) =>
              SignalPrekeysCompanion.insert(
            prekeyId: prekeyId,
            record: record,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SignalPrekeysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SignalPrekeysTable,
    SignalPrekeyEntry,
    $$SignalPrekeysTableFilterComposer,
    $$SignalPrekeysTableOrderingComposer,
    $$SignalPrekeysTableAnnotationComposer,
    $$SignalPrekeysTableCreateCompanionBuilder,
    $$SignalPrekeysTableUpdateCompanionBuilder,
    (
      SignalPrekeyEntry,
      BaseReferences<_$AppDatabase, $SignalPrekeysTable, SignalPrekeyEntry>
    ),
    SignalPrekeyEntry,
    PrefetchHooks Function()>;
typedef $$SignalSignedPrekeysTableCreateCompanionBuilder
    = SignalSignedPrekeysCompanion Function({
  Value<int> signedPrekeyId,
  required Uint8List record,
  required DateTime createdAt,
});
typedef $$SignalSignedPrekeysTableUpdateCompanionBuilder
    = SignalSignedPrekeysCompanion Function({
  Value<int> signedPrekeyId,
  Value<Uint8List> record,
  Value<DateTime> createdAt,
});

class $$SignalSignedPrekeysTableFilterComposer
    extends Composer<_$AppDatabase, $SignalSignedPrekeysTable> {
  $$SignalSignedPrekeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get signedPrekeyId => $composableBuilder(
      column: $table.signedPrekeyId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$SignalSignedPrekeysTableOrderingComposer
    extends Composer<_$AppDatabase, $SignalSignedPrekeysTable> {
  $$SignalSignedPrekeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get signedPrekeyId => $composableBuilder(
      column: $table.signedPrekeyId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SignalSignedPrekeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $SignalSignedPrekeysTable> {
  $$SignalSignedPrekeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get signedPrekeyId => $composableBuilder(
      column: $table.signedPrekeyId, builder: (column) => column);

  GeneratedColumn<Uint8List> get record =>
      $composableBuilder(column: $table.record, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SignalSignedPrekeysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SignalSignedPrekeysTable,
    SignalSignedPrekeyEntry,
    $$SignalSignedPrekeysTableFilterComposer,
    $$SignalSignedPrekeysTableOrderingComposer,
    $$SignalSignedPrekeysTableAnnotationComposer,
    $$SignalSignedPrekeysTableCreateCompanionBuilder,
    $$SignalSignedPrekeysTableUpdateCompanionBuilder,
    (
      SignalSignedPrekeyEntry,
      BaseReferences<_$AppDatabase, $SignalSignedPrekeysTable,
          SignalSignedPrekeyEntry>
    ),
    SignalSignedPrekeyEntry,
    PrefetchHooks Function()> {
  $$SignalSignedPrekeysTableTableManager(
      _$AppDatabase db, $SignalSignedPrekeysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SignalSignedPrekeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SignalSignedPrekeysTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SignalSignedPrekeysTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> signedPrekeyId = const Value.absent(),
            Value<Uint8List> record = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              SignalSignedPrekeysCompanion(
            signedPrekeyId: signedPrekeyId,
            record: record,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> signedPrekeyId = const Value.absent(),
            required Uint8List record,
            required DateTime createdAt,
          }) =>
              SignalSignedPrekeysCompanion.insert(
            signedPrekeyId: signedPrekeyId,
            record: record,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SignalSignedPrekeysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SignalSignedPrekeysTable,
    SignalSignedPrekeyEntry,
    $$SignalSignedPrekeysTableFilterComposer,
    $$SignalSignedPrekeysTableOrderingComposer,
    $$SignalSignedPrekeysTableAnnotationComposer,
    $$SignalSignedPrekeysTableCreateCompanionBuilder,
    $$SignalSignedPrekeysTableUpdateCompanionBuilder,
    (
      SignalSignedPrekeyEntry,
      BaseReferences<_$AppDatabase, $SignalSignedPrekeysTable,
          SignalSignedPrekeyEntry>
    ),
    SignalSignedPrekeyEntry,
    PrefetchHooks Function()>;
typedef $$SignalSenderKeysTableCreateCompanionBuilder
    = SignalSenderKeysCompanion Function({
  required String groupId,
  required String senderAddress,
  Value<int> deviceId,
  required Uint8List record,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$SignalSenderKeysTableUpdateCompanionBuilder
    = SignalSenderKeysCompanion Function({
  Value<String> groupId,
  Value<String> senderAddress,
  Value<int> deviceId,
  Value<Uint8List> record,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$SignalSenderKeysTableFilterComposer
    extends Composer<_$AppDatabase, $SignalSenderKeysTable> {
  $$SignalSenderKeysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get groupId => $composableBuilder(
      column: $table.groupId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get senderAddress => $composableBuilder(
      column: $table.senderAddress, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$SignalSenderKeysTableOrderingComposer
    extends Composer<_$AppDatabase, $SignalSenderKeysTable> {
  $$SignalSenderKeysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get groupId => $composableBuilder(
      column: $table.groupId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get senderAddress => $composableBuilder(
      column: $table.senderAddress,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get deviceId => $composableBuilder(
      column: $table.deviceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<Uint8List> get record => $composableBuilder(
      column: $table.record, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$SignalSenderKeysTableAnnotationComposer
    extends Composer<_$AppDatabase, $SignalSenderKeysTable> {
  $$SignalSenderKeysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get senderAddress => $composableBuilder(
      column: $table.senderAddress, builder: (column) => column);

  GeneratedColumn<int> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<Uint8List> get record =>
      $composableBuilder(column: $table.record, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SignalSenderKeysTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SignalSenderKeysTable,
    SignalSenderKeyEntry,
    $$SignalSenderKeysTableFilterComposer,
    $$SignalSenderKeysTableOrderingComposer,
    $$SignalSenderKeysTableAnnotationComposer,
    $$SignalSenderKeysTableCreateCompanionBuilder,
    $$SignalSenderKeysTableUpdateCompanionBuilder,
    (
      SignalSenderKeyEntry,
      BaseReferences<_$AppDatabase, $SignalSenderKeysTable,
          SignalSenderKeyEntry>
    ),
    SignalSenderKeyEntry,
    PrefetchHooks Function()> {
  $$SignalSenderKeysTableTableManager(
      _$AppDatabase db, $SignalSenderKeysTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SignalSenderKeysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SignalSenderKeysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SignalSenderKeysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> groupId = const Value.absent(),
            Value<String> senderAddress = const Value.absent(),
            Value<int> deviceId = const Value.absent(),
            Value<Uint8List> record = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SignalSenderKeysCompanion(
            groupId: groupId,
            senderAddress: senderAddress,
            deviceId: deviceId,
            record: record,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String groupId,
            required String senderAddress,
            Value<int> deviceId = const Value.absent(),
            required Uint8List record,
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              SignalSenderKeysCompanion.insert(
            groupId: groupId,
            senderAddress: senderAddress,
            deviceId: deviceId,
            record: record,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SignalSenderKeysTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SignalSenderKeysTable,
    SignalSenderKeyEntry,
    $$SignalSenderKeysTableFilterComposer,
    $$SignalSenderKeysTableOrderingComposer,
    $$SignalSenderKeysTableAnnotationComposer,
    $$SignalSenderKeysTableCreateCompanionBuilder,
    $$SignalSenderKeysTableUpdateCompanionBuilder,
    (
      SignalSenderKeyEntry,
      BaseReferences<_$AppDatabase, $SignalSenderKeysTable,
          SignalSenderKeyEntry>
    ),
    SignalSenderKeyEntry,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db, _db.messages);
  $$ContactsTableTableManager get contacts =>
      $$ContactsTableTableManager(_db, _db.contacts);
  $$GroupsTableTableManager get groups =>
      $$GroupsTableTableManager(_db, _db.groups);
  $$GroupReceiptsTableTableManager get groupReceipts =>
      $$GroupReceiptsTableTableManager(_db, _db.groupReceipts);
  $$SignalSessionsTableTableManager get signalSessions =>
      $$SignalSessionsTableTableManager(_db, _db.signalSessions);
  $$SignalPrekeysTableTableManager get signalPrekeys =>
      $$SignalPrekeysTableTableManager(_db, _db.signalPrekeys);
  $$SignalSignedPrekeysTableTableManager get signalSignedPrekeys =>
      $$SignalSignedPrekeysTableTableManager(_db, _db.signalSignedPrekeys);
  $$SignalSenderKeysTableTableManager get signalSenderKeys =>
      $$SignalSenderKeysTableTableManager(_db, _db.signalSenderKeys);
}

mixin _$MessageDaoMixin on DatabaseAccessor<AppDatabase> {
  $MessagesTable get messages => attachedDatabase.messages;
  MessageDaoManager get managers => MessageDaoManager(this);
}

class MessageDaoManager {
  final _$MessageDaoMixin _db;
  MessageDaoManager(this._db);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db.attachedDatabase, _db.messages);
}

mixin _$OutboxDaoMixin on DatabaseAccessor<AppDatabase> {
  $MessagesTable get messages => attachedDatabase.messages;
  OutboxDaoManager get managers => OutboxDaoManager(this);
}

class OutboxDaoManager {
  final _$OutboxDaoMixin _db;
  OutboxDaoManager(this._db);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db.attachedDatabase, _db.messages);
}

mixin _$ReceiptDaoMixin on DatabaseAccessor<AppDatabase> {
  $GroupReceiptsTable get groupReceipts => attachedDatabase.groupReceipts;
  ReceiptDaoManager get managers => ReceiptDaoManager(this);
}

class ReceiptDaoManager {
  final _$ReceiptDaoMixin _db;
  ReceiptDaoManager(this._db);
  $$GroupReceiptsTableTableManager get groupReceipts =>
      $$GroupReceiptsTableTableManager(_db.attachedDatabase, _db.groupReceipts);
}

mixin _$ContactDaoMixin on DatabaseAccessor<AppDatabase> {
  $ContactsTable get contacts => attachedDatabase.contacts;
  ContactDaoManager get managers => ContactDaoManager(this);
}

class ContactDaoManager {
  final _$ContactDaoMixin _db;
  ContactDaoManager(this._db);
  $$ContactsTableTableManager get contacts =>
      $$ContactsTableTableManager(_db.attachedDatabase, _db.contacts);
}

mixin _$GroupDaoMixin on DatabaseAccessor<AppDatabase> {
  $GroupsTable get groups => attachedDatabase.groups;
  GroupDaoManager get managers => GroupDaoManager(this);
}

class GroupDaoManager {
  final _$GroupDaoMixin _db;
  GroupDaoManager(this._db);
  $$GroupsTableTableManager get groups =>
      $$GroupsTableTableManager(_db.attachedDatabase, _db.groups);
}
