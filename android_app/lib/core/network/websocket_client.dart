import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

/// Lightweight generic WebSocket JSON event stream client for live backend telemetry.
class WebSocketClient {
  WebSocketClient({
    required this._uri,
    WebSocketChannel Function(Uri uri)? channelFactory,
  }) : _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final Uri _uri;
  final WebSocketChannel Function(Uri uri) _channelFactory;

  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>>? _controller;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  bool _disposed = false;

  bool get isConnected => _channel != null;

  /// Opens the WebSocket connection with automatic backoff reconnect on drops.
  Stream<Map<String, dynamic>> connect() {
    _disposed = false;
    _disposeSocketOnly();
    final controller = _controller ??=
        StreamController<Map<String, dynamic>>.broadcast();
    _openSocket(controller);
    return controller.stream;
  }

  void _openSocket(StreamController<Map<String, dynamic>> controller) {
    if (_disposed || controller.isClosed) return;
    _disposeSocketOnly();

    try {
      final channel = _channelFactory(_uri);
      _channel = channel;
      _subscription = channel.stream.listen(
        (raw) {
          _reconnectAttempt = 0;
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic> && !controller.isClosed) {
                controller.add(decoded);
              }
            } catch (err, st) {
              if (!controller.isClosed) {
                controller.addError(err, st);
              }
            }
          }
        },
        onError: (Object err, StackTrace st) {
          if (!controller.isClosed) {
            controller.addError(err, st);
          }
          _scheduleReconnect(controller);
        },
        onDone: () {
          _channel = null;
          _scheduleReconnect(controller);
        },
      );
    } catch (err, st) {
      if (!controller.isClosed) {
        controller.addError(err, st);
      }
      _scheduleReconnect(controller);
    }
  }

  void _scheduleReconnect(StreamController<Map<String, dynamic>> controller) {
    if (_disposed || controller.isClosed) return;
    _reconnectTimer?.cancel();
    final delaySecs = (1 << _reconnectAttempt).clamp(2, 15);
    _reconnectAttempt = (_reconnectAttempt + 1).clamp(0, 4);
    _reconnectTimer = Timer(Duration(seconds: delaySecs), () {
      _openSocket(controller);
    });
  }

  /// Sends a JSON-encodable message over the active socket.
  void sendJson(Map<String, dynamic> payload) {
    final channel = _channel;
    if (channel == null) {
      throw StateError('WebSocketClient is not connected');
    }
    channel.sink.add(jsonEncode(payload));
  }

  Future<void> close() async {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _disposeSocketOnly();
    await _controller?.close();
    _controller = null;
  }

  void _disposeSocketOnly() {
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
  }
}
