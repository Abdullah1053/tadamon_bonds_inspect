import '../../core/utils/format_utils.dart';

class Bond {
  final int id;
  final int? stackId;
  final String type; // 'receipt' | 'disbursement'
  final String typeLabel;
  final String bondSerial;
  final int? bondSerialNum;
  final String date;
  final String operationName;
  final String receivedFrom;
  final String carNumber;
  final String note;
  final bool isMissing;
  final String status; // 'normal' | 'cancelled' | 'missing'
  final String statusLabel;
  final bool hasImage;
  final String? imageUrl;
  final String? localImagePath;

  const Bond({
    required this.id,
    required this.stackId,
    required this.type,
    required this.typeLabel,
    required this.bondSerial,
    required this.bondSerialNum,
    required this.date,
    required this.operationName,
    required this.receivedFrom,
    required this.carNumber,
    required this.note,
    required this.isMissing,
    required this.status,
    required this.statusLabel,
    required this.hasImage,
    required this.imageUrl,
    this.localImagePath,
  });

  bool get isReceipt => type == 'receipt';
  bool get isDisbursement => type == 'disbursement';

  String get partyLabel => isDisbursement ? 'صُرف إلى' : 'وارد من';

  String get displayTypeLabel {
    if (typeLabel.isNotEmpty) return typeLabel;
    return isDisbursement ? 'سند صرف مواد' : 'سند استلام مواد';
  }

  String get displayStatusLabel {
    if (statusLabel.isNotEmpty) return statusLabel;
    switch (status) {
      case 'normal':
        return 'سليم';
      case 'cancelled':
        return 'ملغي';
      case 'missing':
        return 'مفقود';
      default:
        return status;
    }
  }

  factory Bond.fromJson(Map<String, dynamic> json) {
    final serial = (json['bond_serial'] ?? '').toString();
    final rawImageUrl = json['image_url']?.toString().trim();
    return Bond(
      id: _toInt(json['id'], 'bond.id'),
      stackId: _toNullableInt(json['stack_id']),
      type: (json['type'] ?? 'receipt').toString(),
      typeLabel: (json['type_label'] ?? '').toString(),
      bondSerial: serial,
      bondSerialNum: FormatUtils.parseSerialNum(serial),
      date: (json['date'] ?? '').toString(),
      operationName: (json['operation_name'] ?? '').toString(),
      receivedFrom: (json['received_from'] ?? '').toString(),
      carNumber: (json['car_number'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      isMissing: _toBool(json['is_missing']),
      status: (json['status'] ?? 'normal').toString(),
      statusLabel: (json['status_label'] ?? '').toString(),
      hasImage: _toBool(json['has_image']),
      imageUrl: (rawImageUrl != null && rawImageUrl.isNotEmpty)
          ? rawImageUrl
          : null,
    );
  }

  factory Bond.fromDb(Map<String, dynamic> map) {
    final rawImageUrl = map['image_url']?.toString().trim();
    return Bond(
      id: (map['id'] as num).toInt(),
      stackId: (map['stack_id'] as num?)?.toInt(),
      type: (map['type'] ?? 'receipt').toString(),
      typeLabel: (map['type_label'] ?? '').toString(),
      bondSerial: (map['bond_serial'] ?? '').toString(),
      bondSerialNum: (map['bond_serial_num'] as num?)?.toInt(),
      date: (map['date'] ?? '').toString(),
      operationName: (map['operation_name'] ?? '').toString(),
      receivedFrom: (map['received_from'] ?? '').toString(),
      carNumber: (map['car_number'] ?? '').toString(),
      note: (map['note'] ?? '').toString(),
      isMissing: ((map['is_missing'] as num?)?.toInt() ?? 0) == 1,
      status: (map['status'] ?? 'normal').toString(),
      statusLabel: (map['status_label'] ?? '').toString(),
      hasImage: ((map['has_image'] as num?)?.toInt() ?? 0) == 1,
      imageUrl: (rawImageUrl != null && rawImageUrl.isNotEmpty)
          ? rawImageUrl
          : null,
      localImagePath: map['local_image_path']?.toString(),
    );
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'stack_id': stackId,
        'type': type,
        'type_label': typeLabel,
        'bond_serial': bondSerial,
        'bond_serial_num': bondSerialNum,
        'date': date,
        'operation_name': operationName,
        'received_from': receivedFrom,
        'car_number': carNumber,
        'note': note,
        'is_missing': isMissing ? 1 : 0,
        'status': status,
        'status_label': statusLabel,
        'has_image': hasImage ? 1 : 0,
        'image_url': imageUrl,
        'local_image_path': localImagePath,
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

int? _toNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

bool _toBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    return lower == 'true' || lower == '1';
  }
  return false;
}
