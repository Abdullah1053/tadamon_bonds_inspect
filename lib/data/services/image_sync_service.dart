import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../db/app_database.dart';
import 'sync_service.dart';

class ImageStorageStats {
  final int totalRequired;
  final int downloadedCount;
  final int totalBytes;

  const ImageStorageStats({
    required this.totalRequired,
    required this.downloadedCount,
    required this.totalBytes,
  });

  static const empty = ImageStorageStats(
    totalRequired: 0,
    downloadedCount: 0,
    totalBytes: 0,
  );

  String get formattedSizeMb {
    final mb = totalBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class ImageSyncProgress {
  final int total;
  final int completed;
  final int skipped;
  final int downloaded;
  final int failed;
  final List<String> failedUrls;
  final bool isCancelled;

  const ImageSyncProgress({
    required this.total,
    required this.completed,
    required this.skipped,
    required this.downloaded,
    required this.failed,
    required this.failedUrls,
    this.isCancelled = false,
  });

  double get fraction => total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
  int get percentage => (fraction * 100).round();
}

class ImageSyncService {
  ImageSyncService._();

  static final ImageSyncService instance = ImageSyncService._();
  static const int _maxConcurrentDownloads = 5;
  static const int _maxRetriesPerFile = 2;

  CancelToken? _activeCancelToken;

  bool get isCancelled => _activeCancelToken?.isCancelled ?? false;

  void cancel() {
    _activeCancelToken?.cancel('تم إيقاف تحميل الصور مؤقتاً من قبل المستخدم.');
  }

  Future<Directory> getImagesDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory(p.join(docsDir.path, AppConstants.bondImagesFolder));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  static String hashFilenameForUrl(String resolvedUrl) {
    final digest = sha1.convert(utf8.encode(resolvedUrl)).toString();
    final uri = Uri.tryParse(resolvedUrl);
    var ext = uri != null ? p.extension(uri.path).toLowerCase() : '';
    if (ext.isEmpty ||
        ext.length > 6 ||
        !RegExp(r'^\.[a-z0-9]+$').hasMatch(ext)) {
      ext = '.jpg';
    }
    return '$digest$ext';
  }

  Future<File> getLocalImageFile(String resolvedUrl) async {
    final dir = await getImagesDirectory();
    return File(p.join(dir.path, hashFilenameForUrl(resolvedUrl)));
  }

  Future<File?> getExistingLocalImage(String resolvedUrl) async {
    final file = await getLocalImageFile(resolvedUrl);
    if (await file.exists() && await file.length() > 0) {
      return file;
    }
    return null;
  }

  Future<ImageStorageStats> getStorageStats(String baseUrl) async {
    final rawUrls = await AppDatabase.instance.getDistinctImageUrls();
    final resolvedUrls = rawUrls
        .map((u) => SyncService.resolveImageUrl(u, baseUrl))
        .whereType<String>()
        .toSet();

    final dir = await getImagesDirectory();
    final existingSizes = <String, int>{};
    var totalBytes = 0;

    if (await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          final name = p.basename(entity.path);
          if (name.endsWith('.tmp')) continue;
          final size = await entity.length();
          if (size > 0) {
            existingSizes[name] = size;
            totalBytes += size;
          }
        }
      }
    }

    var downloadedCount = 0;
    for (final url in resolvedUrls) {
      final filename = hashFilenameForUrl(url);
      if (existingSizes.containsKey(filename)) {
        downloadedCount++;
      }
    }

    return ImageStorageStats(
      totalRequired: resolvedUrls.length,
      downloadedCount: downloadedCount,
      totalBytes: totalBytes,
    );
  }

  Dio _buildDownloadDio(String apiKey) {
    final headers = <String, dynamic>{};
    if (apiKey.trim().isNotEmpty) {
      headers['X-API-KEY'] = apiKey.trim();
    }
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 60),
        headers: headers,
      ),
    );
  }

  Future<ImageSyncProgress> syncImages({
    required String baseUrl,
    required String apiKey,
    List<String>? onlyResolvedUrls,
    bool cleanupOrphans = true,
    required void Function(ImageSyncProgress progress) onProgress,
  }) async {
    if (!await SyncService.instance.hasNetworkConnection()) {
      throw const SyncException(
        'لا يوجد اتصال بالإنترنت. يمكنك تصفح الصور المحفوظة مسبقاً فقط.',
      );
    }

    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final dir = await getImagesDirectory();

    final Set<String> targetUrls;
    if (onlyResolvedUrls != null) {
      targetUrls = onlyResolvedUrls.toSet();
    } else {
      final rawUrls = await AppDatabase.instance.getDistinctImageUrls();
      targetUrls = rawUrls
          .map((u) => SyncService.resolveImageUrl(u, baseUrl))
          .whereType<String>()
          .toSet();
    }

    final expectedFilenames = <String>{};
    final missingQueue = <String>[];
    var skipped = 0;

    for (final url in targetUrls) {
      final filename = hashFilenameForUrl(url);
      expectedFilenames.add(filename);
      final file = File(p.join(dir.path, filename));
      if (await file.exists() && await file.length() > 0) {
        skipped++;
      } else {
        missingQueue.add(url);
      }
    }

    var downloaded = 0;
    final failedUrls = <String>[];

    ImageSyncProgress snapshotProgress() {
      return ImageSyncProgress(
        total: targetUrls.length,
        completed: skipped + downloaded + failedUrls.length,
        skipped: skipped,
        downloaded: downloaded,
        failed: failedUrls.length,
        failedUrls: List<String>.unmodifiable(failedUrls),
        isCancelled: cancelToken.isCancelled,
      );
    }

    onProgress(snapshotProgress());

    if (missingQueue.isNotEmpty) {
      final dio = _buildDownloadDio(apiKey);
      var nextIndex = 0;

      Future<void> worker() async {
        while (true) {
          if (cancelToken.isCancelled) return;
          if (nextIndex >= missingQueue.length) return;
          final url = missingQueue[nextIndex++];

          final filename = hashFilenameForUrl(url);
          final finalPath = p.join(dir.path, filename);
          final tmpPath = '$finalPath.tmp';

          final ok = await _downloadWithRetry(
            dio: dio,
            url: url,
            tmpPath: tmpPath,
            finalPath: finalPath,
            cancelToken: cancelToken,
          );

          if (cancelToken.isCancelled) return;

          if (ok) {
            downloaded++;
          } else {
            failedUrls.add(url);
          }
          onProgress(snapshotProgress());
        }
      }

      final workerCount = missingQueue.length < _maxConcurrentDownloads
          ? missingQueue.length
          : _maxConcurrentDownloads;
      await Future.wait(List.generate(workerCount, (_) => worker()));
    }

    // Cleanup orphan files only after a complete, uncancelled, error-free full sync
    if (cleanupOrphans &&
        onlyResolvedUrls == null &&
        !cancelToken.isCancelled &&
        failedUrls.isEmpty) {
      await _cleanupOrphans(dir, expectedFilenames);
    } else {
      await _cleanupTempFiles(dir);
    }

    final finalProgress = snapshotProgress();
    onProgress(finalProgress);
    if (identical(_activeCancelToken, cancelToken)) {
      _activeCancelToken = null;
    }
    return finalProgress;
  }

  Future<bool> _downloadWithRetry({
    required Dio dio,
    required String url,
    required String tmpPath,
    required String finalPath,
    required CancelToken cancelToken,
  }) async {
    for (var attempt = 0; attempt <= _maxRetriesPerFile; attempt++) {
      if (cancelToken.isCancelled) return false;
      final tmpFile = File(tmpPath);
      try {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
        await dio.download(
          url,
          tmpPath,
          cancelToken: cancelToken,
          deleteOnError: true,
        );
        if (await tmpFile.exists() && await tmpFile.length() > 0) {
          final finalFile = File(finalPath);
          if (await finalFile.exists()) {
            await finalFile.delete();
          }
          await tmpFile.rename(finalPath);
          return true;
        }
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) {
          if (await tmpFile.exists()) {
            await tmpFile.delete();
          }
          return false;
        }
      } catch (_) {
        // Retry if attempts remain
      }
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
    }
    return false;
  }

  Future<File?> downloadSingleImage(
    String resolvedUrl, {
    String apiKey = '',
  }) async {
    final existing = await getExistingLocalImage(resolvedUrl);
    if (existing != null) return existing;

    final dir = await getImagesDirectory();
    final filename = hashFilenameForUrl(resolvedUrl);
    final finalPath = p.join(dir.path, filename);
    final tmpPath = '$finalPath.tmp';
    final dio = _buildDownloadDio(apiKey);
    final cancelToken = CancelToken();

    final ok = await _downloadWithRetry(
      dio: dio,
      url: resolvedUrl,
      tmpPath: tmpPath,
      finalPath: finalPath,
      cancelToken: cancelToken,
    );
    if (!ok) return null;
    final file = File(finalPath);
    return (await file.exists() && await file.length() > 0) ? file : null;
  }

  Future<void> _cleanupOrphans(
    Directory dir,
    Set<String> expectedFilenames,
  ) async {
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        final name = p.basename(entity.path);
        if (name.endsWith('.tmp') || !expectedFilenames.contains(name)) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    }
  }

  Future<void> _cleanupTempFiles(Directory dir) async {
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.tmp')) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> clearAllOfflineImages() async {
    final dir = await getImagesDirectory();
    if (!await dir.exists()) return;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        try {
          await entity.delete();
        } catch (_) {}
      }
    }
  }
}
