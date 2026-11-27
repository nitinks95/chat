// This is a generated file - do not edit.
//
// Generated from chat_protocol.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports
// ignore_for_file: unused_import

import 'dart:convert' as $convert;
import 'dart:core' as $core;
import 'dart:typed_data' as $typed_data;

@$core.Deprecated('Use receiptTypeDescriptor instead')
const ReceiptType$json = {
  '1': 'ReceiptType',
  '2': [
    {'1': 'RECEIPT_TYPE_UNSPECIFIED', '2': 0},
    {'1': 'SENT', '2': 1},
    {'1': 'DELIVERED', '2': 2},
    {'1': 'READ', '2': 3},
  ],
};

/// Descriptor for `ReceiptType`. Decode as a `google.protobuf.EnumDescriptorProto`.
final $typed_data.Uint8List receiptTypeDescriptor = $convert.base64Decode(
    'CgtSZWNlaXB0VHlwZRIcChhSRUNFSVBUX1RZUEVfVU5TUEVDSUZJRUQQABIICgRTRU5UEAESDQ'
    'oJREVMSVZFUkVEEAISCAoEUkVBRBAD');

@$core.Deprecated('Use envelopeDescriptor instead')
const Envelope$json = {
  '1': 'Envelope',
  '2': [
    {'1': 'message_id', '3': 1, '4': 1, '5': 9, '10': 'messageId'},
    {'1': 'source_device_id', '3': 2, '4': 1, '5': 9, '10': 'sourceDeviceId'},
    {'1': 'destination_id', '3': 3, '4': 1, '5': 9, '10': 'destinationId'},
    {'1': 'timestamp_ms', '3': 4, '4': 1, '5': 3, '10': 'timestampMs'},
    {
      '1': 'encrypted_1to1',
      '3': 10,
      '4': 1,
      '5': 11,
      '6': '.chat.protocol.v1.Encrypted1to1Message',
      '9': 0,
      '10': 'encrypted1to1'
    },
    {
      '1': 'sender_key_distribution',
      '3': 11,
      '4': 1,
      '5': 11,
      '6': '.chat.protocol.v1.SenderKeyDistributionMessage',
      '9': 0,
      '10': 'senderKeyDistribution'
    },
    {
      '1': 'encrypted_group',
      '3': 12,
      '4': 1,
      '5': 11,
      '6': '.chat.protocol.v1.EncryptedGroupMessage',
      '9': 0,
      '10': 'encryptedGroup'
    },
    {
      '1': 'receipt',
      '3': 13,
      '4': 1,
      '5': 11,
      '6': '.chat.protocol.v1.ReceiptMessage',
      '9': 0,
      '10': 'receipt'
    },
    {
      '1': 'prekey_bundle',
      '3': 14,
      '4': 1,
      '5': 11,
      '6': '.chat.protocol.v1.PrekeyBundle',
      '9': 0,
      '10': 'prekeyBundle'
    },
  ],
  '8': [
    {'1': 'payload'},
  ],
};

/// Descriptor for `Envelope`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List envelopeDescriptor = $convert.base64Decode(
    'CghFbnZlbG9wZRIdCgptZXNzYWdlX2lkGAEgASgJUgltZXNzYWdlSWQSKAoQc291cmNlX2Rldm'
    'ljZV9pZBgCIAEoCVIOc291cmNlRGV2aWNlSWQSJQoOZGVzdGluYXRpb25faWQYAyABKAlSDWRl'
    'c3RpbmF0aW9uSWQSIQoMdGltZXN0YW1wX21zGAQgASgDUgt0aW1lc3RhbXBNcxJPCg5lbmNyeX'
    'B0ZWRfMXRvMRgKIAEoCzImLmNoYXQucHJvdG9jb2wudjEuRW5jcnlwdGVkMXRvMU1lc3NhZ2VI'
    'AFINZW5jcnlwdGVkMXRvMRJoChdzZW5kZXJfa2V5X2Rpc3RyaWJ1dGlvbhgLIAEoCzIuLmNoYX'
    'QucHJvdG9jb2wudjEuU2VuZGVyS2V5RGlzdHJpYnV0aW9uTWVzc2FnZUgAUhVzZW5kZXJLZXlE'
    'aXN0cmlidXRpb24SUgoPZW5jcnlwdGVkX2dyb3VwGAwgASgLMicuY2hhdC5wcm90b2NvbC52MS'
    '5FbmNyeXB0ZWRHcm91cE1lc3NhZ2VIAFIOZW5jcnlwdGVkR3JvdXASPAoHcmVjZWlwdBgNIAEo'
    'CzIgLmNoYXQucHJvdG9jb2wudjEuUmVjZWlwdE1lc3NhZ2VIAFIHcmVjZWlwdBJFCg1wcmVrZX'
    'lfYnVuZGxlGA4gASgLMh4uY2hhdC5wcm90b2NvbC52MS5QcmVrZXlCdW5kbGVIAFIMcHJla2V5'
    'QnVuZGxlQgkKB3BheWxvYWQ=');

@$core.Deprecated('Use prekeyBundleDescriptor instead')
const PrekeyBundle$json = {
  '1': 'PrekeyBundle',
  '2': [
    {'1': 'identity_key', '3': 1, '4': 1, '5': 12, '10': 'identityKey'},
    {'1': 'signed_prekey', '3': 2, '4': 1, '5': 12, '10': 'signedPrekey'},
    {
      '1': 'signed_prekey_sig',
      '3': 3,
      '4': 1,
      '5': 12,
      '10': 'signedPrekeySig'
    },
    {
      '1': 'one_time_prekeys',
      '3': 4,
      '4': 3,
      '5': 11,
      '6': '.chat.protocol.v1.PrekeyBundle.OneTimePrekey',
      '10': 'oneTimePrekeys'
    },
  ],
  '3': [PrekeyBundle_OneTimePrekey$json],
};

@$core.Deprecated('Use prekeyBundleDescriptor instead')
const PrekeyBundle_OneTimePrekey$json = {
  '1': 'OneTimePrekey',
  '2': [
    {'1': 'key_id', '3': 1, '4': 1, '5': 13, '10': 'keyId'},
    {'1': 'public_key', '3': 2, '4': 1, '5': 12, '10': 'publicKey'},
  ],
};

/// Descriptor for `PrekeyBundle`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List prekeyBundleDescriptor = $convert.base64Decode(
    'CgxQcmVrZXlCdW5kbGUSIQoMaWRlbnRpdHlfa2V5GAEgASgMUgtpZGVudGl0eUtleRIjCg1zaW'
    'duZWRfcHJla2V5GAIgASgMUgxzaWduZWRQcmVrZXkSKgoRc2lnbmVkX3ByZWtleV9zaWcYAyAB'
    'KAxSD3NpZ25lZFByZWtleVNpZxJWChBvbmVfdGltZV9wcmVrZXlzGAQgAygLMiwuY2hhdC5wcm'
    '90b2NvbC52MS5QcmVrZXlCdW5kbGUuT25lVGltZVByZWtleVIOb25lVGltZVByZWtleXMaRQoN'
    'T25lVGltZVByZWtleRIVCgZrZXlfaWQYASABKA1SBWtleUlkEh0KCnB1YmxpY19rZXkYAiABKA'
    'xSCXB1YmxpY0tleQ==');

@$core.Deprecated('Use encrypted1to1MessageDescriptor instead')
const Encrypted1to1Message$json = {
  '1': 'Encrypted1to1Message',
  '2': [
    {
      '1': 'identity_key',
      '3': 1,
      '4': 1,
      '5': 12,
      '9': 0,
      '10': 'identityKey',
      '17': true
    },
    {
      '1': 'one_time_prekey_id',
      '3': 2,
      '4': 1,
      '5': 13,
      '9': 1,
      '10': 'oneTimePrekeyId',
      '17': true
    },
    {'1': 'ephemeral_key', '3': 3, '4': 1, '5': 12, '10': 'ephemeralKey'},
    {'1': 'counter', '3': 4, '4': 1, '5': 13, '10': 'counter'},
    {'1': 'previous_counter', '3': 5, '4': 1, '5': 13, '10': 'previousCounter'},
    {'1': 'ciphertext', '3': 6, '4': 1, '5': 12, '10': 'ciphertext'},
  ],
  '8': [
    {'1': '_identity_key'},
    {'1': '_one_time_prekey_id'},
  ],
};

/// Descriptor for `Encrypted1to1Message`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List encrypted1to1MessageDescriptor = $convert.base64Decode(
    'ChRFbmNyeXB0ZWQxdG8xTWVzc2FnZRImCgxpZGVudGl0eV9rZXkYASABKAxIAFILaWRlbnRpdH'
    'lLZXmIAQESMAoSb25lX3RpbWVfcHJla2V5X2lkGAIgASgNSAFSD29uZVRpbWVQcmVrZXlJZIgB'
    'ARIjCg1lcGhlbWVyYWxfa2V5GAMgASgMUgxlcGhlbWVyYWxLZXkSGAoHY291bnRlchgEIAEoDV'
    'IHY291bnRlchIpChBwcmV2aW91c19jb3VudGVyGAUgASgNUg9wcmV2aW91c0NvdW50ZXISHgoK'
    'Y2lwaGVydGV4dBgGIAEoDFIKY2lwaGVydGV4dEIPCg1faWRlbnRpdHlfa2V5QhUKE19vbmVfdG'
    'ltZV9wcmVrZXlfaWQ=');

@$core.Deprecated('Use senderKeyDistributionMessageDescriptor instead')
const SenderKeyDistributionMessage$json = {
  '1': 'SenderKeyDistributionMessage',
  '2': [
    {'1': 'group_id', '3': 1, '4': 1, '5': 9, '10': 'groupId'},
    {'1': 'iteration', '3': 2, '4': 1, '5': 13, '10': 'iteration'},
    {'1': 'chain_key', '3': 3, '4': 1, '5': 12, '10': 'chainKey'},
    {'1': 'signing_key', '3': 4, '4': 1, '5': 12, '10': 'signingKey'},
  ],
};

/// Descriptor for `SenderKeyDistributionMessage`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List senderKeyDistributionMessageDescriptor =
    $convert.base64Decode(
        'ChxTZW5kZXJLZXlEaXN0cmlidXRpb25NZXNzYWdlEhkKCGdyb3VwX2lkGAEgASgJUgdncm91cE'
        'lkEhwKCWl0ZXJhdGlvbhgCIAEoDVIJaXRlcmF0aW9uEhsKCWNoYWluX2tleRgDIAEoDFIIY2hh'
        'aW5LZXkSHwoLc2lnbmluZ19rZXkYBCABKAxSCnNpZ25pbmdLZXk=');

@$core.Deprecated('Use encryptedGroupMessageDescriptor instead')
const EncryptedGroupMessage$json = {
  '1': 'EncryptedGroupMessage',
  '2': [
    {'1': 'group_id', '3': 1, '4': 1, '5': 9, '10': 'groupId'},
    {'1': 'iteration', '3': 2, '4': 1, '5': 13, '10': 'iteration'},
    {'1': 'ciphertext', '3': 3, '4': 1, '5': 12, '10': 'ciphertext'},
    {'1': 'signature', '3': 4, '4': 1, '5': 12, '10': 'signature'},
  ],
};

/// Descriptor for `EncryptedGroupMessage`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List encryptedGroupMessageDescriptor = $convert.base64Decode(
    'ChVFbmNyeXB0ZWRHcm91cE1lc3NhZ2USGQoIZ3JvdXBfaWQYASABKAlSB2dyb3VwSWQSHAoJaX'
    'RlcmF0aW9uGAIgASgNUglpdGVyYXRpb24SHgoKY2lwaGVydGV4dBgDIAEoDFIKY2lwaGVydGV4'
    'dBIcCglzaWduYXR1cmUYBCABKAxSCXNpZ25hdHVyZQ==');

@$core.Deprecated('Use receiptMessageDescriptor instead')
const ReceiptMessage$json = {
  '1': 'ReceiptMessage',
  '2': [
    {'1': 'message_id', '3': 1, '4': 1, '5': 9, '10': 'messageId'},
    {
      '1': 'recipient_device_id',
      '3': 2,
      '4': 1,
      '5': 9,
      '10': 'recipientDeviceId'
    },
    {
      '1': 'event_type',
      '3': 3,
      '4': 1,
      '5': 14,
      '6': '.chat.protocol.v1.ReceiptType',
      '10': 'eventType'
    },
    {'1': 'timestamp_ms', '3': 4, '4': 1, '5': 3, '10': 'timestampMs'},
  ],
};

/// Descriptor for `ReceiptMessage`. Decode as a `google.protobuf.DescriptorProto`.
final $typed_data.Uint8List receiptMessageDescriptor = $convert.base64Decode(
    'Cg5SZWNlaXB0TWVzc2FnZRIdCgptZXNzYWdlX2lkGAEgASgJUgltZXNzYWdlSWQSLgoTcmVjaX'
    'BpZW50X2RldmljZV9pZBgCIAEoCVIRcmVjaXBpZW50RGV2aWNlSWQSPAoKZXZlbnRfdHlwZRgD'
    'IAEoDjIdLmNoYXQucHJvdG9jb2wudjEuUmVjZWlwdFR5cGVSCWV2ZW50VHlwZRIhCgx0aW1lc3'
    'RhbXBfbXMYBCABKANSC3RpbWVzdGFtcE1z');
