import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/db/app_database.dart';
import '../../data/models/bond_model.dart';
import '../../data/models/stack_model.dart';
import '../../data/services/app_state.dart';
import '../../data/services/image_sync_service.dart';
import '../../data/services/sync_service.dart';

class StackDetailScreen extends StatefulWidget {
  final AppState appState;
  final BondStack stack;
  final StackStats stats;

  const StackDetailScreen({
    super.key,
    required this.appState,
    required this.stack,
    required this.stats,
  });

  @override
  State<StackDetailScreen> createState() => _StackDetailScreenState();
}

class _StackDetailScreenState extends State<StackDetailScreen> {
  final TextEditingController _filterController = TextEditingController();
  List<Bond> _bonds = [];
  bool _isLoading = true;
  String _statusFilter = 'all';
  String _textFilter = '';

  bool _isCachingImages = false;
  int _cachedDone = 0;
  int _cachedTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadBonds();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  Future<void> _loadBonds() async {
    setState(() => _isLoading = true);
    final rows = await AppDatabase.instance.getBondsInStack(widget.stack.id);
    if (!mounted) return;
    setState(() {
      _bonds = rows;
      _isLoading = false;
    });
  }

  List<Bond> get _filteredBonds {
    final q = _textFilter.trim().toLowerCase();
    return _bonds.where((b) {
      if (_statusFilter != 'all' && b.status != _statusFilter) return false;
      if (q.isEmpty) return true;
      return b.bondSerial.toLowerCase().contains(q) ||
          b.receivedFrom.toLowerCase().contains(q) ||
          b.operationName.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _cacheStackImagesOffline() async {
    if (_isCachingImages) return;
    if (!widget.appState.isOnline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب الاتصال بالإنترنت لتحميل صور الدفتر وحفظها محلياً.'),
        ),
      );
      return;
    }

    final urls = _bonds
        .where((b) => b.hasImage)
        .map((b) => SyncService.resolveImageUrl(b.imageUrl, widget.appState.baseUrl))
        .whereType<String>()
        .toSet()
        .toList();

    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد صور مرفقة في هذا الدفتر.')),
      );
      return;
    }

    setState(() {
      _isCachingImages = true;
      _cachedDone = 0;
      _cachedTotal = urls.length;
    });

    try {
      final result = await ImageSyncService.instance.syncImages(
        baseUrl: widget.appState.baseUrl,
        apiKey: widget.appState.apiKey,
        onlyResolvedUrls: urls,
        cleanupOrphans: false,
        onProgress: (prog) {
          if (!mounted) return;
          setState(() {
            _cachedDone = prog.completed;
            _cachedTotal = prog.total;
          });
        },
      );
      await widget.appState.refreshLocalStats();
      if (!mounted) return;
      setState(() => _isCachingImages = false);

      final succeeded = result.total - result.failed;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.failed == 0
                ? 'تم حفظ جميع صور الدفتر ($succeeded) محلياً للعمل بدون إنترنت.'
                : 'تم حفظ $succeeded من أصل ${result.total} صورة (تعذر ${result.failed}).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCachingImages = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل صور الدفتر: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredBonds;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.stack.stackName),
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppColors.slate200)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'النطاق: ${widget.stack.rangeLabel}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate700,
                          ),
                        ),
                      ),
                      Text(
                        '${widget.stats.total} سند',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.blue700,
                        ),
                      ),
                    ],
                  ),
                  if (widget.stats.withImage > 0) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed:
                          _isCachingImages ? null : _cacheStackImagesOffline,
                      icon: _isCachingImages
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_for_offline_outlined),
                      label: Text(
                        _isCachingImages
                            ? 'جاري تحميل الصور ($_cachedDone / $_cachedTotal)...'
                            : 'تحميل صور هذا الدفتر للعمل بدون إنترنت (${widget.stats.withImage})',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.blue700,
                        side: const BorderSide(color: AppColors.blue100),
                        backgroundColor: AppColors.blue50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (_isCachingImages && _cachedTotal > 0) ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: _cachedDone / _cachedTotal,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ],
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _filterController,
                    onChanged: (v) => setState(() => _textFilter = v),
                    decoration: InputDecoration(
                      hintText: 'تصفية السندات...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _textFilter.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _filterController.clear();
                                setState(() => _textFilter = '');
                              },
                            )
                          : null,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _statusChip('all', 'الكل (${widget.stats.total})'),
                        const SizedBox(width: 6),
                        _statusChip('normal', 'سليم (${widget.stats.normal})'),
                        const SizedBox(width: 6),
                        _statusChip(
                          'cancelled',
                          'ملغي (${widget.stats.cancelled})',
                        ),
                        const SizedBox(width: 6),
                        _statusChip(
                          'missing',
                          'مفقود (${widget.stats.missing})',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'لا توجد سندات مطابقة.',
                            style: TextStyle(color: AppColors.slate500),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final bond = filtered[index];
                            return Card(
                              child: ListTile(
                                onTap: () {
                                  widget.appState.openBondInInspector(bond);
                                  Navigator.of(context).pop();
                                },
                                leading: Text(
                                  bond.isDisbursement ? '📤' : '📥',
                                  style: const TextStyle(fontSize: 22),
                                ),
                                title: Row(
                                  children: [
                                    Text(
                                      '№ ${bond.bondSerial}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.slate900,
                                      ),
                                    ),
                                    if (bond.hasImage) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.image_outlined,
                                        size: 16,
                                        color: AppColors.blue600,
                                      ),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  [
                                    if (bond.date.isNotEmpty) bond.date,
                                    if (bond.receivedFrom.isNotEmpty)
                                      bond.receivedFrom,
                                    if (bond.operationName.isNotEmpty)
                                      bond.operationName,
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: BondStatusBadge(
                                  status: bond.status,
                                  label: bond.displayStatusLabel,
                                  compact: true,
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String value, String label) {
    final selected = _statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _statusFilter = value),
      selectedColor: AppColors.blue100,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? AppColors.blue700 : AppColors.slate700,
      ),
    );
  }
}
