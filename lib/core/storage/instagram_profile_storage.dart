import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../errors/app_exception.dart';
import '../../features/profile/profile_models.dart';

abstract class InstagramProfileStore {
  Future<InstagramUserProfile?> readProfile();
  Future<void> saveProfile(InstagramUserProfile profile);
  Future<void> clearProfile();
}

class InstagramProfileStorage implements InstagramProfileStore {
  InstagramProfileStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _profileKey = 'instagram_profile_v1';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<InstagramUserProfile?> readProfile() async {
    try {
      final rawValue = await _secureStorage.read(key: _profileKey);
      if (rawValue == null || rawValue.isEmpty) {
        return null;
      }

      final decoded = jsonDecode(rawValue);
      if (decoded is! Map<String, dynamic>) {
        throw const AppException(
          AppExceptionType.secureStorageFailure,
          'Stored Instagram profile payload was not a JSON object.',
        );
      }

      return InstagramUserProfile.fromJson(decoded);
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to read the Instagram profile from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> saveProfile(InstagramUserProfile profile) async {
    try {
      final encoded = jsonEncode(profile);
      await _secureStorage.write(key: _profileKey, value: encoded);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to save the Instagram profile to secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> clearProfile() async {
    try {
      await _secureStorage.delete(key: _profileKey);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to clear the Instagram profile from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}
