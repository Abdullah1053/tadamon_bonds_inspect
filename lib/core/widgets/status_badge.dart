import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BondStatusBadge extends StatelessWidget {
  final String status;
  final String label;
  final bool compact;

  const BondStatusBadge({
    super.key,
    required this.status,
    required this.label,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 6 : 7,
            height: compact ? 6 : 7,
            decoration: BoxDecoration(
              color: style.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: style.fg,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  static _BadgeStyle _styleFor(String status) {
    switch (status) {
      case 'normal':
        return const _BadgeStyle(
          bg: AppColors.emerald50,
          fg: AppColors.emerald700,
          border: AppColors.emerald100,
          dot: AppColors.emerald600,
        );
      case 'cancelled':
        return const _BadgeStyle(
          bg: AppColors.amber50,
          fg: AppColors.amber700,
          border: AppColors.amber100,
          dot: AppColors.amber600,
        );
      case 'missing':
        return const _BadgeStyle(
          bg: AppColors.red50,
          fg: AppColors.red700,
          border: AppColors.red100,
          dot: AppColors.red600,
        );
      default:
        return const _BadgeStyle(
          bg: AppColors.slate100,
          fg: AppColors.slate700,
          border: AppColors.slate200,
          dot: AppColors.slate500,
        );
    }
  }
}

class _BadgeStyle {
  final Color bg;
  final Color fg;
  final Color border;
  final Color dot;

  const _BadgeStyle({
    required this.bg,
    required this.fg,
    required this.border,
    required this.dot,
  });
}

class StatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color bgColor;
  final Color textColor;

  const StatPill({
    super.key,
    required this.label,
    required this.count,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
