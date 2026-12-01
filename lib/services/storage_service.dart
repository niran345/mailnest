import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/account.dart';
import '../models/app_settings.dart';

/// Everything is stored in the phone's secure keystore
/// (Android Keystore / iOS Keychain). Nothing leaves the device.
class StorageService {
  static const _storage = FlutterSecureStorage();
  static const _accountKey = 'mailnest.account';
  static const _settingsKey = 'mailnest.settings';

  Future<MailAccount?> loadAccount() async {
    try {
      final raw = await _storage.read(key: _accountKey);
      if (raw == null) return null;
      return MailAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveAccount(MailAccount account) =>
      _storage.write(key: _accountKey, value: jsonEncode(account.toJson()));

  Future<void> deleteAccount() => _storage.delete(key: _accountKey);

  Future<AppSettings> loadSettings() async {
    try {
      final raw = await _storage.read(key: _settingsKey);
      if (raw == null) return const AppSettings();
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) =>
      _storage.write(key: _settingsKey, value: jsonEncode(settings.toJson()));
}
