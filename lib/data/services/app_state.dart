import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../db/app_database.dart';
import '../models/bond_model.dart';
import '../models/sync_models.dart';
import 'preferences_service.dart';
import 'sync_service.dart';

class AppState extends ChangeNotifier {
  bool _initialized = false;
  bool _isOnline = true;
  bool _isSyncing = false;
  SyncStage _syncStage = SyncStage.idle;
  double? _syncProgress;
  String? _syncError;

  String _baseUrl = AppConstants.defaultBaseUrl;
  String _apiKey = '';
  String? _lastSyncedAt;
  SyncCounts _localCounts = SyncCounts.empty;

  int _currentTabIndex = 0;
  Bond? _pendingBondToInspect;
  int _dataRevision = 0;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  bool get initialized => _initialized;
  bool get isOnline => _isOnline;
  bool get isSyncing => _isSyncing;
  SyncStage get syncStage => _syncStage;
  double? get syncProgress => _syncProgress;
  String? get syncError => _syncError;
  String get baseUrl => _baseUrl;
  String get apiKey => _apiKey;
  String? get lastSyncedAt => _lastSyncedAt;
  SyncCounts get localCounts => _localCounts;
  bool get isDatabaseEmpty => _localCounts.bonds == 0 && _localCounts.stacks == 0;
  int get currentTabIndex => _currentTabIndex;
  Bond? get pendingBondToInspect => _pendingBondToInspect;
  int get dataRevision => _dataRevision;

  Future<void> init() async {
    if (_initialized) return;

    final prefs = PreferencesService.instance;
    _baseUrl = await prefs.getBaseUrl();
    _apiKey = await prefs.getApiKey();
    _lastSyncedAt = await prefs.getLastSyncedAt();
    _localCounts = await AppDatabase.instance.getCounts();

    final initialConn = await Connectivity().checkConnectivity();
    _isOnline = initialConn.any((r) => r != ConnectivityResult.none);

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online != _isOnline) {
        _isOnline = online;
        notifyListeners();
      }
    });

    _initialized = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  void setTabIndex(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  void openBondInInspector(Bond bond) {
    _pendingBondToInspect = bond;
    _currentTabIndex = 0;
    notifyListeners();
  }

  Bond? consumePendingBond() {
    final bond = _pendingBondToInspect;
    _pendingBondToInspect = null;
    return bond;
  }

  Future<void> refreshLocalStats() async {
    _localCounts = await AppDatabase.instance.getCounts();
    _lastSyncedAt = await PreferencesService.instance.getLastSyncedAt();
    notifyListeners();
  }

  Future<void> updateServerSettings({
    required String baseUrl,
    required String apiKey,
  }) async {
    final cleanUrl = baseUrl.trim().isEmpty
        ? AppConstants.defaultBaseUrl
        : baseUrl.trim();
    final cleanKey = apiKey.trim();

    await PreferencesService.instance.setBaseUrl(cleanUrl);
    await PreferencesService.instance.setApiKey(cleanKey);
    _baseUrl = cleanUrl;
    _apiKey = cleanKey;
    notifyListeners();
  }

  Future<bool> runSync() async {
    if (_isSyncing) return false;

    _isSyncing = true;
    _syncError = null;
    _syncStage = SyncStage.connecting;
    _syncProgress = null;
    notifyListeners();

    try {
      await SyncService.instance.syncSnapshot(
        baseUrl: _baseUrl,
        apiKey: _apiKey,
        onProgress: (stage, progress) {
          _syncStage = stage;
          _syncProgress = progress;
          notifyListeners();
        },
      );

      _localCounts = await AppDatabase.instance.getCounts();
      _lastSyncedAt = await PreferencesService.instance.getLastSyncedAt();
      _dataRevision++;
      _isSyncing = false;
      _syncStage = SyncStage.completed;
      _syncProgress = 1.0;
      notifyListeners();
      return true;
    } on SyncException catch (e) {
      _isSyncing = false;
      _syncStage = SyncStage.error;
      _syncError = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _isSyncing = false;
      _syncStage = SyncStage.error;
      _syncError = 'حدث خطأ غير متوقع: $e';
      notifyListeners();
      return false;
    }
  }
}
