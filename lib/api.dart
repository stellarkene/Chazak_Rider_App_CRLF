import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

final navigatorKey = GlobalKey<NavigatorState>();

class Api {
  static const _tokenKey = 'auth_token';
  static const _nameKey = 'rider_name';

  static String riderName = '';

  static final Dio _dio = Dio(BaseOptions(
    baseUrl: apiBaseUrl,
    headers: {'Accept': 'application/json'},
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
  ))
    ..interceptors.add(InterceptorsWrapper(
      onError: (e, handler) async {
        // Token rejected (account removed, token revoked): go back to the login screen
        final expired = e.response?.statusCode == 401 && e.requestOptions.path != '/login';
        if (expired) {
          await _clearSession();
          navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
        }
        handler.next(e);
      },
    ));

  // ---- session ----

  static Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    riderName = prefs.getString(_nameKey) ?? '';
    if (token == null) return false;

    _dio.options.headers['Authorization'] = 'Bearer $token';
    return true;
  }

  static Future<void> login(String email, String password) async {
    final res = await _dio.post('/login', data: {'email': email, 'password': password});

    final token = res.data['token'] as String;
    riderName = (res.data['name'] ?? '') as String;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_nameKey, riderName);

    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  static Future<void> logout() async {
    try {
      await _dio.post('/rider/logout');
    } catch (_) {
      // offline or already expired: still sign out locally
    }
    await _clearSession();
  }

  static Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_nameKey);
    _dio.options.headers.remove('Authorization');
  }

  // ---- deliveries ----

  static Future<List<Map<String, dynamic>>> myOrders() async {
    final res = await _dio.get('/rider/orders');
    return List<Map<String, dynamic>>.from(res.data);
  }

  /// Sends the scanned QR content + scan time. Returns the delivery id for the signature step.
  static Future<int> scanOrder(Map<String, dynamic> payload) async {
    final res = await _dio.post('/rider/scan', data: {
      ...payload,
      'scanned_at': DateTime.now().toUtc().toIso8601String(),
    });
    return res.data['delivery_id'] as int;
  }

  static Future<void> uploadSignature(int deliveryId, Uint8List png) async {
    final form = FormData.fromMap({
      'signature': MultipartFile.fromBytes(png, filename: 'signature.png'),
    });
    await _dio.post('/rider/deliveries/$deliveryId/signature', data: form);
  }
}

/// Turns any error into a message a rider can read
String errorMessage(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) return data['message'].toString();

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'Cannot reach the server. Check your connection.';
      default:
        return e.message ?? 'Something went wrong.';
    }
  }
  return e.toString();
}