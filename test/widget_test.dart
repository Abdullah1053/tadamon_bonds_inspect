import 'package:flutter_test/flutter_test.dart';
import 'package:tadamon_bonds_inspecter/core/utils/format_utils.dart';
import 'package:tadamon_bonds_inspecter/data/models/bond_model.dart';
import 'package:tadamon_bonds_inspecter/data/models/sync_models.dart';
import 'package:tadamon_bonds_inspecter/data/services/app_state.dart';
import 'package:tadamon_bonds_inspecter/main.dart';

void main() {
  test('FormatUtils.parseSerialNum handles leading zeros and non-numeric', () {
    expect(FormatUtils.parseSerialNum('00851'), 851);
    expect(FormatUtils.parseSerialNum('028502'), 28502);
    expect(FormatUtils.parseSerialNum('ABC-12'), isNull);
    expect(FormatUtils.parseSerialNum('  '), isNull);
  });

  test('Bond.fromJson parses zero-padded serial and labels', () {
    final bond = Bond.fromJson({
      'id': 10,
      'stack_id': 2,
      'type': 'disbursement',
      'type_label': 'سند صرف مواد',
      'bond_serial': '00851',
      'date': '2026-10-01',
      'operation_name': 'مشروع المياه',
      'received_from': 'أحمد علي',
      'car_number': '',
      'note': 'ملاحظة',
      'is_missing': false,
      'status': 'normal',
      'status_label': 'سليم',
      'has_image': true,
      'image_url': 'https://test.althuraya-yemen.com/storage/bonds/10.jpg',
    });

    expect(bond.bondSerial, '00851');
    expect(bond.bondSerialNum, 851);
    expect(bond.partyLabel, 'صُرف إلى');
    expect(bond.hasImage, isTrue);
  });

  test('SyncSnapshot.fromJson throws FormatException on invalid payload', () {
    expect(
      () => SyncSnapshot.fromJson({'meta': {}}),
      throwsFormatException,
    );
  });

  testWidgets('TadamonBondsApp renders Arabic RTL shell with 3 tabs',
      (WidgetTester tester) async {
    final appState = AppState();
    await tester.pumpWidget(TadamonBondsApp(appState: appState));

    expect(find.text('فحص السند'), findsOneWidget);
    expect(find.text('الدفاتر'), findsOneWidget);
    expect(find.text('المزامنة'), findsOneWidget);
  });
}
