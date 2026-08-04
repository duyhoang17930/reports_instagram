import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

class AppSettings {
  final String userId;
  final bool followersHistoryEnabled;
  final bool followingHistoryEnabled;
  final bool restrictedAccountsHistoryEnabled;
  final bool deletedAccountsHistoryEnabled;

  const AppSettings({
    required this.userId,
    this.followersHistoryEnabled = true,
    this.followingHistoryEnabled = true,
    this.restrictedAccountsHistoryEnabled = true,
    this.deletedAccountsHistoryEnabled = true,
  });

  AppSettings copyWith({
    String? userId,
    bool? followersHistoryEnabled,
    bool? followingHistoryEnabled,
    bool? restrictedAccountsHistoryEnabled,
    bool? deletedAccountsHistoryEnabled,
  }) {
    return AppSettings(
      userId: userId ?? this.userId,
      followersHistoryEnabled: followersHistoryEnabled ?? this.followersHistoryEnabled,
      followingHistoryEnabled: followingHistoryEnabled ?? this.followingHistoryEnabled,
      restrictedAccountsHistoryEnabled: restrictedAccountsHistoryEnabled ?? this.restrictedAccountsHistoryEnabled,
      deletedAccountsHistoryEnabled: deletedAccountsHistoryEnabled ?? this.deletedAccountsHistoryEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'followersHistoryEnabled': followersHistoryEnabled,
      'followingHistoryEnabled': followingHistoryEnabled,
      'restrictedAccountsHistoryEnabled': restrictedAccountsHistoryEnabled,
      'deletedAccountsHistoryEnabled': deletedAccountsHistoryEnabled,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      userId: json['userId'] as String? ?? '',
      followersHistoryEnabled: json['followersHistoryEnabled'] as bool? ?? true,
      followingHistoryEnabled: json['followingHistoryEnabled'] as bool? ?? true,
      restrictedAccountsHistoryEnabled: json['restrictedAccountsHistoryEnabled'] as bool? ?? true,
      deletedAccountsHistoryEnabled: json['deletedAccountsHistoryEnabled'] as bool? ?? true,
    );
  }

  factory AppSettings.generate() {
    // Generate a short unique ID (like GQ3996UHFSGNWDXD88IBPZ)
    final uuid = const Uuid().v4().replaceAll('-', '').toUpperCase();
    // Take first 18 characters for a shorter ID
    final shortId = uuid.substring(0, 18);
    // Format as GQ + 16 chars
    final formattedId = 'GQ$shortId';

    return AppSettings(
      userId: formattedId,
    );
  }
}

abstract class AppSettingsStore {
  Future<AppSettings> readSettings();
  Future<void> saveSettings(AppSettings settings);
}

class AppSettingsStorage implements AppSettingsStore {
  AppSettingsStorage({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _settingsKey = 'app_settings_v1';

  final FlutterSecureStorage _secureStorage;

  @override
  Future<AppSettings> readSettings() async {
    try {
      final rawValue = await _secureStorage.read(key: _settingsKey);
      if (rawValue == null || rawValue.isEmpty) {
        // Generate new settings with a new user ID
        final newSettings = AppSettings.generate();
        await saveSettings(newSettings);
        return newSettings;
      }

      final decoded = jsonDecode(rawValue);
      if (decoded is! Map<String, dynamic>) {
        final newSettings = AppSettings.generate();
        await saveSettings(newSettings);
        return newSettings;
      }

      return AppSettings.fromJson(decoded);
    } catch (e) {
      final newSettings = AppSettings.generate();
      await saveSettings(newSettings);
      return newSettings;
    }
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _secureStorage.write(
      key: _settingsKey,
      value: jsonEncode(settings.toJson()),
    );
  }
}
