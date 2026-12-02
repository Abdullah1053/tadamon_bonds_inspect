import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_utils.dart';
import '../../../core/widgets/offline_bond_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bond_item_model.dart';
import '../../../data/models/bond_model.dart';
import '../../../data/services/sync_service.dart';

class BondDetailCard extends StatelessWidget {
  final Bond bond;
  final List<BondItem> items;
  final String baseUrl;
  final bool isOnline;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const BondDetailCard({
    super.key,
    required this.bond,
    required this.items,
    required this.baseUrl,
    required this.isOnline,
    required this.hasPrevious,
    required this.hasNext,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedImageUrl = bond.hasImage
        ? SyncService.resolveImageUrl(bond.imageUrl, baseUrl)
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Type + Serial + Status + Prev/Next
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bond.isDisbursement
                        ? AppColors.amber50
                        : AppColors.blue50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: bond.isDisbursement
                          ? AppColors.amber100
                          : AppColors.blue100,
                    ),
                  ),
                  child: Text(
                    bond.isDisbursement ? '📤' : '📥',
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '№ ${bond.bondSerial}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.slate900,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        bond.displayTypeLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
                BondStatusBadge(
                  status: bond.status,
                  label: bond.displayStatusLabel,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Previous / Next Navigation
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasPrevious ? onPrevious : null,
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('السابق'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.slate800,
                      side: const BorderSide(color: AppColors.slate300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasNext ? onNext : null,
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: const Text('التالي'),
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
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(),
            ),

            // Metadata Grid
            _MetadataGrid(bond: bond),

            // Highlighted Notes Box
            if (bond.note.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amber50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.amber100),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.sticky_note_2_outlined,
                      size: 18,
                      color: AppColors.amber700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ملاحظات السند',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.amber800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            bond.note,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.slate800,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(),
            ),

            // Items Table Header
            Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: AppColors.slate700,
                ),
                const SizedBox(width: 6),
                const Text(
                  'الأصناف والمواد',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.blue50,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${items.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.blue700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.slate50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: Text(
                  bond.status == 'cancelled' || bond.status == 'missing'
                      ? 'لا توجد أصناف مسجلة لأن حالة السند (${bond.displayStatusLabel}).'
                      : 'لا توجد أصناف مسجلة في هذا السند.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.slate500,
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slate200),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      color: AppColors.slate100,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: const Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '#',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'بيان الصنف',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate600,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: Text(
                              'الكمية',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(),
                      Container(
                        color: i.isEven ? Colors.white : AppColors.slate50,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.slate500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                items[i].itemDescription.isNotEmpty
                                    ? items[i].itemDescription
                                    : '-',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.slate900,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 72,
                              child: Text(
                                FormatUtils.formatQuantity(items[i].quantity),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.blue700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Attached Bond Image
            if (resolvedImageUrl != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(),
              ),
              const Row(
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 18,
                    color: AppColors.slate700,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'صورة السند المرفقة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OfflineBondImage(
                imageUrl: resolvedImageUrl,
                bondSerial: bond.bondSerial,
                isOnline: isOnline,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetadataGrid extends StatelessWidget {
  final Bond bond;

  const _MetadataGrid({required this.bond});

  @override
  Widget build(BuildContext context) {
    final carText = bond.carNumber.trim().isEmpty ? 'N/A' : bond.carNumber;
    final dateText = bond.date.trim().isEmpty ? '-' : bond.date;
    final opText =
        bond.operationName.trim().isEmpty ? '-' : bond.operationName;
    final partyText =
        bond.receivedFrom.trim().isEmpty ? '-' : bond.receivedFrom;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetaTile(
                icon: Icons.calendar_today_outlined,
                label: 'التاريخ',
                value: dateText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetaTile(
                icon: Icons.work_outline,
                label: 'العملية / المشروع',
                value: opText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetaTile(
                icon: Icons.person_outline,
                label: bond.partyLabel,
                value: partyText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetaTile(
                icon: Icons.local_shipping_outlined,
                label: 'رقم السيارة / القاطرة',
                value: carText,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetaTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetaTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.slate500),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.slate900,
            ),
          ),
        ],
      ),
    );
  }
}
