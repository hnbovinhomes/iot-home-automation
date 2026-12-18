class AppConfig {
  // Đổi IP theo máy chạy Backend (ví dụ http://192.168.1.50:3000)
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.100:3000',
  );

  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: 'http://192.168.1.100:3000',
  );

  static const Duration requestTimeout = Duration(seconds: 6);
}