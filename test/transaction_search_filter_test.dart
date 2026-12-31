import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/branch_transfer/branch_transfer_form_screen.dart';
import 'package:real_web_rough_entry_system/branch_transfer/branch_transfer_mst_model.dart';
import 'package:real_web_rough_entry_system/branch_transfer_confirm/branch_transfer_confirm_form_screen.dart';
import 'package:real_web_rough_entry_system/branch_transfer_confirm/branch_transfer_confirm_mst_model.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/import_entry/import_api.dart';
import 'package:real_web_rough_entry_system/import_entry/import_form_screen.dart';
import 'package:real_web_rough_entry_system/import_entry/import_model.dart';
import 'package:real_web_rough_entry_system/internal_stock_transfer/internal_stock_transfer_form_screen.dart';
import 'package:real_web_rough_entry_system/internal_stock_transfer/internal_stock_transfer_mst_model.dart';
import 'package:real_web_rough_entry_system/internal_stock_transfer_confirm/internal_stock_transfer_confirm_form_screen.dart';
import 'package:real_web_rough_entry_system/internal_stock_transfer_confirm/internal_stock_transfer_confirm_mst_model.dart';
import 'package:real_web_rough_entry_system/memo%20issue/memo_issue_model.dart';
import 'package:real_web_rough_entry_system/memo%20issue/memoiss_form_screen.dart';
import 'package:real_web_rough_entry_system/memo%20receive/memo_rec_model.dart';
import 'package:real_web_rough_entry_system/memo%20receive/memorec_form_screen.dart';
import 'package:real_web_rough_entry_system/party/party_model.dart';
import 'package:real_web_rough_entry_system/payment/payment_form_screen.dart';
import 'package:real_web_rough_entry_system/payment/payment_mst_model.dart';
import 'package:real_web_rough_entry_system/polish_purchase/polish_purchase_form_screen.dart';
import 'package:real_web_rough_entry_system/polish_purchase/polish_purchase_model.dart';
import 'package:real_web_rough_entry_system/purchase/purchase_details_model.dart';
import 'package:real_web_rough_entry_system/purchase/purchase_form_screen.dart';
import 'package:real_web_rough_entry_system/reassortment/reassortment_api.dart';
import 'package:real_web_rough_entry_system/reassortment/reassortment_form_screen.dart';
import 'package:real_web_rough_entry_system/sale/sale_form_screen.dart';
import 'package:real_web_rough_entry_system/sale/sale_model.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:real_web_rough_entry_system/user/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'column_search_keys.dart';

/// One Transaction screen: how to open it, how to fill its search list with
/// the ids 1, 2 and 3 (weight or amount = id), and the columns to filter.
class _Case {
  final String name;
  final Widget screen;
  final void Function(DefaultController dc) fill;
  final String textColumn;
  final String idColumn;
  final String numberColumn;

  const _Case(this.name, this.screen, this.fill, this.textColumn, {this.idColumn = 'ID', this.numberColumn = 'ID'});
}

const _ids = [1, 2, 3];
String _day(int i) => '2026-12-0${i}T10:00:00.000';

final _cases = <_Case>[
  _Case('Rough Purchase', const PurchaseFormScreen(showHeader: false), (dc) {
    dc.purchaseDataList.assignAll(_ids.map((i) => PurchaseDetailsModel.fromJson(
        {'RoughPurMstID': i, 'InvoiceNo': 'R$i', 'InvoiceDate': _day(i), 'PartyCode': i, 'TWeight': i * 1.5, 'CompanyCode': 1})));
  }, 'Party'),
  _Case('Polish Purchase', const PolishPurchaseFormScreen(showHeader: false), (dc) {
    dc.polishPurchaseList.assignAll(_ids.map((i) => PolishPurchaseModel.fromJson(
        {'PolishPurMstID': i, 'InvoiceNo': 'P$i', 'InvoiceDate': _day(i), 'PartyCode': i, 'CompanyCode': 1})));
  }, 'Party'),
  _Case('Branch Transfer', const BranchTransferFormScreen(), (dc) {
    dc.branchTransferList.assignAll(_ids.map((i) => BranchTransferMstModel.fromJson(
        {'BranchTransferMstID': i, 'TransferDate': _day(i), 'FromCrId': i, 'ToCrId': 1, 'CompanyCode': 1})));
  }, 'FromMan'),
  _Case('Branch Transfer Confirm', const BranchTransferConfirmFormScreen(), (dc) {
    dc.branchTransferConfirmList.assignAll(_ids.map((i) => BranchTransferConfirmMstModel.fromJson(
        {'BranchTransferConfirmMstID': i, 'CreatedAt': _day(i), 'ToCrId': i, 'ManagerName': 'Man $i'})));
  }, 'ManagerName'),
  _Case('Internal Stock Transfer', const InternalStockTransferFormScreen(), (dc) {
    dc.internalStockTransferList.assignAll(_ids.map((i) => InternalStockTransferMstModel.fromJson(
        {'InternalStockTransferMstID': i, 'TransferDate': _day(i), 'FromCrId': i, 'ToCrId': 1, 'CompanyCode': 1})));
  }, 'FromMan'),
  _Case('Internal Stock Transfer Confirm', const InternalStockTransferConfirmFormScreen(), (dc) {
    dc.internalStockTransferConfirmList.assignAll(_ids.map((i) => InternalStockTransferConfirmMstModel.fromJson(
        {'InternalStockTransferConfirmMstID': i, 'CreatedAt': _day(i), 'ToCrId': i, 'ManagerName': 'Man $i'})));
  }, 'ManagerName'),
  _Case('Memo Issue', const MemoIssFormScreen(showHeader: false), (dc) {
    dc.memoIssueList.assignAll(_ids.map((i) => MemoIssueModel.fromJson(
        {'MemoIssueMstID': i, 'SDate': _day(i), 'InvoiceDate': _day(i), 'PartyCode': i, 'TWeight': i * 1.0, 'TotRsAmt': i * 10.0, 'CompanyCode': 1})));
  }, 'Party', numberColumn: 'Tot Wt'),
  _Case('Memo Return', const MemoRecFormScreen(showHeader: false), (dc) {
    dc.memoRecList.assignAll(_ids.map((i) => MemoRecModel.fromJson(
        {'MemoRecMstID': i, 'SDate': _day(i), 'InvoiceDate': _day(i), 'PartyCode': i, 'CompanyCode': 1})));
  }, 'Party'),
  _Case('Polish Sale', const SaleFormScreen(showHeader: false), (dc) {
    dc.polishSaleList.assignAll(_ids.map((i) => PolishSaleModel.fromJson(
        {'PolishSaleMstID': i, 'InvoiceNo': 'S$i', 'InvoiceDate': _day(i), 'PartyCode': i, 'TWeight': i * 1.0, 'CompanyCode': 1})));
  }, 'Party', numberColumn: 'Tot Wt'),
  _Case('Payment', const PaymentFormScreen(showHeader: false), (dc) {
    dc.paymentMstList.assignAll(_ids.map((i) => PaymentMstModel.fromJson(
        {'PaymentMstID': i, 'PaymentDate': _day(i), 'ChequeNo': 'C$i', 'PartyCode': i, 'JAmtRs': i * 1.0, 'UAmtRs': 0.0, 'AAmtRs': 0.0, 'CompanyCode': 1})));
  }, 'Party', idColumn: 'Id', numberColumn: 'Jama AmtRs'),
  _Case('Import', const ImportFormScreen(showHeader: false), (dc) {
    ImportApi.to.importList.assignAll(_ids.map((i) => ImportMstModel(
        importMstID: i, importDate: _day(i), managerName: 'Man $i', kapanNo: 'K$i', totWt: i * 1.5)));
  }, 'Manager'),
  _Case('Reassortment', const ReassortmentFormScreen(showHeader: false), (dc) {
    ReassortmentApi.to.list.assignAll(_ids.map((i) =>
        <String, dynamic>{'ReassortMstID': i, 'ReassortDate': _day(i), 'ManagerName': 'Man $i', 'TotIssWt': i * 1.5}));
  }, 'Manager'),
];

/// Lets the delayed focus calls, dialogs and failed API calls finish.
Future<void> _wait(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<int> _shownIds(WidgetTester tester, String idColumn) {
  final grid = tester.widget<AppDataGrid>(find.byType(AppDataGrid));
  return grid.source.effectiveRows
      .map((r) => r.getCells().firstWhere((c) => c.columnName == idColumn).value as int)
      .toList()
    ..sort();
}

Future<void> _openFilter(WidgetTester tester, String column) async {
  await tester.tap(find.byKey(ValueKey('grid_filter_icon_$column')));
  await _wait(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'username': 'AdminUser', 'companyCode': 1, 'branchCode': 1, 'userGroup': 'ADMIN'});
    Get.reset();
    Get.put(ThemeController());
    Get.put(TabControllerX());
    final dc = Get.put(DefaultController());
    dc.companyCode.value = 1;
    dc.currentUserGrp.value = 'ADMIN';
  });

  // No server in a test: every API call answers with an empty list.
  setUpAll(() {
    ApiService.to.dio.interceptors.insert(
      0,
      dio.InterceptorsWrapper(
        onRequest: (options, handler) =>
            handler.resolve(dio.Response(requestOptions: options, statusCode: 200, data: <dynamic>[])),
      ),
    );
  });

  tearDown(Get.reset);

  for (final c in _cases) {
    testWidgets('${c.name}: search list column filter works and stays', (tester) async {
      tester.view.physicalSize = const Size(3000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 30));
      });

      await tester.pumpWidget(GetMaterialApp(home: Scaffold(body: c.screen)));
      await _wait(tester);
      await tester.tap(find.text('Search').first);
      await _wait(tester);

      final dc = Get.find<DefaultController>();
      dc.companyCode.value = 1;
      dc.partyMstList.assignAll(_ids.map((i) => PartyMstModel(partyCode: i, partyName: 'Party $i')));
      dc.userModelList.assignAll(_ids.map((i) => UserModel(counterMstId: i, userName: 'Man $i', branchCode: 1)));
      c.fill(dc);
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [1, 2, 3]);

      // From / To range on a number column
      await _openFilter(tester, c.numberColumn);
      final fields = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
      await tester.enterText(fields.at(0), '2');
      await tester.tap(find.text('Apply Range Filter'));
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2, 3]);
      expect(find.text('Active Filters:'), findsOneWidget);

      // Tick list on a text column, together with the range
      await _openFilter(tester, c.textColumn);
      final firstValue = find.descendant(of: find.byType(Dialog), matching: find.byType(Checkbox)).at(3);
      await tester.tap(firstValue); // untick the third value
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2]);

      // Window resized: the list is built again, the filter must stay
      tester.view.physicalSize = const Size(2800, 1300);
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2]);

      // Data refreshed: the filter must stay
      c.fill(dc);
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2]);

      await tester.tap(find.text('Clear All'));
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [1, 2, 3]);

      // Text field under the column name
      final field = find.descendant(
          of: find.byKey(ValueKey('grid_column_search_${c.textColumn}')), matching: find.byType(TextField));
      await tester.enterText(field, c.textColumn == 'Party' ? 'y 2' : 'n 2');
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2]);
      c.fill(dc); // data refreshed: text and filter must stay
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [2]);
      expect(tester.widget<TextField>(field).controller!.text, isNotEmpty);
      await tester.enterText(field, '');
      await _wait(tester);
      expect(_shownIds(tester, c.idColumn), [1, 2, 3]);
      await checkKeysStayInField(tester, field);
    });
  }
}
