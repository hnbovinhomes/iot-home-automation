import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketService {
  io.Socket? _socket;

  void connect({
    required String baseUrl,
    required void Function(Map<String, dynamic> payload) onSnapshot,
    required void Function(bool connected) onStatusChange,
  }) {
    _socket?.dispose();
    _socket = io.io(
      baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(999999)
          .setReconnectionDelay(1500)
          .build(),
    );

    _socket!
      ..onConnect((_) => onStatusChange(true))
      ..onDisconnect((_) => onStatusChange(false))
      ..onConnectError((_) => onStatusChange(false))
      ..on('state:sync', (data) => _handleMap(data, onSnapshot))
      ..on('device-status', (data) => _handleMap(data, onSnapshot))
      ..on('device:update', (data) => _handleMap(data, onSnapshot))
      ..on('sensor:update', (data) => _handleMap(data, onSnapshot))
      ..on('mode:update', (data) => _handleMap(data, onSnapshot));
  }

  void _handleMap(
    dynamic data,
    void Function(Map<String, dynamic> payload) onSnapshot,
  ) {
    if (data is Map<String, dynamic>) {
      onSnapshot(data);
    } else if (data is Map) {
      onSnapshot(Map<String, dynamic>.from(data));
    }
  }

  void dispose() {
    _socket?.dispose();
  }
}