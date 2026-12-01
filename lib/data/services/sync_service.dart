import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/format_utils.dart';
import '../db/app_database.dart';
import '../models/sync_models.dart';
import 'preferences_service.dart';

class SyncException implements Exception {
  final String message;
  const SyncException(this.message);

  @override
  String toString() => message;
}

class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  Future<bool> hasNetworkConnection() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Dio _buildDio(String baseUrl, String apiKey) {
    final normalized = FormatUtils.normalizeBaseUrl(baseUrl);
    final headers = <String, dynamic>{
      'Accept': 'application/json',
      'Accept-Encoding': 'gzip',
    };
    if (apiKey.trim().isNotEmpty) {
      headers['X-API-KEY'] = apiKey.trim();
    }

    return Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 120),
        sendTimeout: const Duration(seconds: 20),
        headers: headers,
      ),
    );
  }

  Future<SyncMeta> fetchMeta({
    required String baseUrl,
    required String apiKey,
  }) async {
    if (!await hasNetworkConnection()) {
      throw const SyncException(
        'لا يوجد اتصال بالإنترنت. يرجى التحقق من الشبكة والمحاولة مرة أخرى.',
      );
    }

    final dio = _buildDio(baseUrl, apiKey);
    try {
      final response = await dio.get<dynamic>(AppConstants.syncMetaEndpoint);
      final data = _decodeJsonMap(response.data);
      return SyncMeta.fromJson(data);
    } on DioException catch (e) {
      throw SyncException(_mapDioError(e));
    } on FormatException catch (e) {
      throw SyncException(e.message);
    } catch (e) {
      throw SyncException('حدث خطأ غير متوقع أثناء الاتصال بالخادم: $e');
    }
  }

  Future<SyncSnapshot> syncSnapshot({
    required String baseUrl,
    required String apiKey,
    required void Function(SyncStage stage, double? progress) onProgress,
  }) async {
    if (!await hasNetworkConnection()) {
      throw const SyncException(
        'لا يوجد اتصال بالإنترنت. تم الاحتفاظ بالبيانات المحلية الحالية دون تغيير.',
      );
    }

    onProgress(SyncStage.connecting, null);
    final dio = _buildDio(baseUrl, apiKey);

    try {
      final response = await dio.get<dynamic>(
        AppConstants.syncSnapshotEndpoint,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            onProgress(SyncStage.downloading, (received / total).clamp(0.0, 1.0));
          } else {
            onProgress(SyncStage.downloading, null);
          }
        },
      );

      final map = _decodeJsonMap(response.data);
      final snapshot = SyncSnapshot.fromJson(map);

      onProgress(SyncStage.saving, null);
      await AppDatabase.instance.replaceAllData(snapshot);

      final actualCounts = SyncCounts(
        stacks: snapshot.stacks.length,
        bonds: snapshot.bonds.length,
        bondItems: snapshot.bondItems.length,
      );

      await PreferencesService.instance.saveSyncMetadata(
        syncedAtIso: DateTime.now().toIso8601String(),
        counts: actualCounts,
        schemaVersion: snapshot.meta.schemaVersion,
      );

      onProgress(SyncStage.completed, 1.0);
      return snapshot;
    } on DioException catch (e) {
      throw SyncException(_mapDioError(e));
    } on FormatException catch (e) {
      throw SyncException(
        'فشل تحليل بيانات الخادم (${e.message}). البيانات المحلية لم تتأثر.',
      );
    } catch (e) {
      if (e is SyncException) rethrow;
      throw SyncException(
        'تعذرت المزامنة: $e. تم الاحتفاظ بالبيانات المحلية الحالية.',
      );
    }
  }

  Map<String, dynamic> _decodeJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    throw const FormatException('استجابة الخادم ليست بصيغة JSON صالحة.');
  }

  String _mapDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return 'انتهت مهلة الاتصال بالخادم. يرجى المحاولة مرة أخرى.';
      case DioExceptionType.connectionError:
        return 'تعذر الوصول إلى الخادم. تحقق من رابط الخادم أو اتصال الإنترنت.';
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode;
        if (code == 401 || code == 403) {
          return 'فشل التحقق من الصلاحية ($code). تحقق من مفتاح API في الإعدادات.';
        }
        if (code == 404) {
          return 'نقطة المزامنة غير موجودة (404). تحقق من رابط الخادم.';
        }
        return 'استجاب الخادم بخطأ (${code ?? 'غير معروف'}).';
      case DioExceptionType.cancel:
        return 'تم إلغاء عملية المزامنة.';
      case DioExceptionType.badCertificate:
        return 'شهادة الأمان للخادم غير صالحة.';
      case DioExceptionType.unknown:
        return 'تعذر الاتصال بالخادم. البيانات المحلية لم تتأثر.';
    }
  }

  static String? resolveImageUrl(String? rawUrl, String baseUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = FormatUtils.normalizeBaseUrl(baseUrl);
    if (trimmed.startsWith('/')) {
      return '$base$trimmed';
    }
    return '$base/$trimmed';
  }
}
