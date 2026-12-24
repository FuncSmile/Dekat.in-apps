import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:dekatin_mobile/core/config/app_config.dart';
import 'package:dekatin_mobile/core/network/token_storage.dart';

/// Parsed server event from `/ws`.
class WsEvent {
  const WsEvent({required this.type, required this.payload});

  final String type;
  final Map<String, dynamic> payload;

  factory WsEvent.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return WsEvent(
      type: json['type']?.toString() ?? 'UNKNOWN',
      payload: rawPayload is Map<String, dynamic> ? rawPayload : const {},
    );
  }
}

/// Real-time WebSocket client adhering to PRD Section 12:
/// - Authenticates via first-message `AUTH` frame (never query string token).
/// - Reconnects automatically with exponential backoff and re-subscribes.
class DekatinWsClient {
  DekatinWsClient({required this.config, required this.tokenStorage});

  final AppConfig config;
  final TokenStorage tokenStorage;

  final _controller = StreamController<WsEvent>.broadcast();
  Stream<WsEvent> get events => _controller.stream;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  bool _shouldConnect = false;
  int _reconnectAttempt = 0;

  Map<String, dynamic>? _activeNearbySubscription;
  void Function()? onReconnected;

  void connect() {
    _shouldConnect = true;
    _openSocket();
  }

  void disconnect() {
    _shouldConnect = false;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _channel = null;
    _reconnectAttempt = 0;
  }

  void subscribeNearby({
    required double latitude,
    required double longitude,
    required double radius,
    String? categoryId,
  }) {
    _activeNearbySubscription = {
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
      'category_id': ?categoryId,
    };
    _send('SUBSCRIBE_NEARBY', _activeNearbySubscription);
  }

  void unsubscribeNearby() {
    _activeNearbySubscription = null;
    _send('UNSUBSCRIBE_NEARBY', null);
  }

  void _openSocket() {
    final token = tokenStorage.accessToken;
    if (!_shouldConnect || token == null || token.isEmpty) return;

    _subscription?.cancel();
    _channel?.sink.close();

    try {
      final channel = WebSocketChannel.connect(Uri.parse(config.wsUrl));
      _channel = channel;

      // First-message AUTH frame (no token in URL query string per PRD Section 12).
      _send('AUTH', {'token': token});

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _send('PING', null),
      );

      _subscription = channel.stream.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              final event = WsEvent.fromJson(decoded);
              if (event.type == 'AUTHENTICATED') {
                final wasReconnect = _reconnectAttempt > 0;
                _reconnectAttempt = 0;
                if (_activeNearbySubscription != null) {
                  _send('SUBSCRIBE_NEARBY', _activeNearbySubscription);
                }
                if (wasReconnect) {
                  onReconnected?.call();
                }
              }
              _controller.add(event);
            }
          } catch (_) {
            // Ignore malformed messages without crashing the stream.
          }
        },
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _send(String type, Map<String, dynamic>? payload) {
    final channel = _channel;
    if (channel == null) return;
    final body = <String, dynamic>{'type': type};
    if (payload != null) {
      body['payload'] = payload;
    }
    try {
      channel.sink.add(jsonEncode(body));
    } catch (_) {
      // Handled by reconnect lifecycle.
    }
  }

  void _scheduleReconnect() {
    if (!_shouldConnect) return;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();

    final seconds = (2 << _reconnectAttempt).clamp(2, 15);
    _reconnectAttempt = (_reconnectAttempt + 1).clamp(0, 4);
    _reconnectTimer = Timer(Duration(seconds: seconds), _openSocket);
  }

  void dispose() {
    disconnect();
    _controller.close();
  }
}
