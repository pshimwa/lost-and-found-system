import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiService {
  ApiService._(this._dio);

  final Dio _dio;

  static Future<ApiService> create() async {
    final baseUrl = await _resolveBaseUrl();
    return ApiService._(
      Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          contentType: Headers.jsonContentType,
          responseType: ResponseType.json,
        ),
      ),
    );
  }

  static Future<String> _resolveBaseUrl() async {
    const configuredBaseUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredBaseUrl.isNotEmpty) {
      return configuredBaseUrl;
    }

    if (kIsWeb) {
      return 'http://localhost:3000';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return _resolveAndroidBaseUrl();
    }

    return 'http://localhost:3000';
  }

  static Future<String> _resolveAndroidBaseUrl() async {
    const candidates = <String>[
      'http://10.0.2.2:3000',
      'http://10.0.3.2:3000',
      'http://localhost:3000',
    ];

    for (final candidate in candidates) {
      if (await _canReach(candidate)) {
        return candidate;
      }
    }

    return candidates.first;
  }

  static Future<bool> _canReach(String baseUrl) async {
    final probe = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 2),
        receiveTimeout: const Duration(seconds: 2),
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    try {
      final response = await probe.get<Object?>('/health');
      return response.statusCode != null && response.statusCode! < 500;
    } on DioException {
      return false;
    } finally {
      probe.close(force: true);
    }
  }

  Dio get client => _dio;

  void setToken(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
      return;
    }
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }
}
