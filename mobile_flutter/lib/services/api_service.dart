import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../models/control_command.dart';
import '../models/device_state.dart';

class ApiService {
  final String baseUrl;
  final http.Client _client;

  ApiService({
    this.baseUrl = AppConfig.baseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  Future<SmartHomeSnapshot> fetchState() async {
    final uri = Uri.parse('$baseUrl/api/state');
    final res = await _client.get(uri).timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    return SmartHomeSnapshot.fromJson(decoded);
  }

  Future<void> sendControl(ControlCommand command) async {
    final uri = Uri.parse('$baseUrl/api/control');
    final res = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(command.toJson()),
        )
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Điều khiển thất bại (${res.statusCode})');
    }
  }

  Future<void> setMode(ControlMode mode) async {
    final uri = Uri.parse('$baseUrl/api/mode');
    final res = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'mode': mode == ControlMode.auto ? 'AUTO' : 'MANUAL'}),
        )
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Đổi chế độ thất bại (${res.statusCode})');
    }
  }
}