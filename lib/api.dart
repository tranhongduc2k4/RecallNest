import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef Json = Map<String, dynamic>;

Json object(Object? value) => value is Json ? value : <String, dynamic>{};
List<Json> rows(Object? value) =>
    value is List ? value.whereType<Json>().toList() : <Json>[];
List<Object?> items(Object? value) => value is List ? value : const [];
String label(Object? value, [String fallback = '']) =>
    value == null || value.toString().isEmpty ? fallback : value.toString();

class ApiException implements Exception {
  const ApiException(this.message, [this.status]);
  final String message;
  final int? status;

  @override
  String toString() => message;
}

class Api {
  Api({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = const FlutterSecureStorage();
  final _sessionExpired = StreamController<void>.broadcast();
  static const _tokenKey = 'food_ai_token';
  String? _token;

  Stream<void> get sessionExpired => _sessionExpired.stream;

  static String get baseUrl {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) {
      return configured.replaceFirst(RegExp(r'/+$'), '');
    }
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return android ? 'http://10.0.2.2:5000/api' : 'http://localhost:5000/api';
  }

  WebSocketChannel? subscribeToNotifications(Object userId) {
    final token = _token;
    if (token == null) return null;
    const configured = String.fromEnvironment('WS_BASE_URL');
    final apiUri = Uri.parse(baseUrl);
    final base = configured.isEmpty
        ? apiUri
              .replace(
                scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
                path: apiUri.path.replaceFirst(RegExp(r'/api$'), '/ws'),
              )
              .toString()
        : configured.replaceFirst(RegExp(r'/+$'), '');
    final channel = WebSocketChannel.connect(
      Uri.parse('$base/notifications/$userId'),
    );
    channel.ready.then<void>((_) => channel.sink.add(token)).ignore();
    return channel;
  }

  Future<Json?> restore() async {
    _token = await _storage.read(key: _tokenKey);
    if (_token == null) return null;
    try {
      return object(await get('/auth/me'));
    } on ApiException catch (error) {
      if (error.status == 403) {
        await signOut();
      } else if (error.status != 401) {
        rethrow;
      }
      return null;
    }
  }

  Future<Json> signIn(String username, String password) async {
    final request = http.Request('POST', _uri('/auth/login'))
      ..bodyFields = {'username': username, 'password': password};
    final result = object(await _send(request));
    final token = result['access_token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Máy chủ không trả về phiên đăng nhập.');
    }
    _token = token;
    try {
      final profile = object(await get('/auth/me'));
      await _storage.write(key: _tokenKey, value: token);
      return profile;
    } catch (_) {
      _token = null;
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
    _token = null;
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Future<Object?> get(String path, {Map<String, String>? query}) =>
      call('GET', path, query: query);

  Future<Object?> call(
    String method,
    String path, {
    Json? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 30),
  }) {
    final request = http.Request(method, _uri(path, query));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    return _send(request, timeout);
  }

  Future<Object?> upload(
    String method,
    String path, {
    Map<String, String> fields = const {},
    Map<String, List<XFile>> files = const {},
  }) async {
    final request = http.MultipartRequest(method, _uri(path));
    request.fields.addAll(fields);
    for (final entry in files.entries) {
      for (final file in entry.value) {
        request.files.add(
          http.MultipartFile(
            entry.key,
            file.openRead(),
            await file.length(),
            filename: file.name,
          ),
        );
      }
    }
    return _send(request, const Duration(minutes: 2));
  }

  Future<Object?> _send(
    http.BaseRequest request, [
    Duration timeout = const Duration(seconds: 30),
  ]) async {
    request.headers['Accept'] = 'application/json';
    final token = _token;
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('Máy chủ phản hồi quá chậm. Vui lòng thử lại.');
    } on http.ClientException {
      throw const ApiException('Không thể kết nối với máy chủ.');
    }
    if (response.statusCode == 401 && token != null && token == _token) {
      _token = null;
      try {
        await _storage.delete(key: _tokenKey);
      } catch (error) {
        debugPrint(
          'Không thể xóa phiên đã hết hạn khỏi bộ nhớ: ${error.runtimeType}',
        );
      }
      if (_token == null && !_sessionExpired.isClosed) {
        _sessionExpired.add(null);
      }
      throw const ApiException(
        'Phiên đã hết hạn. Vui lòng đăng nhập lại.',
        401,
      );
    }
    final Object? decoded;
    try {
      decoded = response.bodyBytes.isEmpty
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('Phản hồi máy chủ không hợp lệ.', response.statusCode);
    }
    final data = object(decoded);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = data['detail'];
      final message = detail is List
          ? detail
                .map((item) => label(object(item)['msg'], label(item)))
                .join(', ')
          : label(
              detail,
              label(data['message'], 'Lỗi máy chủ (${response.statusCode}).'),
            );
      throw ApiException(message, response.statusCode);
    }
    return data['status'] == 'success' && data.containsKey('data')
        ? data['data']
        : decoded;
  }

  void close() {
    _client.close();
    unawaited(_sessionExpired.close());
  }
}
