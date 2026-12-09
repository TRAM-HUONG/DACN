import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://dacn-onwe.onrender.com',
  );

  io.Socket? _socket;
  String? _currentUserCode;
  final StreamController _reminderController = StreamController.broadcast();
  final StreamController _notificationController = StreamController.broadcast();
  final Set<String> _seenNotificationIds = <String>{};

  Stream get onReminder => _reminderController.stream;
  Stream get onNotification => _notificationController.stream;

  void connect(String? userCode) {
    final normalized = (userCode ?? '').trim();
    if (normalized.isEmpty) {
      disconnect();
      return;
    }

    if (_socket != null &&
        _socket!.connected &&
        _currentUserCode == normalized) {
      _socket!.emit('register-user', normalized);
      return;
    }

    disconnect();
    _currentUserCode = normalized;

    final socket = io.io(
      _baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .enableReconnection()
          .setQuery({'userCode': normalized})
          .setAuth({'userCode': normalized})
          .build(),
    );

    socket.onConnect((_) {
      socket.emit('register-user', normalized);
    });

    socket.on('ke-hoach:nhac-hen', (data) {
      if (data is Map) {
        _reminderController.add(Map<String, dynamic>.from(data));
      }
    });

    socket.on('thong-bao:moi', (data) {
      if (data is Map) {
        final payload = Map<String, dynamic>.from(data);
        final dedupKey = (payload['notificationId'] ?? payload['id'] ?? '')
            .toString()
            .trim();
        if (dedupKey.isNotEmpty) {
          if (_seenNotificationIds.contains(dedupKey)) return;
          _seenNotificationIds.add(dedupKey);
          if (_seenNotificationIds.length > 200) {
            _seenNotificationIds.remove(_seenNotificationIds.first);
          }
        }
        _notificationController.add(payload);
      }
    });

    _socket = socket;
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _currentUserCode = null;
  }
}
