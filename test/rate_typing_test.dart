import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/memo%20issue/memoiss_form_screen.dart';
import 'package:real_web_rough_entry_system/payment/payment_form_screen.dart';
import 'package:real_web_rough_entry_system/polish_purchase/polish_purchase_form_screen.dart';
import 'package:real_web_rough_entry_system/purchase/purchase_form_screen.dart';
import 'package:real_web_rough_entry_system/sale/sale_details_model.dart';
import 'package:real_web_rough_entry_system/sale/sale_form_screen.dart';
import 'package:real_web_rough_entry_system/sale/sale_model.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A typed rate stays as typed (it was: Rate Rs 3.556, click in Rate ($) -> 3.560).
void main() {
  setUpAll(() {
    // No server in a test: every API call answers with an empty list.
    ApiService.to.dio.interceptors.insert(
      0,
      dio.InterceptorsWrapper(
        onRequest: (o, h) => h.resolve(dio.Response(requestOptions: o, statusCode: 200, data: <dynamic>[])),
      ),
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'username': 'AdminUser', 'companyCode': 1, 'branchCode': 1, 'userGroup': 'ADMIN'});
    Get.reset();
    Get.put(ThemeController());
    Get.put(TabControllerX());
    final dc = Get.put(DefaultController());
    dc.companyCode.value = 1;
    dc.currentUserGrp.value = 'ADMIN';
    dc.canUserEdit.value = true;
    dc.currentCrId.value = 5;
    dc.currentUserBranch.value = 1;
    dc.currentUserDesiCode.value = 4;
    // Shakti Diamond's settings
    dc.rateRsDecimals.value = 3;
    dc.rateDollarDecimals.value = 4;
    dc.amountRsDecimals.value = 3;
    dc.amountDollarDecimals.value = 2;
    dc.exchangeRateDecimals.value = 7;
    dc.weightDecimals.value = 2;
  });
  tearDown(Get.reset);

  Future<void> settle(WidgetTester t) async {
    for (int i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester t, Widget screen) async {
    t.view.physicalSize = const Size(2400, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(GetMaterialApp(home: Scaffold(body: screen)));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Add').last);
    await settle(t);
  }

  Finder field(TextEditingController c) =>
      find.byWidgetPredicate((w) => w is EditableText && w.controller == c);

  // Every real click / Tab puts the cursor in the field.
  Future<void> click(WidgetTester t, TextEditingController c) async {
    await t.ensureVisible(field(c));
    await t.showKeyboard(field(c));
    c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    await t.pump();
    c.selection = TextSelection.collapsed(offset: c.text.length);
    await settle(t);
  }

  Future<void> type(WidgetTester t, TextEditingController c, String text) async {
    await click(t, c);
    await t.enterText(field(c), text);
    await settle(t);
  }

  final screens = <String, Widget>{
    'Polish Sale': const SaleFormScreen(showHeader: false),
    'Memo Issue': const MemoIssFormScreen(showHeader: false),
    'Purchase': const PurchaseFormScreen(showHeader: false),
    'Polish Purchase': const PolishPurchaseFormScreen(showHeader: false),
  };
  for (final e in screens.entries) {
    testWidgets('${e.key}: typed rates stay', (t) async {
      await open(t, e.value);
      final dynamic s = t.state(find.byType(e.value.runtimeType));
      final TextEditingController wt = s.wtController, rs = s.rateRsController, usd = s.rateDollarController;
      s.dollarRateController.text = '100';
      await settle(t);

      await type(t, wt, '2');
      await type(t, rs, '3.556');
      expect(usd.text, '0.0356');
      for (final c in [usd, wt, s.dollarRateController as TextEditingController, rs, usd]) {
        await click(t, c);
        expect(rs.text, '3.556');
      }
      expect(s.amountRsController.text, '7.112');
      await type(t, wt, '3');
      expect(rs.text, '3.556');
      expect(s.amountRsController.text, '10.668');

      // Purchase screens: only the rate of the selected currency can be typed
      if (e.key.contains('Purchase')) return;

      // $ typed: that one stays, Rs follows
      await type(t, usd, '0.0777');
      expect(rs.text, '7.770');
      await click(t, rs);
      await type(t, wt, '4');
      await click(t, usd);
      expect(usd.text, '0.0777');
      expect(s.amountRsController.text, '31.080');

      await type(t, rs, '3.556');
      await click(t, usd);
      expect(rs.text, '3.556');
    });
  }

  for (final name in ['Polish Sale', 'Memo Issue']) {
    testWidgets('$name: saved row keeps its rates on edit', (t) async {
      final screen = screens[name]!;
      await open(t, screen);
      final dynamic s = t.state(find.byType(screen.runtimeType));
      s.dollarRateController.text = '88';
      s.entries.add(<String, dynamic>{
        'id': '5', 'type': 'POLISH/REJECTION', 'saleType': 'MANUAL', 'pcs': '1', 'wt': '2.00',
        'shape': 'ROUND', 'charni': '+2', 'color': 'D', 'clarity': 'VVS',
        'rateRs': '3.556', 'amountRs': '7.112', 'rateDollar': '0.0404', 'amountDollar': '0.08',
      });
      s.setState(() {});
      await settle(t);
      t.widget<InkWell>(find
          .ancestor(of: find.byIcon(Icons.edit_outlined).first, matching: find.byType(InkWell))
          .first).onTap!();
      await settle(t);
      expect(s.rateRsController.text, '3.556');
      await click(t, s.rateDollarController);
      await type(t, s.wtController, '1.50');
      expect(s.rateRsController.text, '3.556');
      expect(s.rateDollarController.text, '0.0404');
      expect(s.amountRsController.text, '5.334');
      // new $ Rate: only Rate ($) follows
      await type(t, s.dollarRateController, '90');
      expect(s.rateRsController.text, '3.556');
      expect(s.rateDollarController.text, '0.0395');

      // Update puts the same values in the row
      s.penWtController.clear(); // no stock limit from the empty test server
      t.widgetList<AppButton>(find.byType(AppButton)).firstWhere((b) => b.text == 'Update').onPressed!();
      await settle(t);
      expect(s.entries.single['rateRs'], '3.556');
      expect(s.entries.single['amountRs'], '5.334');
      expect(s.entries.single['wt'], '1.50');
    });
  }

  testWidgets('Polish Sale: a new entry does not keep the \$ Rate of the last bill', (t) async {
    await open(t, screens['Polish Sale']!);
    final s = t.state<SaleFormScreenState>(find.byType(SaleFormScreen));
    s.dollarRateController.text = '83.3333333';
    await t.tap(find.text('Cancel').last);
    await settle(t);
    await t.tap(find.text('Add').last);
    await settle(t);
    expect(s.dollarRateController.text, '100.00');
  });

  testWidgets('Polish Sale: Add with a bill open starts an empty form', (t) async {
    await open(t, screens['Polish Sale']!);
    final s = t.state<SaleFormScreenState>(find.byType(SaleFormScreen));
    await t.tap(find.text('Cancel').last);
    await settle(t);
    await t.tap(find.text('Search').last);
    await settle(t);
    // the search has reloaded the (empty) lists from the server
    Get.find<DefaultController>().polishSaleList.assignAll([
      PolishSaleModel.fromJson({
        'PolishSaleMstID': 9, 'InvoiceNo': 'S-9', 'InvoiceDate': '2026-12-01', 'DueDate': '2026-12-01',
        'CompanyCode': 1, 'PartyCode': 2, 'BrokerCode': 22, 'RdType': r'$', 'DollarRate': 83.3333333,
      }),
    ]);
    Get.find<DefaultController>().saleDetailsList.assignAll([
      SaleDetailsModel.fromJson({'PolishSaleDetID': 1, 'PolishSaleMstID': 9, 'Carats': 2.0, 'RateRs': 5.0}),
    ]);
    await settle(t);
    await t.tap(find.text('S-9'));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('S-9'));
    await settle(t);
    expect(double.parse(s.dollarRateController.text), 83.3333333);
    expect(s.entries, hasLength(1));

    await t.tap(find.text('Add').last);
    await settle(t);
    expect(s.dollarRateController.text, '100.00');
    expect(s.entries, isEmpty);
    expect(s.invoiceNoController.text, '');
    expect(s.dateController.text, isNotEmpty);
  });

  testWidgets('Payment: a click in the \$ field keeps the typed Ex.Rate', (t) async {
    await open(t, const PaymentFormScreen(showHeader: false));
    final s = t.state<PaymentFormScreenState>(find.byType(PaymentFormScreen));
    s.exRateController.text = '88.5';
    s.jamaCreditController.text = '500.125';
    expect(s.jamaDollarController.text, '5.65');
    s.jamaDollarController.selection = const TextSelection.collapsed(offset: 0);
    s.jamaCreditController.selection = const TextSelection.collapsed(offset: 0);
    expect(s.exRateController.text, '88.5');
    expect(s.jamaCreditController.text, '500.125');
    s.jamaDollarController.text = '5'; // typed $ still sets the Ex.Rate
    expect(double.parse(s.exRateController.text), 100.025);
  });
}
