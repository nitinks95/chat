import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/features/contacts/safety_number_helper.dart';

/// Persisted local identity keypair and prekey sequence state.
class LocalIdentityRecord {
  LocalIdentityRecord({
    required this.seed,
    required this.publicKey,
    required this.activeSignedPrekeyId,
    required this.nextOneTimePrekeyId,
    List<int>? signedPrekeyIds,
  }) : signedPrekeyIds = signedPrekeyIds ?? <int>[];

  static const int currentVersion = 1;

  final Uint8List seed;
  final Uint8List publicKey;
  int activeSignedPrekeyId;
  int nextOneTimePrekeyId;
  final List<int> signedPrekeyIds;

  Uint8List toBytes() {
    final jsonMap = <String, dynamic>{
      'v': currentVersion,
      'seed': base64Encode(seed),
      'publicKey': base64Encode(publicKey),
      'activeSignedPrekeyId': activeSignedPrekeyId,
      'nextOneTimePrekeyId': nextOneTimePrekeyId,
      'signedPrekeyIds': signedPrekeyIds,
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(jsonMap)));
  }

  factory LocalIdentityRecord.fromBytes(Uint8List bytes) {
    final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final rawIds = (map['signedPrekeyIds'] as List<dynamic>? ?? const [])
        .map((e) => (e as num).toInt())
        .toList();
    return LocalIdentityRecord(
      seed: Uint8List.fromList(base64Decode(map['seed'] as String)),
      publicKey: Uint8List.fromList(base64Decode(map['publicKey'] as String)),
      activeSignedPrekeyId: (map['activeSignedPrekeyId'] as num).toInt(),
      nextOneTimePrekeyId: (map['nextOneTimePrekeyId'] as num).toInt(),
      signedPrekeyIds: rawIds,
    );
  }
}

/// Persisted X25519 keypair for one-time prekeys or signed prekeys.
class KeyPairRecord {
  KeyPairRecord({
    required this.keyId,
    required this.privateKey,
    required this.publicKey,
    this.signature,
  });

  static const int currentVersion = 1;

  final int keyId;
  final Uint8List privateKey;
  final Uint8List publicKey;
  final Uint8List? signature;

  Uint8List toBytes() {
    final jsonMap = <String, dynamic>{
      'v': currentVersion,
      'keyId': keyId,
      'privateKey': base64Encode(privateKey),
      'publicKey': base64Encode(publicKey),
      if (signature != null) 'signature': base64Encode(signature!),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(jsonMap)));
  }

  factory KeyPairRecord.fromBytes(Uint8List bytes) {
    final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final sig = map['signature'] as String?;
    return KeyPairRecord(
      keyId: (map['keyId'] as num).toInt(),
      privateKey: Uint8List.fromList(base64Decode(map['privateKey'] as String)),
      publicKey: Uint8List.fromList(base64Decode(map['publicKey'] as String)),
      signature: sig != null ? Uint8List.fromList(base64Decode(sig)) : null,
    );
  }
}

/// Metadata attached to outbound prekey messages until the responder replies.
class PendingPrekeyHeader {
  PendingPrekeyHeader({
    required this.ephemeralKey,
    this.oneTimePrekeyId,
  });

  final Uint8List ephemeralKey;
  final int? oneTimePrekeyId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'ephemeralKey': base64Encode(ephemeralKey),
        if (oneTimePrekeyId != null) 'oneTimePrekeyId': oneTimePrekeyId,
      };

  factory PendingPrekeyHeader.fromJson(Map<String, dynamic> map) {
    return PendingPrekeyHeader(
      ephemeralKey:
          Uint8List.fromList(base64Decode(map['ephemeralKey'] as String)),
      oneTimePrekeyId: (map['oneTimePrekeyId'] as num?)?.toInt(),
    );
  }
}

/// Serializable Double Ratchet session state stored via [SessionStore].
class DoubleRatchetSessionRecord {
  DoubleRatchetSessionRecord({
    required this.peerId,
    required this.peerIdentityKey,
    required this.rootKey,
    required this.dhSendPrivateKey,
    required this.dhSendPublicKey,
    this.dhRecvPublicKey,
    this.sendChainKey,
    this.recvChainKey,
    this.sendCount = 0,
    this.recvCount = 0,
    this.previousSendCount = 0,
    this.pendingPrekey,
    this.lastHandshakeEphemeralKey,
    List<Uint8List>? seenHandshakeEphemeralKeys,
    Map<String, Uint8List>? skippedMessageKeys,
  })  : seenHandshakeEphemeralKeys =
            seenHandshakeEphemeralKeys ?? <Uint8List>[],
        skippedMessageKeys = skippedMessageKeys ?? <String, Uint8List>{};

  static const int maxSeenHandshakeEphemeralKeys = 100;
  static const int currentVersion = 1;

  final String peerId;
  Uint8List peerIdentityKey;
  Uint8List rootKey;
  Uint8List dhSendPrivateKey;
  Uint8List dhSendPublicKey;
  Uint8List? dhRecvPublicKey;
  Uint8List? sendChainKey;
  Uint8List? recvChainKey;
  int sendCount;
  int recvCount;
  int previousSendCount;
  PendingPrekeyHeader? pendingPrekey;
  Uint8List? lastHandshakeEphemeralKey;
  final List<Uint8List> seenHandshakeEphemeralKeys;
  final Map<String, Uint8List> skippedMessageKeys;

  bool hasSeenHandshakeEphemeral(List<int> ephemeralKey) {
    for (final seen in seenHandshakeEphemeralKeys) {
      if (CryptoStorageAdapter._bytesEqual(seen, ephemeralKey)) {
        return true;
      }
    }
    return false;
  }

  void recordHandshakeEphemeral(List<int> ephemeralKey) {
    if (hasSeenHandshakeEphemeral(ephemeralKey)) {
      return;
    }
    seenHandshakeEphemeralKeys.add(Uint8List.fromList(ephemeralKey));
    while (seenHandshakeEphemeralKeys.length > maxSeenHandshakeEphemeralKeys) {
      seenHandshakeEphemeralKeys.removeAt(0);
    }
  }

  DoubleRatchetSessionRecord copy() {
    return DoubleRatchetSessionRecord(
      peerId: peerId,
      peerIdentityKey: Uint8List.fromList(peerIdentityKey),
      rootKey: Uint8List.fromList(rootKey),
      dhSendPrivateKey: Uint8List.fromList(dhSendPrivateKey),
      dhSendPublicKey: Uint8List.fromList(dhSendPublicKey),
      dhRecvPublicKey:
          dhRecvPublicKey != null ? Uint8List.fromList(dhRecvPublicKey!) : null,
      sendChainKey:
          sendChainKey != null ? Uint8List.fromList(sendChainKey!) : null,
      recvChainKey:
          recvChainKey != null ? Uint8List.fromList(recvChainKey!) : null,
      sendCount: sendCount,
      recvCount: recvCount,
      previousSendCount: previousSendCount,
      pendingPrekey: pendingPrekey == null
          ? null
          : PendingPrekeyHeader(
              ephemeralKey: Uint8List.fromList(pendingPrekey!.ephemeralKey),
              oneTimePrekeyId: pendingPrekey!.oneTimePrekeyId,
            ),
      lastHandshakeEphemeralKey: lastHandshakeEphemeralKey != null
          ? Uint8List.fromList(lastHandshakeEphemeralKey!)
          : null,
      seenHandshakeEphemeralKeys: seenHandshakeEphemeralKeys
          .map((k) => Uint8List.fromList(k))
          .toList(),
      skippedMessageKeys: <String, Uint8List>{
        for (final entry in skippedMessageKeys.entries)
          entry.key: Uint8List.fromList(entry.value),
      },
    );
  }

  Uint8List toBytes() {
    final jsonMap = <String, dynamic>{
      'v': currentVersion,
      'peerId': peerId,
      'peerIdentityKey': base64Encode(peerIdentityKey),
      'rootKey': base64Encode(rootKey),
      'dhSendPrivateKey': base64Encode(dhSendPrivateKey),
      'dhSendPublicKey': base64Encode(dhSendPublicKey),
      if (dhRecvPublicKey != null)
        'dhRecvPublicKey': base64Encode(dhRecvPublicKey!),
      if (sendChainKey != null) 'sendChainKey': base64Encode(sendChainKey!),
      if (recvChainKey != null) 'recvChainKey': base64Encode(recvChainKey!),
      'sendCount': sendCount,
      'recvCount': recvCount,
      'previousSendCount': previousSendCount,
      if (pendingPrekey != null) 'pendingPrekey': pendingPrekey!.toJson(),
      if (lastHandshakeEphemeralKey != null)
        'lastHandshakeEphemeralKey': base64Encode(lastHandshakeEphemeralKey!),
      'seenHandshakeEphemeralKeys': seenHandshakeEphemeralKeys
          .map(base64Encode)
          .toList(),
      'skippedMessageKeys': <String, String>{
        for (final entry in skippedMessageKeys.entries)
          entry.key: base64Encode(entry.value),
      },
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(jsonMap)));
  }

  factory DoubleRatchetSessionRecord.fromBytes(Uint8List bytes) {
    final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final rawSkipped =
        map['skippedMessageKeys'] as Map<String, dynamic>? ?? const {};
    final skipped = <String, Uint8List>{
      for (final entry in rawSkipped.entries)
        entry.key: Uint8List.fromList(base64Decode(entry.value as String)),
    };
    final rawSeen =
        map['seenHandshakeEphemeralKeys'] as List<dynamic>? ?? const [];
    final seen = rawSeen
        .map((e) => Uint8List.fromList(base64Decode(e as String)))
        .toList();
    final dhr = map['dhRecvPublicKey'] as String?;
    final cks = map['sendChainKey'] as String?;
    final ckr = map['recvChainKey'] as String?;
    final pending = map['pendingPrekey'] as Map<String, dynamic>?;
    final lastHandshake = map['lastHandshakeEphemeralKey'] as String?;

    return DoubleRatchetSessionRecord(
      peerId: map['peerId'] as String,
      peerIdentityKey:
          Uint8List.fromList(base64Decode(map['peerIdentityKey'] as String)),
      rootKey: Uint8List.fromList(base64Decode(map['rootKey'] as String)),
      dhSendPrivateKey:
          Uint8List.fromList(base64Decode(map['dhSendPrivateKey'] as String)),
      dhSendPublicKey:
          Uint8List.fromList(base64Decode(map['dhSendPublicKey'] as String)),
      dhRecvPublicKey:
          dhr != null ? Uint8List.fromList(base64Decode(dhr)) : null,
      sendChainKey: cks != null ? Uint8List.fromList(base64Decode(cks)) : null,
      recvChainKey: ckr != null ? Uint8List.fromList(base64Decode(ckr)) : null,
      sendCount: (map['sendCount'] as num).toInt(),
      recvCount: (map['recvCount'] as num).toInt(),
      previousSendCount: (map['previousSendCount'] as num).toInt(),
      pendingPrekey:
          pending != null ? PendingPrekeyHeader.fromJson(pending) : null,
      lastHandshakeEphemeralKey: lastHandshake != null
          ? Uint8List.fromList(base64Decode(lastHandshake))
          : null,
      seenHandshakeEphemeralKeys: seen,
      skippedMessageKeys: skipped,
    );
  }
}

/// Bridges [AppDatabase] opaque Signal stores and DAOs to [SignalEngine].
class CryptoStorageAdapter {
  CryptoStorageAdapter({
    required SessionStore sessionStore,
    required PreKeyStore preKeyStore,
    required SignedPreKeyStore signedPreKeyStore,
    required SenderKeyStore senderKeyStore,
    ContactDao? contactDao,
  })  : _sessionStore = sessionStore,
        _preKeyStore = preKeyStore,
        _signedPreKeyStore = signedPreKeyStore,
        _senderKeyStore = senderKeyStore,
        _contactDao = contactDao;

  /// Creates an adapter backed directly by [AppDatabase].
  factory CryptoStorageAdapter.fromDatabase(AppDatabase db) {
    return CryptoStorageAdapter(
      sessionStore: db,
      preKeyStore: db,
      signedPreKeyStore: db,
      senderKeyStore: db,
      contactDao: db.contactDao,
    );
  }

  /// Reserved sentinel ID in [SignedPreKeyStore] for local identity state.
  /// Valid Signal signed prekey IDs are strictly positive (>= 1).
  static const int _localIdentityRecordId = -1;

  final SessionStore _sessionStore;
  final PreKeyStore _preKeyStore;
  final SignedPreKeyStore _signedPreKeyStore;
  final SenderKeyStore _senderKeyStore;
  final ContactDao? _contactDao;

  static const int maxSeenHandshakeKeys = 100;
  final List<Uint8List> _seenHandshakeEphemeralKeys = <Uint8List>[];

  bool hasSeenHandshakeEphemeralKey(List<int> ephemeralKey) {
    for (final seen in _seenHandshakeEphemeralKeys) {
      if (_bytesEqual(seen, ephemeralKey)) {
        return true;
      }
    }
    return false;
  }

  void recordHandshakeEphemeralKey(List<int> ephemeralKey) {
    if (hasSeenHandshakeEphemeralKey(ephemeralKey)) {
      return;
    }
    _seenHandshakeEphemeralKeys.add(Uint8List.fromList(ephemeralKey));
    while (_seenHandshakeEphemeralKeys.length > maxSeenHandshakeKeys) {
      _seenHandshakeEphemeralKeys.removeAt(0);
    }
  }

  Future<LocalIdentityRecord?> loadIdentity() async {
    final raw =
        await _signedPreKeyStore.loadSignedPreKey(_localIdentityRecordId);
    if (raw == null) {
      return null;
    }
    return LocalIdentityRecord.fromBytes(raw);
  }

  Future<void> saveIdentity(LocalIdentityRecord record) {
    return _signedPreKeyStore.storeSignedPreKey(
      _localIdentityRecordId,
      record.toBytes(),
    );
  }

  Future<KeyPairRecord?> loadPreKey(int preKeyId) async {
    final raw = await _preKeyStore.loadPreKey(preKeyId);
    if (raw == null) {
      return null;
    }
    return KeyPairRecord.fromBytes(raw);
  }

  Future<void> savePreKey(KeyPairRecord record) {
    return _preKeyStore.storePreKey(record.keyId, record.toBytes());
  }

  Future<bool> containsPreKey(int preKeyId) {
    return _preKeyStore.containsPreKey(preKeyId);
  }

  Future<void> removePreKey(int preKeyId) {
    return _preKeyStore.removePreKey(preKeyId);
  }

  Future<KeyPairRecord?> loadSignedPreKey(int signedPreKeyId) async {
    if (signedPreKeyId <= 0) {
      return null;
    }
    final raw = await _signedPreKeyStore.loadSignedPreKey(signedPreKeyId);
    if (raw == null) {
      return null;
    }
    return KeyPairRecord.fromBytes(raw);
  }

  Future<void> saveSignedPreKey(KeyPairRecord record) {
    if (record.keyId <= 0) {
      throw ArgumentError.value(
        record.keyId,
        'record.keyId',
        'Signed prekey ID must be positive',
      );
    }
    return _signedPreKeyStore.storeSignedPreKey(record.keyId, record.toBytes());
  }

  Future<void> removeSignedPreKey(int signedPreKeyId) {
    if (signedPreKeyId <= 0) {
      return Future<void>.value();
    }
    return _signedPreKeyStore.removeSignedPreKey(signedPreKeyId);
  }

  Future<DoubleRatchetSessionRecord?> loadSession(
    String address, {
    int deviceId = 1,
  }) async {
    final raw = await _sessionStore.loadSession(address, deviceId: deviceId);
    if (raw == null) {
      return null;
    }
    return DoubleRatchetSessionRecord.fromBytes(raw);
  }

  Future<void> saveSession(
    String address,
    DoubleRatchetSessionRecord record, {
    int deviceId = 1,
  }) {
    return _sessionStore.storeSession(
      address,
      record.toBytes(),
      deviceId: deviceId,
    );
  }

  Future<bool> containsSession(String address, {int deviceId = 1}) {
    return _sessionStore.containsSession(address, deviceId: deviceId);
  }

  Future<void> deleteSession(String address, {int deviceId = 1}) {
    return _sessionStore.deleteSession(address, deviceId: deviceId);
  }

  Future<Uint8List?> loadPeerIdentityKey(String userId) async {
    final contact = await _contactDao?.getContactById(userId);
    if (contact?.identityKey != null) {
      return contact!.identityKey;
    }
    final session = await loadSession(userId);
    return session?.peerIdentityKey;
  }

  Future<Map<String, Uint8List>> loadAllPeerIdentityKeys() async {
    final result = <String, Uint8List>{};
    final contactDao = _contactDao;
    if (contactDao == null) {
      return result;
    }
    final contacts = await contactDao.watchContacts().first;
    for (final contact in contacts) {
      if (contact.identityKey != null) {
        result[contact.userId] = Uint8List.fromList(contact.identityKey!);
      }
    }
    return result;
  }

  Future<void> savePeerIdentityKey(String userId, Uint8List identityKey) async {
    final contactDao = _contactDao;
    if (contactDao == null) {
      return;
    }
    final existing = await contactDao.getContactById(userId);
    final now = DateTime.now().toUtc();
    final fingerprint = SafetyNumberHelper.formatFingerprint(identityKey);
    if (existing == null) {
      await contactDao.upsertContact(
        ContactsCompanion.insert(
          userId: userId,
          displayName: userId,
          identityKey: Value(Uint8List.fromList(identityKey)),
          identityKeyFingerprint: Value(fingerprint),
          updatedAt: Value(now),
        ),
      );
      return;
    }

    final existingKey = existing.identityKey;
    if (existingKey == null) {
      await contactDao.upsertContact(
        ContactsCompanion(
          userId: Value(userId),
          displayName: Value(existing.displayName),
          identityKey: Value(Uint8List.fromList(identityKey)),
          identityKeyFingerprint: Value(fingerprint),
          updatedAt: Value(now),
        ),
      );
      return;
    }

    if (!_bytesEqual(existingKey, identityKey)) {
      await contactDao.upsertContact(
        ContactsCompanion(
          userId: Value(userId),
          displayName: Value(existing.displayName),
          identityKey: Value(Uint8List.fromList(identityKey)),
          identityKeyFingerprint: Value(fingerprint),
          verificationStatus: const Value(VerificationStatus.keyChangedAlert),
          updatedAt: Value(now),
        ),
      );
    }
  }

  // --- SenderKeyStore pass-through for GroupCryptoService (Task 8) ---

  Future<Uint8List?> loadSenderKey(
    String groupId,
    String senderAddress, {
    int deviceId = 1,
  }) {
    return _senderKeyStore.loadSenderKey(
      groupId,
      senderAddress,
      deviceId: deviceId,
    );
  }

  Future<void> storeSenderKey(
    String groupId,
    String senderAddress,
    Uint8List record, {
    int deviceId = 1,
  }) {
    return _senderKeyStore.storeSenderKey(
      groupId,
      senderAddress,
      record,
      deviceId: deviceId,
    );
  }

  Future<void> deleteSenderKey(
    String groupId,
    String senderAddress, {
    int deviceId = 1,
  }) {
    return _senderKeyStore.deleteSenderKey(
      groupId,
      senderAddress,
      deviceId: deviceId,
    );
  }

  Future<void> deleteSenderKeysForGroup(String groupId) {
    return _senderKeyStore.deleteSenderKeysForGroup(groupId);
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
