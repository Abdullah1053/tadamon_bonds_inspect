import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/db/app_database.dart';
import '../../../data/models/bond_item_model.dart';
import '../../../data/models/bond_model.dart';
import '../../../data/models/stack_model.dart';
import '../../../data/services/app_state.dart';
import 'widgets/bond_detail_card.dart';
import 'widgets/related_bonds_section.dart';
import 'widgets/stack_context_banner.dart';

enum _SearchMode { serial, receiver, item }

class InspectScreen extends StatefulWidget {
  final AppState appState;

  const InspectScreen({
    super.key,
    required this.appState,
  });

  @override
  State<InspectScreen> createState() => _InspectScreenState();
}

class _InspectScreenState extends State<InspectScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  _SearchMode _searchMode = _SearchMode.serial;
  bool _isLoading = false;
  bool _hasSearched = false;

  List<Bond> _matchedBonds = [];
  Bond? _selectedBond;
  List<BondItem> _bondItems = [];
  BondStack? _assignedStack;
  StackStats? _stackStats;
  List<BondStack> _rangeMatchingStacks = [];
  List<Bond> _relatedBonds = [];
  int _lastDataRevision = -1;

  @override
  void initState() {
    super.initState();
    _lastDataRevision = widget.appState.dataRevision;
    widget.appState.addListener(_onAppStateChanged);
    _checkPendingBond();
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onAppStateChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    _checkPendingBond();
    if (_lastDataRevision != widget.appState.dataRevision) {
      _lastDataRevision = widget.appState.dataRevision;
      if (_selectedBond != null) {
        _loadBondDetails(_selectedBond!);
      }
    }
  }

  void _checkPendingBond() {
    final pending = widget.appState.consumePendingBond();
    if (pending != null) {
      _searchController.text = pending.bondSerial;
      setState(() {
        _searchMode = _SearchMode.serial;
        _matchedBonds = [pending];
        _hasSearched = true;
      });
      _loadBondDetails(pending);
    }
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _hasSearched = false;
        _matchedBonds = [];
        _selectedBond = null;
        _bondItems = [];
        _assignedStack = null;
        _stackStats = null;
        _rangeMatchingStacks = [];
        _relatedBonds = [];
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });

    final db = AppDatabase.instance;
    final List<Bond> matches;
    switch (_searchMode) {
      case _SearchMode.serial:
        matches = await db.searchBondsBySerial(query);
      case _SearchMode.receiver:
        matches = await db.searchBondsByReceiver(query);
      case _SearchMode.item:
        matches = await db.searchBondsByItemDescription(query);
    }

    if (!mounted) return;
    if (matches.isEmpty) {
      setState(() {
        _isLoading = false;
        _matchedBonds = [];
        _selectedBond = null;
        _bondItems = [];
        _assignedStack = null;
        _stackStats = null;
        _rangeMatchingStacks = [];
        _relatedBonds = [];
      });
      return;
    }

    setState(() {
      _matchedBonds = matches;
    });
    await _loadBondDetails(matches.first);
  }

  Future<void> _loadBondDetails(Bond bond) async {
    setState(() => _isLoading = true);

    final db = AppDatabase.instance;
    final itemsFuture = db.getBondItems(bond.id);
    final stackFuture = bond.stackId != null
        ? db.getStackById(bond.stackId!)
        : Future<BondStack?>.value(null);
    final statsFuture = bond.stackId != null
        ? db.getStackStats(bond.stackId!)
        : Future<StackStats?>.value(null);
    final rangeStacksFuture = bond.bondSerialNum != null
        ? db.getStacksMatchingSerialNum(bond.bondSerialNum!)
        : Future<List<BondStack>>.value(const []);
    final relatedFuture = bond.stackId != null
        ? db.getBondsInStack(bond.stackId!)
        : db.getNearbyUnassignedBonds(bond.bondSerialNum);

    final items = await itemsFuture;
    final stack = await stackFuture;
    final stats = await statsFuture;
    final rangeStacks = await rangeStacksFuture;
    final related = await relatedFuture;

    if (!mounted) return;
    setState(() {
      _selectedBond = bond;
      _bondItems = items;
      _assignedStack = stack;
      _stackStats = stats;
      _rangeMatchingStacks = rangeStacks;
      _relatedBonds = related;
      _isLoading = false;
    });
  }

  int get _currentRelatedIndex {
    final current = _selectedBond;
    if (current == null) return -1;
    return _relatedBonds.indexWhere((b) => b.id == current.id);
  }

  void _stepRelated(int delta) {
    final idx = _currentRelatedIndex;
    if (idx < 0) return;
    final nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= _relatedBonds.length) return;
    _loadBondDetails(_relatedBonds[nextIdx]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        if (widget.appState.isDatabaseEmpty) {
          return _EmptyDbPrompt(
            isOnline: widget.appState.isOnline,
            isSyncing: widget.appState.isAnySyncRunning,
            onSyncNow: () async {
              final ok = await widget.appState.runSyncEverything();
              if (!ok && context.mounted && widget.appState.syncError != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(widget.appState.syncError!)),
                );
              }
            },
            onGoToSyncTab: () => widget.appState.setTabIndex(2),
          );
        }

        final relatedIdx = _currentRelatedIndex;
        final hasPrev = relatedIdx > 0;
        final hasNext =
            relatedIdx >= 0 && relatedIdx < _relatedBonds.length - 1;

        return Column(
          children: [
            _buildSearchHeader(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _selectedBond == null
                      ? _buildEmptyOrNoResult()
                      : RefreshIndicator(
                          onRefresh: () => _loadBondDetails(_selectedBond!),
                          child: ListView(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            children: [
                              if (_matchedBonds.length > 1) ...[
                                _MatchesSwitcher(
                                  matches: _matchedBonds,
                                  selectedId: _selectedBond!.id,
                                  onSelect: _loadBondDetails,
                                ),
                                const SizedBox(height: 12),
                              ],
                              StackContextBanner(
                                bond: _selectedBond!,
                                assignedStack: _assignedStack,
                                stackStats: _stackStats,
                                rangeMatchingStacks: _rangeMatchingStacks,
                              ),
                              const SizedBox(height: 12),
                              BondDetailCard(
                                bond: _selectedBond!,
                                items: _bondItems,
                                baseUrl: widget.appState.baseUrl,
                                isOnline: widget.appState.isOnline,
                                hasPrevious: hasPrev,
                                hasNext: hasNext,
                                onPrevious:
                                    hasPrev ? () => _stepRelated(-1) : null,
                                onNext: hasNext ? () => _stepRelated(1) : null,
                              ),
                              const SizedBox(height: 12),
                              RelatedBondsSection(
                                isAssignedToStack:
                                    _selectedBond!.stackId != null,
                                bonds: _relatedBonds,
                                selectedBondId: _selectedBond!.id,
                                onSelectBond: (bond) {
                                  _loadBondDetails(bond);
                                  if (_scrollController.hasClients) {
                                    _scrollController.animateTo(
                                      0,
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchHeader() {
    final hint = switch (_searchMode) {
      _SearchMode.serial => 'أدخل الرقم التسلسلي (مثال: 851 أو 00851)...',
      _SearchMode.receiver => 'ابحث باسم المستلم أو المورد...',
      _SearchMode.item => 'ابحث بوصف الصنف داخل السندات...',
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.slate200)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  keyboardType: _searchMode == _SearchMode.serial
                      ? TextInputType.text
                      : TextInputType.text,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _performSearch(),
                  decoration: InputDecoration(
                    hintText: hint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _performSearch();
                            },
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _performSearch,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue600,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'فحص',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _modeChip(_SearchMode.serial, 'الرقم التسلسلي', Icons.tag),
                const SizedBox(width: 6),
                _modeChip(
                  _SearchMode.receiver,
                  'المستلم / المورد',
                  Icons.person_search_outlined,
                ),
                const SizedBox(width: 6),
                _modeChip(
                  _SearchMode.item,
                  'الصنف',
                  Icons.inventory_2_outlined,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(_SearchMode mode, String label, IconData icon) {
    final selected = _searchMode == mode;
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? AppColors.blue700 : AppColors.slate600,
      ),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _searchMode = mode);
      },
      selectedColor: AppColors.blue100,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? AppColors.blue700 : AppColors.slate700,
      ),
    );
  }

  Widget _buildEmptyOrNoResult() {
    if (_hasSearched) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.search_off_rounded,
                size: 56,
                color: AppColors.slate400,
              ),
              const SizedBox(height: 12),
              Text(
                'لم يتم العثور على سند مطابق لـ "${_searchController.text.trim()}"',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'تحقق من الرقم التسلسلي أو جرّب البحث باسم المستلم أو الصنف.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.slate500),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.blue50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.document_scanner_outlined,
                size: 48,
                color: AppColors.blue600,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'فحص السندات بدون إنترنت',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.slate900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'متوفر محلياً: ${widget.appState.localCounts.bonds} سند في ${widget.appState.localCounts.stacks} دفتر.\nأدخل الرقم التسلسلي للسند في الأعلى لعرض كافة تفاصيله.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.slate600,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchesSwitcher extends StatelessWidget {
  final List<Bond> matches;
  final int selectedId;
  final ValueChanged<Bond> onSelect;

  const _MatchesSwitcher({
    required this.matches,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.blue50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.blue100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'تم العثور على ${matches.length} سندات مطابقة — اختر السند المطلوب:',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.blue700,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: matches.map((bond) {
                final selected = bond.id == selectedId;
                final typeShort = bond.isDisbursement ? 'صرف' : 'استلام';
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${bond.isDisbursement ? '📤' : '📥'} № ${bond.bondSerial} ($typeShort)',
                    ),
                    selected: selected,
                    onSelected: (_) => onSelect(bond),
                    selectedColor: AppColors.blue600,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.slate800,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDbPrompt extends StatelessWidget {
  final bool isOnline;
  final bool isSyncing;
  final VoidCallback onSyncNow;
  final VoidCallback onGoToSyncTab;

  const _EmptyDbPrompt({
    required this.isOnline,
    required this.isSyncing,
    required this.onSyncNow,
    required this.onGoToSyncTab,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: AppColors.blue50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.cloud_download_outlined,
                    size: 44,
                    color: AppColors.blue600,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'مرحباً بك في فحص السندات',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'قاعدة البيانات المحلية فارغة حالياً. قم بمزامنة البيانات من الخادم لمرة واحدة، وبعدها سيعمل التطبيق بالكامل بدون إنترنت.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.slate600,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: isSyncing ? null : onSyncNow,
                    icon: isSyncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sync),
                    label: Text(
                      isSyncing ? 'جاري المزامنة...' : 'مزامنة الآن',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onGoToSyncTab,
                  child: const Text('إعدادات الخادم والمزامنة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
