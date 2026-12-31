import 'package:dio/dio.dart' as dio;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/column_search_field.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/controllers/theme_controller.dart';
import 'package:real_web_rough_entry_system/party-ledger/party_ledger_form_screen.dart';
import 'package:real_web_rough_entry_system/party/party_model.dart';
import 'package:real_web_rough_entry_system/report/report_screen.dart';
import 'package:real_web_rough_entry_system/report/stock_summary_report.dart';
import 'package:real_web_rough_entry_system/report/trial_balance_report.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/advanced_dashboard.dart';
import 'package:real_web_rough_entry_system/tab-view-dashboard/tab_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// The text field under each column name in the reports, the Party Ledger and
/// the dashboard tables, on sample data (no server).

const _grids = [
  'STOCK', 'POLISH STOCK', 'ALL STOCK', 'CASH BANK', 'TRIAL BALANCE', 'TRIAL BALANCE NEW', //
  'PARTY PAYABLE', 'PARTY RECEIVABLE', 'ROUGH PURCHASE OUTSTANDING', 'POLISH PURCHASE OUTSTANDING',
  'ROUGH PURCHASE OUTSTANDING AS ON', 'POLISH PURCHASE OUTSTANDING AS ON', 'SALE OUTSTANDING',
  'SALE OUTSTANDING AS ON', 'ROUGH PURCHASE SUMMARY', 'POLISH PURCHASE SUMMARY', 'ROUGH PURCHASE DETAILS',
  'POLISH PURCHASE DETAILS', 'SALES DETAILS', 'IMPORT DETAILS', 'MEMO ISSUE', 'MEMO RECEIVE', 'MEMO PENDING',
  'BRANCH TRANSFER', 'INTERNAL TRANSFER',
];
const _summaries = [
  'ROUGH STOCK BRANCH SUMMARY', 'ROUGH STOCK MANAGER SUMMARY', //
  'POLISH STOCK BRANCH SUMMARY', 'POLISH STOCK MANAGER SUMMARY',
];
const _reports = [..._grids, ..._summaries, 'TRIAL BALANCE TYPEWISE'];

const _texts = [
  'BrokerName', 'Charni', 'Clarity', 'Color', 'ConfirmBy', 'Description', 'FromBranch', 'InvoiceNo', 'ItemType', //
  'KapanNo', 'KindLabel', 'ManagerName', 'MemoNo', 'PartyName', 'PolishType', 'PurchaseInvNo', 'QualityClarity',
  'RateType', 'Shape', 'Status', 'StoneType', 'ToBranch', 'ToManagerName', 'Item', 'Quality', 'RoughType',
  'BranchName', 'Book', 'Party', 'Remarks1', 'Remarks2', 'Group', 'Type', 'PanNo', 'Address',
];
const _integers = [
  'Days', 'Items', 'Pcs', 'PendingPcs', 'RecPcs', 'SrNo', 'StockPc', 'DueDays', 'OverdueDays', 'DocId', //
  'ManagerId', 'BranchCode', 'PartyCode', 'BrokerCode',
];
const _numbers = [
  'Amount', 'AmountDollar', 'AmountRs', 'AvgRate', 'ConfirmWt', 'FinalAmount', 'FinalAmountRs', 'GstAmountRs', //
  'IssueWt', 'LessAmount', 'LessRate', 'LossWt', 'NetAmountRs', 'OutWt', 'PendingAmountDollar', 'PendingAmountRs',
  'PendingRate', 'PendingWt', 'Rate', 'RateDollar', 'RateRs', 'RecWt', 'RoundOf', 'RoundOfRs', 'SaleWt', 'Wt',
  'PurWt', 'ImportWt', 'TrInWt', 'TrOutWt', 'MemoWt', 'ReasInWt', 'ReasOutWt', 'StockWt', 'NetAmt', 'BroPer',
  'BroAmt', 'InvoiceAmt', 'PaidAmt', 'BalanceAmt', 'PayDollar', 'PayRs', 'RecDollar', 'RecRs', 'BalDollar', 'BalRs',
  'OpDrRs', 'OpDrDollar', 'OpCrRs', 'OpCrDollar', 'TrDrRs', 'TrDrDollar', 'TrCrRs', 'TrCrDollar', 'ClDrRs',
  'ClDrDollar', 'ClCrRs', 'ClCrDollar',
];
const _amounts = [1234.5, 20.25, 7.0];

Map<String, dynamic> _row(int i) => {
      for (final k in _texts) k: '$k ${'ABC'[i]}',
      for (final k in _integers) k: i + 1,
      for (int n = 0; n < _numbers.length; n++) _numbers[n]: _amounts[i] + n,
      for (final k in ['InvoiceDate', 'ConfirmDate', 'DueDate', 'MemoDate', 'Date']) k: '2026-11-1${i}T00:00:00',
    };

Map<String, dynamic> _party(int code, String name, double dr, double cr) => {
      'PartyCode': code, 'PartyName': name, 'TypeGroupName': 'Group $code', 'TypeName': 'Type', //
      'DrRs': dr, 'CrRs': cr, 'DrDollar': 0, 'CrDollar': 0,
    };

dynamic _answer(String path) {
  final rows = [for (int i = 0; i < 3; i++) _row(i)];
  if (path.contains('report-master')) {
    return {
      'types': [
        {'ReportTypeCode': 1, 'ReportTypeName': 'All', 'SortID': 1}
      ],
      'reports': [
        for (int i = 0; i < _reports.length; i++)
          {
            'ReportCode': i + 1, 'ReportName': _reports[i], 'ReportTypeCode': 1, 'SortID': i, //
            'WebKey': _reports[i].replaceAll(' ', '_'),
          },
      ],
    };
  }
  if (path.contains('trial-balance-typewise')) {
    return {
      'types': [
        {
          'TypeCode': 1, 'TypeName': 'BANK', 'DrRs': 1500.5, 'CrRs': 20, 'DrDollar': 0, 'CrDollar': 0, //
          'parties': [_party(1, 'Axis', 1000.5, 0), _party(2, 'HDFC', 500, 20)],
        },
        {
          'TypeCode': 2, 'TypeName': 'CASH', 'DrRs': 75, 'CrRs': 0, 'DrDollar': 0, 'CrDollar': 0, //
          'parties': [_party(3, 'Petty', 75, 0)],
        },
      ],
    };
  }
  if (path.contains('party-payable') || path.contains('party-receivable')) return rows;
  if (path.contains('rough-entry/report/')) {
    return {
      'rows': rows, 'invoices': rows, 'items': rows, 'books': <dynamic>[], //
      'opening': {'Rs': 5, 'Dollar': 5}, 'closing': {'Rs': 999, 'Dollar': 888},
    };
  }
  if (path.contains('credit-debit')) {
    Map<String, dynamic> entry(int id, String day, double cr, double dr) => {
          'CreditDebitMstID': id, 'PartyCode': 1, 'CompanyCode': 1, 'InvDate': '${day}T00:00:00', //
          'CreditRs': cr, 'DebitRs': dr, 'CreditDollar': 0, 'DebitDollar': 0, 'InvoiceNo': 'INV$id',
          'Remarks1': 'note $id',
        };
    String day(int d) => DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(Duration(days: d)));
    return [entry(1, day(30), 100, 0), entry(2, day(20), 0, 1300.5), entry(3, day(10), 2000, 0)];
  }
  if (path.contains('outstandingPaymentDetails')) {
    return [
      for (int i = 0; i < 3; i++)
        {
          'InvNo': 'S${i + 1}', 'OrgInvDate': '2026-11-1$i', 'DueDays': i * 10, 'DueDate': '2026-12-1$i', //
          'TraType': 'Sale', 'DrCr': 'Dr', 'AmtRs': _amounts[i], 'AmtDollar': 0, 'BAmtRs': _amounts[i],
          'BRDrCr': 'Dr', 'BAmtDollar': 0, 'BDDrCr': '', 'Status': 'UNPAID', 'PartyCode': 1,
        },
    ];
  }
  if (path.contains('outstandingPurchaseDetails')) {
    return [
      for (int i = 0; i < 3; i++)
        {
          'PartyCode': i, 'TrnType': i == 1 ? 'Purchase' : 'Sale', 'MstID': i, 'InvNo': 'D${i + 1}', //
          'DueDate': '2026-01-1$i', 'BAmtRs': _amounts[i], 'PartyName': 'Dash ${'ABC'[i]}', 'CompanyCode': 1,
        },
    ];
  }
  return <dynamic>[];
}

Future<void> _wait(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _in(Finder box) => find.descendant(of: box, matching: find.byType(TextField));
Finder _field(String column, {Finder? grid}) {
  final key = find.byKey(ValueKey('grid_column_search_$column'));
  return _in(grid == null ? key : find.descendant(of: grid, matching: key));
}

/// Text the grid shows in each cell of [row].
Map<String, String> _shown(DataGridSource source, DataGridRow row) {
  String text(Widget w) {
    if (w is Text) return w.data ?? '';
    if (w is Container && w.child != null) return text(w.child!);
    if (w is InkWell && w.child != null) return text(w.child!);
    return '?';
  }

  final cells = source.buildRow(row)!.cells;
  final names = row.getCells().map((c) => c.columnName).toList();
  return {for (int i = 0; i < names.length; i++) names[i]: text(cells[i])};
}

/// Types what a row shows into the field of every column: that row must be
/// found, and only rows that show this text.
Future<void> _checkEveryColumn(WidgetTester tester, Finder gridFinder, String name) async {
  AppDataGrid grid() => tester.widget<AppDataGrid>(gridFinder);
  final all = grid().source.effectiveRows.length;
  expect(all, greaterThanOrEqualTo(3), reason: name);
  for (final column in grid().columns.where((c) => c.visible).map((c) => c.columnName).toList()) {
    final field = _field(column, grid: gridFinder);
    expect(field, findsOneWidget, reason: '$name / $column');
    final source = grid().source;
    final row = source.effectiveRows[1];
    final typed = _shown(source, row)[column]!;
    if (typed.isEmpty) continue; // nothing shown in this column
    await tester.enterText(field, typed);
    await _wait(tester);
    final found = grid().source.effectiveRows;
    expect(found, contains(row), reason: '$name / $column: $typed');
    for (final r in found) {
      expect(_shown(source, r)[column], contains(typed), reason: '$name / $column');
    }
    await tester.enterText(field, '');
    await _wait(tester);
    expect(grid().source.effectiveRows.length, all, reason: '$name / $column emptied');
  }
}

void _open(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}

Future<void> _pick(WidgetTester tester, String report) async {
  final dropdown = tester
      .widgetList<AppDropdown<int>>(find.byWidgetPredicate((w) => w is AppDropdown<int>))
      .firstWhere((d) => d.label == 'Report *');
  dropdown.onChanged!(_reports.indexOf(report) + 1);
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

  setUpAll(() {
    ApiService.to.dio.interceptors.insert(
      0,
      dio.InterceptorsWrapper(
        onRequest: (options, handler) => handler
            .resolve(dio.Response(requestOptions: options, statusCode: 200, data: _answer(options.path))),
      ),
    );
  });

  tearDown(Get.reset);

  Future<void> openReports(WidgetTester tester) async {
    _open(tester, const Size(5000, 1400));
    await tester.pumpWidget(const GetMaterialApp(home: Scaffold(body: ReportScreen(showHeader: false))));
    await _wait(tester);
  }

  for (final report in _grids) {
    testWidgets('$report: every column has a field that filters', (tester) async {
      await openReports(tester);
      await _pick(tester, report);
      await _checkEveryColumn(tester, find.byType(AppDataGrid), report);
    });
  }

  testWidgets('Totals follow the field, Clear and another report empty it', (tester) async {
    await openReports(tester);
    await _pick(tester, 'PARTY PAYABLE');
    final source = tester.widget<AppDataGrid>(find.byType(AppDataGrid)).source;
    final column = source.rows.first.getCells().firstWhere((c) => '${c.value}' == 'PartyName A').columnName;
    expect(find.text('3 Invoices'), findsOneWidget);
    await tester.enterText(_field(column), 'name b');
    await _wait(tester);
    expect(find.text('1 Invoices'), findsOneWidget);

    await _pick(tester, 'CASH BANK');
    await _pick(tester, 'PARTY PAYABLE');
    expect(tester.widget<TextField>(_field(column)).controller!.text, '');
    expect(find.text('3 Invoices'), findsOneWidget);

    // closing balance of the period does not change with a filter
    await _pick(tester, 'CASH BANK');
    expect(find.textContaining('999'), findsWidgets);
    await tester.enterText(_field('Party'), 'party b');
    await _wait(tester);
    expect(find.textContaining('999'), findsWidgets);
  });

  testWidgets('Sale Outstanding: a collapsed section is not counted while filtering', (tester) async {
    await openReports(tester);
    await _pick(tester, 'SALE OUTSTANDING');
    await tester.tap(find.textContaining('BROKER').first);
    await _wait(tester);
    expect(find.text('6 Entries'), findsOneWidget);
    await tester.enterText(_field('Invoice No'), 'no b');
    await _wait(tester);
    expect(find.text('1 Entries'), findsOneWidget);
  });

  testWidgets('Trial Balance Typewise: both tables have fields, totals follow', (tester) async {
    await openReports(tester);
    await _pick(tester, 'TRIAL BALANCE TYPEWISE');
    final report = tester.widget<TrialBalanceView>(find.byType(TrialBalanceView)).report;
    Finder field(String c) => _in(find.byKey(ValueKey('search $c')));
    expect(find.text('CASH'), findsOneWidget);
    await tester.enterText(field('Type'), 'ban');
    await _wait(tester);
    expect(find.text('CASH'), findsNothing);
    expect(report.totalDr, 1500.5);
    await tester.enterText(field('Dr'), '1,500.50');
    await _wait(tester);
    expect(report.types.single.typeName, 'BANK');

    report.expandAll(true);
    await _wait(tester);
    await tester.enterText(field('1|Party Name'), 'hd');
    await _wait(tester);
    expect(find.text('Axis'), findsNothing);
    expect(find.text('HDFC'), findsOneWidget);
    expect(report.filterText, 'Column filter: Type, Dr. Amount, Party Name');

    // nothing found: the fields stay, so the text can be changed
    await tester.enterText(field('Type'), 'zzz');
    await _wait(tester);
    expect(report.types, isEmpty);
    expect(field('Type'), findsOneWidget);
    await tester.enterText(field('Type'), '');
    await _wait(tester);
    expect(find.text('HDFC'), findsOneWidget);
    expect(find.text('Axis'), findsNothing);

    await _pick(tester, 'CASH BANK');
    await _pick(tester, 'TRIAL BALANCE TYPEWISE');
    expect(tester.widget<TextField>(field('Dr')).controller!.text, '');
    expect(report.types.length, 2);
    expect(tester.takeException(), isNull);
  });

  for (final name in _summaries) {
    testWidgets('$name: both tables have fields, totals follow', (tester) async {
      await openReports(tester);
      await _pick(tester, name);
      final report = tester.widget<StockSummaryView>(find.byType(StockSummaryView)).report;
      Finder field(String c) => _in(find.byKey(ValueKey('search $c')));
      expect(report.groups.length, 3);
      final total = report.grandTotals['StockWt']!;

      for (final c in report.summaryColumns) {
        await tester.enterText(field(c.key), report.textOf(c, report.groups[1].totals));
        await _wait(tester);
        expect(report.groups.single.name, endsWith('B'), reason: '$name ${c.key}');
        expect(report.grandTotals['StockWt'], report.groups.single.totals['StockWt']);
        await tester.enterText(field(c.key), '');
        await _wait(tester);
      }
      expect(report.grandTotals['StockWt'], total);

      await tester.enterText(field('name'), 'name c');
      await _wait(tester);
      final group = report.groups.single;
      report.expandAll(true);
      await _wait(tester);
      for (final c in report.detailColumns) {
        final f = field('${group.key}|${c.key}');
        await tester.enterText(f, 'zzz');
        await _wait(tester);
        expect(report.shownGroup(group).lines, isEmpty, reason: '$name ${c.key}');
        await tester.enterText(f, report.textOf(c, group.lines.first));
        await _wait(tester);
        expect(report.shownGroup(group).lines.length, 1, reason: '$name ${c.key}');
        await tester.enterText(f, '');
        await _wait(tester);
      }
      report.clearFilter();
      await _wait(tester);
      expect(tester.widget<TextField>(field('name')).controller!.text, '');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Party Ledger: both tables, Closing keeps its value, Cr / Dr can be typed', (tester) async {
    _open(tester, const Size(3000, 1800));
    await tester.pumpWidget(const GetMaterialApp(home: Scaffold(body: PartyLedgerFormScreen(showHeader: false))));
    await _wait(tester);
    final dc = Get.find<DefaultController>();
    dc.partyMstList.assignAll([PartyMstModel(partyCode: 1, partyName: 'Party 1', companyCode: 1)]);
    await _wait(tester);
    final party = tester.widget<AppDropdown<String>>(find.byWidgetPredicate((w) => w is AppDropdown<String>).first);
    party.onChanged!('1');
    await _wait(tester);
    await tester.tap(find.text('Show').first);
    await _wait(tester);
    expect(find.byType(AppDataGrid), findsNWidgets(2));
    final ledger = find.ancestor(of: find.byKey(const ValueKey('grid_column_search_Particulars')), matching: find.byType(AppDataGrid));
    final outstanding = find.ancestor(of: find.byKey(const ValueKey('grid_column_search_Status')), matching: find.byType(AppDataGrid));
    await _checkEveryColumn(tester, ledger, 'Ledger');
    await _checkEveryColumn(tester, outstanding, 'Outstanding');

    final source = tester.widget<AppDataGrid>(ledger).source;
    List<Object?> ids() => source.effectiveRows.map((r) => r.getCells().first.value).toList();
    await tester.enterText(_field('Closing Rs'), 'dr');
    await _wait(tester);
    expect(ids(), [2]);
    expect(_shown(source, source.effectiveRows.single)['Closing Rs'], contains('1,200.5'));
    await tester.enterText(_field('Closing Rs'), '1200.5');
    await _wait(tester);
    expect(ids(), [2]);
    await tester.enterText(_field('Closing Rs'), 'cr');
    await _wait(tester);
    expect(ids(), [1, 3]);
  });

  testWidgets('Dashboard table: fields filter and the Total line follows', (tester) async {
    _open(tester, const Size(1800, 2600));
    await tester.pumpWidget(const GetMaterialApp(home: Scaffold(body: AdvancedDashboard())));
    await _wait(tester);
    await tester.tap(find.byIcon(Icons.table_chart_rounded).first);
    await _wait(tester);
    tester.takeException(); // the cards are too narrow for the wide test font
    final grid = find.byType(AppDataGrid);
    await _checkEveryColumn(tester, grid, 'Dashboard');
    expect(find.text('Total (3)'), findsOneWidget);
    await tester.enterText(_field('PartyName'), 'dash b');
    await _wait(tester);
    expect(find.text('Total (1)'), findsOneWidget);
    expect(find.descendant(of: grid, matching: find.textContaining('20.25')), findsNWidgets(2));
  });

  test('columnTextFound', () {
    expect(columnTextFound('SHREE', 'Shree Gems'), isTrue);
    expect(columnTextFound('1234.5', '1,234.500', 1234.5), isTrue);
    expect(columnTextFound('1,234.50', '1,234.500', 1234.5), isTrue);
    expect(columnTextFound('34', '1,234.500', 1234.5), isTrue);
    expect(columnTextFound('34.50', '1,234.500', 1234.5), isFalse);
    expect(columnTextFound('105.50', '-105.50', -105.5), isTrue);
  });
}
