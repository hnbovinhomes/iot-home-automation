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
  bool demoFallbackMode = true; // Bật true để test UI khi chưa có Backend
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
      if (!demoFallbackMode) {
        lastError = 'Không thể tải trạng thái: $e';
      }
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

  Future<void> setDoorOpen(bool open) async {
    await _runOptimistic(
      optimistic: snapshot.copyWith(doorOpen: open, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'door', value: open ? 'OPEN' : 'CLOSE'),
      errorLabel: 'cửa',
    );
  }

  Future<void> setCurtainPct(int pct) async {
    final clamped = pct.clamp(0, 100);
    await _runOptimistic(
      optimistic:
          snapshot.copyWith(curtainPct: clamped, updatedAt: DateTime.now()),
      command: ControlCommand(device: 'curtain', value: clamped),
      errorLabel: 'rèm',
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
      if (!demoFallbackMode) {
        snapshot = previous;
        lastError = 'Đổi chế độ thất bại: $e';
      }
      notifyListeners();
    }
  }

  void toggleDemoFallback(bool enabled) {
    demoFallbackMode = enabled;
    notifyListeners();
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
      if (!demoFallbackMode) {
        snapshot = previous;
        lastError = 'Lỗi điều khiển $errorLabel: $e';
      }
      notifyListeners();
    }
  }

  SmartHomeSnapshot _mergePayload(
    SmartHomeSnapshot current,
    Map<String, dynamic> payload,
  ) {
    final sensors = (payload['sensors'] as Map<String, dynamic>?) ?? payload;
    final devices = (payload['devices'] as Map<String, dynamic>?) ?? payload;

    ControlMode nextMode = current.mode;
    if (payload['mode'] != null) {
      nextMode = payload['mode'].toString().toUpperCase() == 'AUTO'
          ? ControlMode.auto
          : ControlMode.manual;
    }

    return current.copyWith(
      mode: nextMode,
      temperatureC: sensors['temperature'] != null
          ? (sensors['temperature'] as num).toDouble()
          : current.temperatureC,
      humidityPct: sensors['humidity'] != null
          ? (sensors['humidity'] as num).toDouble()
          : current.humidityPct,
      lightOn: devices['light'] != null
          ? (devices['light'] == true || devices['light'] == 1)
          : current.lightOn,
      fanLevel: devices['fan'] != null
          ? ((devices['fan'] as num).toInt()).clamp(0, 3)
          : current.fanLevel,
      doorOpen: devices['door'] != null
          ? (devices['door'] == true ||
              devices['door'] == 'OPEN' ||
              devices['door'] == 1)
          : current.doorOpen,
      curtainPct: devices['curtain'] != null
          ? ((devices['curtain'] as num).toInt()).clamp(0, 100)
          : current.curtainPct,
      updatedAt: DateTime.tryParse(payload['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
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
    super.dispose();
  }
}