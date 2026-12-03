import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format_utils.dart';
import '../../core/widgets/excel_report_card.dart';
import '../../data/models/sync_models.dart';
import '../../data/services/app_state.dart';
import '../../data/services/sync_service.dart';

class SyncScreen extends StatefulWidget {
  final AppState appState;

  const SyncScreen({
    super.key,
    required this.appState,
  });

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _apiKeyController;
  bool _obscureApiKey = true;
  bool _checkingMeta = false;
  SyncMeta? _serverMeta;
  String? _metaError;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.appState.baseUrl);
    _apiKeyController = TextEditingController(text: widget.appState.apiKey);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _handleDownloadAllImages() async {
    final ok = await widget.appState.runImageSync();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحميل جميع الصور وحفظها محلياً بنجاح.'),
          backgroundColor: AppColors.emerald600,
        ),
      );
    }
  }

  Future<void> _handleSyncDataOnly() async {
    final ok = await widget.appState.runDataOnlySync();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تمت مزامنة البيانات وتقرير الإكسل بنجاح.'),
          backgroundColor: AppColors.emerald600,
        ),
      );
    }
  }

  Future<void> _confirmClearImages() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('مسح الصور المحفوظة'),
          content: Text(
            'سيتم حذف جميع الصور المحفوظة محلياً (${widget.appState.imageStats.formattedSizeMb}) لتوفير مساحة التخزين. لن تتأثر بيانات السندات النصية ويمكنك إعادة تحميل الصور لاحقاً.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.red600),
              child: const Text('مسح الصور'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await widget.appState.clearOfflineImages();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم مسح الصور المحفوظة محلياً.')),
      );
    }
  }

  Future<void> _checkServerMeta() async {
    setState(() {
      _checkingMeta = true;
      _metaError = null;
    });
    try {
      final meta = await SyncService.instance.fetchMeta(
        baseUrl: widget.appState.baseUrl,
        apiKey: widget.appState.apiKey,
      );
      if (!mounted) return;
      setState(() {
        _serverMeta = meta;
        _checkingMeta = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _metaError = e.toString();
        _checkingMeta = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    FocusScope.of(context).unfocus();
    await widget.appState.updateServerSettings(
      baseUrl: _urlController.text,
      apiKey: _apiKeyController.text,
    );
    if (!mounted) return;
    _urlController.text = widget.appState.baseUrl;
    _apiKeyController.text = widget.appState.apiKey;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إعدادات الخادم.')),
    );
  }

  String _stageText(SyncStage stage, double? progress) {
    switch (stage) {
      case SyncStage.idle:
        return '';
      case SyncStage.connecting:
        return 'المرحلة 1: جاري الاتصال بالخادم...';
      case SyncStage.downloading:
        if (progress != null) {
          final pct = (progress * 100).round();
          return 'المرحلة 1: جاري تحميل البيانات... ($pct%)';
        }
        return 'المرحلة 1: جاري تحميل البيانات...';
      case SyncStage.saving:
        return 'المرحلة 1: جاري حفظ البيانات محلياً...';
      case SyncStage.completed:
        return 'تمت مزامنة البيانات بنجاح';
      case SyncStage.error:
        return 'تعذرت مزامنة البيانات';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final state = widget.appState;
        final counts = state.localCounts;
        final imgStats = state.imageStats;
        final imgProg = state.imageSyncProgress;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Card 1: Data Status
            Card(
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
                            color: state.isOnline
                                ? AppColors.emerald50
                                : AppColors.slate100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            state.isOnline ? Icons.wifi : Icons.wifi_off,
                            color: state.isOnline
                                ? AppColors.emerald600
                                : AppColors.slate500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'البيانات — آخر مزامنة',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.slate500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                FormatUtils.formatTimestamp(state.lastSyncedAt),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.slate900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _CountBox(
                            label: 'الدفاتر',
                            count: counts.stacks,
                            icon: Icons.collections_bookmark_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CountBox(
                            label: 'السندات',
                            count: counts.bonds,
                            icon: Icons.description_outlined,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CountBox(
                            label: 'الأصناف',
                            count: counts.bondItems,
                            icon: Icons.inventory_2_outlined,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Card 2: Offline Images Status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.blue50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.photo_library_outlined,
                        color: AppColors.blue600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'الصور المحفوظة محلياً',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${imgStats.downloadedCount} / ${imgStats.totalRequired} صورة',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.slate900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        imgStats.formattedSizeMb,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.slate700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Card 3: Offline Excel Report
            ExcelReportCard(appState: state),

            const SizedBox(height: 14),

            // Sync Actions Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          state.isAnySyncRunning ? null : _handleSyncDataOnly,
                      icon: state.isSyncing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.sync),
                      label: Text(
                        state.isSyncing
                            ? 'جاري مزامنة البيانات...'
                            : 'مزامنة البيانات والتقرير (سريع)',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue600,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: state.isAnySyncRunning ||
                              state.localCounts.bonds == 0
                          ? null
                          : _handleDownloadAllImages,
                      icon: state.isSyncingImages
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.cloud_download_outlined,
                              size: 18,
                            ),
                      label: Text(
                        state.isSyncingImages
                            ? 'جاري تحميل الصور...'
                            : 'تحميل جميع الصور للعمل بدون إنترنت (اختياري)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.slate800,
                        side: const BorderSide(color: AppColors.slate300),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ملاحظة: يتم حفظ أي صورة تفتحها تلقائياً على الجهاز عند توفر الإنترنت، أو يمكنك تحميل صور دفتر محدد من شاشة الدفاتر.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.slate500,
                        height: 1.4,
                      ),
                    ),

                    // Phase 1 Progress
                    if (state.isSyncing ||
                        state.syncStage == SyncStage.completed) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: state.syncStage == SyncStage.completed
                              ? AppColors.emerald50
                              : AppColors.blue50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: state.syncStage == SyncStage.completed
                                ? AppColors.emerald100
                                : AppColors.blue100,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _stageText(state.syncStage, state.syncProgress),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: state.syncStage == SyncStage.completed
                                    ? AppColors.emerald700
                                    : AppColors.blue700,
                              ),
                            ),
                            if (state.isSyncing) ...[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: state.syncProgress,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    // Phase 2 Image Sync Progress
                    if (state.isSyncingImages && imgProg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.blue50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.blue100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'جاري تحميل الصور: ${imgProg.completed} / ${imgProg.total} (${imgProg.percentage}%)',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.blue700,
                                    ),
                                  ),
                                ),
                                if (imgProg.failed > 0)
                                  Text(
                                    'فشل: ${imgProg.failed}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.red600,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: imgProg.fraction,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: state.pauseImageSync,
                              icon: const Icon(
                                Icons.pause_circle_outline,
                                size: 18,
                              ),
                              label: const Text('إيقاف مؤقت'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.amber800,
                                side: const BorderSide(color: AppColors.amber600),
                                backgroundColor: AppColors.amber50,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Retry Failed Images Button
                    if (!state.isSyncingImages &&
                        state.failedImageUrls.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed:
                            state.isAnySyncRunning ? null : state.retryFailedImages,
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          'إعادة محاولة الصور الفاشلة (${state.failedImageUrls.length})',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.amber600,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],

                    // Errors
                    if (state.syncStage == SyncStage.error &&
                        state.syncError != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBanner(message: state.syncError!),
                    ],
                    if (state.imageSyncError != null) ...[
                      const SizedBox(height: 12),
                      _ErrorBanner(message: state.imageSyncError!),
                    ],

                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _checkingMeta || state.isAnySyncRunning
                          ? null
                          : _checkServerMeta,
                      icon: _checkingMeta
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.info_outline, size: 18),
                      label: const Text('فحص بيانات الخادم قبل المزامنة'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.slate700,
                        side: const BorderSide(color: AppColors.slate300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (_metaError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _metaError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.red600,
                        ),
                      ),
                    ],
                    if (_serverMeta != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.slate50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.slate200),
                        ),
                        child: Text(
                          'على الخادم: ${_serverMeta!.counts.stacks} دفتر، '
                          '${_serverMeta!.counts.bonds} سند، '
                          '${_serverMeta!.counts.bondItems} صنف.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slate700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Collapsible Server & Storage Settings
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.slate700,
                ),
                title: const Text(
                  'إعدادات الخادم والتخزين',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate900,
                  ),
                ),
                subtitle: Text(
                  state.baseUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slate500,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  TextField(
                    controller: _urlController,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'رابط الخادم (Base URL)',
                      hintText: AppConstants.defaultBaseUrl,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _apiKeyController,
                    textDirection: TextDirection.ltr,
                    obscureText: _obscureApiKey,
                    decoration: InputDecoration(
                      labelText: 'مفتاح API (X-API-KEY - اختياري)',
                      hintText: 'يُترك فارغاً إذا لم يكن مطلوباً',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureApiKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _obscureApiKey = !_obscureApiKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _saveSettings,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.slate900,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('حفظ الإعدادات'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          _urlController.text = AppConstants.defaultBaseUrl;
                          _apiKeyController.clear();
                          _saveSettings();
                        },
                        child: const Text('استعادة الافتراضي'),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: state.isAnySyncRunning ||
                              imgStats.totalBytes == 0
                          ? null
                          : _confirmClearImages,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(
                        'مسح الصور المحفوظة (${imgStats.formattedSizeMb})',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.red700,
                        side: const BorderSide(color: AppColors.red100),
                        backgroundColor: AppColors.red50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.red50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.red100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppColors.red600, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.red700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountBox extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;

  const _CountBox({
    required this.label,
    required this.count,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.blue600),
          const SizedBox(height: 6),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.slate900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}
