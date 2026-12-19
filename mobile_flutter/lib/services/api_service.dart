import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../models/control_command.dart';
import '../models/device_state.dart';

class ApiService {
  final String baseUrl;
  final http.Client _client;
  String? token;

  ApiService({this.baseUrl = AppConfig.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _getJson(String path) async {
    final res = await _client
        .get(Uri.parse('$baseUrl$path'), headers: _headers)
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<SmartHomeSnapshot> fetchState() async {
    return SmartHomeSnapshot.fromJson(await _getJson('/api/status'));
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    final res = await _client
        .post(Uri.parse('$baseUrl/api/auth/login'),
            headers: _headers,
            body: jsonEncode({'username': username, 'password': password}))
        .timeout(AppConfig.requestTimeout);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(data['error'] ?? 'Đăng nhập thất bại');
    }
    token = data['token'] as String?;
    return data;
  }

  Future<void> sendControl(ControlCommand command) async {
    final device = command.device;
    dynamic value = command.value;
    if (device == 'light' && value is bool) {
      // Boolean payload is accepted by the backend.
    }
    final endpoint = device == 'buzzer'
        ? '$baseUrl/api/buzzer'
        : '$baseUrl/api/devices/$device';
    final res = await _client
        .post(Uri.parse(endpoint),
            headers: _headers, body: jsonEncode({'value': value}))
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body);
      throw Exception(data['error'] ?? 'Điều khiển thất bại (${res.statusCode})');
    }
  }

  Future<void> setMode(ControlMode mode) async {
    final res = await _client
        .post(Uri.parse('$baseUrl/api/mode'),
            headers: _headers,
            body: jsonEncode({'mode': mode == ControlMode.auto ? 'AUTO' : 'MANUAL'}))
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Đổi chế độ thất bại (${res.statusCode})');
    }
  }

  void dispose() => _client.close();
}
