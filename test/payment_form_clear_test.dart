import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/party/party_model.dart';
import 'package:real_web_rough_entry_system/payment/payment_form_screen.dart';
import 'package:real_web_rough_entry_system/payment/payment_mst_model.dart';
import 'package:real_web_rough_entry_system/payment/pending_payment_model.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fake server. Nothing in this test reaches a real API or database.
class _FakeServer implements HttpClientAdapter {
  int saveStatus = 200;
  int saves = 0;
  Map<String, dynamic>? payload;
  Completer<void>? holdSave;
  Completer<void>? holdReload;
  Completer<void>? holdDetails;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    ResponseBody json(Object body, [int status = 200]) => ResponseBody.fromString(
        jsonEncode(body), status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
    final path = o.uri.toString();
    if (path.contains('payment-mst/save') || path.contains('payment-mst/full')) {
      saves++;
      if (o.data is String) payload = jsonDecode(o.data as String) as Map<String, dynamic>;
      await holdSave?.future;
      return json({'message': 'server says', 'data': null}, saveStatus);
    }
    if (path.contains('search/paymentDetails')) {
      await holdDetails?.future;
      final party = o.uri.queryParameters['partyCode'];
      return json([_row('E-$party', 'PARTY', 500, jama: party == '2' ? 60 : 0)]);
    }
    await holdReload?.future;
    if (path.contains('getPendingPayment')) return json(_pending);
    return json([]);
  }
}

Map<String, dynamic> _row(String inv, String type, num amt, {num jama = 0, int party = 2, num? usd}) => {
      'InvNo': inv, 'MstID': 4, 'SubRefID': 1, 'TraType': type, 'TrnType': 'Sale', 'DrCr': 'DR',
      'DueDate': '2026-11-30', 'OrgInvDate': '2026-11-25', 'AmtRs': amt.toDouble(), 'BAmtRs': amt.toDouble(),
      'JAmtRs': jama.toDouble(), 'UAmtRs': 0.0, 'OAmtRs': 0.0, 'PartyCode': party, 'CompanyCode': 1,
      'AmtDollar': usd?.toDouble(), 'BAmtDollar': (usd ?? 0).toDouble(), 'BDDrCr': usd == null ? 'Cr' : 'Dr',
      'JAmtDollar': 0.0, 'UAmtDollar': 0.0, 'OAmtDollar': 0.0,
    };

final _pending = [
  _row('S-4', 'PARTY', 201.19),
  _row('S-4', 'BROKER', 2.01),
  _row('S-9', 'PARTY', 90, party: 3, usd: 9),
  _row('S-10', 'PARTY', 50, party: 3),
];

void main() {
  late DefaultController c;
  late _FakeServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({'username': 'x', 'companyCode': 1});
    Get.reset();
    Get.put(ThemeController());
    Get.put(TabControllerX());
    c = Get.put(DefaultController());
    server = _FakeServer();
    ApiService.to.dio.httpClientAdapter = server;
    c.companyCode.value = 1;
    c.canUserEdit.value = true;
    c.canUserDelete.value = true;
    c.partyMstList.assignAll([
      PartyMstModel(partyCode: 1, partyName: 'CASH', typeCode: 3, companyCode: 1),
      PartyMstModel(partyCode: 2, partyName: 'EVERMINE', typeCode: 1, companyCode: 1),
      PartyMstModel(partyCode: 3, partyName: 'OTHER', typeCode: 1, companyCode: 1),
    ]);
    c.pendingPaymentList.assignAll(_pending.map(PendingPaymentModel.fromJson));
    c.paymentMstList.assignAll([
      PaymentMstModel(
          paymentMstID: 77, paymentDate: '2026-12-01', paymentDay: 'Tuesday', chequeNo: 'CH7',
          partyCode: 1, accountCode: 2, jAmtRs: 100.0, uAmtRs: 0.0, aAmtRs: 100.0, pAmtRs: 0.0, remarks1: 'old', companyCode: 1),
    ]);
  });

  Future<PaymentFormScreenState> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GetMaterialApp(home: PaymentFormScreen(showHeader: false)));
    await tester.pump(const Duration(seconds: 1));
    return tester.state<PaymentFormScreenState>(find.byType(PaymentFormScreen));
  }

  Future<void> settle(WidgetTester tester) async {
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> press(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> pick(WidgetTester tester, String label, String? code) async {
    tester
        .widgetList<AppDropdown<String>>(find.byType(AppDropdown<String>))
        .firstWhere((d) => d.label!.startsWith(label))
        .onChanged!(code);
    await settle(tester);
  }

  /// Add, both parties, Jama 201.19 and 150 typed on the S-4 PARTY row.
  Future<void> fill(WidgetTester tester, PaymentFormScreenState s) async {
    await press(tester, 'Add');
    await pick(tester, 'Book', '1');
    await pick(tester, 'Account', '2');
    s.checkNoController.text = 'CH1';
    s.exRateController.text = '80';
    s.jamaCreditController.text = '201.19';
    s.remarks1Controller.text = 'note';
    await settle(tester);
    await _typeJama(tester, '150');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(s.accountPartyCreditDebitDataGridSource.first.jAmtRs, 150);
    expect(double.parse(s.accountCreditController.text), closeTo(51.19, 0.001));
  }

  void expectCleared(PaymentFormScreenState s) {
    for (final t in [
      s.dateController, s.checkNoController, s.balance1Controller, s.balance2Controller,
      s.jamaCreditController, s.udharDebitController, s.mstIdController, s.remarks1Controller,
      s.bookUdharController, s.bookCreditController, s.accountUdharController,
      s.accountCreditController, s.exRateController, s.jamaDollarController, s.udharDollarController,
    ]) {
      expect(t.text, '');
    }
    expect(s.selectedTypeBookParty.value, '');
    expect(s.selectedTypeAccountParty.value, '');
    expect(s.selectedPaymentMstID.value, 0);
    expect(s.paymentDay, isNull);
    expect(s.accountPartyCreditDebitDataGridSource, isEmpty);
    expect(s.editAccountPartyCreditDebitDataGridSource, isEmpty);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1)); // the wait to focus + Add
  }

  testWidgets('Cancel clears everything, also the amounts typed on the rows', (tester) async {
    final s = await open(tester);
    await fill(tester, s);
    await press(tester, 'Cancel');
    expectCleared(s);
    await press(tester, 'Add');
    await pick(tester, 'Account', '2');
    expect(s.accountPartyCreditDebitDataGridSource.map((e) => e.jAmtRs), [0, 0]);
    await finish(tester);
  });

  testWidgets('Cancel works while a row has a wrong amount open', (tester) async {
    final s = await open(tester);
    await fill(tester, s);
    await _typeJama(tester, '999');
    await press(tester, 'Cancel');
    expect(find.text('Alert'), findsNothing);
    expectCleared(s);
    await finish(tester);
  });

  testWidgets('Save clears at once, saves once, and an error keeps the entry', (tester) async {
    final s = await open(tester);
    await fill(tester, s);

    server.saveStatus = 500;
    await press(tester, 'Save');
    expect(s.jamaCreditController.text, '201.19');
    expect(s.accountPartyCreditDebitDataGridSource.first.jAmtRs, 150);
    await press(tester, 'OK');

    server
      ..saves = 0
      ..saveStatus = 200
      ..holdSave = Completer()
      ..holdReload = Completer();
    await tester.tap(find.text('Save'));
    await tester.pump();
    server.holdSave!.complete();
    await settle(tester);
    expect(server.saves, 1);
    expectCleared(s); // the lists are still reloading here
    server.holdReload!.complete();
    await settle(tester);
    await finish(tester);
  });

  testWidgets('Changing a party clears amounts on the rows too', (tester) async {
    final s = await open(tester);
    await fill(tester, s);
    await pick(tester, 'Book', null);
    expect(s.jamaCreditController.text, '');
    expect(s.exRateController.text, '');
    expect(s.accountPartyCreditDebitDataGridSource.map((e) => e.jAmtRs), [0, 0]);
    await pick(tester, 'Account', '3');
    expect(s.accountPartyCreditDebitDataGridSource.map((e) => e.invNo), ['S-9', 'S-10']);
    await finish(tester);
  });

  testWidgets('Emptying Jama empties the On A/C amounts', (tester) async {
    final s = await open(tester);
    await press(tester, 'Add');
    await pick(tester, 'Account', '2');
    s.jamaCreditController.text = '5';
    await settle(tester);
    expect(double.parse(s.accountCreditController.text), 5);
    s.jamaCreditController.text = '';
    await settle(tester);
    expect(s.accountCreditController.text, '');
    expect(s.bookUdharController.text, '');
    await finish(tester);
  });

  testWidgets('Edit after an open entry, party change, and Delete', (tester) async {
    final s = await open(tester);
    await fill(tester, s);
    await press(tester, 'Search');
    await tester.tap(find.text('CH7'));
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text('CH7').evaluate().isNotEmpty) await tester.tap(find.text('CH7'));
    await settle(tester);
    expect(s.selectedPaymentMstID.value, 77);
    expect(s.checkNoController.text, 'CH7');
    expect(s.exRateController.text, '');
    expect(s.accountPartyCreditDebitDataGridSource, isEmpty);
    expect(s.editAccountPartyCreditDebitDataGridSource.single.jAmtRs, 60);
    expect(find.text('ACCOUNT OUTSTANDING (1)'), findsOneWidget);
    expect(double.parse(s.accountCreditController.text), 40);

    await pick(tester, 'Account', '3');
    expect(s.editAccountPartyCreditDebitDataGridSource.single.invNo, 'E-3');
    expect(double.parse(s.accountCreditController.text), 100); // nothing on the new party's bills

    // Delete asks first
    server.saves = 0;
    await press(tester, 'Delete');
    expect(find.text('Confirm Delete'), findsOneWidget);
    await press(tester, 'Cancel');
    expect(server.saves, 0);
    expect(s.selectedPaymentMstID.value, 77);
    await press(tester, 'Delete');
    await press(tester, 'Delete');
    expect(server.saves, 1);
    expectCleared(s);
    await finish(tester);
  });

  testWidgets('A saved payment keeps its values when a party is changed', (tester) async {
    c.partyMstList.add(PartyMstModel(partyCode: 4, partyName: 'ICICI BANK', typeCode: 4, companyCode: 1));
    c.partyMstList.add(PartyMstModel(partyCode: 5, partyName: 'HDFC BANK', typeCode: 4, companyCode: 1));
    final s = await open(tester);
    await press(tester, 'Search');
    await tester.tap(find.text('CH7'));
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text('CH7').evaluate().isNotEmpty) await tester.tap(find.text('CH7'));
    await settle(tester);
    s.exRateController.text = '20';
    s.remarks1Controller.text = 'note';
    await settle(tester);
    List<String> top() => [
          s.jamaCreditController.text, s.udharDebitController.text, s.exRateController.text,
          s.jamaDollarController.text, s.udharDollarController.text, s.remarks1Controller.text,
          s.checkNoController.text, s.dateController.text, s.mstIdController.text,
        ];
    final before = top();
    expect(double.parse(before.first), 100);
    final rows = s.editAccountPartyCreditDebitDataGridSource;
    void same({double jama = 60}) {
      expect(top(), before);
      expect(rows.single.invNo, 'E-2');
      expect(rows.single.jAmtRs, jama);
      expect(double.parse(s.accountCreditController.text), 100 - jama);
      expect(double.parse(s.bookUdharController.text), 100);
    }

    same();
    await pick(tester, 'Book', '4');
    expect(s.selectedTypeBookParty.value, '4');
    same();
    // an amount typed after opening, also while its cell is still open
    await _typeJama(tester, '70', inv: 'E-2');
    await pick(tester, 'Book', '1');
    final cell = find.descendant(
        of: find.byKey(s.accountPartyDataGridKey), matching: find.byType(TextField));
    expect(tester.widget<TextField>(cell).controller!.text, '70');
    await tester.showKeyboard(cell);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    same(jama: 70);
    await pick(tester, 'Account', '2'); // the same party
    same(jama: 70);
    await pick(tester, 'Book', '4');
    same(jama: 70);

    // Another account party: its own bills, not paid yet; no save before they are loaded
    server.saves = 0;
    server.holdDetails = Completer();
    await pick(tester, 'Account', '3');
    c.isLoading.value = false; // another list finished loading: Save is active again
    await settle(tester);
    await press(tester, 'Save');
    expect(server.saves, 0);
    expect(find.textContaining('still loading'), findsOneWidget);
    await press(tester, 'OK');
    server.holdDetails!.complete();
    server.holdDetails = null;
    await settle(tester);
    expect(top(), before);
    expect(rows.single.invNo, 'E-3');
    expect(rows.single.jAmtRs, 0);
    expect(double.parse(s.accountCreditController.text), 100);
    // Jama stays open for typing, Udhar stays closed
    TextField field(TextEditingController t) => tester.widget<TextField>(
        find.byWidgetPredicate((w) => w is TextField && w.controller == t));
    bool open2(TextEditingController t) => (field(t).enabled ?? true) && !field(t).readOnly;
    expect(open2(s.jamaCreditController), isTrue);
    expect(open2(s.udharDebitController), isFalse);

    // Back to the payment's own party: the saved amounts are there again
    await pick(tester, 'Account', '2');
    same();

    // Bank and Bank is not allowed: the other party is emptied, the amounts stay
    await pick(tester, 'Account', '5');
    expect(s.selectedTypeBookParty.value, '');
    expect(top(), before);
    await pick(tester, 'Book', '4');
    expect(s.selectedTypeAccountParty.value, '');
    expect(rows, isEmpty);
    expect(top(), before);

    await pick(tester, 'Account', '2');
    same();
    await press(tester, 'Save');
    expect(server.saves, 1);
    expect(server.payload!['master']['PartyCode'], 4);
    expect(server.payload!['master']['JAmtRs'], 100);
    expect((server.payload!['detAcc'] as List).single['JAmtRs'], 60);
    await finish(tester);
  });

  Future<void> enter(WidgetTester tester, String inv, String column, String amount) async {
    await _typeJama(tester, amount, column: column, inv: inv);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
  }

  testWidgets(r'$ columns: filled, checked, and saved balanced', (tester) async {
    c.amountDollarDecimals.value = 2;
    c.amountRsDecimals.value = 2;
    final s = await open(tester);
    for (final h in [r'Jama $', r'Udhar $', r'Out Amt $', r'Amt $']) {
      expect(find.text(h), findsOneWidget);
    }
    await press(tester, 'Add');
    await pick(tester, 'Book', '1');
    await pick(tester, 'Account', '3');
    s.exRateController.text = '30';
    s.jamaCreditController.text = '100';
    await settle(tester);
    expect(s.jamaDollarController.text, '3.33');

    final rows = s.accountPartyCreditDebitDataGridSource;
    await enter(tester, 'S-9', 'Jama Rs', '70');
    expect(rows[0].jAmtDollar, 2.33);
    expect(rows[0].oAmtDollar, 6.67);
    await enter(tester, 'S-10', 'Jama Rs', '30');
    expect(rows[1].jAmtDollar, 1.0);
    expect(rows[1].oAmtDollar, 0.0); // the invoice has no $ amount
    expect(find.text(r'$ 0.00'), findsNWidgets(2)); // nothing left on account

    // More than the invoice's own $ is refused
    await enter(tester, 'S-9', r'Jama $', '9.5');
    expect(find.textContaining(r'Jama $ (9.50) cannot be greater than Out Amt $ (9.00)'), findsOneWidget);
    await press(tester, 'OK');
    await tester.enterText(find.byType(TextField).last, '9.5');
    await tester.pump(const Duration(seconds: 1));

    // More than the payment's $ is refused on Save
    await enter(tester, 'S-9', r'Jama $', '8');
    expect(rows[0].jAmtRs, 70);
    await press(tester, 'Save');
    expect(server.saves, 0);
    expect(find.textContaining('cannot be greater than Jama Amount'), findsOneWidget);
    await press(tester, 'OK');

    // Typing $ or Ex.Rate in the header leaves the rows' $ alone
    s.jamaDollarController.text = '4';
    await settle(tester);
    expect(double.parse(s.exRateController.text), 25);
    expect(rows.map((e) => e.jAmtDollar), [8, 1]);
    s.exRateController.text = '20';
    await settle(tester);
    expect(rows.map((e) => e.jAmtDollar), [8, 1]);
    // but a row's own Rs still fills that row's $
    await enter(tester, 'S-10', 'Jama Rs', '30');
    expect(rows.map((e) => e.jAmtDollar), [8, 1.5]);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await enter(tester, 'S-9', r'Jama $', '3');
    await settle(tester);

    await press(tester, 'Save');
    expect(server.saves, 1);
    final ledger = (server.payload!['ledger'] as List).cast<Map<String, dynamic>>();
    double total(String k) => ledger.fold(0.0, (t, r) => t + ((r[k] as num?) ?? 0));
    expect(total('DebitDollar'), 5);
    expect(total('CreditDollar'), 5);
    final inv = ledger.where((r) => r['InvoiceNo'] != 'ON ACCOUNT').toList();
    expect(inv.map((r) => r['CreditDollar']), [3, 1.5]);
    expect(inv[0]['InvAmtDollar'], 9);
    expect(inv[1].containsKey('InvAmtDollar'), isFalse); // stays empty, as on the invoice
    final det = (server.payload!['detAcc'] as List).cast<Map<String, dynamic>>();
    expect(det.map((r) => r['JAmtDollar']), [3, 1.5]);
    expect(det[0]['OAmtDollar'], 6);
    final out = Platform.environment['PAYLOAD_OUT'];
    if (out != null) File(out).writeAsStringSync(jsonEncode(server.payload));
    expectCleared(s);

    await press(tester, 'OK');
    await press(tester, 'Add');
    await pick(tester, 'Account', '3');
    expect(s.accountPartyCreditDebitDataGridSource.map((e) => e.jAmtDollar), [0, 0]);
    await finish(tester);
  });

  testWidgets('Search list shows every column with its value', (tester) async {
    c.amountRsDecimals.value = 2;
    c.amountDollarDecimals.value = 2;
    c.exchangeRateDecimals.value = 2;
    c.paymentMstList.assignAll([
      PaymentMstModel.fromJson({
        'PaymentMstID': 31, 'PaymentDate': '2026-12-25', 'PaymentDay': 'Friday', 'ChequeNo': 'CQ',
        'PartyCode': 1, 'AccountCode': 2, 'RateType': 'RS', 'ExRate': 100, 'JAmtRs': 0,
        'JAmtDollar': 0, 'UAmtRs': 200, 'UAmtDollar': 2, 'AAmtRs': 0, 'AAmtDollar': 0,
        'Remarks1': 'my note', 'CompanyCode': 1,
      }),
      // Empty fields must not break the list
      PaymentMstModel.fromJson({'PaymentMstID': 32, 'PartyCode': 1, 'AccountCode': 3, 'CompanyCode': 1}),
    ]);
    await open(tester);
    tester.view.physicalSize = const Size(3000, 1200);
    await press(tester, 'Search');
    for (final t in [
      'MST ID', 'Date', 'Day', 'Cheque / Ref No.', 'Book Party', 'Account Party', 'Rate Type', 'Ex.Rate',
      'Jama Amt Rs', r'Jama Amt $', 'Udhar Amt Rs', r'Udhar Amt $', 'Acc. Amt Rs', r'Acc. Amt $', 'Remarks',
      '31', '32', '25-12-2026', 'Friday', 'CQ', 'EVERMINE', 'OTHER', 'RS', '100.00', 'my note',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('CASH'), findsNWidgets(2));
    expect(find.text('200.00'), findsNWidgets(2)); // row and total
    expect(find.text('2.00'), findsNWidgets(2));
    await finish(tester);
  });

  group('Enter', () {
    Future<void> enterKey(WidgetTester tester) async {
      // A real Enter: key event, then the text field's own action
      final focus = FocusManager.instance.primaryFocus!;
      final inText = focus.context?.findAncestorStateOfType<EditableTextState>() != null ||
          focus.context?.widget is EditableText;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      if (inText) await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
    }

    bool onButton(String text) {
      final focus = FocusManager.instance.primaryFocus?.context;
      return focus != null &&
          find.descendant(of: find.byWidget(focus.widget), matching: find.text(text)).evaluate().isNotEmpty &&
          focus.findAncestorWidgetOfExactType<ElevatedButton>() != null;
    }

    Future<void> start(WidgetTester tester, PaymentFormScreenState s, String party, {bool udhar = false}) async {
      await press(tester, 'Add');
      await pick(tester, 'Book', '1');
      await pick(tester, 'Account', party);
      (udhar ? s.udharDebitController : s.jamaCreditController).text = '100';
      await settle(tester);
      final remarks = find.byWidgetPredicate((w) => w is EditableText && w.controller == s.remarks1Controller);
      await tester.tap(remarks);
      await settle(tester);
      await enterKey(tester);
    }

    Finder openCell(PaymentFormScreenState s) => find.descendant(
        of: find.byKey(s.accountPartyDataGridKey), matching: find.byType(TextField));

    testWidgets('Remarks, every row, Save, popup, + Add', (tester) async {
      final s = await open(tester);
      await start(tester, s, '3');
      final rows = s.accountPartyCreditDebitDataGridSource;
      final jamaX = tester.getCenter(find.text('Jama Rs')).dx;
      expect(tester.getCenter(openCell(s)).dx, closeTo(jamaX, 20));
      await tester.enterText(openCell(s), '60');
      await enterKey(tester);
      expect(rows[0].jAmtRs, 60);
      expect(tester.getCenter(openCell(s)).dy, closeTo(tester.getCenter(find.text('S-10')).dy, 2));

      // Too much: the popup closes with Enter and the same cell stays open
      await tester.enterText(openCell(s), '51');
      await enterKey(tester);
      expect(find.text('Alert'), findsOneWidget);
      await enterKey(tester);
      expect(find.text('Alert'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(openCell(s), '40');
      await enterKey(tester);
      expect(rows[1].jAmtRs, 40);
      expect(openCell(s), findsNothing);
      expect(onButton('Save'), isTrue);

      await enterKey(tester);
      expect(server.saves, 1);
      expect(find.text('Success'), findsOneWidget);
      await enterKey(tester);
      expect(find.text('Success'), findsNothing);
      expectCleared(s);
      expect(onButton('Add'), isTrue);
      await enterKey(tester);
      expect(s.mstIdController.text, 'AUTO');
      await finish(tester);
    });

    testWidgets('Udhar goes to the Udhar column; an error returns to Save', (tester) async {
      final s = await open(tester);
      await start(tester, s, '3', udhar: true);
      expect(tester.getCenter(openCell(s)).dx,
          closeTo(tester.getCenter(find.text('Udhar Rs')).dx, 20));
      await enterKey(tester);
      await enterKey(tester);
      expect(onButton('Save'), isTrue);
      server.saveStatus = 500;
      await enterKey(tester);
      expect(find.text('Error'), findsOneWidget);
      await enterKey(tester);
      expect(find.text('Error'), findsNothing);
      expect(onButton('Save'), isTrue);
      await finish(tester);
    });

    testWidgets('A list longer than the grid scrolls down to the last row', (tester) async {
      c.pendingPaymentList.assignAll([
        for (int i = 0; i < 30; i++) PendingPaymentModel.fromJson(_row('L-$i', 'PARTY', 500, party: 3)),
      ]);
      final s = await open(tester);
      await start(tester, s, '3');
      for (int i = 0; i < 30; i++) {
        expect(openCell(s), findsOneWidget, reason: 'row $i');
        expect(tester.getCenter(openCell(s)).dy, closeTo(tester.getCenter(find.text('L-$i')).dy, 2));
        await tester.enterText(openCell(s), '1');
        await enterKey(tester);
      }
      expect(s.accountPartyCreditDebitDataGridSource.map((e) => e.jAmtRs), everyElement(1));
      expect(onButton('Save'), isTrue);
      await finish(tester);
    });

    testWidgets('A sorted table is walked in the order shown', (tester) async {
      c.pendingPaymentList.assignAll([
        PendingPaymentModel.fromJson(_row('B', 'PARTY', 200, party: 3)),
        PendingPaymentModel.fromJson(_row('C', 'PARTY', 300, party: 3)),
        PendingPaymentModel.fromJson(_row('A', 'PARTY', 100, party: 3)),
      ]);
      final s = await open(tester);
      await press(tester, 'Add');
      await pick(tester, 'Account', '3');
      await pick(tester, 'Book', '1');
      s.jamaCreditController.text = '100';
      await settle(tester);
      final source = (s.accountPartyDataGridKey.currentWidget! as SfDataGrid).source;
      source.sortedColumns.add(const SortColumnDetails(
          name: 'Inv No', sortDirection: DataGridSortDirection.ascending));
      await source.sort();
      await settle(tester);
      await tester.tap(find.byWidgetPredicate(
          (w) => w is EditableText && w.controller == s.remarks1Controller));
      await settle(tester);
      await enterKey(tester);
      for (final amount in ['1', '2', '3']) {
        expect(openCell(s), findsOneWidget, reason: 'amount $amount');
        await tester.enterText(openCell(s), amount);
        await enterKey(tester);
      }
      expect({for (final e in s.accountPartyCreditDebitDataGridSource) e.invNo: e.jAmtRs},
          {'A': 1, 'B': 2, 'C': 3});
      expect(onButton('Save'), isTrue);
      await finish(tester);
    });

    for (final udhar in [false, true]) {
      final side = udhar ? 'Udhar' : 'Jama';
      testWidgets('$side with \$: Rs, \$ of the same row, next row, Save', (tester) async {
        c.amountDollarDecimals.value = 2;
        c.amountRsDecimals.value = 2;
        final s = await open(tester);
        s.exRateController.text = '';
        await press(tester, 'Add');
        await pick(tester, 'Book', '1');
        await pick(tester, 'Account', '3');
        s.exRateController.text = '20';
        (udhar ? s.udharDebitController : s.jamaCreditController).text = '100';
        await settle(tester);
        await tester.tap(find.byWidgetPredicate(
            (w) => w is EditableText && w.controller == s.remarks1Controller));
        await settle(tester);
        await enterKey(tester);

        final rows = s.accountPartyCreditDebitDataGridSource;
        double rs(int i) => (udhar ? rows[i].uAmtRs : rows[i].jAmtRs)!.toDouble();
        double usd(int i) => (udhar ? rows[i].uAmtDollar : rows[i].jAmtDollar)!.toDouble();
        void expectAt(String column, String inv) {
          expect(openCell(s), findsOneWidget, reason: '$column $inv');
          final at = tester.getCenter(openCell(s));
          expect(at.dx, closeTo(tester.getCenter(find.text(column)).dx, 20), reason: '$column $inv');
          expect(at.dy, closeTo(tester.getCenter(find.text(inv)).dy, 2), reason: '$column $inv');
        }

        expectAt('$side Rs', 'S-9');
        await tester.enterText(openCell(s), '60');
        await enterKey(tester);
        expectAt('$side \$', 'S-9');
        expect(tester.widget<TextField>(openCell(s)).controller!.text, '3.00');
        await enterKey(tester); // unchanged
        expect([rs(0), usd(0)], [60, 3]);
        expectAt('$side Rs', 'S-10');
        await tester.enterText(openCell(s), '40');
        await enterKey(tester);
        expectAt('$side \$', 'S-10');
        await tester.enterText(openCell(s), '1.5');
        await enterKey(tester);
        expect([rs(1), usd(1)], [40, 1.5]);
        expect(openCell(s), findsNothing);
        expect(onButton('Save'), isTrue);
        await enterKey(tester);
        expect(server.saves, 1);
        await enterKey(tester);
        expect(onButton('Add'), isTrue);
        await finish(tester);
      });
    }

    testWidgets(r'Too much $ keeps the $ cell open; sorted by Rs no row is lost', (tester) async {
      c.amountDollarDecimals.value = 2;
      c.amountRsDecimals.value = 2;
      final s = await open(tester);
      await press(tester, 'Add');
      await pick(tester, 'Book', '1');
      await pick(tester, 'Account', '3');
      s.exRateController.text = '20';
      s.jamaCreditController.text = '100';
      await settle(tester);
      final source = (s.accountPartyDataGridKey.currentWidget! as SfDataGrid).source;
      source.sortedColumns.add(const SortColumnDetails(
          name: 'Jama Rs', sortDirection: DataGridSortDirection.ascending));
      await source.sort();
      await settle(tester);
      await tester.tap(find.byWidgetPredicate(
          (w) => w is EditableText && w.controller == s.remarks1Controller));
      await settle(tester);
      await enterKey(tester);
      final rows = s.accountPartyCreditDebitDataGridSource;
      await tester.enterText(openCell(s), '60'); // S-9 now sorts below S-10
      await enterKey(tester);
      await tester.enterText(openCell(s), '9.5');
      await enterKey(tester);
      expect(find.text('Alert'), findsOneWidget);
      await enterKey(tester);
      expect(find.text('Alert'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(openCell(s), '4');
      await enterKey(tester);
      expect(rows[0].jAmtDollar, 4);
      expect(tester.getCenter(openCell(s)).dy,
          closeTo(tester.getCenter(find.text('S-10')).dy, 2));
      await finish(tester);
    });

    testWidgets('An old payment in Edit works the same', (tester) async {
      final s = await open(tester);
      await press(tester, 'Search');
      await tester.tap(find.text('CH7'));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('CH7').evaluate().isNotEmpty) await tester.tap(find.text('CH7'));
      await settle(tester);
      expect(s.selectedPaymentMstID.value, 77);
      await tester.tap(find.byWidgetPredicate(
          (w) => w is EditableText && w.controller == s.remarks1Controller));
      await settle(tester);
      await enterKey(tester);
      expect(tester.getCenter(openCell(s)).dx,
          closeTo(tester.getCenter(find.text('Jama Rs')).dx, 20));
      await tester.enterText(openCell(s), '50');
      await enterKey(tester);
      expect(s.editAccountPartyCreditDebitDataGridSource.single.jAmtRs, 50);
      expect(onButton('Save'), isTrue);
      await enterKey(tester);
      expect(find.text('Success'), findsOneWidget);
      await enterKey(tester);
      expect(find.text('Success'), findsNothing);
      expectCleared(s);
      expect(onButton('Add'), isTrue);
      await finish(tester);
    });

    testWidgets('No rows: Remarks goes straight to Save', (tester) async {
      final s = await open(tester);
      c.pendingPaymentList.clear();
      await start(tester, s, '3');
      expect(s.accountPartyCreditDebitDataGridSource, isEmpty);
      expect(onButton('Save'), isTrue);
      await finish(tester);
    });
  });

  testWidgets(r'$ cells stay closed until the payment has a $ amount', (tester) async {
    final s = await open(tester);
    await press(tester, 'Add');
    await pick(tester, 'Account', '3');
    s.jamaCreditController.text = '100';
    await settle(tester);
    final header = tester.getCenter(find.text(r'Jama $'));
    await tester.tapAt(Offset(header.dx, tester.getCenter(find.text('S-9')).dy));
    await settle(tester);
    expect(
        find.descendant(of: find.byKey(s.accountPartyDataGridKey), matching: find.byType(TextField)),
        findsNothing);
    await finish(tester);
  });

  /// Clicks a cell of the outstanding grid, then waits like a real user.
  Future<Finder> clickCell(WidgetTester tester, PaymentFormScreenState s, String inv,
      [String column = 'Jama Rs']) async {
    final header = tester.getCenter(find.text(column));
    await tester.tapAt(Offset(header.dx, tester.getCenter(find.text(inv).first).dy));
    await settle(tester);
    return find.descendant(
        of: find.byKey(s.accountPartyDataGridKey), matching: find.byType(TextField));
  }

  testWidgets('Clicking from one open cell straight to another opens it', (tester) async {
    final s = await open(tester);
    await press(tester, 'Add');
    await pick(tester, 'Book', '1');
    await pick(tester, 'Account', '3');
    s.jamaCreditController.text = '100';
    await settle(tester);

    final rows = s.accountPartyCreditDebitDataGridSource;
    expect(await clickCell(tester, s, 'S-9'), findsOneWidget);
    expect(await clickCell(tester, s, 'S-10'), findsOneWidget);
    await tester.enterText(await clickCell(tester, s, 'S-9'), '40');
    await tester.enterText(await clickCell(tester, s, 'S-10'), '25');
    expect(await clickCell(tester, s, 'S-9'), findsOneWidget);
    expect(rows.map((e) => e.jAmtRs), [40, 25]);

    // and the next payment starts with a working grid
    await press(tester, 'Cancel');
    await press(tester, 'Add');
    await pick(tester, 'Account', '3');
    s.jamaCreditController.text = '100';
    await settle(tester);
    expect(await clickCell(tester, s, 'S-10'), findsOneWidget);
    expect(find.text('Alert'), findsNothing);

    // also after changing the party with a cell open
    await pick(tester, 'Account', '2');
    expect(s.exRateController.text, '');
    s.jamaCreditController.text = '100';
    await settle(tester);
    expect(await clickCell(tester, s, 'S-4'), findsOneWidget);
    expect(find.text('Alert'), findsNothing);
    await finish(tester);
  });

  testWidgets('Rs on the rows cannot be more than the payment, also not in an open cell', (tester) async {
    c.amountRsDecimals.value = 3;
    final s = await open(tester);
    await press(tester, 'Add');
    await pick(tester, 'Book', '1');
    await pick(tester, 'Account', '3');
    s.jamaCreditController.text = '20.556';
    await settle(tester);
    final rows = s.accountPartyCreditDebitDataGridSource;
    await enter(tester, 'S-9', 'Jama Rs', '20.556');

    // Typed, and Save clicked without Enter
    await tester.enterText(await clickCell(tester, s, 'S-10'), '5.5');
    await press(tester, 'Save');
    expect(server.saves, 0);
    expect(find.textContaining('(26.056) cannot be greater than the payment amount (20.556)'), findsOneWidget);
    await press(tester, 'OK');

    await tester.enterText(await clickCell(tester, s, 'S-9'), '15.056');
    await press(tester, 'Save');
    expect(rows, isEmpty); // saved and cleared
    expect(server.saves, 1);
    final det = (server.payload!['detAcc'] as List).cast<Map<String, dynamic>>();
    expect(det.map((r) => r['JAmtRs']), [15.056, 5.5]);
    await finish(tester);
  });

  testWidgets('An amount being typed survives a rebuild of the form', (tester) async {
    final s = await open(tester);
    await press(tester, 'Add');
    await pick(tester, 'Account', '3');
    s.jamaCreditController.text = '100';
    await settle(tester);
    await tester.enterText(await clickCell(tester, s, 'S-9'), '40');
    s.accountPartyCreditDebitDataGridSource.refresh();
    await settle(tester);
    expect(await clickCell(tester, s, 'S-10'), findsOneWidget);
    expect(s.accountPartyCreditDebitDataGridSource.first.jAmtRs, 40);
    await finish(tester);
  });
}

Future<void> _typeJama(WidgetTester tester, String amount,
    {String column = 'Jama Rs', String inv = 'S-4'}) async {
  final header = tester.getCenter(find.text(column));
  final row = tester.getCenter(find.text(inv).first);
  await tester.tapAt(Offset(header.dx, row.dy));
  await tester.pump(const Duration(milliseconds: 500));
  final cell = find.descendant(
      of: find.byKey(tester.state<PaymentFormScreenState>(find.byType(PaymentFormScreen)).accountPartyDataGridKey),
      matching: find.byType(TextField));
  await tester.enterText(cell, amount);
  await tester.pump(const Duration(milliseconds: 100));
}
