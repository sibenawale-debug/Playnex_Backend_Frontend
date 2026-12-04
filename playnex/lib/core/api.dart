import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pass at build time: --dart-define=API_BASE_URL=http://10.0.2.2:8080
const String kApiBase =
    String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080');

class ApiException implements Exception {
  final int? status;
  final String message;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Central API client. Backend replies { status, data, message }; every
/// method returns the `data` part and throws [ApiException] on failure.
class Api {
  Api._();
  static final Api i = Api._();

  final _store = const FlutterSecureStorage();
  void Function()? onUnauthorized;

  /// `message` of the last successful backend reply (e.g. refund notes).
  String? lastMessage;

  late final Dio dio = Dio(BaseOptions(
    baseUrl: '$kApiBase/api',
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 25),
    headers: {'Accept': 'application/json'},
  ))
    ..interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) async {
        final t = await _store.read(key: 'jwt');
        if (t != null) o.headers['Authorization'] = 'Bearer $t';
        h.next(o);
      },
      onError: (e, h) {
        final hadToken = e.requestOptions.headers.containsKey('Authorization');
        if (e.response?.statusCode == 401 && hadToken) onUnauthorized?.call();
        h.next(e);
      },
    ));

  Future<String?> token() => _store.read(key: 'jwt');
  Future<void> saveToken(String t) => _store.write(key: 'jwt', value: t);
  Future<void> clearToken() => _store.delete(key: 'jwt');

  Future<dynamic> _run(Future<Response> Function() f) async {
    try {
      final r = await f();
      final b = r.data;
      if (b is Map) lastMessage = b['message']?.toString();
      if (b is Map && b.containsKey('data')) return b['data'];
      return b;
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  Future<dynamic> get(String p, {Map<String, dynamic>? q}) =>
      _run(() => dio.get(p, queryParameters: q));
  Future<dynamic> post(String p, {Object? body}) =>
      _run(() => dio.post(p, data: body ?? {}));
  Future<dynamic> patch(String p, {Object? body}) =>
      _run(() => dio.patch(p, data: body ?? {}));
  Future<dynamic> delete(String p) => _run(() => dio.delete(p));
  Future<dynamic> postForm(String p, FormData f) =>
      _run(() => dio.post(p, data: f));

  ApiException _toException(DioException e) {
    final code = e.response?.statusCode;
    final d = e.response?.data;
    if (d is Map && d['message'] is String && (d['message'] as String).isNotEmpty) {
      return ApiException(d['message'] as String, code);
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException('The server took too long to respond. Please try again.');
      case DioExceptionType.connectionError:
        return ApiException('Cannot reach the Playnex server. Check your connection.');
      default:
    }
    switch (code) {
      case 400:
        return ApiException('Invalid request.', code);
      case 401:
        return ApiException('Please sign in again.', code);
      case 403:
        return ApiException('You do not have permission to do that.', code);
      case 404:
        return ApiException('Not found.', code);
      case 409:
        return ApiException('This conflicts with the current booking state.', code);
      case 429:
        return ApiException('Too many requests. Please wait a moment.', code);
    }
    if (code != null && code >= 500) {
      return ApiException('Server error. Please try again later.', code);
    }
    return ApiException('Something went wrong. Please try again.', code);
  }
}

/// Backend-relative URLs such as /uploads/profiles/x.webp.
String assetUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http')) return path;
  return '$kApiBase$path';
}

/// Emulator-only helper (not needed for Khalti, whose checkout URL is on khalti.com).
/// A localhost URL is rewritten to the configured API host (10.0.2.2).
String fixCheckoutUrl(String url) {
  final u = Uri.parse(url);
  if (u.host == 'localhost' || u.host == '127.0.0.1') {
    final b = Uri.parse(kApiBase);
    return u.replace(host: b.host, port: b.hasPort ? b.port : null).toString();
  }
  return url;
}
