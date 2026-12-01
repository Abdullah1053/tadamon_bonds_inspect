class BondStack {
  final int id;
  final String stackName;
  final int startSerial;
  final int endSerial;

  const BondStack({
    required this.id,
    required this.stackName,
    required this.startSerial,
    required this.endSerial,
  });

  factory BondStack.fromJson(Map<String, dynamic> json) {
    return BondStack(
      id: _toInt(json['id'], 'stack.id'),
      stackName: (json['stack_name'] ?? '').toString(),
      startSerial: _toInt(json['start_serial'], 'stack.start_serial'),
      endSerial: _toInt(json['end_serial'], 'stack.end_serial'),
    );
  }

  factory BondStack.fromDb(Map<String, dynamic> map) {
    return BondStack(
      id: (map['id'] as num).toInt(),
      stackName: (map['stack_name'] ?? '').toString(),
      startSerial: (map['start_serial'] as num).toInt(),
      endSerial: (map['end_serial'] as num).toInt(),
    );
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'stack_name': stackName,
        'start_serial': startSerial,
        'end_serial': endSerial,
      };

  bool containsSerialNum(int? serialNum) {
    if (serialNum == null) return false;
    return serialNum >= startSerial && serialNum <= endSerial;
  }

  String get rangeLabel => '$startSerial .. $endSerial';
}

class StackStats {
  final int total;
  final int normal;
  final int cancelled;
  final int missing;
  final int withImage;

  const StackStats({
    required this.total,
    required this.normal,
    required this.cancelled,
    required this.missing,
    required this.withImage,
  });

  static const empty = StackStats(
    total: 0,
    normal: 0,
    cancelled: 0,
    missing: 0,
    withImage: 0,
  );

  factory StackStats.fromDb(Map<String, dynamic> map) {
    return StackStats(
      total: (map['total'] as num?)?.toInt() ?? 0,
      normal: (map['normal'] as num?)?.toInt() ?? 0,
      cancelled: (map['cancelled'] as num?)?.toInt() ?? 0,
      missing: (map['missing'] as num?)?.toInt() ?? 0,
      withImage: (map['with_image'] as num?)?.toInt() ?? 0,
    );
  }
}

class StackWithStats {
  final BondStack stack;
  final StackStats stats;

  const StackWithStats({
    required this.stack,
    required this.stats,
  });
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
