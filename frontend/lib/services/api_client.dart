import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// Base URL for the Go backend.
///
/// Override at build/run time so you don't have to edit source per platform:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.5:8080
///
/// Defaults below match the common local-dev cases:
///  - Android emulator reaches the host machine at 10.0.2.2, not localhost.
///  - iOS simulator and desktop/web can use localhost directly.
///  - A physical device needs your machine's LAN IP — pass API_BASE_URL.
String get _defaultBaseUrl {
  if (Platform.isAndroid) return 'http://10.0.2.2:8080';
  return 'http://localhost:8080';
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  final String baseUrl;
  final http.Client _client;

  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ??
            const String.fromEnvironment('API_BASE_URL', defaultValue: ''),
        _client = client ?? http.Client();

  String get resolvedBaseUrl => baseUrl.isNotEmpty ? baseUrl : _defaultBaseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$resolvedBaseUrl$path').replace(queryParameters: query);
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    final res = await _client.get(_uri(path, query));
    return _handle(res);
  }

  Future<dynamic> post(String path, {Object? body}) async {
    final res = await _client.post(
      _uri(path),
      headers: {'Content-Type': 'application/json'},
      body: body == null ? null : jsonEncode(body),
    );
    return _handle(res);
  }

  Future<dynamic> delete(String path) async {
    final res = await _client.delete(_uri(path));
    return _handle(res);
  }

  dynamic _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.body.isEmpty) return null;
      return jsonDecode(res.body);
    }
    String message = res.body;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] != null) {
        message = decoded['error'].toString();
      }
    } catch (_) {
      // body wasn't JSON — use raw text as-is
    }
    throw ApiException(res.statusCode, message);
  }
}
