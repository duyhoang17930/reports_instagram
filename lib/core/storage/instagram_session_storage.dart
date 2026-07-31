import 'dart:convert';

import '../errors/app_exception.dart';
import '../../features/instagram/instagram_models.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class InstagramSessionStore {
  Future<InstagramSession?> readSession();

  Future<void> saveSession(InstagramSession session);

  Future<void> clearSession();
}

class InstagramSessionStorage implements InstagramSessionStore {
  InstagramSessionStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _sessionKey = 'instagram_session_v1';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<InstagramSession?> readSession() async {
    try {
      final rawValue = await _secureStorage.read(key: _sessionKey);
      if (rawValue == null || rawValue.isEmpty) {
        return null;
      }

      final decoded = jsonDecode(rawValue);
      if (decoded is! Map<String, dynamic>) {
        throw const AppException(
          AppExceptionType.secureStorageFailure,
          'Stored Instagram session payload was not a JSON object.',
        );
      }

      final session = InstagramSession.fromJson(decoded);
      return session.hasRequiredCookies ? session : null;
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to read the Instagram session from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> saveSession(InstagramSession session) async {
    try {
      await _secureStorage.write(
        key: _sessionKey,
        value: jsonEncode(session.toJson()),
      );
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to save the Instagram session to secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> clearSession() async {
    try {
      await _secureStorage.delete(key: _sessionKey);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to clear the Instagram session from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}
