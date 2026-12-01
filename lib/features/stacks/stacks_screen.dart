import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/db/app_database.dart';
import '../../data/models/stack_model.dart';
import '../../data/services/app_state.dart';
import 'stack_detail_screen.dart';

class StacksScreen extends StatefulWidget {
  final AppState appState;

  const StacksScreen({
    super.key,
    required this.appState,
  });

  @override
  State<StacksScreen> createState() => _StacksScreenState();
}

class _StacksScreenState extends State<StacksScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<StackWithStats> _stacks = [];
  bool _isLoading = true;
  String _searchQuery = '';
  int _lastDataRevision = -1;

  @override
  void initState() {
    super.initState();
    _lastDataRevision = widget.appState.dataRevision;
    widget.appState.addListener(_onAppStateChanged);
    _loadStacks();
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onAppStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    if (_lastDataRevision != widget.appState.dataRevision) {
      _lastDataRevision = widget.appState.dataRevision;
      _loadStacks();
    }
  }

  Future<void> _loadStacks() async {
    if (!widget.appState.initialized || widget.appState.isDatabaseEmpty) {
      if (!mounted) return;
      setState(() {
        _stacks = [];
        _isLoading = false;
      });
      return;
    }
    setState(() => _isLoading = true);
    final result = await AppDatabase.instance.getAllStacksWithStats();
    if (!mounted) return;
    setState(() {
      _stacks = result;
      _isLoading = false;
    });
  }

  List<StackWithStats> get _filteredStacks {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _stacks;
    final numQ = int.tryParse(q);
    return _stacks.where((item) {
      final s = item.stack;
      if (s.stackName.toLowerCase().contains(q)) return true;
      if (s.id.toString() == q) return true;
      if (numQ != null && s.containsSerialNum(numQ)) return true;
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredStacks;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: AppColors.slate200)),
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: InputDecoration(
              hintText: 'ابحث باسم الدفتر أو رقم تسلسلي ضمن نطاقه...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.collections_bookmark_outlined,
                              size: 52,
                              color: AppColors.slate400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _stacks.isEmpty
                                  ? 'لا توجد دفاتر محفوظة محلياً بعد.'
                                  : 'لا توجد دفاتر مطابقة للبحث.',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadStacks,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          final stack = item.stack;
                          final stats = item.stats;
                          return Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => StackDetailScreen(
                                      appState: widget.appState,
                                      stack: stack,
                                      stats: stats,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.menu_book_outlined,
                                          size: 20,
                                          color: AppColors.blue600,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            stack.stackName,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.slate900,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right,
                                          color: AppColors.slate400,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'النطاق التسلسلي: ${stack.rangeLabel}  •  ID #${stack.id}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.slate600,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        StatPill(
                                          label: 'الإجمالي',
                                          count: stats.total,
                                          bgColor: AppColors.slate100,
                                          textColor: AppColors.slate800,
                                        ),
                                        StatPill(
                                          label: 'سليم',
                                          count: stats.normal,
                                          bgColor: AppColors.emerald50,
                                          textColor: AppColors.emerald700,
                                        ),
                                        StatPill(
                                          label: 'ملغي',
                                          count: stats.cancelled,
                                          bgColor: AppColors.amber50,
                                          textColor: AppColors.amber700,
                                        ),
                                        StatPill(
                                          label: 'مفقود',
                                          count: stats.missing,
                                          bgColor: AppColors.red50,
                                          textColor: AppColors.red700,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
