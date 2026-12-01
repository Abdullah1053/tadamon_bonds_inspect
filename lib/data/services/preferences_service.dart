import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../models/sync_models.dart';

class PreferencesService {
  PreferencesService._();

  static final PreferencesService instance = PreferencesService._();

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _store async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String> getBaseUrl() async {
    final prefs = await _store;
    final value = prefs.getString(AppConstants.prefBaseUrl);
    if (value == null || value.trim().isEmpty) {
      return AppConstants.defaultBaseUrl;
    }
    return value.trim();
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await _store;
    await prefs.setString(AppConstants.prefBaseUrl, url.trim());
  }

  Future<String> getApiKey() async {
    final prefs = await _store;
    return prefs.getString(AppConstants.prefApiKey) ?? '';
  }

  Future<void> setApiKey(String apiKey) async {
    final prefs = await _store;
    await prefs.setString(AppConstants.prefApiKey, apiKey.trim());
  }

  Future<String?> getLastSyncedAt() async {
    final prefs = await _store;
    return prefs.getString(AppConstants.prefLastSyncedAt);
  }

  Future<SyncCounts> getCachedCounts() async {
    final prefs = await _store;
    return SyncCounts(
      stacks: prefs.getInt(AppConstants.prefStacksCount) ?? 0,
      bonds: prefs.getInt(AppConstants.prefBondsCount) ?? 0,
      bondItems: prefs.getInt(AppConstants.prefItemsCount) ?? 0,
    );
  }

  Future<void> saveSyncMetadata({
    required String syncedAtIso,
    required SyncCounts counts,
    int? schemaVersion,
  }) async {
    final prefs = await _store;
    await prefs.setString(AppConstants.prefLastSyncedAt, syncedAtIso);
    await prefs.setInt(AppConstants.prefStacksCount, counts.stacks);
    await prefs.setInt(AppConstants.prefBondsCount, counts.bonds);
    await prefs.setInt(AppConstants.prefItemsCount, counts.bondItems);
    if (schemaVersion != null) {
      await prefs.setInt(AppConstants.prefSchemaVersion, schemaVersion);
    }
  }
}
