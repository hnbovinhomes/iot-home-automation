import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../models/control_command.dart';
import '../models/device_state.dart';
import 'auth_session.dart';

class ApiService {
  final String baseUrl;
  final http.Client _client;
  String? _bearerToken;

  ApiService({
    this.baseUrl = AppConfig.baseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  void setBearerToken(String? token) {
    _bearerToken = (token == null || token.trim().isEmpty) ? null : token.trim();
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) headers['Content-Type'] = 'application/json';
    if (_bearerToken != null) {
      headers['Authorization'] = 'Bearer $_bearerToken';
    }
    return headers;
  }

  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/login');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'username': username.trim(),
            'password': password,
          }),
        )
        .timeout(AppConfig.requestTimeout);

    final decoded = _tryDecodeMap(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300 || decoded['token'] == null) {
      throw Exception(
        decoded['error'] ?? decoded['message'] ?? 'Đăng nhập thất bại (${res.statusCode})',
      );
    }

    final token = decoded['token'].toString();
    setBearerToken(token);
    final userJson = (decoded['user'] as Map<String, dynamic>?) ?? const {};
    return AuthSession(token: token, user: AuthUser.fromJson(userJson));
  }

  Future<void> register({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/register');
    final res = await _client
        .post(
          uri,
          headers: _headers(),
          body: jsonEncode({
            'username': username.trim(),
            'password': password,
          }),
        )
        .timeout(AppConfig.requestTimeout);

    if (res.statusCode >= 200 && res.statusCode < 300) return;
    final decoded = _tryDecodeMap(res.body);
    throw Exception(
      decoded['error'] ?? decoded['message'] ?? 'Đăng ký thất bại (${res.statusCode})',
    );
  }

  Future<SmartHomeSnapshot> fetchState() async {
    final uri = Uri.parse('$baseUrl/api/state');
    final res = await _client
        .get(uri, headers: _headers(jsonBody: false))
        .timeout(AppConfig.requestTimeout);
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
          headers: _headers(),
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
          headers: _headers(),
          body: jsonEncode({'mode': mode == ControlMode.auto ? 'AUTO' : 'MANUAL'}),
        )
        .timeout(AppConfig.requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Đổi chế độ thất bại (${res.statusCode})');
    }
  }

  Map<String, dynamic> _tryDecodeMap(String body) {
    if (body.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }
}
