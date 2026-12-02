import 'dart:io';

import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/format_utils.dart';
import 'sync_service.dart';

class ExcelExportMeta {
  final String path;
  final int sizeBytes;
  final DateTime lastModified;

  const ExcelExportMeta({
    required this.path,
    required this.sizeBytes,
    required this.lastModified,
  });

  String get formattedSize {
    if (sizeBytes < 1024 * 1024) {
      final kb = (sizeBytes / 1024).toStringAsFixed(0);
      return '$kb KB';
    }
    final mb = (sizeBytes / (1024 * 1024)).toStringAsFixed(1);
    return '$mb MB';
  }
}

class ExcelExportService {
  ExcelExportService._();

  static final ExcelExportService instance = ExcelExportService._();

  Future<File> _getExcelFile() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(docsDir.path, AppConstants.exportsFolder));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    return File(p.join(exportsDir.path, AppConstants.excelFileName));
  }

  Future<bool> hasLocalExcel() async {
    final file = await _getExcelFile();
    return await file.exists() && await file.length() > 0;
  }

  Future<ExcelExportMeta?> getLocalExcelMeta() async {
    final file = await _getExcelFile();
    if (!await file.exists()) return null;
    final size = await file.length();
    if (size <= 0) return null;
    final modified = await file.lastModified();
    return ExcelExportMeta(
      path: file.path,
      sizeBytes: size,
      lastModified: modified,
    );
  }

  Future<ExcelExportMeta> downloadLatestExcel({
    required String baseUrl,
    required String apiKey,
  }) async {
    if (!await SyncService.instance.hasNetworkConnection()) {
      throw const SyncException(
        'لا يوجد اتصال بالإنترنت لتحميل ملف الإكسل.',
      );
    }

    final targetFile = await _getExcelFile();
    final tmpPath = '${targetFile.path}.tmp';
    final tmpFile = File(tmpPath);

    final normalizedBase = FormatUtils.normalizeBaseUrl(baseUrl);
    final headers = <String, dynamic>{};
    if (apiKey.trim().isNotEmpty) {
      headers['X-API-KEY'] = apiKey.trim();
    }

    final dio = Dio(
      BaseOptions(
        baseUrl: normalizedBase,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 120),
        headers: headers,
      ),
    );

    try {
      if (await tmpFile.exists()) {
        await tmpFile.delete();
      }

      await dio.download(
        AppConstants.exportExcelEndpoint,
        tmpPath,
        deleteOnError: true,
      );

      if (!await tmpFile.exists() || await tmpFile.length() <= 0) {
        throw const SyncException('ملف الإكسل المستلم من الخادم فارغ أو غير صالح.');
      }

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);

      final size = await targetFile.length();
      final modified = await targetFile.lastModified();
      return ExcelExportMeta(
        path: targetFile.path,
        sizeBytes: size,
        lastModified: modified,
      );
    } on DioException catch (e) {
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        throw SyncException('فشل التحقق من الصلاحية ($code) عند تحميل الإكسل.');
      }
      throw const SyncException('تعذر تحميل ملف الإكسل من الخادم.');
    } catch (e) {
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      if (e is SyncException) rethrow;
      throw SyncException('تعذر تحميل ملف الإكسل: $e');
    }
  }

  Future<OpenResult> openLocalExcel() async {
    final file = await _getExcelFile();
    if (!await file.exists() || await file.length() <= 0) {
      throw const SyncException('ملف الإكسل غير محفوظ محلياً بعد.');
    }
    return OpenFilex.open(file.path);
  }

  Future<void> shareLocalExcel() async {
    final file = await _getExcelFile();
    if (!await file.exists() || await file.length() <= 0) {
      throw const SyncException('ملف الإكسل غير محفوظ محلياً بعد.');
    }
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'مجموع تقارير السندات',
    );
  }
}
