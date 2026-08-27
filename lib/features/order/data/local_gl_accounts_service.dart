import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/cached_gl_accounts.dart';

class LocalGlAccountsService {
  LocalGlAccountsService({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;
  static const _storageKey = 'cached_gl_accounts';

  Future<SharedPreferences> get _preferences async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> save(CachedGlAccounts accounts) async {
    final prefs = await _preferences;
    await prefs.setString(_storageKey, jsonEncode(accounts.toJson()));
  }

  Future<CachedGlAccounts?> load() async {
    final prefs = await _preferences;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      return CachedGlAccounts.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await _preferences;
    await prefs.remove(_storageKey);
  }
}
