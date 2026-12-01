import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/bond_model.dart';
import '../../../data/models/stack_model.dart';

class StackContextBanner extends StatelessWidget {
  final Bond bond;
  final BondStack? assignedStack;
  final StackStats? stackStats;
  final List<BondStack> rangeMatchingStacks;

  const StackContextBanner({
    super.key,
    required this.bond,
    required this.assignedStack,
    required this.stackStats,
    required this.rangeMatchingStacks,
  });

  @override
  Widget build(BuildContext context) {
    final serialNum = bond.bondSerialNum;
    final hasAssigned = assignedStack != null;
    final isMismatch = hasAssigned &&
        serialNum != null &&
        !assignedStack!.containsSerialNum(serialNum);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasAssigned)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.blue100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.collections_bookmark_outlined,
                      size: 18,
                      color: AppColors.blue600,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        assignedStack!.stackName,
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
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ID #${assignedStack!.id}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.slate600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'نطاق الدفتر: ${assignedStack!.rangeLabel}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate600,
                  ),
                ),
                if (stackStats != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatPill(
                        label: 'الإجمالي',
                        count: stackStats!.total,
                        bgColor: AppColors.slate100,
                        textColor: AppColors.slate800,
                      ),
                      StatPill(
                        label: 'سليم',
                        count: stackStats!.normal,
                        bgColor: AppColors.emerald50,
                        textColor: AppColors.emerald700,
                      ),
                      StatPill(
                        label: 'ملغي',
                        count: stackStats!.cancelled,
                        bgColor: AppColors.amber50,
                        textColor: AppColors.amber700,
                      ),
                      StatPill(
                        label: 'مفقود',
                        count: stackStats!.missing,
                        bgColor: AppColors.red50,
                        textColor: AppColors.red700,
                      ),
                      StatPill(
                        label: 'بصورة',
                        count: stackStats!.withImage,
                        bgColor: AppColors.blue50,
                        textColor: AppColors.blue700,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        if (!hasAssigned || isMismatch) ...[
          if (hasAssigned) const SizedBox(height: 10),
          _buildWarningBanner(isMismatch),
        ],
      ],
    );
  }

  Widget _buildWarningBanner(bool isMismatch) {
    final otherMatches = rangeMatchingStacks
        .where((s) => s.id != assignedStack?.id)
        .toList();

    final String title = isMismatch
        ? 'تنبيه: رقم السند خارج نطاق الدفتر المرتبط به'
        : 'تنبيه: هذا السند غير مرتبط بأي دفتر';

    final StringBuffer details = StringBuffer();
    if (isMismatch) {
      details.write(
        'الرقم التسلسلي (${bond.bondSerial}) لا يقع ضمن نطاق الدفتر '
        '"${assignedStack!.stackName}" (${assignedStack!.rangeLabel}).',
      );
    } else {
      details.write(
        'لا يوجد دفتر مخصص لهذا السند في قاعدة البيانات المحلية.',
      );
    }

    if (otherMatches.isNotEmpty) {
      final names = otherMatches
          .map((s) => '"${s.stackName}" (${s.rangeLabel})')
          .join('، ');
      details.write('\nيقع الرقم ضمن نطاق الدفتر: $names.');
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.amber50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.amber600.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.amber700,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.amber800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  details.toString(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.amber800,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
