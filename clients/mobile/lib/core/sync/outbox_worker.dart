import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/chat_socket_client.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:fixnum/fixnum.dart';

/// Durable outbox worker that encrypts pending messages via [SignalEngine],
/// sends them over [ChatSocketClient], and retries transient errors with
/// exponential backoff.
class OutboxWorker {
  OutboxWorker({
    required AppDatabase db,
    required SignalEngine crypto,
    required ChatSocketClient socket,
    String? sourceUserId,
    this.maxRetries = 5,
    this.initialBackoff = const Duration(milliseconds: 200),
    this.maxBackoff = const Duration(seconds: 30),
    Future<void> Function(Duration duration)? delayFn,
  })  : _db = db,
        _crypto = crypto,
        _socket = socket,
        _sourceUserId = sourceUserId ?? crypto.userId,
        _delayFn = delayFn ?? Future<void>.delayed;

  final AppDatabase _db;
  final SignalEngine _crypto;
  final ChatSocketClient _socket;
  final String _sourceUserId;
  final int maxRetries;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final Future<void> Function(Duration duration) _delayFn;

  final Set<String> _inFlightIds = <String>{};
  final Map<String, Envelope> _preparedEnvelopes = <String, Envelope>{};

  StreamSubscription<SocketConnectionState>? _connectionSub;
  StreamSubscription<List<MessageEntry>>? _outboxSub;
  Future<void>? _activeFlush;
  bool _flushAgain = false;
  bool _started = false;
  bool _disposed = false;

  /// Starts reactive synchronization on socket connect and pending outbox inserts.
  void startSync() {
    if (_started || _disposed) {
      return;
    }
    _started = true;

    _connectionSub = _socket.connectionState.listen((state) {
      if (state == SocketConnectionState.connected && !_disposed) {
        unawaited(flush());
      }
    });

    _outboxSub = _db.outboxDao.watchPendingMessages().listen((pending) {
      if (pending.isNotEmpty && _socket.isConnected && !_disposed) {
        unawaited(flush());
      }
    });

    if (_socket.isConnected) {
      unawaited(flush());
    }
  }

  /// Flushes all pending messages in FIFO order. Concurrent calls coalesce cleanly.
  Future<void> flush() {
    if (_disposed || !_socket.isConnected) {
      return Future<void>.value();
    }
    if (_activeFlush != null) {
      _flushAgain = true;
      return _activeFlush!;
    }

    final future = _runFlushLoop();
    _activeFlush = future;
    return future.whenComplete(() {
      if (identical(_activeFlush, future)) {
        _activeFlush = null;
      }
    });
  }

  /// Moves all failed outbox messages back to `pending` and triggers a flush.
  Future<void> retryFailed() async {
    if (_disposed) {
      return;
    }
    final failedMessages = await (_db.select(_db.messages)
          ..where((t) => t.status.equalsValue(MessageStatus.failed))
          ..orderBy([
            (t) => OrderingTerm.asc(t.timestamp),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();

    for (final msg in failedMessages) {
      await _db.outboxDao.markPending(msg.id);
    }

    await flush();
  }

  /// Cancels stream subscriptions and stops any pending retry loops.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _connectionSub?.cancel();
    await _outboxSub?.cancel();
    _connectionSub = null;
    _outboxSub = null;
    _preparedEnvelopes.clear();
  }

  Future<void> _runFlushLoop() async {
    do {
      _flushAgain = false;
      if (_disposed || !_socket.isConnected) {
        break;
      }

      final pending = await _db.outboxDao.getPendingMessages();
      for (final msg in pending) {
        if (_disposed || !_socket.isConnected) {
          break;
        }
        if (_inFlightIds.contains(msg.id)) {
          continue;
        }

        // Re-verify persisted status to suppress duplicate dispatch.
        final fresh = await _db.messageDao.findMessageById(msg.id);
        if (fresh == null ||
            fresh.status != MessageStatus.pending ||
            fresh.isGroup) {
          _preparedEnvelopes.remove(msg.id);
          continue;
        }

        _inFlightIds.add(msg.id);
        try {
          await _processSingleMessage(fresh);
        } finally {
          _inFlightIds.remove(msg.id);
        }
      }
    } while (_flushAgain && !_disposed && _socket.isConnected);
  }

  Future<void> _processSingleMessage(MessageEntry msg) async {
    Envelope envelope;
    try {
      envelope = _preparedEnvelopes[msg.id] ?? await _buildEnvelope(msg);
      _preparedEnvelopes[msg.id] = envelope;
    } on SignalCryptoException {
      // Missing session or crypto failure is terminal until user action / retryFailed.
      _preparedEnvelopes.remove(msg.id);
      await _db.outboxDao.markFailed(msg.id);
      return;
    }

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      if (_disposed || !_socket.isConnected) {
        return;
      }

      try {
        final ack = await _socket.sendEnvelope(envelope);
        if (ack.status.toUpperCase() == 'ACCEPTED') {
          await _db.outboxDao.markSent(msg.id);
          _preparedEnvelopes.remove(msg.id);
          return;
        }
        throw ChatSocketException(
          'Unexpected server ACK status: ${ack.status}',
          isTerminal: true,
        );
      } on ChatSocketException catch (err) {
        if (err.isTerminal) {
          _preparedEnvelopes.remove(msg.id);
          await _db.outboxDao.markFailed(msg.id);
          return;
        }
        if (attempt >= maxRetries) {
          _preparedEnvelopes.remove(msg.id);
          await _db.outboxDao.markFailed(msg.id);
          return;
        }
        await _delayFn(_backoffForAttempt(attempt));
      } catch (_) {
        if (attempt >= maxRetries) {
          _preparedEnvelopes.remove(msg.id);
          await _db.outboxDao.markFailed(msg.id);
          return;
        }
        await _delayFn(_backoffForAttempt(attempt));
      }
    }
  }

  Future<Envelope> _buildEnvelope(MessageEntry msg) async {
    final plaintext = Uint8List.fromList(utf8.encode(msg.content));
    final encrypted = await _crypto.encrypt1to1(msg.chatId, plaintext);
    return Envelope(
      messageId: msg.id,
      sourceDeviceId: _sourceUserId,
      destinationId: msg.chatId,
      timestampMs: Int64(msg.timestamp.toUtc().millisecondsSinceEpoch),
      encrypted1to1: encrypted,
    );
  }

  Duration _backoffForAttempt(int attempt) {
    final shift = min(attempt, 16);
    final ms = min(
      initialBackoff.inMilliseconds * (1 << shift),
      maxBackoff.inMilliseconds,
    );
    return Duration(milliseconds: ms);
  }
}
