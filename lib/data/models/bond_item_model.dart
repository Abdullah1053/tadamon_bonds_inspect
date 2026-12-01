class BondItem {
  final int id;
  final int bondId;
  final String itemDescription;
  final double quantity;

  const BondItem({
    required this.id,
    required this.bondId,
    required this.itemDescription,
    required this.quantity,
  });

  factory BondItem.fromJson(Map<String, dynamic> json) {
    return BondItem(
      id: _toInt(json['id'], 'bond_item.id'),
      bondId: _toInt(json['bond_id'], 'bond_item.bond_id'),
      itemDescription: (json['item_description'] ?? '').toString(),
      quantity: _toDouble(json['quantity']),
    );
  }

  factory BondItem.fromDb(Map<String, dynamic> map) {
    return BondItem(
      id: (map['id'] as num).toInt(),
      bondId: (map['bond_id'] as num).toInt(),
      itemDescription: (map['item_description'] ?? '').toString(),
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'bond_id': bondId,
        'item_description': itemDescription,
        'quantity': quantity,
      };
}

int _toInt(dynamic value, String field) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final parsed = int.tryParse(value.trim());
    if (parsed != null) return parsed;
  }
  throw FormatException('Invalid integer for $field: $value');
}

double _toDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? 0.0;
  return 0.0;
}
