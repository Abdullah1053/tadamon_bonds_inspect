import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bond_model.dart';

class RelatedBondsSection extends StatefulWidget {
  final bool isAssignedToStack;
  final List<Bond> bonds;
  final int selectedBondId;
  final ValueChanged<Bond> onSelectBond;

  const RelatedBondsSection({
    super.key,
    required this.isAssignedToStack,
    required this.bonds,
    required this.selectedBondId,
    required this.onSelectBond,
  });

  @override
  State<RelatedBondsSection> createState() => _RelatedBondsSectionState();
}

class _RelatedBondsSectionState extends State<RelatedBondsSection> {
  final TextEditingController _filterController = TextEditingController();
  String _statusFilter = 'all';
  String _textFilter = '';

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  List<Bond> get _filteredBonds {
    final query = _textFilter.trim().toLowerCase();
    return widget.bonds.where((bond) {
      if (_statusFilter != 'all' && bond.status != _statusFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return bond.bondSerial.toLowerCase().contains(query) ||
          bond.receivedFrom.toLowerCase().contains(query) ||
          bond.operationName.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredBonds;
    final title = widget.isAssignedToStack
        ? 'سندات نفس الدفتر'
        : 'سندات غير مرتبطة قريبة (±25)';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.list_alt_outlined,
                  size: 18,
                  color: AppColors.slate700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.slate900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${filtered.length} / ${widget.bonds.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _filterController,
              onChanged: (v) => setState(() => _textFilter = v),
              decoration: InputDecoration(
                hintText: 'تصفية بالرقم، الجهة، أو العملية...',
                prefixIcon: const Icon(Icons.filter_list, size: 18),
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
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStatusChip('all', 'الكل'),
                  const SizedBox(width: 6),
                  _buildStatusChip('normal', 'سليم'),
                  const SizedBox(width: 6),
                  _buildStatusChip('cancelled', 'ملغي'),
                  const SizedBox(width: 6),
                  _buildStatusChip('missing', 'مفقود'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.slate50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'لا توجد سندات مطابقة للتصفية الحالية.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.slate500, fontSize: 13),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final bond = filtered[index];
                  final isSelected = bond.id == widget.selectedBondId;
                  return InkWell(
                    onTap: () => widget.onSelectBond(bond),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.blue50 : AppColors.slate50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.blue600
                              : AppColors.slate200,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            bond.isDisbursement ? '📤' : '📥',
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '№ ${bond.bondSerial}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? AppColors.blue700
                                            : AppColors.slate900,
                                      ),
                                    ),
                                    if (bond.hasImage) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.image_outlined,
                                        size: 14,
                                        color: AppColors.blue600,
                                      ),
                                    ],
                                  ],
                                ),
                                if (bond.receivedFrom.isNotEmpty ||
                                    bond.operationName.isNotEmpty)
                                  Text(
                                    [
                                      if (bond.receivedFrom.isNotEmpty)
                                        bond.receivedFrom,
                                      if (bond.operationName.isNotEmpty)
                                        bond.operationName,
                                    ].join(' • '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.slate600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          BondStatusBadge(
                            status: bond.status,
                            label: bond.displayStatusLabel,
                            compact: true,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String value, String label) {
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
