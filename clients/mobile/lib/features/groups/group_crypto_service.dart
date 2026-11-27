import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/crypto_storage_adapter.dart';
import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:cryptography/cryptography.dart';

/// Exception thrown when Sender Key distribution, verification, or decryption fails.
class DecryptionException implements Exception {
  DecryptionException(this.message);

  final String message;

  @override
  String toString() => 'DecryptionException: $message';
}

/// Serializable Signal Sender Key state persisted in [SenderKeyStore].
class SenderKeyRecord {
  SenderKeyRecord({
    required this.groupId,
    required this.senderId,
    required this.iteration,
    required this.chainKey,
    required this.signingPublicKey,
    this.signingPrivateKey,
    Map<int, Uint8List>? skippedMessageKeys,
  }) : skippedMessageKeys = skippedMessageKeys ?? <int, Uint8List>{};

  static const int currentVersion = 1;

  final String groupId;
  final String senderId;
  int iteration;
  Uint8List chainKey;
  Uint8List signingPublicKey;
  Uint8List? signingPrivateKey;
  final Map<int, Uint8List> skippedMessageKeys;

  SenderKeyRecord copy() {
    return SenderKeyRecord(
      groupId: groupId,
      senderId: senderId,
      iteration: iteration,
      chainKey: Uint8List.fromList(chainKey),
      signingPublicKey: Uint8List.fromList(signingPublicKey),
      signingPrivateKey: signingPrivateKey != null
          ? Uint8List.fromList(signingPrivateKey!)
          : null,
      skippedMessageKeys: <int, Uint8List>{
        for (final entry in skippedMessageKeys.entries)
          entry.key: Uint8List.fromList(entry.value),
      },
    );
  }

  Uint8List toBytes() {
    final jsonMap = <String, dynamic>{
      'v': currentVersion,
      'groupId': groupId,
      'senderId': senderId,
      'iteration': iteration,
      'chainKey': base64Encode(chainKey),
      'signingPublicKey': base64Encode(signingPublicKey),
      if (signingPrivateKey != null)
        'signingPrivateKey': base64Encode(signingPrivateKey!),
      'skippedMessageKeys': <String, String>{
        for (final entry in skippedMessageKeys.entries)
          entry.key.toString(): base64Encode(entry.value),
      },
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(jsonMap)));
  }

  factory SenderKeyRecord.fromBytes(Uint8List bytes) {
    final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final rawSkipped =
        map['skippedMessageKeys'] as Map<String, dynamic>? ?? const {};
    final skipped = <int, Uint8List>{};
    for (final entry in rawSkipped.entries) {
      final iter = int.tryParse(entry.key);
      if (iter != null) {
        skipped[iter] = Uint8List.fromList(base64Decode(entry.value as String));
      }
    }
    final priv = map['signingPrivateKey'] as String?;
    return SenderKeyRecord(
      groupId: map['groupId'] as String,
      senderId: map['senderId'] as String,
      iteration: (map['iteration'] as num).toInt(),
      chainKey: Uint8List.fromList(base64Decode(map['chainKey'] as String)),
      signingPublicKey:
          Uint8List.fromList(base64Decode(map['signingPublicKey'] as String)),
      signingPrivateKey:
          priv != null ? Uint8List.fromList(base64Decode(priv)) : null,
      skippedMessageKeys: skipped,
    );
  }
}

/// Callback used to deliver a pairwise 1:1-encrypted SKDM to [recipientId].
typedef SendSkdmCallback = Future<void> Function(
  String recipientId,
  Encrypted1to1Message encryptedSkdm,
);

/// Callback used to transmit an [EncryptedGroupMessage] to [groupId].
typedef SendGroupMessageCallback = Future<void> Function(
  String groupId,
  EncryptedGroupMessage message,
);

/// Signal Sender Key cryptographic engine supporting 1:N symmetric-ratchet group
/// encryption, Ed25519 message signing, out-of-order skipped key caching, and
/// lazy Sender Key rotation on member eviction.
class GroupCryptoService {
  GroupCryptoService({
    required SignalEngine crypto,
    required CryptoStorageAdapter storage,
    GroupDao? groupDao,
    SendSkdmCallback? onSendSkdm,
    SendGroupMessageCallback? onSendGroupMessage,
    int deviceId = 1,
  })  : _crypto = crypto,
        _storage = storage,
        _groupDao = groupDao,
        _onSendSkdm = onSendSkdm,
        _onSendGroupMessage = onSendGroupMessage,
        _deviceId = deviceId;

  /// Creates a [GroupCryptoService] backed by [db]'s [SenderKeyStore] and [GroupDao].
  factory GroupCryptoService.fromDatabase({
    required AppDatabase db,
    required SignalEngine crypto,
    SendSkdmCallback? onSendSkdm,
    SendGroupMessageCallback? onSendGroupMessage,
    int deviceId = 1,
  }) {
    return GroupCryptoService(
      crypto: crypto,
      storage: CryptoStorageAdapter.fromDatabase(db),
      groupDao: db.groupDao,
      onSendSkdm: onSendSkdm,
      onSendGroupMessage: onSendGroupMessage,
      deviceId: deviceId,
    );
  }

  static const int maxSkip = 1000;
  static const int maxSkippedKeysPerSender = 2000;
  static final List<int> _zeroSalt32 = List<int>.filled(32, 0x00);
  static final List<int> _msgKeyInfo =
      utf8.encode('ChatProtocol_SenderKey_Msg_v1');

  final SignalEngine _crypto;
  final CryptoStorageAdapter _storage;
  final GroupDao? _groupDao;
  final SendSkdmCallback? _onSendSkdm;
  final SendGroupMessageCallback? _onSendGroupMessage;
  final int _deviceId;

  final Ed25519 _ed25519 = Ed25519();
  final AesGcm _aesGcm = AesGcm.with256bits();
  final Hmac _hmacSha256 = Hmac.sha256();
  final Hkdf _hkdf32 = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  final Random _random = Random.secure();

  final Map<String, Future<void>> _locks = <String, Future<void>>{};
  final Set<String> _inMemoryStaleGroups = <String>{};
  final Map<String, List<String>> _inMemoryRosters = <String, List<String>>{};

  String get userId => _crypto.userId;

  /// Creates or updates local group membership state in SQLite ([GroupDao]).
  Future<void> createGroup(
    String groupId,
    List<String> memberIds, {
    String? name,
    int epoch = 1,
    List<String>? adminIds,
  }) async {
    if (groupId.trim().isEmpty) {
      throw ArgumentError.value(groupId, 'groupId', 'Cannot be empty');
    }

    final normalizedMembers = _normalizeMembers(memberIds);
    final normalizedAdmins = (adminIds == null || adminIds.isEmpty)
        ? <String>[_crypto.userId]
        : adminIds.where((id) => id.trim().isNotEmpty).toSet().toList();

    final groupDao = _groupDao;
    if (groupDao != null) {
      final existing = await groupDao.getGroupById(groupId);
      final bool preserveStale = existing?.senderKeyStale ?? false;
      final int resolvedEpoch = (existing != null && existing.epoch >= epoch)
          ? existing.epoch
          : epoch;

      if (!preserveStale) {
        _inMemoryStaleGroups.remove(groupId);
      } else {
        _inMemoryStaleGroups.add(groupId);
      }
      _inMemoryRosters[groupId] = List<String>.from(normalizedMembers);

      await groupDao.upsertGroup(
        GroupsCompanion.insert(
          id: groupId,
          name: (name != null && name.trim().isNotEmpty)
              ? name
              : (existing?.name ?? groupId),
          adminIdsJson: jsonEncode(normalizedAdmins),
          memberIdsJson: jsonEncode(normalizedMembers),
          epoch: Value(resolvedEpoch),
          senderKeyStale: Value(preserveStale),
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    } else {
      _inMemoryRosters[groupId] = List<String>.from(normalizedMembers);
      _inMemoryStaleGroups.remove(groupId);
    }
  }

  /// Returns active member IDs for [groupId] from SQLite or in-memory state.
  Future<List<String>> getActiveMembers(String groupId) async {
    final groupDao = _groupDao;
    if (groupDao != null) {
      final entry = await groupDao.getGroupById(groupId);
      if (entry != null) {
        return _decodeStringList(entry.memberIdsJson);
      }
    }
    return List<String>.from(_inMemoryRosters[groupId] ?? const <String>[]);
  }

  /// Marks [groupId]'s outbound Sender Key as stale so the next
  /// [sendGroupMessage] lazily rotates it and distributes new SKDMs.
  Future<void> invalidateSenderKey(String groupId) {
    return _withLock('send:$groupId', () async {
      await _setStale(groupId, true);
    });
  }

  /// Removes [memberId] from [groupId]'s active roster, deletes any cached
  /// receiver Sender Key for [memberId], and marks the local Sender Key stale.
  Future<void> onMemberEvicted(
    String groupId,
    String memberId, {
    int? epoch,
  }) {
    return _withLock('send:$groupId', () async {
      await _storage.deleteSenderKey(groupId, memberId, deviceId: _deviceId);

      final existingInMem = _inMemoryRosters[groupId];
      if (existingInMem != null) {
        existingInMem.removeWhere((id) => id == memberId);
      }

      final groupDao = _groupDao;
      if (groupDao != null) {
        final existing = await groupDao.getGroupById(groupId);
        if (existing != null) {
          if (epoch != null && epoch <= existing.epoch) {
            return;
          }
          final members = _decodeStringList(existing.memberIdsJson)
            ..removeWhere((id) => id == memberId);
          final admins = _decodeStringList(existing.adminIdsJson)
            ..removeWhere((id) => id == memberId);
          final nextEpoch = epoch != null && epoch > existing.epoch
              ? epoch
              : existing.epoch + 1;

          await groupDao.upsertGroup(
            GroupsCompanion(
              id: Value(existing.id),
              name: Value(existing.name),
              adminIdsJson: Value(jsonEncode(admins)),
              memberIdsJson: Value(jsonEncode(members)),
              epoch: Value(nextEpoch),
              senderKeyStale: const Value(true),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
          _inMemoryRosters[groupId] = members;
          _inMemoryStaleGroups.add(groupId);
        }
      }

      _inMemoryStaleGroups.add(groupId);
    });
  }

  /// Returns whether [groupId]'s outbound Sender Key is currently marked stale.
  Future<bool> isSenderKeyStale(String groupId) async {
    final groupDao = _groupDao;
    if (groupDao != null) {
      final existing = await groupDao.getGroupById(groupId);
      if (existing != null) {
        return existing.senderKeyStale;
      }
    }
    return _inMemoryStaleGroups.contains(groupId);
  }

  /// Encrypts [plaintext] for [groupId] using the active Sender Key.
  ///
  /// If no local Sender Key exists or the key is marked stale (e.g., after a
  /// member eviction), lazily creates a brand-new Sender Key, distributes its
  /// [SenderKeyDistributionMessage] via pairwise 1:1 E2EE (`SignalEngine.encrypt1to1`)
  /// strictly to current active members, clears the stale flag, and encrypts.
  Future<EncryptedGroupMessage> sendGroupMessage(
    String groupId,
    String plaintext,
  ) {
    return _withLock('send:$groupId', () async {
      if (groupId.trim().isEmpty) {
        throw ArgumentError.value(groupId, 'groupId', 'Cannot be empty');
      }

      var record = await loadSenderKeyRecord(
        groupId,
        _crypto.userId,
        deviceId: _deviceId,
      );
      final stale = await _isStaleUnlocked(groupId);

      if (record == null || record.signingPrivateKey == null || stale) {
        // Mark stale before distributing so a partial/failed SKDM fan-out
        // guarantees a clean re-rotation on the next send attempt.
        await _setStale(groupId, true);
        final created = await _createFreshSenderKey(groupId);
        record = created.record;
        await _distributeSkdmToRoster(groupId, created.skdm);
        await _storage.storeSenderKey(
          groupId,
          _crypto.userId,
          record.toBytes(),
          deviceId: _deviceId,
        );
        await _setStale(groupId, false);
      }

      final currentIteration = record.iteration;
      final step = await _kdfChain(record.chainKey);

      final clearBytes = Uint8List.fromList(utf8.encode(plaintext));
      final aad = _buildGroupAad(groupId, currentIteration);
      final ciphertext = await _encryptWithMessageKey(
        step.messageKey,
        clearBytes,
        aad,
      );

      final signingKeyPair =
          await _ed25519.newKeyPairFromSeed(record.signingPrivateKey!);
      final signInput = _buildSignaturePayload(
        groupId,
        currentIteration,
        ciphertext,
      );
      final sig = await _ed25519.sign(signInput, keyPair: signingKeyPair);

      record.chainKey = step.nextChainKey;
      record.iteration = currentIteration + 1;
      await _storage.storeSenderKey(
        groupId,
        _crypto.userId,
        record.toBytes(),
        deviceId: _deviceId,
      );

      final groupMsg = EncryptedGroupMessage(
        groupId: groupId,
        iteration: currentIteration,
        ciphertext: ciphertext,
        signature: Uint8List.fromList(sig.bytes),
      );

      if (_onSendGroupMessage != null) {
        await _onSendGroupMessage(groupId, groupMsg);
      }

      return groupMsg;
    });
  }

  /// Decrypts a pairwise 1:1-encapsulated [SenderKeyDistributionMessage] from
  /// [senderId] via [SignalEngine.decrypt1to1] and persists their Sender Key.
  Future<void> decryptAndProcessSenderKeyDistribution(
    String senderId,
    Encrypted1to1Message encryptedSkdm, {
    int deviceId = 1,
  }) async {
    final Uint8List rawSkdm;
    try {
      rawSkdm = await _crypto.decrypt1to1(senderId, encryptedSkdm);
    } on SignalCryptoException catch (err) {
      throw DecryptionException(
        'Failed to decrypt SKDM from $senderId: ${err.message}',
      );
    }

    final SenderKeyDistributionMessage skdm;
    try {
      skdm = SenderKeyDistributionMessage.fromBuffer(rawSkdm);
    } catch (err) {
      throw DecryptionException('Malformed SKDM payload from $senderId: $err');
    }

    await processSenderKeyDistribution(senderId, skdm, deviceId: deviceId);
  }

  /// Stores a validated [SenderKeyDistributionMessage] received from [senderId].
  Future<void> processSenderKeyDistribution(
    String senderId,
    SenderKeyDistributionMessage skdm, {
    int deviceId = 1,
  }) {
    if (senderId.trim().isEmpty) {
      throw DecryptionException('Sender ID cannot be empty');
    }
    if (skdm.groupId.trim().isEmpty) {
      throw DecryptionException('SKDM group_id cannot be empty');
    }
    if (skdm.chainKey.length != 32) {
      throw DecryptionException('SKDM chain_key must be 32 bytes');
    }
    if (skdm.signingKey.length != 32) {
      throw DecryptionException('SKDM signing_key must be 32 bytes');
    }

    return _withLock('recv:${skdm.groupId}:$senderId:$deviceId', () async {
      final record = SenderKeyRecord(
        groupId: skdm.groupId,
        senderId: senderId,
        iteration: skdm.iteration,
        chainKey: Uint8List.fromList(skdm.chainKey),
        signingPublicKey: Uint8List.fromList(skdm.signingKey),
      );
      await _storage.storeSenderKey(
        skdm.groupId,
        senderId,
        record.toBytes(),
        deviceId: deviceId,
      );
    });
  }

  /// Verifies the Ed25519 signature of [message] from [senderId], advances the
  /// stored Sender Key chain, and decrypts the AES-256-GCM ciphertext.
  Future<String> processGroupMessage(
    String groupId,
    String senderId,
    EncryptedGroupMessage message, {
    int deviceId = 1,
  }) {
    return _withLock('recv:$groupId:$senderId:$deviceId', () async {
      if (message.hasGroupId() &&
          message.groupId.isNotEmpty &&
          message.groupId != groupId) {
        throw DecryptionException(
          'Group ID mismatch: expected $groupId, got ${message.groupId}',
        );
      }
      if (message.signature.length != 64) {
        throw DecryptionException('Invalid group message signature length');
      }
      if (message.ciphertext.length < 28) {
        throw DecryptionException('Group ciphertext too short');
      }

      final existing = await loadSenderKeyRecord(
        groupId,
        senderId,
        deviceId: deviceId,
      );
      if (existing == null) {
        throw DecryptionException(
          'No sender key registered for $senderId in group $groupId',
        );
      }

      // Verify Ed25519 signature BEFORE advancing chain state.
      final senderPubKey = SimplePublicKey(
        existing.signingPublicKey,
        type: KeyPairType.ed25519,
      );
      final signInput = _buildSignaturePayload(
        groupId,
        message.iteration,
        message.ciphertext,
      );
      final validSig = await _ed25519.verify(
        signInput,
        signature: Signature(message.signature, publicKey: senderPubKey),
      );
      if (!validSig) {
        throw DecryptionException(
          'Invalid Ed25519 signature for $senderId in group $groupId',
        );
      }

      final working = existing.copy();
      final targetIteration = message.iteration;
      final aad = _buildGroupAad(groupId, targetIteration);

      // 1. Check cached skipped message keys for out-of-order delivery.
      final skippedKey = working.skippedMessageKeys[targetIteration];
      if (skippedKey != null) {
        final clearBytes = await _decryptWithMessageKey(
          skippedKey,
          message.ciphertext,
          aad,
        );
        working.skippedMessageKeys.remove(targetIteration);
        await _storage.storeSenderKey(
          groupId,
          senderId,
          working.toBytes(),
          deviceId: deviceId,
        );
        return _decodeUtf8(clearBytes);
      }

      if (targetIteration < working.iteration) {
        throw DecryptionException(
          'Sender key iteration $targetIteration already consumed for $senderId',
        );
      }

      if (targetIteration > working.iteration + maxSkip) {
        throw DecryptionException(
          'Sender key skip count exceeds limit ($maxSkip)',
        );
      }

      while (working.iteration < targetIteration) {
        final skippedStep = await _kdfChain(working.chainKey);
        working.skippedMessageKeys[working.iteration] = skippedStep.messageKey;
        if (working.skippedMessageKeys.length > maxSkippedKeysPerSender) {
          working.skippedMessageKeys
              .remove(working.skippedMessageKeys.keys.first);
        }
        working.chainKey = skippedStep.nextChainKey;
        working.iteration = working.iteration + 1;
      }

      final currentStep = await _kdfChain(working.chainKey);
      working.chainKey = currentStep.nextChainKey;
      working.iteration = working.iteration + 1;

      final clearBytes = await _decryptWithMessageKey(
        currentStep.messageKey,
        message.ciphertext,
        aad,
      );

      await _storage.storeSenderKey(
        groupId,
        senderId,
        working.toBytes(),
        deviceId: deviceId,
      );

      return _decodeUtf8(clearBytes);
    });
  }

  /// Loads a persisted [SenderKeyRecord] for `(groupId, senderId)` if present.
  Future<SenderKeyRecord?> loadSenderKeyRecord(
    String groupId,
    String senderId, {
    int deviceId = 1,
  }) async {
    final raw = await _storage.loadSenderKey(
      groupId,
      senderId,
      deviceId: deviceId,
    );
    if (raw == null) {
      return null;
    }
    return SenderKeyRecord.fromBytes(raw);
  }

  Future<({SenderKeyRecord record, SenderKeyDistributionMessage skdm})>
      _createFreshSenderKey(String groupId) async {
    final chainKey = Uint8List.fromList(
      List<int>.generate(32, (_) => _random.nextInt(256)),
    );
    final signingPair = await _ed25519.newKeyPair();
    final signingData = await signingPair.extract();
    final signingPub = Uint8List.fromList(signingData.publicKey.bytes);
    final signingPriv = Uint8List.fromList(signingData.bytes);

    final record = SenderKeyRecord(
      groupId: groupId,
      senderId: _crypto.userId,
      iteration: 0,
      chainKey: chainKey,
      signingPublicKey: signingPub,
      signingPrivateKey: signingPriv,
    );

    final skdm = SenderKeyDistributionMessage(
      groupId: groupId,
      iteration: 0,
      chainKey: chainKey,
      signingKey: signingPub,
    );

    return (record: record, skdm: skdm);
  }

  Future<void> _distributeSkdmToRoster(
    String groupId,
    SenderKeyDistributionMessage skdm,
  ) async {
    final onSendSkdm = _onSendSkdm;
    if (onSendSkdm == null) {
      return;
    }

    final skdmBytes = Uint8List.fromList(skdm.writeToBuffer());
    final members = await getActiveMembers(groupId);
    for (final memberId in members) {
      if (memberId == _crypto.userId) {
        continue;
      }
      final encrypted1to1 = await _crypto.encrypt1to1(memberId, skdmBytes);
      await onSendSkdm(memberId, encrypted1to1);
    }
  }

  Future<bool> _isStaleUnlocked(String groupId) async {
    final groupDao = _groupDao;
    if (groupDao != null) {
      final existing = await groupDao.getGroupById(groupId);
      if (existing != null) {
        return existing.senderKeyStale;
      }
    }
    return _inMemoryStaleGroups.contains(groupId);
  }

  Future<void> _setStale(String groupId, bool stale) async {
    if (stale) {
      _inMemoryStaleGroups.add(groupId);
    } else {
      _inMemoryStaleGroups.remove(groupId);
    }
    final groupDao = _groupDao;
    if (groupDao != null) {
      await groupDao.setSenderKeyStale(groupId, stale);
    }
  }

  Future<({Uint8List nextChainKey, Uint8List messageKey})> _kdfChain(
    Uint8List chainKey,
  ) async {
    final key = SecretKey(chainKey);
    final mkMac = await _hmacSha256.calculateMac(
      const <int>[0x01],
      secretKey: key,
    );
    final nextCkMac = await _hmacSha256.calculateMac(
      const <int>[0x02],
      secretKey: key,
    );
    return (
      nextChainKey: Uint8List.fromList(nextCkMac.bytes),
      messageKey: Uint8List.fromList(mkMac.bytes),
    );
  }

  Future<Uint8List> _encryptWithMessageKey(
    Uint8List messageKey,
    Uint8List plaintext,
    Uint8List aad,
  ) async {
    final aeadKey = await _deriveAeadKey(messageKey);
    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: aeadKey,
      aad: aad,
    );
    return box.concatenation();
  }

  Future<Uint8List> _decryptWithMessageKey(
    Uint8List messageKey,
    List<int> payload,
    Uint8List aad,
  ) async {
    try {
      final aeadKey = await _deriveAeadKey(messageKey);
      final box = SecretBox.fromConcatenation(
        payload,
        nonceLength: _aesGcm.nonceLength,
        macLength: _aesGcm.macAlgorithm.macLength,
      );
      final clear = await _aesGcm.decrypt(
        box,
        secretKey: aeadKey,
        aad: aad,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw DecryptionException('Group message authentication failed');
    } on ArgumentError catch (err) {
      throw DecryptionException('Malformed group ciphertext: ${err.message}');
    }
  }

  Future<SecretKey> _deriveAeadKey(Uint8List messageKey) async {
    final derived = await _hkdf32.deriveKey(
      secretKey: SecretKey(messageKey),
      nonce: _zeroSalt32,
      info: _msgKeyInfo,
    );
    return SecretKey(derived.bytes);
  }

  static Uint8List _buildGroupAad(String groupId, int iteration) {
    final groupBytes = utf8.encode(groupId);
    final out = Uint8List(groupBytes.length + 4);
    out.setAll(0, groupBytes);
    ByteData.sublistView(out, groupBytes.length)
        .setUint32(0, iteration, Endian.big);
    return out;
  }

  static Uint8List _buildSignaturePayload(
    String groupId,
    int iteration,
    List<int> ciphertext,
  ) {
    final groupBytes = utf8.encode(groupId);
    final builder = BytesBuilder(copy: false)
      ..add(groupBytes)
      ..addByte((iteration >> 24) & 0xFF)
      ..addByte((iteration >> 16) & 0xFF)
      ..addByte((iteration >> 8) & 0xFF)
      ..addByte(iteration & 0xFF)
      ..add(ciphertext);
    return builder.toBytes();
  }

  static String _decodeUtf8(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException catch (err) {
      throw DecryptionException('Invalid UTF-8 group plaintext: ${err.message}');
    }
  }

  List<String> _normalizeMembers(List<String> memberIds) {
    final seen = <String>{};
    final out = <String>[];
    if (_crypto.userId.isNotEmpty) {
      seen.add(_crypto.userId);
      out.add(_crypto.userId);
    }
    for (final raw in memberIds) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        out.add(trimmed);
      }
    }
    return out;
  }

  static List<String> _decodeStringList(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List) {
      return <String>[];
    }
    return decoded.map((e) => e.toString()).toList();
  }

  Future<T> _withLock<T>(String key, Future<T> Function() action) {
    final prev = _locks[key] ?? Future<void>.value();
    final completer = Completer<void>();
    final next = prev.whenComplete(() {}).then((_) => completer.future);
    _locks[key] = next;

    return prev.whenComplete(() {}).then((_) async {
      try {
        return await action();
      } finally {
        completer.complete();
        if (identical(_locks[key], next)) {
          _locks.remove(key);
        }
      }
    });
  }
}
