import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_storage.dart';
import '../domain/user_model.dart';

class AuthRepository {
  final ApiClient _client;

  AuthRepository([ApiClient? client]) : _client = client ?? ApiClient();

  Future<UserModel> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.login,
        data: {
          'email': identifier.trim(),
          'identifier': identifier.trim(),
          'password': password,
        },
      );

      if (response.data['success'] == true) {
        final token = response.data['token'] as String;
        final userData = response.data['user'] as Map<String, dynamic>;
        final user = UserModel.fromJson(userData);

        await SecureStorageService.instance.saveToken(token);
        await SecureStorageService.instance.saveUserData(jsonEncode(user.toJson()));

        return user;
      } else {
        throw Exception(response.data['message'] ?? 'Login failed');
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.message ?? 'Login request failed';
      throw Exception(msg);
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<UserModel?> checkCurrentUser() async {
    final token = await SecureStorageService.instance.getToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _client.dio.get(ApiConstants.me);
      if (response.data['success'] == true) {
        final user = UserModel.fromJson(response.data['user']);
        await SecureStorageService.instance.saveUserData(jsonEncode(user.toJson()));
        return user;
      }
    } catch (e) {
      debugPrint('Error validating token: $e');
      if (e is DioException) {
        final status = e.response?.statusCode;
        if (status == 401 || status == 403) {
          // Token is definitively invalid or expired on server; force clean logout
          await SecureStorageService.instance.clearAll();
          return null;
        }
      }
      final cachedJson = await SecureStorageService.instance.getUserData();
      if (cachedJson != null) {
        try {
          return UserModel.fromJson(jsonDecode(cachedJson));
        } catch (_) {}
      }
    }
    return null;
  }

  Future<void> logout() async {
    try {
      await _client.dio.post(ApiConstants.logout);
    } catch (_) {}
    await SecureStorageService.instance.clearAll();
  }
}
