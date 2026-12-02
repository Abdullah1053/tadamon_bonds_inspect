import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../db/app_database.dart';
import '../models/bond_model.dart';
import '../models/sync_models.dart';
import 'excel_export_service.dart';
import 'image_sync_service.dart';
import 'preferences_service.dart';
import 'sync_service.dart';

class AppState extends ChangeNotifier {
  bool _initialized = false;
  bool _isOnline = true;
  bool _isSyncing = false;
  SyncStage _syncStage = SyncStage.idle;
  double? _syncProgress;
  String? _syncError;

  bool _isSyncingImages = false;
  ImageSyncProgress? _imageSyncProgress;
  List<String> _failedImageUrls = const [];
  String? _imageSyncError;
  ImageStorageStats _imageStats = ImageStorageStats.empty;

  ExcelExportMeta? _excelMeta;
  bool _isDownloadingExcel = false;
  String? _excelWarning;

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
  bool get isAnySyncRunning => _isSyncing || _isSyncingImages;
  SyncStage get syncStage => _syncStage;
  double? get syncProgress => _syncProgress;
  String? get syncError => _syncError;

  bool get isSyncingImages => _isSyncingImages;
  ImageSyncProgress? get imageSyncProgress => _imageSyncProgress;
  List<String> get failedImageUrls => _failedImageUrls;
  String? get imageSyncError => _imageSyncError;
  ImageStorageStats get imageStats => _imageStats;

  ExcelExportMeta? get excelMeta => _excelMeta;
  bool get isDownloadingExcel => _isDownloadingExcel;
  String? get excelWarning => _excelWarning;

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
    _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
    _excelMeta = await ExcelExportService.instance.getLocalExcelMeta();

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
    _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
    _excelMeta = await ExcelExportService.instance.getLocalExcelMeta();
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
    _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
    notifyListeners();
  }

  /// Phase 1 only: Syncs SQLite data without downloading images.
  Future<bool> runSync() => runDataOnlySync();

  Future<bool> runDataOnlySync() async {
    if (_isSyncing || _isSyncingImages) return false;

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
      _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
      _dataRevision++;
      _isSyncing = false;
      _syncStage = SyncStage.completed;
      _syncProgress = 1.0;
      notifyListeners();

      // Non-fatal Excel report sync
      await _downloadExcelSilently();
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

  /// Phase 1 + Phase 2: Syncs SQLite data and then downloads all missing bond images.
  Future<bool> runSyncEverything() async {
    final dataOk = await runDataOnlySync();
    if (!dataOk) return false;
    return runImageSync();
  }

  /// Phase 2: Differential, resumable image sync.
  Future<bool> runImageSync({List<String>? onlyResolvedUrls}) async {
    if (_isSyncing || _isSyncingImages) return false;

    _isSyncingImages = true;
    _imageSyncError = null;
    _imageSyncProgress = null;
    notifyListeners();

    try {
      final result = await ImageSyncService.instance.syncImages(
        baseUrl: _baseUrl,
        apiKey: _apiKey,
        onlyResolvedUrls: onlyResolvedUrls,
        cleanupOrphans: onlyResolvedUrls == null,
        onProgress: (progress) {
          _imageSyncProgress = progress;
          notifyListeners();
        },
      );

      _failedImageUrls = result.failedUrls;
      _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
      _isSyncingImages = false;
      notifyListeners();
      return !result.isCancelled && result.failed == 0;
    } on SyncException catch (e) {
      _isSyncingImages = false;
      _imageSyncError = e.message;
      _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
      notifyListeners();
      return false;
    } catch (e) {
      _isSyncingImages = false;
      _imageSyncError = 'تعذر تحميل الصور: $e';
      _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
      notifyListeners();
      return false;
    }
  }

  void pauseImageSync() {
    if (!_isSyncingImages) return;
    ImageSyncService.instance.cancel();
  }

  Future<bool> retryFailedImages() {
    if (_failedImageUrls.isEmpty) return Future.value(true);
    return runImageSync(onlyResolvedUrls: List<String>.from(_failedImageUrls));
  }

  Future<void> clearOfflineImages() async {
    if (_isSyncingImages) return;
    await ImageSyncService.instance.clearAllOfflineImages();
    _failedImageUrls = const [];
    _imageSyncProgress = null;
    _imageSyncError = null;
    _imageStats = await ImageSyncService.instance.getStorageStats(_baseUrl);
    notifyListeners();
  }

  Future<void> _downloadExcelSilently() async {
    _isDownloadingExcel = true;
    _excelWarning = null;
    notifyListeners();
    try {
      _excelMeta = await ExcelExportService.instance.downloadLatestExcel(
        baseUrl: _baseUrl,
        apiKey: _apiKey,
      );
    } catch (e) {
      debugPrint('Non-fatal Excel sync warning: $e');
      _excelWarning = e.toString();
    } finally {
      _isDownloadingExcel = false;
      notifyListeners();
    }
  }

  Future<bool> downloadExcelOnly() async {
    if (_isDownloadingExcel) return false;
    _isDownloadingExcel = true;
    _excelWarning = null;
    notifyListeners();
    try {
      _excelMeta = await ExcelExportService.instance.downloadLatestExcel(
        baseUrl: _baseUrl,
        apiKey: _apiKey,
      );
      _isDownloadingExcel = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isDownloadingExcel = false;
      _excelWarning = e.toString();
      notifyListeners();
      return false;
    }
  }
}
