import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/payment/account_party_credit_debit_datagrid.dart';
import 'package:real_web_rough_entry_system/payment/edit_account_party_credit_debit_datagrid.dart';
import 'package:real_web_rough_entry_system/payment/payment_details_model.dart';
import 'package:real_web_rough_entry_system/payment/pending_payment_model.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

const _columns = [
  'Id', 'Due Date', 'Inv No', 'Jama Rs', r'Jama $', 'Udhar Rs', r'Udhar $', 'Out AmtRs', r'Out Amt $',
  'Trn Type', 'TraType', 'Inv Date', 'Dr/Cr', 'Amt Rs', r'Amt $',
];

PendingPaymentModel _pending(String inv, int id, String type, double amt) =>
    PendingPaymentModel(
        mstID: id, invNo: inv, traType: type, trnType: 'Sale', drCr: 'DR',
        dueDate: '2026-11-30', orgInvDate: '2026-11-25',
        amtRs: amt, bAmtRs: amt, oAmtRs: amt, jAmtRs: 0.0, uAmtRs: 0.0);

PaymentDetailsModel _detail(String inv, int id, String type, double amt) =>
    PaymentDetailsModel(
        mstID: id, invNo: inv, traType: type, trnType: 'Sale', drCr: 'DR',
        dueDate: '2026-11-30', orgInvDate: '2026-11-25',
        amtRs: amt, bAmtRs: amt, oAmtRs: amt, jAmtRs: 0.0, uAmtRs: 0.0);

void main() {
  late TextEditingController jama, udhar, accCr, accDr;

  setUp(() {
    SharedPreferences.setMockInitialValues({'username': 'x', 'companyCode': 1});
    Get.reset();
    Get.put(ThemeController());
    Get.put(TabControllerX());
    Get.put(DefaultController());
    jama = TextEditingController(text: '201.19');
    udhar = TextEditingController();
    accCr = TextEditingController();
    accDr = TextEditingController();
  });

  Future<void> pumpGrid(WidgetTester tester, DataGridSource source) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 400,
          child: AppDataGrid(
            source: source,
            navigationMode: GridNavigationMode.cell,
            selectionMode: SelectionMode.single,
            allowEditing: true,
            columns: [
              for (final c in _columns)
                GridColumn(
                    columnName: c, width: 120, visible: c != 'Id',
                    allowEditing: c == 'Jama Rs' || c == 'Udhar Rs',
                    label: Text(c)),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  // Grid columns are 120 wide; Jama Rs is the 3rd visible, Udhar Rs the 5th.
  Future<void> tapCell(WidgetTester tester, int row, int visibleColumn) async {
    final first = tester.getCenter(find.text('S-2'));
    final next = tester.getCenter(find.text('S-3'));
    await tester.tapAt(Offset(
        first.dx + 120.0 * (visibleColumn - 1), first.dy + (next.dy - first.dy) * row));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  }

  Future<void> pressEnter(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    if (tester.testTextInput.hasAnyClients) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    await tester.pumpAndSettle();
  }

  List<dynamic> values(DataGridSource s, int row) =>
      s.rows[row].getCells().map((c) => c.value).toList();

  // Same invoice and MstID, BROKER first: a lookup by either finds the wrong one.
  List<T> entries<T>(T Function(String, int, String, double) make) => [
        make('S-2', 2, 'PARTY', 730.05),
        make('S-3', 3, 'PARTY', 908.52),
        make('S-4', 4, 'BROKER', 2.01),
        make('S-4', 4, 'PARTY', 201.19),
      ];

  final sources = <String, (DataGridSource, List<dynamic>) Function()>{
    'new': () {
      final list = entries(_pending).obs;
      Get.find<DefaultController>().pendingPaymentList.value = list.toList();
      return (AccountPartyCreditDebitDataGrid(list, udhar, accDr, accCr, jama), list);
    },
    'edit': () {
      final list = entries(_detail).obs;
      Get.find<DefaultController>().accPartyPaymentDetailsList.value = list.toList();
      return (EditAccountPartyCreditDebitDataGrid(list, udhar, accDr, accCr, jama), list);
    },
  };

  sources.forEach((name, build) {
    testWidgets('$name: Enter on 0 keeps the PARTY row as it is', (tester) async {
      final (source, _) = build();
      await pumpGrid(tester, source);
      final before = values(source, 3);
      for (final col in [2, 4]) {
        await tapCell(tester, 3, col);
        await pressEnter(tester);
        expect(values(source, 3), before);
      }
      expect(values(source, 2)[10], 'BROKER');
    });

    testWidgets('$name: each row is checked against its own amount', (tester) async {
      final (source, list) = build();
      await pumpGrid(tester, source);
      await tapCell(tester, 3, 2);
      await tester.enterText(find.byType(TextField), '201.19');
      await pressEnter(tester);
      expect(find.text('Alert'), findsNothing);
      expect(list[3].jAmtRs, 201.19);
      expect(list[2].jAmtRs, 0.0);

      await tapCell(tester, 2, 2);
      await tester.enterText(find.byType(TextField), '3');
      await pressEnter(tester);
      expect(find.text('Alert'), findsOneWidget);
      expect(find.textContaining('2.01'), findsWidgets);
      expect(list[2].jAmtRs, 0.0);
      await pressEnter(tester);
      expect(find.text('Alert'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('$name: Enter closes the alert and does not reopen it', (tester) async {
      final (source, list) = build();
      await pumpGrid(tester, source);
      await tapCell(tester, 3, 2);
      await tester.enterText(find.byType(TextField), '500');
      await pressEnter(tester);
      expect(find.text('Alert'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));

      await pressEnter(tester);
      expect(find.text('Alert'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Alert'), findsNothing);

      // The cell is still open: a valid amount is accepted straight away.
      await tester.enterText(find.byType(TextField), '100');
      await pressEnter(tester);
      expect(list[3].jAmtRs, 100.0);

      // OK button works too.
      await tapCell(tester, 3, 2);
      await tester.enterText(find.byType(TextField), '500');
      await pressEnter(tester);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Alert'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('$name: a sorted grid updates the right row', (tester) async {
      final (source, list) = build();
      await pumpGrid(tester, source);
      source.sortedColumns.add(const SortColumnDetails(
          name: 'Amt Rs', sortDirection: DataGridSortDirection.descending));
      await source.sort();
      await tester.pumpAndSettle();
      // Sorted: S-3, S-2, S-4 PARTY, S-4 BROKER
      final y = tester.getCenter(find.text('PARTY').at(2)).dy;
      final x = tester.getCenter(find.text('S-2')).dx + 120;
      await tester.tapAt(Offset(x, y));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '150');
      await pressEnter(tester);
      expect(list[3].jAmtRs, 150.0);
      expect(source.rows.map((r) => r.getCells()[10].value).toList(),
          ['PARTY', 'PARTY', 'BROKER', 'PARTY']);
    });
  });
}
