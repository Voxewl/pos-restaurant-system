import 'package:flutter/foundation.dart';

class ApiConfig {
  // Your host PC's local IPv4 address (from ipconfig)
  static const String _serverIp = '192.168.1.40';

  static String get baseUrl {
    // 1. Windows Desktop App (always on the same PC as the server)
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return 'http://localhost:3000/api';
    }
    // 2. Physical Android/iOS phones, Tablets, Web & Emulators on Wi-Fi
    return 'http://$_serverIp:3000/api';
  }

  static String get menuUrl => '$baseUrl/menu';
  static String get orderUrl => '$baseUrl/orders';
}