import 'package:flutter/foundation.dart';
import '../core/config/app_config.dart';
import '../core/network/connection_state.dart';
import '../models/control_command.dart';
import '../models/device_state.dart';
import '../models/sensor_reading.dart';
import '../services/api_service.dart';
import '../services/socket_service.dart';

class SmartHomeController extends ChangeNotifier {
  final ApiService _apiService;
  final SocketService _socketService;

  SmartHomeController({
    ApiService? apiService,
    SocketService? socketService,
  })  : _apiService = apiService ?? ApiService(),
        _socketService = socketService ?? SocketService();

  SmartHomeSnapshot snapshot = SmartHomeSnapshot.initial();
  NetworkStatus networkStatus = NetworkStatus.disconnected;
  String esp32Status = 'unknown';
  bool isLoading = false;
  String? lastError;

  final List<SensorReading> history = [];

  Future<void> init() async {
    _recordHistory(snapshot);
    await refreshState();
    _connectSocket();
  }

  void _connectSocket() {
    networkStatus = NetworkStatus.reconnecting;
    notifyListeners();

    _socketService.connect(
      baseUrl: AppConfig.socketUrl,
      onStatusChange: (connected) {
        networkStatus =
            connected ? NetworkStatus.connected : NetworkStatus.disconnected;
        notifyListeners();
      },
      onSnapshot: (payload) {
  final connection = payload['connection'];

final status = (
  connection is Map
      ? connection['esp32']
      : payload['status']
)?.toString().toLowerCase();

if (status == 'online' || status == 'offline') {
  esp32Status = status!;
}
  final merged = _mergePayload(snapshot, payload);
  snapshot = merged;
  _recordHistory(merged);
  notifyListeners();
},
    );
  }

  Future<void> refreshState() async {
    isLoading = true;
    lastError = null;
    notifyListeners();

    try {
      final fetched = await _apiService.fetchState();
      snapshot = fetched.copyWith(updatedAt: fetched.updatedAt ?? DateTime.now());
      _recordHistory(snapshot);
      networkStatus = NetworkStatus.connected;
    } catch (e) {
      lastError = 'Không thể tải trạng thái: $e';
      if (networkStatus != NetworkStatus.connected) {
        networkStatus = NetworkStatus.disconnected;
      }
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setLight(bool value) async {
    await _runOptimistic(
      optimistic: snapshot.copyWith(lightOn: value, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'light', value: value),
      errorLabel: 'đèn',
    );
  }

  Future<void> setFanLevel(int level) async {
    final clamped = level.clamp(0, 3);
    await _runOptimistic(
      optimistic:
          snapshot.copyWith(fanLevel: clamped, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'fan', value: clamped),
      errorLabel: 'quạt',
    );
  }

  Future<void> setBuzzer(bool on) async {
    await _runOptimistic(
      optimistic: snapshot.copyWith(buzzerOn: on, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'buzzer', value: on),
      errorLabel: 'còi báo',
    );
  }

  Future<void> setDoorOpen(bool open) async {
    await _runOptimistic(
      optimistic: snapshot.copyWith(doorOpen: open, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'door', value: open ? 'OPEN' : 'CLOSE'),
      errorLabel: 'cửa',
    );
  }


  Future<void> setMode(ControlMode mode) async {
    final previous = snapshot;
    snapshot = snapshot.copyWith(mode: mode, updatedAt: DateTime.now());
    lastError = null;
    notifyListeners();

    try {
      await _apiService.setMode(mode);
    } catch (e) {
      snapshot = previous;
      lastError = 'Đổi chế độ thất bại: $e';
      notifyListeners();
    }
  }

  Future<void> _runOptimistic({
    required SmartHomeSnapshot optimistic,
    required ControlCommand command,
    required String errorLabel,
  }) async {
    final previous = snapshot;
    snapshot = optimistic;
    lastError = null;
    notifyListeners();

    try {
      await _apiService.sendControl(command);
    } catch (e) {
      snapshot = previous;
      lastError = 'Lỗi điều khiển $errorLabel: $e';
      notifyListeners();
    }
  }

  SmartHomeSnapshot _mergePayload(
    SmartHomeSnapshot current,
    Map<String, dynamic> payload,
  ) {
    final merged = <String, dynamic>{
      'mode': payload['mode'] ?? (current.mode == ControlMode.auto ? 'AUTO' : 'MANUAL'),
      'sensors': {
        'temperature': payload['sensors']?['temperature'] ?? current.temperatureC,
        'humidity': payload['sensors']?['humidity'] ?? current.humidityPct,
      },
      'devices': {
        'light': payload['devices']?['light'] ?? current.lightOn,
        'fan': payload['devices']?['fan'] ?? current.fanLevel,
        'door': payload['devices']?['door'] ?? (current.doorOpen ? 'OPEN' : 'CLOSE'),
        'buzzer': payload['devices']?['buzzer'] ?? current.buzzerOn,
      },
      'updatedAt': payload['updatedAt'] ?? DateTime.now().toIso8601String(),
    };
    return SmartHomeSnapshot.fromJson(merged);
  }

  void _recordHistory(SmartHomeSnapshot s) {
    history.insert(
      0,
      SensorReading(
        temperatureC: s.temperatureC,
        humidityPct: s.humidityPct,
        updatedAt: s.updatedAt ?? DateTime.now(),
      ),
    );
    if (history.length > 30) {
      history.removeRange(30, history.length);
    }
  }

  void clearError() {
    lastError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _socketService.dispose();
    _apiService.dispose();
    super.dispose();
  }
}