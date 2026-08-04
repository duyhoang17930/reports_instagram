import 'dart:convert';

import '../errors/app_exception.dart';
import '../../features/instagram/instagram_models.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class InstagramSessionStore {
  Future<InstagramSession?> readSession();

  Future<void> saveSession(InstagramSession session);

  Future<void> clearSession();

  Future<List<InstagramSession>> readAccounts();
  Future<void> saveAccount(InstagramSession session);
  Future<void> removeAccount(String username);
  Future<void> setActiveAccount(String username);
  Future<String?> getActiveUsername();
  Future<void> clearAllAccounts();
}

class InstagramSessionStorage implements InstagramSessionStore {
  InstagramSessionStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _sessionKey = 'instagram_session_v1';
  static const String _accountsKey = 'instagram_accounts_v1';
  static const String _activeAccountKey = 'instagram_active_account_v1';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<InstagramSession?> readSession() async {
    try {
      // FIRST: Check the active account from accounts list (most reliable after switching)
      final activeIdentifier = await getActiveUsername();
      if (activeIdentifier != null) {
        final accounts = await readAccounts();
        // Try to match by userId first (more reliable)
        for (final account in accounts) {
          if (account.instagramUserId == activeIdentifier && account.hasRequiredCookies) {
            // Also update legacy key to match
            await _secureStorage.write(
              key: _sessionKey,
              value: jsonEncode(account.toJson()),
            );
            return account;
          }
        }
        // If not found by userId, try to match by username (with null check)
        for (final account in accounts) {
          if (account.username != null && account.username == activeIdentifier && account.hasRequiredCookies) {
            // Also update legacy key to match
            await _secureStorage.write(
              key: _sessionKey,
              value: jsonEncode(account.toJson()),
            );
            return account;
          }
        }
      }

      // Fall back to legacy key if no active account set
      final rawValue = await _secureStorage.read(key: _sessionKey);
      if (rawValue != null && rawValue.isNotEmpty) {
        final decoded = jsonDecode(rawValue);
        if (decoded is Map<String, dynamic>) {
          final session = InstagramSession.fromJson(decoded);
          if (session.hasRequiredCookies) {
            return session;
          }
        }
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  @override
  Future<void> saveSession(InstagramSession session) async {
    try {
      // Save as active account
      await saveAccount(session);
      // Use username if available, otherwise use userId
      await setActiveAccount(session.username ?? session.instagramUserId);

      // Also save to legacy key as fallback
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
      final activeUsername = await getActiveUsername();
      if (activeUsername != null) {
        await removeAccount(activeUsername);
      }
      await _secureStorage.delete(key: _activeAccountKey);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to clear the Instagram session from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<List<InstagramSession>> readAccounts() async {
    try {
      final rawValue = await _secureStorage.read(key: _accountsKey);
      if (rawValue == null || rawValue.isEmpty) {
        return [];
      }
      final decoded = jsonDecode(rawValue);
      if (decoded is! List) {
        return [];
      }
      final accounts = <InstagramSession>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          accounts.add(InstagramSession.fromJson(item));
        }
      }

      // Clean up invalid accounts (those with null username and empty userId)
      // and deduplicate by userId
      final validAccounts = <String, InstagramSession>{};
      for (final account in accounts) {
        // Skip accounts with no valid identifier
        if ((account.username == null || account.username!.isEmpty) &&
            (account.instagramUserId.isEmpty)) {
          continue;
        }
        // Use userId as key to deduplicate, keeping the last one
        final key = account.instagramUserId.isNotEmpty
            ? account.instagramUserId
            : account.username;
        if (key != null && key.isNotEmpty) {
          validAccounts[key] = account;
        }
      }

      // If we cleaned up some accounts, save the cleaned list
      if (validAccounts.length != accounts.length) {
        final cleanedList = validAccounts.values.toList();
        await _saveAccountsList(cleanedList);
        return cleanedList;
      }

      return accounts;
    } catch (e) {
      return [];
    }
  }

  Future<void> _saveAccountsList(List<InstagramSession> accounts) async {
    final accountsJson = accounts.map((a) => a.toJson()).toList();
    await _secureStorage.write(
      key: _accountsKey,
      value: jsonEncode(accountsJson),
    );
  }

  @override
  Future<void> saveAccount(InstagramSession session) async {
    try {
      // Get existing accounts (with cleanup applied)
      final accounts = await readAccounts();

      // Skip if we already have this userId
      for (final existing in accounts) {
        if (existing.instagramUserId == session.instagramUserId) {
          // Account already exists, don't add duplicate
          return;
        }
      }

      // Use username if available, otherwise use userId as fallback
      final effectiveUsername = session.username ?? session.instagramUserId;

      // Create a new session with the effective username set
      final sessionWithUsername = InstagramSession(
        cookies: session.cookies,
        instagramUserId: session.instagramUserId,
        username: effectiveUsername,
        profilePictureUrl: session.profilePictureUrl,
        browserUserAgent: session.browserUserAgent,
        secChUa: session.secChUa,
        secChUaMobile: session.secChUaMobile,
        secChUaPlatform: session.secChUaPlatform,
        xIgWwwClaim: session.xIgWwwClaim,
        xWebSessionId: session.xWebSessionId,
        fbDtsg: session.fbDtsg,
        jazoest: session.jazoest,
        lsd: session.lsd,
        capturedAt: session.capturedAt,
        lastValidatedAt: session.lastValidatedAt,
      );

      // Add new account
      accounts.add(sessionWithUsername);

      // Save accounts list
      await _saveAccountsList(accounts);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to save the Instagram account to secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> removeAccount(String identifier) async {
    try {
      final accounts = await readAccounts();
      // Remove by matching username OR userId
      accounts.removeWhere((a) =>
          a.username == identifier ||
          a.instagramUserId == identifier);

      final accountsJson = accounts.map((a) => a.toJson()).toList();
      await _secureStorage.write(
        key: _accountsKey,
        value: jsonEncode(accountsJson),
      );

      // If removed active account, clear active
      final activeUsername = await getActiveUsername();
      if (activeUsername == identifier) {
        await _secureStorage.delete(key: _activeAccountKey);
      }
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to remove the Instagram account from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> setActiveAccount(String username) async {
    await _secureStorage.write(key: _activeAccountKey, value: username);
  }

  @override
  Future<String?> getActiveUsername() async {
    return await _secureStorage.read(key: _activeAccountKey);
  }

  @override
  Future<void> clearAllAccounts() async {
    try {
      await _secureStorage.delete(key: _accountsKey);
      await _secureStorage.delete(key: _activeAccountKey);
      await _secureStorage.delete(key: _sessionKey);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.secureStorageFailure,
        'Failed to clear all accounts from secure storage.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}
