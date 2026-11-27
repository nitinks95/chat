// This is a generated file - do not edit.
//
// Generated from chat_protocol.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:fixnum/fixnum.dart' as $fixnum;
import 'package:protobuf/protobuf.dart' as $pb;

import 'chat_protocol.pbenum.dart';

export 'package:protobuf/protobuf.dart' show GeneratedMessageGenericExtensions;

export 'chat_protocol.pbenum.dart';

enum Envelope_Payload {
  encrypted1to1,
  senderKeyDistribution,
  encryptedGroup,
  receipt,
  prekeyBundle,
  notSet
}

/// Top-level WebSocket frame envelope routed blindly by the untrusted backend.
class Envelope extends $pb.GeneratedMessage {
  factory Envelope({
    $core.String? messageId,
    $core.String? sourceDeviceId,
    $core.String? destinationId,
    $fixnum.Int64? timestampMs,
    Encrypted1to1Message? encrypted1to1,
    SenderKeyDistributionMessage? senderKeyDistribution,
    EncryptedGroupMessage? encryptedGroup,
    ReceiptMessage? receipt,
    PrekeyBundle? prekeyBundle,
  }) {
    final result = Envelope._();
    if (messageId != null) result.messageId = messageId;
    if (sourceDeviceId != null) result.sourceDeviceId = sourceDeviceId;
    if (destinationId != null) result.destinationId = destinationId;
    if (timestampMs != null) result.timestampMs = timestampMs;
    if (encrypted1to1 != null) result.encrypted1to1 = encrypted1to1;
    if (senderKeyDistribution != null)
      result.senderKeyDistribution = senderKeyDistribution;
    if (encryptedGroup != null) result.encryptedGroup = encryptedGroup;
    if (receipt != null) result.receipt = receipt;
    if (prekeyBundle != null) result.prekeyBundle = prekeyBundle;
    return result;
  }

  Envelope._();

  factory Envelope.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Envelope()..mergeFromBuffer(data, registry);
  factory Envelope.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Envelope()..mergeFromJson(json, registry);

  static const $core.Map<$core.int, Envelope_Payload> _Envelope_PayloadByTag = {
    10: Envelope_Payload.encrypted1to1,
    11: Envelope_Payload.senderKeyDistribution,
    12: Envelope_Payload.encryptedGroup,
    13: Envelope_Payload.receipt,
    14: Envelope_Payload.prekeyBundle,
    0: Envelope_Payload.notSet
  };
  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Envelope',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: Envelope.$_createMessage)
    ..oo(0, [10, 11, 12, 13, 14])
    ..aOS(1, _omitFieldNames ? '' : 'messageId')
    ..aOS(2, _omitFieldNames ? '' : 'sourceDeviceId')
    ..aOS(3, _omitFieldNames ? '' : 'destinationId')
    ..aInt64(4, _omitFieldNames ? '' : 'timestampMs')
    ..aOM<Encrypted1to1Message>(10, _omitFieldNames ? '' : 'encrypted1to1',
        protoName: 'encrypted_1to1',
        subBuilder: Encrypted1to1Message.$_createMessage)
    ..aOM<SenderKeyDistributionMessage>(
        11, _omitFieldNames ? '' : 'senderKeyDistribution',
        subBuilder: SenderKeyDistributionMessage.$_createMessage)
    ..aOM<EncryptedGroupMessage>(12, _omitFieldNames ? '' : 'encryptedGroup',
        subBuilder: EncryptedGroupMessage.$_createMessage)
    ..aOM<ReceiptMessage>(13, _omitFieldNames ? '' : 'receipt',
        subBuilder: ReceiptMessage.$_createMessage)
    ..aOM<PrekeyBundle>(14, _omitFieldNames ? '' : 'prekeyBundle',
        subBuilder: PrekeyBundle.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Envelope clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Envelope copyWith(void Function(Envelope) updates) =>
      super.copyWith((message) => updates(message as Envelope)) as Envelope;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use Envelope() / Envelope.new instead')
  static Envelope create() => Envelope._();
  static $pb.GeneratedMessage $_createMessage() => Envelope._();
  @$core.override
  Envelope createEmptyInstance() => Envelope._();
  @$core.pragma('dart2js:noInline')
  static Envelope getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Envelope>(Envelope.$_createMessage);
  static Envelope? _defaultInstance;

  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  Envelope_Payload whichPayload() => _Envelope_PayloadByTag[$_whichOneof(0)]!;
  @$pb.TagNumber(10)
  @$pb.TagNumber(11)
  @$pb.TagNumber(12)
  @$pb.TagNumber(13)
  @$pb.TagNumber(14)
  void clearPayload() => $_clearField($_whichOneof(0));

  @$pb.TagNumber(1)
  $core.String get messageId => $_getSZ(0);
  @$pb.TagNumber(1)
  set messageId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMessageId() => $_has(0);
  @$pb.TagNumber(1)
  void clearMessageId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get sourceDeviceId => $_getSZ(1);
  @$pb.TagNumber(2)
  set sourceDeviceId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSourceDeviceId() => $_has(1);
  @$pb.TagNumber(2)
  void clearSourceDeviceId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.String get destinationId => $_getSZ(2);
  @$pb.TagNumber(3)
  set destinationId($core.String value) => $_setString(2, value);
  @$pb.TagNumber(3)
  $core.bool hasDestinationId() => $_has(2);
  @$pb.TagNumber(3)
  void clearDestinationId() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get timestampMs => $_getI64(3);
  @$pb.TagNumber(4)
  set timestampMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTimestampMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearTimestampMs() => $_clearField(4);

  @$pb.TagNumber(10)
  Encrypted1to1Message get encrypted1to1 => $_getN(4);
  @$pb.TagNumber(10)
  set encrypted1to1(Encrypted1to1Message value) => $_setField(10, value);
  @$pb.TagNumber(10)
  $core.bool hasEncrypted1to1() => $_has(4);
  @$pb.TagNumber(10)
  void clearEncrypted1to1() => $_clearField(10);
  @$pb.TagNumber(10)
  Encrypted1to1Message ensureEncrypted1to1() => $_ensure(4);

  @$pb.TagNumber(11)
  SenderKeyDistributionMessage get senderKeyDistribution => $_getN(5);
  @$pb.TagNumber(11)
  set senderKeyDistribution(SenderKeyDistributionMessage value) =>
      $_setField(11, value);
  @$pb.TagNumber(11)
  $core.bool hasSenderKeyDistribution() => $_has(5);
  @$pb.TagNumber(11)
  void clearSenderKeyDistribution() => $_clearField(11);
  @$pb.TagNumber(11)
  SenderKeyDistributionMessage ensureSenderKeyDistribution() => $_ensure(5);

  @$pb.TagNumber(12)
  EncryptedGroupMessage get encryptedGroup => $_getN(6);
  @$pb.TagNumber(12)
  set encryptedGroup(EncryptedGroupMessage value) => $_setField(12, value);
  @$pb.TagNumber(12)
  $core.bool hasEncryptedGroup() => $_has(6);
  @$pb.TagNumber(12)
  void clearEncryptedGroup() => $_clearField(12);
  @$pb.TagNumber(12)
  EncryptedGroupMessage ensureEncryptedGroup() => $_ensure(6);

  @$pb.TagNumber(13)
  ReceiptMessage get receipt => $_getN(7);
  @$pb.TagNumber(13)
  set receipt(ReceiptMessage value) => $_setField(13, value);
  @$pb.TagNumber(13)
  $core.bool hasReceipt() => $_has(7);
  @$pb.TagNumber(13)
  void clearReceipt() => $_clearField(13);
  @$pb.TagNumber(13)
  ReceiptMessage ensureReceipt() => $_ensure(7);

  @$pb.TagNumber(14)
  PrekeyBundle get prekeyBundle => $_getN(8);
  @$pb.TagNumber(14)
  set prekeyBundle(PrekeyBundle value) => $_setField(14, value);
  @$pb.TagNumber(14)
  $core.bool hasPrekeyBundle() => $_has(8);
  @$pb.TagNumber(14)
  void clearPrekeyBundle() => $_clearField(14);
  @$pb.TagNumber(14)
  PrekeyBundle ensurePrekeyBundle() => $_ensure(8);
}

class PrekeyBundle_OneTimePrekey extends $pb.GeneratedMessage {
  factory PrekeyBundle_OneTimePrekey({
    $core.int? keyId,
    $core.List<$core.int>? publicKey,
  }) {
    final result = PrekeyBundle_OneTimePrekey._();
    if (keyId != null) result.keyId = keyId;
    if (publicKey != null) result.publicKey = publicKey;
    return result;
  }

  PrekeyBundle_OneTimePrekey._();

  factory PrekeyBundle_OneTimePrekey.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PrekeyBundle_OneTimePrekey()..mergeFromBuffer(data, registry);
  factory PrekeyBundle_OneTimePrekey.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PrekeyBundle_OneTimePrekey()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PrekeyBundle.OneTimePrekey',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: PrekeyBundle_OneTimePrekey.$_createMessage)
    ..aI(1, _omitFieldNames ? '' : 'keyId', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'publicKey', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PrekeyBundle_OneTimePrekey clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PrekeyBundle_OneTimePrekey copyWith(
          void Function(PrekeyBundle_OneTimePrekey) updates) =>
      super.copyWith(
              (message) => updates(message as PrekeyBundle_OneTimePrekey))
          as PrekeyBundle_OneTimePrekey;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use PrekeyBundle_OneTimePrekey() / PrekeyBundle_OneTimePrekey.new instead')
  static PrekeyBundle_OneTimePrekey create() => PrekeyBundle_OneTimePrekey._();
  static $pb.GeneratedMessage $_createMessage() =>
      PrekeyBundle_OneTimePrekey._();
  @$core.override
  PrekeyBundle_OneTimePrekey createEmptyInstance() =>
      PrekeyBundle_OneTimePrekey._();
  @$core.pragma('dart2js:noInline')
  static PrekeyBundle_OneTimePrekey getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<PrekeyBundle_OneTimePrekey>(
          PrekeyBundle_OneTimePrekey.$_createMessage);
  static PrekeyBundle_OneTimePrekey? _defaultInstance;

  @$pb.TagNumber(1)
  $core.int get keyId => $_getIZ(0);
  @$pb.TagNumber(1)
  set keyId($core.int value) => $_setUnsignedInt32(0, value);
  @$pb.TagNumber(1)
  $core.bool hasKeyId() => $_has(0);
  @$pb.TagNumber(1)
  void clearKeyId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get publicKey => $_getN(1);
  @$pb.TagNumber(2)
  set publicKey($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasPublicKey() => $_has(1);
  @$pb.TagNumber(2)
  void clearPublicKey() => $_clearField(2);
}

/// Public prekey bundle uploaded by clients for X3DH session establishment.
class PrekeyBundle extends $pb.GeneratedMessage {
  factory PrekeyBundle({
    $core.List<$core.int>? identityKey,
    $core.List<$core.int>? signedPrekey,
    $core.List<$core.int>? signedPrekeySig,
    $core.Iterable<PrekeyBundle_OneTimePrekey>? oneTimePrekeys,
  }) {
    final result = PrekeyBundle._();
    if (identityKey != null) result.identityKey = identityKey;
    if (signedPrekey != null) result.signedPrekey = signedPrekey;
    if (signedPrekeySig != null) result.signedPrekeySig = signedPrekeySig;
    if (oneTimePrekeys != null) result.oneTimePrekeys.addAll(oneTimePrekeys);
    return result;
  }

  PrekeyBundle._();

  factory PrekeyBundle.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PrekeyBundle()..mergeFromBuffer(data, registry);
  factory PrekeyBundle.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      PrekeyBundle()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'PrekeyBundle',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: PrekeyBundle.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'identityKey', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        2, _omitFieldNames ? '' : 'signedPrekey', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'signedPrekeySig', $pb.PbFieldType.OY)
    ..pPM<PrekeyBundle_OneTimePrekey>(
        4, _omitFieldNames ? '' : 'oneTimePrekeys',
        subBuilder: PrekeyBundle_OneTimePrekey.$_createMessage)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PrekeyBundle clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  PrekeyBundle copyWith(void Function(PrekeyBundle) updates) =>
      super.copyWith((message) => updates(message as PrekeyBundle))
          as PrekeyBundle;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use PrekeyBundle() / PrekeyBundle.new instead')
  static PrekeyBundle create() => PrekeyBundle._();
  static $pb.GeneratedMessage $_createMessage() => PrekeyBundle._();
  @$core.override
  PrekeyBundle createEmptyInstance() => PrekeyBundle._();
  @$core.pragma('dart2js:noInline')
  static PrekeyBundle getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<PrekeyBundle>(
          PrekeyBundle.$_createMessage);
  static PrekeyBundle? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get identityKey => $_getN(0);
  @$pb.TagNumber(1)
  set identityKey($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasIdentityKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearIdentityKey() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.List<$core.int> get signedPrekey => $_getN(1);
  @$pb.TagNumber(2)
  set signedPrekey($core.List<$core.int> value) => $_setBytes(1, value);
  @$pb.TagNumber(2)
  $core.bool hasSignedPrekey() => $_has(1);
  @$pb.TagNumber(2)
  void clearSignedPrekey() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get signedPrekeySig => $_getN(2);
  @$pb.TagNumber(3)
  set signedPrekeySig($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasSignedPrekeySig() => $_has(2);
  @$pb.TagNumber(3)
  void clearSignedPrekeySig() => $_clearField(3);

  @$pb.TagNumber(4)
  $pb.PbList<PrekeyBundle_OneTimePrekey> get oneTimePrekeys => $_getList(3);
}

/// 1:1 X3DH + Double Ratchet encrypted message payload.
class Encrypted1to1Message extends $pb.GeneratedMessage {
  factory Encrypted1to1Message({
    $core.List<$core.int>? identityKey,
    $core.int? oneTimePrekeyId,
    $core.List<$core.int>? ephemeralKey,
    $core.int? counter,
    $core.int? previousCounter,
    $core.List<$core.int>? ciphertext,
  }) {
    final result = Encrypted1to1Message._();
    if (identityKey != null) result.identityKey = identityKey;
    if (oneTimePrekeyId != null) result.oneTimePrekeyId = oneTimePrekeyId;
    if (ephemeralKey != null) result.ephemeralKey = ephemeralKey;
    if (counter != null) result.counter = counter;
    if (previousCounter != null) result.previousCounter = previousCounter;
    if (ciphertext != null) result.ciphertext = ciphertext;
    return result;
  }

  Encrypted1to1Message._();

  factory Encrypted1to1Message.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Encrypted1to1Message()..mergeFromBuffer(data, registry);
  factory Encrypted1to1Message.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      Encrypted1to1Message()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'Encrypted1to1Message',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: Encrypted1to1Message.$_createMessage)
    ..a<$core.List<$core.int>>(
        1, _omitFieldNames ? '' : 'identityKey', $pb.PbFieldType.OY)
    ..aI(2, _omitFieldNames ? '' : 'oneTimePrekeyId',
        fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'ephemeralKey', $pb.PbFieldType.OY)
    ..aI(4, _omitFieldNames ? '' : 'counter', fieldType: $pb.PbFieldType.OU3)
    ..aI(5, _omitFieldNames ? '' : 'previousCounter',
        fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        6, _omitFieldNames ? '' : 'ciphertext', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Encrypted1to1Message clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  Encrypted1to1Message copyWith(void Function(Encrypted1to1Message) updates) =>
      super.copyWith((message) => updates(message as Encrypted1to1Message))
          as Encrypted1to1Message;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use Encrypted1to1Message() / Encrypted1to1Message.new instead')
  static Encrypted1to1Message create() => Encrypted1to1Message._();
  static $pb.GeneratedMessage $_createMessage() => Encrypted1to1Message._();
  @$core.override
  Encrypted1to1Message createEmptyInstance() => Encrypted1to1Message._();
  @$core.pragma('dart2js:noInline')
  static Encrypted1to1Message getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<Encrypted1to1Message>(
          Encrypted1to1Message.$_createMessage);
  static Encrypted1to1Message? _defaultInstance;

  @$pb.TagNumber(1)
  $core.List<$core.int> get identityKey => $_getN(0);
  @$pb.TagNumber(1)
  set identityKey($core.List<$core.int> value) => $_setBytes(0, value);
  @$pb.TagNumber(1)
  $core.bool hasIdentityKey() => $_has(0);
  @$pb.TagNumber(1)
  void clearIdentityKey() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get oneTimePrekeyId => $_getIZ(1);
  @$pb.TagNumber(2)
  set oneTimePrekeyId($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasOneTimePrekeyId() => $_has(1);
  @$pb.TagNumber(2)
  void clearOneTimePrekeyId() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get ephemeralKey => $_getN(2);
  @$pb.TagNumber(3)
  set ephemeralKey($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasEphemeralKey() => $_has(2);
  @$pb.TagNumber(3)
  void clearEphemeralKey() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.int get counter => $_getIZ(3);
  @$pb.TagNumber(4)
  set counter($core.int value) => $_setUnsignedInt32(3, value);
  @$pb.TagNumber(4)
  $core.bool hasCounter() => $_has(3);
  @$pb.TagNumber(4)
  void clearCounter() => $_clearField(4);

  @$pb.TagNumber(5)
  $core.int get previousCounter => $_getIZ(4);
  @$pb.TagNumber(5)
  set previousCounter($core.int value) => $_setUnsignedInt32(4, value);
  @$pb.TagNumber(5)
  $core.bool hasPreviousCounter() => $_has(4);
  @$pb.TagNumber(5)
  void clearPreviousCounter() => $_clearField(5);

  @$pb.TagNumber(6)
  $core.List<$core.int> get ciphertext => $_getN(5);
  @$pb.TagNumber(6)
  set ciphertext($core.List<$core.int> value) => $_setBytes(5, value);
  @$pb.TagNumber(6)
  $core.bool hasCiphertext() => $_has(5);
  @$pb.TagNumber(6)
  void clearCiphertext() => $_clearField(6);
}

/// Sender Key distribution payload sent over pairwise 1:1 E2EE channels.
class SenderKeyDistributionMessage extends $pb.GeneratedMessage {
  factory SenderKeyDistributionMessage({
    $core.String? groupId,
    $core.int? iteration,
    $core.List<$core.int>? chainKey,
    $core.List<$core.int>? signingKey,
  }) {
    final result = SenderKeyDistributionMessage._();
    if (groupId != null) result.groupId = groupId;
    if (iteration != null) result.iteration = iteration;
    if (chainKey != null) result.chainKey = chainKey;
    if (signingKey != null) result.signingKey = signingKey;
    return result;
  }

  SenderKeyDistributionMessage._();

  factory SenderKeyDistributionMessage.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SenderKeyDistributionMessage()..mergeFromBuffer(data, registry);
  factory SenderKeyDistributionMessage.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      SenderKeyDistributionMessage()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'SenderKeyDistributionMessage',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: SenderKeyDistributionMessage.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'groupId')
    ..aI(2, _omitFieldNames ? '' : 'iteration', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'chainKey', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'signingKey', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SenderKeyDistributionMessage clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  SenderKeyDistributionMessage copyWith(
          void Function(SenderKeyDistributionMessage) updates) =>
      super.copyWith(
              (message) => updates(message as SenderKeyDistributionMessage))
          as SenderKeyDistributionMessage;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use SenderKeyDistributionMessage() / SenderKeyDistributionMessage.new instead')
  static SenderKeyDistributionMessage create() =>
      SenderKeyDistributionMessage._();
  static $pb.GeneratedMessage $_createMessage() =>
      SenderKeyDistributionMessage._();
  @$core.override
  SenderKeyDistributionMessage createEmptyInstance() =>
      SenderKeyDistributionMessage._();
  @$core.pragma('dart2js:noInline')
  static SenderKeyDistributionMessage getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<SenderKeyDistributionMessage>(
          SenderKeyDistributionMessage.$_createMessage);
  static SenderKeyDistributionMessage? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get groupId => $_getSZ(0);
  @$pb.TagNumber(1)
  set groupId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasGroupId() => $_has(0);
  @$pb.TagNumber(1)
  void clearGroupId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get iteration => $_getIZ(1);
  @$pb.TagNumber(2)
  set iteration($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasIteration() => $_has(1);
  @$pb.TagNumber(2)
  void clearIteration() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get chainKey => $_getN(2);
  @$pb.TagNumber(3)
  set chainKey($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasChainKey() => $_has(2);
  @$pb.TagNumber(3)
  void clearChainKey() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.List<$core.int> get signingKey => $_getN(3);
  @$pb.TagNumber(4)
  set signingKey($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSigningKey() => $_has(3);
  @$pb.TagNumber(4)
  void clearSigningKey() => $_clearField(4);
}

/// Group message encrypted once with the sender's Sender Key and signed.
class EncryptedGroupMessage extends $pb.GeneratedMessage {
  factory EncryptedGroupMessage({
    $core.String? groupId,
    $core.int? iteration,
    $core.List<$core.int>? ciphertext,
    $core.List<$core.int>? signature,
  }) {
    final result = EncryptedGroupMessage._();
    if (groupId != null) result.groupId = groupId;
    if (iteration != null) result.iteration = iteration;
    if (ciphertext != null) result.ciphertext = ciphertext;
    if (signature != null) result.signature = signature;
    return result;
  }

  EncryptedGroupMessage._();

  factory EncryptedGroupMessage.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      EncryptedGroupMessage()..mergeFromBuffer(data, registry);
  factory EncryptedGroupMessage.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      EncryptedGroupMessage()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'EncryptedGroupMessage',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: EncryptedGroupMessage.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'groupId')
    ..aI(2, _omitFieldNames ? '' : 'iteration', fieldType: $pb.PbFieldType.OU3)
    ..a<$core.List<$core.int>>(
        3, _omitFieldNames ? '' : 'ciphertext', $pb.PbFieldType.OY)
    ..a<$core.List<$core.int>>(
        4, _omitFieldNames ? '' : 'signature', $pb.PbFieldType.OY)
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EncryptedGroupMessage clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  EncryptedGroupMessage copyWith(
          void Function(EncryptedGroupMessage) updates) =>
      super.copyWith((message) => updates(message as EncryptedGroupMessage))
          as EncryptedGroupMessage;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated(
      'Use EncryptedGroupMessage() / EncryptedGroupMessage.new instead')
  static EncryptedGroupMessage create() => EncryptedGroupMessage._();
  static $pb.GeneratedMessage $_createMessage() => EncryptedGroupMessage._();
  @$core.override
  EncryptedGroupMessage createEmptyInstance() => EncryptedGroupMessage._();
  @$core.pragma('dart2js:noInline')
  static EncryptedGroupMessage getDefault() => _defaultInstance ??=
      $pb.GeneratedMessage.$_defaultFor<EncryptedGroupMessage>(
          EncryptedGroupMessage.$_createMessage);
  static EncryptedGroupMessage? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get groupId => $_getSZ(0);
  @$pb.TagNumber(1)
  set groupId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasGroupId() => $_has(0);
  @$pb.TagNumber(1)
  void clearGroupId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.int get iteration => $_getIZ(1);
  @$pb.TagNumber(2)
  set iteration($core.int value) => $_setUnsignedInt32(1, value);
  @$pb.TagNumber(2)
  $core.bool hasIteration() => $_has(1);
  @$pb.TagNumber(2)
  void clearIteration() => $_clearField(2);

  @$pb.TagNumber(3)
  $core.List<$core.int> get ciphertext => $_getN(2);
  @$pb.TagNumber(3)
  set ciphertext($core.List<$core.int> value) => $_setBytes(2, value);
  @$pb.TagNumber(3)
  $core.bool hasCiphertext() => $_has(2);
  @$pb.TagNumber(3)
  void clearCiphertext() => $_clearField(3);

  @$pb.TagNumber(4)
  $core.List<$core.int> get signature => $_getN(3);
  @$pb.TagNumber(4)
  set signature($core.List<$core.int> value) => $_setBytes(3, value);
  @$pb.TagNumber(4)
  $core.bool hasSignature() => $_has(3);
  @$pb.TagNumber(4)
  void clearSignature() => $_clearField(4);
}

/// Acknowledgement stanza for message delivery and read state transitions.
class ReceiptMessage extends $pb.GeneratedMessage {
  factory ReceiptMessage({
    $core.String? messageId,
    $core.String? recipientDeviceId,
    ReceiptType? eventType,
    $fixnum.Int64? timestampMs,
  }) {
    final result = ReceiptMessage._();
    if (messageId != null) result.messageId = messageId;
    if (recipientDeviceId != null) result.recipientDeviceId = recipientDeviceId;
    if (eventType != null) result.eventType = eventType;
    if (timestampMs != null) result.timestampMs = timestampMs;
    return result;
  }

  ReceiptMessage._();

  factory ReceiptMessage.fromBuffer($core.List<$core.int> data,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ReceiptMessage()..mergeFromBuffer(data, registry);
  factory ReceiptMessage.fromJson($core.String json,
          [$pb.ExtensionRegistry registry = $pb.ExtensionRegistry.EMPTY]) =>
      ReceiptMessage()..mergeFromJson(json, registry);

  static final $pb.BuilderInfo _i = $pb.BuilderInfo(
      _omitMessageNames ? '' : 'ReceiptMessage',
      package:
          const $pb.PackageName(_omitMessageNames ? '' : 'chat.protocol.v1'),
      createEmptyInstance: ReceiptMessage.$_createMessage)
    ..aOS(1, _omitFieldNames ? '' : 'messageId')
    ..aOS(2, _omitFieldNames ? '' : 'recipientDeviceId')
    ..aE<ReceiptType>(3, _omitFieldNames ? '' : 'eventType',
        enumValues: ReceiptType.values)
    ..aInt64(4, _omitFieldNames ? '' : 'timestampMs')
    ..hasRequiredFields = false;

  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReceiptMessage clone() => deepCopy();
  @$core.Deprecated('See https://github.com/google/protobuf.dart/issues/998.')
  ReceiptMessage copyWith(void Function(ReceiptMessage) updates) =>
      super.copyWith((message) => updates(message as ReceiptMessage))
          as ReceiptMessage;

  @$core.override
  $pb.BuilderInfo get info_ => _i;

  @$core.pragma('dart2js:noInline')
  @$core.Deprecated('Use ReceiptMessage() / ReceiptMessage.new instead')
  static ReceiptMessage create() => ReceiptMessage._();
  static $pb.GeneratedMessage $_createMessage() => ReceiptMessage._();
  @$core.override
  ReceiptMessage createEmptyInstance() => ReceiptMessage._();
  @$core.pragma('dart2js:noInline')
  static ReceiptMessage getDefault() =>
      _defaultInstance ??= $pb.GeneratedMessage.$_defaultFor<ReceiptMessage>(
          ReceiptMessage.$_createMessage);
  static ReceiptMessage? _defaultInstance;

  @$pb.TagNumber(1)
  $core.String get messageId => $_getSZ(0);
  @$pb.TagNumber(1)
  set messageId($core.String value) => $_setString(0, value);
  @$pb.TagNumber(1)
  $core.bool hasMessageId() => $_has(0);
  @$pb.TagNumber(1)
  void clearMessageId() => $_clearField(1);

  @$pb.TagNumber(2)
  $core.String get recipientDeviceId => $_getSZ(1);
  @$pb.TagNumber(2)
  set recipientDeviceId($core.String value) => $_setString(1, value);
  @$pb.TagNumber(2)
  $core.bool hasRecipientDeviceId() => $_has(1);
  @$pb.TagNumber(2)
  void clearRecipientDeviceId() => $_clearField(2);

  @$pb.TagNumber(3)
  ReceiptType get eventType => $_getN(2);
  @$pb.TagNumber(3)
  set eventType(ReceiptType value) => $_setField(3, value);
  @$pb.TagNumber(3)
  $core.bool hasEventType() => $_has(2);
  @$pb.TagNumber(3)
  void clearEventType() => $_clearField(3);

  @$pb.TagNumber(4)
  $fixnum.Int64 get timestampMs => $_getI64(3);
  @$pb.TagNumber(4)
  set timestampMs($fixnum.Int64 value) => $_setInt64(3, value);
  @$pb.TagNumber(4)
  $core.bool hasTimestampMs() => $_has(3);
  @$pb.TagNumber(4)
  void clearTimestampMs() => $_clearField(4);
}

const $core.bool _omitFieldNames =
    $core.bool.fromEnvironment('protobuf.omit_field_names');
const $core.bool _omitMessageNames =
    $core.bool.fromEnvironment('protobuf.omit_message_names');
