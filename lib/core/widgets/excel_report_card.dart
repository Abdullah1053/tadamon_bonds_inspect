import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../../data/services/app_state.dart';
import '../../data/services/excel_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_utils.dart';

class ExcelReportCard extends StatelessWidget {
  final AppState appState;

  const ExcelReportCard({
    super.key,
    required this.appState,
  });

  Future<void> _openExcel(BuildContext context) async {
    try {
      final result = await ExcelExportService.instance.openLocalExcel();
      if (!context.mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isNotEmpty
                  ? result.message
                  : 'لم يتم العثور على تطبيق لفتح ملفات Excel على الجهاز.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _shareExcel(BuildContext context) async {
    try {
      await ExcelExportService.instance.shareLocalExcel();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _downloadExcel(BuildContext context) async {
    final ok = await appState.downloadExcelOnly();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحميل تقرير الإكسل الشامل بنجاح.'),
          backgroundColor: AppColors.emerald600,
        ),
      );
    } else if (appState.excelWarning != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(appState.excelWarning!),
          backgroundColor: AppColors.red600,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final meta = appState.excelMeta;
        final isDownloading = appState.isDownloadingExcel;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.table_view_outlined,
                        color: AppColors.emerald700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'تصدير تقرير الإكسل الشامل (مرتب بالتاريخ)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (isDownloading)
                            const Text(
                              'جاري تحميل ملف الإكسل...',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.blue600,
                              ),
                            )
                          else if (meta != null)
                            Text(
                              'جاهز بدون إنترنت • ${meta.formattedSize}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.emerald700,
                              ),
                            )
                          else
                            const Text(
                              'غير محمّل محلياً بعد — قم بالمزامنة عند توفر الإنترنت',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.slate500,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (meta != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'آخر تحديث: ${FormatUtils.formatTimestamp(meta.lastModified.toIso8601String())}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (meta != null)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _openExcel(context),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('فتح الملف'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald600,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _shareExcel(context),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('مشاركة'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.slate800,
                            side: const BorderSide(color: AppColors.slate300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  FilledButton.icon(
                    onPressed: isDownloading || !appState.isOnline
                        ? null
                        : () => _downloadExcel(context),
                    icon: isDownloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download_outlined, size: 18),
                    label: Text(
                      appState.isOnline
                          ? 'تحميل تقرير الإكسل الآن'
                          : 'غير متصل بالإنترنت',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

void showExcelReportBottomSheet(BuildContext context, AppState appState) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.slate50,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.slate300,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
            ExcelReportCard(appState: appState),
          ],
        ),
      ),
    ),
  );
}
