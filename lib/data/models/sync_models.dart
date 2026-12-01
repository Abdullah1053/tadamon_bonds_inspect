import 'bond_item_model.dart';
import 'bond_model.dart';
import 'stack_model.dart';

class SyncCounts {
  final int stacks;
  final int bonds;
  final int bondItems;

  const SyncCounts({
    required this.stacks,
    required this.bonds,
    required this.bondItems,
  });

  static const empty = SyncCounts(stacks: 0, bonds: 0, bondItems: 0);

  factory SyncCounts.fromJson(Map<String, dynamic> json) {
    return SyncCounts(
      stacks: (json['stacks'] as num?)?.toInt() ?? 0,
      bonds: (json['bonds'] as num?)?.toInt() ?? 0,
      bondItems: (json['bond_items'] as num?)?.toInt() ?? 0,
    );
  }
}

class SyncMeta {
  final String serverTime;
  final int? schemaVersion;
  final SyncCounts counts;
  final String? lastUpdatedAt;

  const SyncMeta({
    required this.serverTime,
    required this.schemaVersion,
    required this.counts,
    this.lastUpdatedAt,
  });

  factory SyncMeta.fromJson(Map<String, dynamic> json) {
    final countsRaw = json['counts'];
    return SyncMeta(
      serverTime: (json['server_time'] ?? '').toString(),
      schemaVersion: (json['schema_version'] as num?)?.toInt(),
      counts: countsRaw is Map<String, dynamic>
          ? SyncCounts.fromJson(countsRaw)
          : SyncCounts.empty,
      lastUpdatedAt: json['last_updated_at']?.toString(),
    );
  }
}

class SyncSnapshot {
  final SyncMeta meta;
  final List<BondStack> stacks;
  final List<Bond> bonds;
  final List<BondItem> bondItems;

  const SyncSnapshot({
    required this.meta,
    required this.stacks,
    required this.bonds,
    required this.bondItems,
  });

  factory SyncSnapshot.fromJson(Map<String, dynamic> json) {
    final metaRaw = json['meta'];
    final stacksRaw = json['stacks'];
    final bondsRaw = json['bonds'];
    final itemsRaw = json['bond_items'];

    if (stacksRaw is! List || bondsRaw is! List || itemsRaw is! List) {
      throw const FormatException(
        'استجابة الخادم غير صالحة: البيانات المطلوبة غير مكتملة.',
      );
    }

    return SyncSnapshot(
      meta: metaRaw is Map<String, dynamic>
          ? SyncMeta.fromJson(metaRaw)
          : const SyncMeta(
              serverTime: '',
              schemaVersion: null,
              counts: SyncCounts.empty,
            ),
      stacks: stacksRaw
          .map((e) => BondStack.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      bonds: bondsRaw
          .map((e) => Bond.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      bondItems: itemsRaw
          .map((e) => BondItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

enum SyncStage {
  idle,
  connecting,
  downloading,
  saving,
  completed,
  error,
}
