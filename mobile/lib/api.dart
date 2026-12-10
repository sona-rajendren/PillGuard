import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'data.dart';
import 'demo_store.dart';
import 'notifications.dart';

String get defaultBaseUrl {
  const override = String.fromEnvironment('API_URL');
  if (override.isNotEmpty) return override;
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return 'http://${android ? '10.91.111.167' : 'localhost'}:5000/api';
}

class Api {
  static const _storage = FlutterSecureStorage();
  static final userN = ValueNotifier<Json?>(null);
  static final _sample = DemoStore();
  static String baseUrl = defaultBaseUrl;
  static String? _token;
  static bool demo = false;
  static int _generation = 0;
  static Json get user => userN.value!;
  static String get role => user['role'];
  static String get userId => user['_id'];

  static String normalizeUrl(String input) {
    var value = input.trim();
    if (value.isEmpty) value = defaultBaseUrl;
    if (!value.contains('://')) value = 'http://$value';
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.hasQuery ||
        uri.host.contains(RegExp(r'\s'))) {
      throw const ApiException('Enter an HTTP or HTTPS server address.');
    }
    value = uri.toString().replaceFirst(RegExp(r'/+$'), '');
    return value.endsWith('/api') ? value : '$value/api';
  }

  static Future<void> setBaseUrl(String input) async {
    final normalized = normalizeUrl(input);
    if (!kIsWeb) await _storage.write(key: 'baseUrl', value: normalized);
    baseUrl = normalized;
  }

  static Future<bool> ping(String input) async {
    final address = normalizeUrl(input);
    try {
      final r = await http
          .get(Uri.parse('$address/health'))
          .timeout(const Duration(seconds: 6));
      return r.statusCode == 200 && jsonDecode(r.body)['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> autoDetectServer() async {
    final candidates = [
      'http://10.91.111.167:5000/api',
      'http://127.0.0.1:5000/api',
      'http://10.0.2.2:5000/api',
      'http://localhost:5000/api',
    ];
    for (final c in candidates) {
      if (await ping(c)) return c;
    }
    return null;
  }

  static Future<void> load() async {
    if (kIsWeb) return;
    final saved = await _storage.read(key: 'baseUrl');
    if (saved != null) {
      baseUrl = normalizeUrl(saved);
    } else {
      final detected = await autoDetectServer();
      if (detected != null) baseUrl = detected;
    }
    final savedSession = await _storage.read(key: 'session');
    if (savedSession != null) {
      final session = jsonDecode(savedSession) as Json;
      _token = session['token'];
      userN.value = session['user'] as Json;
    }
  }

  static void startDemo(String role) {
    _generation++;
    demo = true;
    _token = null;
    userN.value = DemoStore.users[role]!;
  }

  static Future<void> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});
  static Future<void> register(Json body) =>
      _authenticate('/auth/register', body);

  static Future<void> _authenticate(String path, Json body) async {
    final session = await post(path, body) as Json;
    if (!kIsWeb) {
      await _storage.write(key: 'session', value: jsonEncode(session));
    }
    _generation++;
    demo = false;
    _token = session['token'];
    userN.value = session['user'] as Json;
  }

  static Future<void> logout() async {
    if (userN.value == null) return;
    final wasLive = !demo;
    _generation++;
    if (wasLive && !kIsWeb) await _storage.delete(key: 'session');
    _token = null;
    demo = false;
    userN.value = null;
    if (wasLive) await Notifier.clear();
  }

  static Future<dynamic> _response(
    Future<http.Response> Function() send,
    int generation,
  ) async {
    late final http.Response response;
    try {
      response = await send().timeout(const Duration(seconds: 45));
    } catch (_) {
      final detected = await autoDetectServer();
      if (detected != null && detected != baseUrl) {
        baseUrl = detected;
        if (!kIsWeb) await _storage.write(key: 'baseUrl', value: baseUrl);
        try {
          response = await send().timeout(const Duration(seconds: 15));
        } catch (_) {
          throw ApiException(
            'Could not reach $baseUrl. Check the server address and connection.',
          );
        }
      } else {
        throw ApiException(
          'Could not reach $baseUrl. Check the server address and connection.',
        );
      }
    }
    if (generation != _generation) throw const ApiException('Session changed.');
    dynamic value;
    try {
      if (response.bodyBytes.isNotEmpty) {
        value = jsonDecode(utf8.decode(response.bodyBytes));
      }
    } on FormatException {
      throw ApiException(
        'Server returned an unreadable reply (HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode == 401 && _token != null) await logout();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        value is Map && value['message'] is String
            ? value['message']
            : 'Server error (${response.statusCode}).',
      );
    }
    return value;
  }

  static Future<dynamic> _request(
    String method,
    String path, [
    Json body = const {},
  ]) async {
    if (demo) {
      return jsonDecode(jsonEncode(_sample.request(role, method, path, body)));
    }
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (method == 'PUT' || method == 'POST') {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    return _response(
      () async => http.Response.fromStream(await req.send()),
      _generation,
    );
  }

  static Future<dynamic> get(String path) => _request('GET', path);
  static Future<dynamic> post(String path, Json body) =>
      _request('POST', path, body);
  static Future<dynamic> put(String path, Json body) =>
      _request('PUT', path, body);
  static Future<dynamic> delete(String path) => _request('DELETE', path);

  static Future<dynamic> upload(
    String path,
    String field,
    XFile photo, {
    String? patientId,
  }) async {
    if (demo) throw const ApiException('Photos require a live server.');
    final generation = _generation;
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    req.headers['Authorization'] = 'Bearer $_token';
    if (patientId != null) req.fields['patientId'] = patientId;
    if (await photo.length() > 5 * 1024 * 1024) {
      throw const ApiException('Choose a photo smaller than 5 MB.');
    }
    final bytes = await photo.readAsBytes();
    final mime = switch (bytes) {
      [0xff, 0xd8, 0xff, ...] => 'image/jpeg',
      [0x89, 0x50, 0x4e, 0x47, ...] => 'image/png',
      [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'image/webp',
      _ => throw const ApiException('Choose a JPEG, PNG or WebP photo.'),
    };
    req.files.add(
      http.MultipartFile.fromBytes(
        field,
        bytes,
        filename: photo.name,
        contentType: MediaType.parse(mime),
      ),
    );
    if (generation != _generation) throw const ApiException('Session changed.');
    return _response(
      () async => http.Response.fromStream(await req.send()),
      generation,
    );
  }
}
