import 'package:app/core/models/models.dart';
import 'package:app/core/network/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.apiService);

  final ApiService apiService;

  AppUser? _user;
  String? _token;
  String? _refreshToken;
  bool _busy = false;
  String? _error;

  AppUser? get user => _user;
  String? get token => _token;
  String? get role => _user?.role;
  bool get isBusy => _busy;
  bool get isAuthenticated => _token != null;
  String? get error => _error;

  String get homeRoute {
    switch (_user?.role) {
      case 'ADMIN':
      case 'SUPERVISOR':
        return '/admin';
      case 'STAFF':
        return '/staff';
      default:
        return '/public';
    }
  }

  Future<bool> login({required String email, required String password}) async {
    _busy = true;
    _error = null;
    notifyListeners();

    try {
      final response = await apiService.client.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email, 'password': password},
      );

      _token = response.data?['token'] as String?;
      _refreshToken = response.data?['refresh_token'] as String?;
      final userJson = response.data?['user'] as Map<String, dynamic>?;
      if (_token == null || userJson == null) {
        _error = 'Login response was incomplete.';
        _busy = false;
        notifyListeners();
        return false;
      }

      _user = AppUser.fromJson(userJson);
      apiService.setToken(_token);
      _busy = false;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      _error = _extractApiError(e) ?? 'Login failed.';
      _busy = false;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Login failed.';
      _busy = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    final token = _token;
    final refresh = _refreshToken;

    _token = null;
    _refreshToken = null;
    _user = null;
    _error = null;
    apiService.setToken(null);
    notifyListeners();

    if (token != null) {
      try {
        await apiService.client.post<Map<String, dynamic>>(
          '/auth/logout',
          data: {'refresh_token': refresh},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      } catch (_) {
        // Client-side logout still succeeds if server call fails.
      }
    }
  }

  Future<bool> updateOwnName(String fullName) async {
    final value = fullName.trim();
    if (_user == null || value.isEmpty) {
      return false;
    }

    _busy = true;
    _error = null;
    notifyListeners();

    try {
      final response = await apiService.client.patch<Map<String, dynamic>>(
        '/auth/me',
        data: {'full_name': value},
      );

      final userJson = response.data?['user'];
      if (userJson is Map<String, dynamic>) {
        _user = AppUser.fromJson(userJson);
      } else {
        _user = _user?.copyWith(fullName: value);
      }

      _busy = false;
      notifyListeners();
      return true;
    } on DioException catch (e) {
      _error = _extractApiError(e) ?? 'Profile update failed.';
      _busy = false;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Profile update failed.';
      _busy = false;
      notifyListeners();
      return false;
    }
  }

  String? _extractApiError(DioException exception) {
    final data = exception.response?.data;
    if (data is Map<String, dynamic>) {
      return data['message'] as String?;
    }
    return null;
  }
}
