import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/acc_type/acc_type_form_screen.dart';
import 'package:real_web_rough_entry_system/acc_type/acc_type_model.dart';
import 'package:real_web_rough_entry_system/assort/assort_form_screen.dart';
import 'package:real_web_rough_entry_system/assort/assort_model.dart';
import 'package:real_web_rough_entry_system/assort/rough_assort_form_screen.dart';
import 'package:real_web_rough_entry_system/assort/rough_assort_mst_model.dart';
import 'package:real_web_rough_entry_system/branch/branch_form_screen.dart';
import 'package:real_web_rough_entry_system/branch/branch_model.dart';
import 'package:real_web_rough_entry_system/charni/charni_form_screen.dart';
import 'package:real_web_rough_entry_system/charni/charni_model.dart';
import 'package:real_web_rough_entry_system/clarity/clarity_form_screen.dart';
import 'package:real_web_rough_entry_system/clarity/clarity_model.dart';
import 'package:real_web_rough_entry_system/color/color_form_screen.dart';
import 'package:real_web_rough_entry_system/color/color_model.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/company/company_form_screen.dart';
import 'package:real_web_rough_entry_system/company/company_model.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/designation/designation_form_screen.dart';
import 'package:real_web_rough_entry_system/designation/designation_model.dart';
import 'package:real_web_rough_entry_system/expense/expense_form_screen.dart';
import 'package:real_web_rough_entry_system/expense/expense_model.dart';
import 'package:real_web_rough_entry_system/expense_group/expense_group_form_screen.dart';
import 'package:real_web_rough_entry_system/expense_group/expense_group_model.dart';
import 'package:real_web_rough_entry_system/party/party_form.dart';
import 'package:real_web_rough_entry_system/party/party_model.dart';
import 'package:real_web_rough_entry_system/polish_type/polish_type_form_screen.dart';
import 'package:real_web_rough_entry_system/polish_type/polish_type_model.dart';
import 'package:real_web_rough_entry_system/quality/quality_form_screen.dart';
import 'package:real_web_rough_entry_system/quality/quality_model.dart';
import 'package:real_web_rough_entry_system/rough/rough_model.dart';
import 'package:real_web_rough_entry_system/rough/rough_type_form_screen.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:real_web_rough_entry_system/shape/shape_form_screen.dart';
import 'package:real_web_rough_entry_system/shape/shape_model.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:real_web_rough_entry_system/user/user_form_screen.dart';
import 'package:real_web_rough_entry_system/user/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'column_search_keys.dart';

/// Text field under each column name, on the search list of every Master
/// screen: each column is typed in once.
typedef _Fill = void Function(DefaultController dc);

const _ids = [101, 102, 103];

Map<String, dynamic> _json(String idKey, String nameKey, int i) =>
    {idKey: i, nameKey: 'Name $i', 'SortID': i + 200, 'Active': i != 102, 'CompanyCode': 1};

final _cases = <(String, Widget, _Fill)>[
  ('Account Type', const AccTypeFormScreen(), (dc) =>
      dc.accTypeModelList.assignAll(_ids.map((i) => AccTypeModel.fromJson(_json('TypeCode', 'TypeName', i))))),
  ('Assort', const AssortFormScreen(showHeader: false), (dc) {
    dc.assortMstList.assignAll(
        _ids.map((i) => AssortMst.fromJson({..._json('AssortMstID', 'Name', i), 'AssortGroup': 'Group 1'})));
  }),
  ('Rough Assort', const RoughAssortFormScreen(showHeader: false), (dc) =>
      dc.roughAssortMstList.assignAll(_ids.map((i) => RoughAssortMst(
          roughAssortMstID: i, invoiceNo: 'R$i', assortWt: i * 1.5, sDate: '2026-12-01T10:00:00.000', companyCode: 1)))),
  ('Branch', const BranchFormScreen(), (dc) =>
      dc.branchModelList.assignAll(_ids.map((i) => BranchModel.fromJson(_json('BranchCode', 'BranchName', i))))),
  ('Charni', const CharniFormScreen(), (dc) =>
      dc.charniModelList.assignAll(_ids.map((i) => CharniModel.fromJson(_json('CharniCode', 'CharniName', i))))),
  ('Clarity', const ClarityFormScreen(), (dc) =>
      dc.clarityModelList.assignAll(_ids.map((i) => ClarityModel.fromJson(_json('ClarityCode', 'ClarityName', i))))),
  ('Color', const ColorFormScreen(), (dc) =>
      dc.colorModelList.assignAll(_ids.map((i) => ColorModel.fromJson(_json('ColorCode', 'ColorName', i))))),
  ('Company', const CompanyFormScreen(), (dc) =>
      dc.companyModelList.assignAll(_ids.map((i) => CompanyMstModel.fromJson(_json('CompanyMstID', 'CompanyName', i))))),
  ('Designation', const DesignationFormScreen(), (dc) =>
      dc.designationModelList.assignAll(_ids.map((i) => DesignationModel.fromJson(_json('DesiCode', 'DesiName', i))))),
  ('Expense', const ExpenseFormScreen(), (dc) =>
      dc.expenseModelList.assignAll(_ids.map((i) => ExpenseModel.fromJson(_json('ExpCode', 'ExpName', i))))),
  ('Expense Group', const ExpenseGroupFormScreen(), (dc) =>
      dc.expenseGroupModelList.assignAll(_ids.map((i) => ExpenseGroupModel.fromJson(_json('ExpGroupCode', 'ExpGroupName', i))))),
  ('Party', const PartyForm(), (dc) =>
      dc.partyMstList.assignAll(_ids.map((i) => PartyMstModel(partyCode: i, partyName: 'Name $i')))),
  ('Polish Type', const PolishTypeFormScreen(), (dc) =>
      dc.polishTypeModelList.assignAll(_ids.map((i) => PolishTypeModel.fromJson(_json('PolishTypeCode', 'PolishTypeName', i))))),
  ('Quality', const QualityFormScreen(), (dc) =>
      dc.qualityModelList.assignAll(_ids.map((i) => QualityModel.fromJson(_json('QualityCode', 'QualityName', i))))),
  ('Rough Type', const RoughTypeFormScreen(), (dc) =>
      dc.roughModel.assignAll(_ids.map((i) => RoughModel.fromJson(_json('RoughTypeCode', 'RoughTypeName', i))))),
  ('Shape', const ShapeFormScreen(), (dc) =>
      dc.shapeModelList.assignAll(_ids.map((i) => ShapeModel.fromJson(_json('ShapeCode', 'ShapeName', i))))),
  ('User', const UserFormScreen(), (dc) =>
      dc.userModelList.assignAll(_ids.map((i) => UserModel(counterMstId: i, userName: 'Name $i', branchCode: 1)))),
];

Future<void> _wait(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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

  for (final (name, screen, fill) in _cases) {
    testWidgets('$name: typing under a column name filters the list', (tester) async {
      tester.view.physicalSize = const Size(4000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 30));
      });

      await tester.pumpWidget(GetMaterialApp(home: Scaffold(body: screen)));
      await _wait(tester);
      if (find.byType(AppDataGrid).evaluate().isEmpty) {
        await tester.tap(find.text('Search').first);
        await _wait(tester);
      }
      fill(Get.find<DefaultController>());
      await _wait(tester);

      AppDataGrid grid() => tester.widget<AppDataGrid>(find.byType(AppDataGrid));
      List<Object?> values(String column) => grid()
          .source
          .effectiveRows
          .map((r) => r.getCells().firstWhere((c) => c.columnName == column).value)
          .toList();

      int typed = 0;
      for (final col in grid().columns.where((c) => c.visible && c.allowFiltering)) {
        final column = col.columnName;
        final all = values(column);
        expect(all.length, 3);
        final field = find.descendant(
            of: find.byKey(ValueKey('grid_column_search_$column')), matching: find.byType(TextField));
        expect(field, findsOneWidget, reason: column);
        final wanted = all[1];
        if (wanted == null || '$wanted'.isEmpty) continue;

        await tester.enterText(field, '$wanted'.toUpperCase());
        await _wait(tester);
        expect(values(column), all.where((v) => v == wanted).toList(), reason: '$column "$wanted"');
        await tester.enterText(field, '');
        await _wait(tester);
        expect(values(column), all, reason: '$column cleared');
        typed++;
      }
      expect(typed, greaterThan(1));

      final first = grid().columns.firstWhere((c) => c.visible && c.allowFiltering).columnName;
      await checkKeysStayInField(
          tester, find.descendant(of: find.byKey(ValueKey('grid_column_search_$first')), matching: find.byType(TextField)));
    });
  }
}
