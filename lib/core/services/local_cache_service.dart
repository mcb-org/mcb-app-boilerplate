import 'dart:convert';

import 'secure_storage_service.dart';

/// Tenant- and user-scoped local cache.
///
/// Keys are always namespaced as `<tenantId>:<userId>:<key>` so data from one
/// account or tenant can never be read by another on a shared field device.
/// Swap the backing store for Hive/SQLite later without touching feature code.
class LocalCacheService {
  LocalCacheService(this._storage);

  final SecureStorageService _storage;

  String? _scope;

  /// Sets the cache scope after sign-in/restore and clears it on sign-out.
  void setScope({required String userId, String? tenantId}) {
    _scope = '${tenantId ?? 'global'}:$userId';
  }

  void clearScope() {
    _scope = null;
  }

  String _key(String key) {
    final scope = _scope;
    if (scope == null) {
      throw StateError('LocalCacheService scope is not set');
    }
    return '$scope:$key';
  }

  Future<void> writeJson(String key, Object value) async {
    await _storage.writeCache(_key(key), jsonEncode(value));
  }

  Future<dynamic> readJson(String key) async {
    final raw = await _storage.readCache(_key(key));
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> remove(String key) async {
    await _storage.deleteCache(_key(key));
  }

  /// Wipes every cached entry. Called on logout and tenant switch.
  Future<void> clearAll() async {
    clearScope();
    await _storage.clearAll();
  }
}
