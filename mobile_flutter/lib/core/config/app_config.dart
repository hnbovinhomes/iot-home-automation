class AppConfig {
  // Set these at build time using --dart-define.
  // Example for a physical Android phone: http://192.168.1.50:3000
  // Android emulator talking to the host PC: http://10.0.2.2:3000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.100.2:3000',
  );

  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: 'http://192.168.100.2:3000',
  );

  static const Duration requestTimeout = Duration(seconds: 8);
}
