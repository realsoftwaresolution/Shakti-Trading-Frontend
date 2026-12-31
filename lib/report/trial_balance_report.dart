import 'dart:developer';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/column_search_field.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// TRIAL BALANCE CLOSING TYPEWISE SUMMARY.
///
/// Data from GET rough-entry/report/trial-balance-typewise?fromDate=&toDate=
/// One line per party type (BANK, BANK OD, CASH, ...) with the Dr and Cr
/// closing balances of its parties; a line opens to its parties
/// (Type Group Name, Type Name, Party Name, Close Dr, Close Cr + Total).
///
/// Closing of a party = Party Master opening balance + every ledger entry up
/// to the To Date (> 0 = Dr, < 0 = Cr).
class TrialBalanceParty {
  final int code;
  final String name;
  final String typeGroupName;
  final String typeName;
  final double drRs, crRs, drDollar, crDollar;
  TrialBalanceParty(this.code, this.name, this.typeGroupName, this.typeName, this.drRs, this.crRs, this.drDollar,
      this.crDollar);

  double dr(bool dollar) => dollar ? drDollar : drRs;
  double cr(bool dollar) => dollar ? crDollar : crRs;
}

class TrialBalanceType {
  final String key;
  final String typeName;
  final String typeGroupName;
  final double drRs, crRs, drDollar, crDollar;
  final List<TrialBalanceParty> parties;
  TrialBalanceType(this.key, this.typeName, this.typeGroupName, this.drRs, this.crRs, this.drDollar, this.crDollar,
      this.parties);

  double dr(bool dollar) => dollar ? drDollar : drRs;
  double cr(bool dollar) => dollar ? crDollar : crRs;
}

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
String _s(dynamic v) => v == null ? '' : v.toString().trim();
final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

class TrialBalanceApi {
  TrialBalanceApi._();
  static final TrialBalanceApi to = TrialBalanceApi._();

  final RxBool isLoading = false.obs;

  /// [partyCodes]: Party filter of the Report screen (empty = all).
  Future<List<TrialBalanceType>?> fetch({DateTime? fromDate, DateTime? toDate, List<int>? partyCodes}) async {
    final dc = Get.find<DefaultController>();
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/trial-balance-typewise',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          if (fromDate != null) 'fromDate': _apiDate.format(fromDate),
          if (toDate != null) 'toDate': _apiDate.format(toDate),
          if (partyCodes != null && partyCodes.isNotEmpty) 'parties': partyCodes.join(','),
        },
      );
      final data = res.data is Map ? res.data as Map : const {};
      final types = ((data['types'] as List?) ?? const []).whereType<Map>().map((t) {
        final parties = ((t['parties'] as List?) ?? const [])
            .whereType<Map>()
            .map((p) => TrialBalanceParty(
                  int.tryParse('${p['PartyCode']}') ?? 0,
                  _s(p['PartyName']),
                  _s(p['TypeGroupName']),
                  _s(p['TypeName']),
                  _d(p['DrRs']),
                  _d(p['CrRs']),
                  _d(p['DrDollar']),
                  _d(p['CrDollar']),
                ))
            .toList();
        return TrialBalanceType('${t['TypeCode'] ?? t['TypeName']}', _s(t['TypeName']), _s(t['TypeGroupName']),
            _d(t['DrRs']), _d(t['CrRs']), _d(t['DrDollar']), _d(t['CrDollar']), parties);
      }).toList();
      return types;
    } catch (e) {
      log('TrialBalanceApi.fetch error: $e');
      String msg = 'Could not load the Trial Balance report.';
      if (e is DioException) {
        final d = e.response?.data;
        if (d is Map && d['message'] != null) {
          msg = d['message'].toString();
        } else if (e.response?.statusCode == 404) {
          msg = 'This report is not available on the server yet. Please restart the API server.';
        }
      }
      errorDialog(messageText: msg);
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}

/// Data + options of the report (shared by the screen, Excel and PDF).
class TrialBalanceReport extends ChangeNotifier {
  final String reportTitle;
  TrialBalanceReport({this.reportTitle = 'Trial Balance Closing TypeWise Summary'});

  List<TrialBalanceType> _all = const [];
  bool loaded = false;

  /// Amounts in Dollar (else Rs).
  bool dollar = false;

  /// Types opened to their parties.
  final Set<String> expanded = {};

  DateTime? fromDate;
  DateTime? toDate;

  /// Text typed under the column names. The type list uses the column name,
  /// the party table of a type '<type key>|<column name>'.
  final Map<String, String> _typed = {};
  String typedOf(String column) => _typed[column] ?? '';
  void setTyped(String column, String text) {
    _typed[column] = text;
    notifyListeners();
  }

  void clearTyped() {
    _typed.clear();
    notifyListeners();
  }

  String get filterText =>
      typedFilterText(_typed, (c) => const {'Dr': 'Dr. Amount', 'Cr': 'Cr. Amount'}[c] ?? c);

  Iterable<TrialBalanceType> get _withBalance =>
      _all.where((t) => t.dr(dollar).abs() >= 0.0005 || t.cr(dollar).abs() >= 0.0005);

  /// Types that have a balance in the currency shown (and match the text typed
  /// under the column names). Totals, Excel and PDF use these too.
  List<TrialBalanceType> get types => _withBalance
      .where((t) =>
          columnTextFound(typedOf('Type'), t.typeName) &&
          columnTextFound(typedOf('Dr'), money(t.dr(dollar)), t.dr(dollar)) &&
          columnTextFound(typedOf('Cr'), money(t.cr(dollar)), t.cr(dollar)))
      .toList();

  /// Parties of [t] that have a balance in the currency shown.
  List<TrialBalanceParty> partiesOf(TrialBalanceType t) =>
      t.parties.where((p) => p.dr(dollar).abs() >= 0.0005 || p.cr(dollar).abs() >= 0.0005).where((p) {
        String typed(String column) => typedOf('${t.key}|$column');
        return columnTextFound(typed(colGroup), p.typeGroupName) &&
            columnTextFound(typed(colType), p.typeName) &&
            columnTextFound(typed(colParty), p.name) &&
            columnTextFound(typed(colDr), money(p.dr(dollar)), p.dr(dollar)) &&
            columnTextFound(typed(colCr), money(p.cr(dollar)), p.cr(dollar));
      }).toList();

  bool get hasData => _withBalance.isNotEmpty;
  int get partyCount => types.fold(0, (s, t) => s + partiesOf(t).length);
  double get totalDr => types.fold(0.0, (s, t) => s + t.dr(dollar));
  double get totalCr => types.fold(0.0, (s, t) => s + t.cr(dollar));

  void setData(List<TrialBalanceType> data, {DateTime? from, DateTime? to}) {
    _all = data;
    fromDate = from;
    toDate = to;
    loaded = true;
    expanded.removeWhere((k) => !data.any((t) => t.key == k));
    notifyListeners();
  }

  void clear() {
    _all = const [];
    _typed.clear();
    loaded = false;
    expanded.clear();
    notifyListeners();
  }

  void setDollar(bool v) {
    dollar = v;
    notifyListeners();
  }

  void toggle(String key) {
    if (!expanded.remove(key)) expanded.add(key);
    notifyListeners();
  }

  void expandAll(bool open) {
    expanded.clear();
    if (open) expanded.addAll(types.map((t) => t.key));
    notifyListeners();
  }

  int get decimals => dollar ? Dec.amountDollar : Dec.amountRs;
  String money(double v) => Dec.numberFormat(decimals).format(v);
  String get currency => dollar ? 'Dollar' : 'Rs';

  String get periodText {
    final f = DateFormat('dd-MM-yyyy');
    if (fromDate == null && toDate == null) return 'All Dates';
    return '${fromDate != null ? f.format(fromDate!) : '...'} to ${toDate != null ? f.format(toDate!) : '...'}';
  }

  // ---------- Excel: one line per party ----------
  static const String colGroup = 'Type Group Name';
  static const String colType = 'Type Name';
  static const String colParty = 'Party Name';
  static const String colDr = 'Close Dr';
  static const String colCr = 'Close Cr';

  Future<void> exportToExcel({List<String> info = const []}) {
    final rows = <DataGridRow>[
      for (final t in types)
        for (final p in partiesOf(t))
          DataGridRow(cells: [
            DataGridCell<String>(columnName: colGroup, value: p.typeGroupName),
            DataGridCell<String>(columnName: colType, value: p.typeName),
            DataGridCell<String>(columnName: colParty, value: p.name),
            DataGridCell<double>(columnName: colDr, value: Dec.round(p.dr(dollar), decimals)),
            DataGridCell<double>(columnName: colCr, value: Dec.round(p.cr(dollar), decimals)),
          ]),
    ];
    return exportReportExcel(
      title: reportTitle,
      view: currency,
      info: [
        'Date: $periodText',
        'Type wise: ${types.map((t) => '${t.typeName} Dr ${money(t.dr(dollar))} Cr ${money(t.cr(dollar))}').join(' | ')}',
        ...info,
        if (filterText.isNotEmpty) filterText,
      ],
      columns: [
        const ReportCol(colGroup, ReportColKind.text),
        const ReportCol(colType, ReportColKind.text),
        const ReportCol(colParty, ReportColKind.text),
        ReportCol(colDr, ReportColKind.number, decimals: decimals),
        ReportCol(colCr, ReportColKind.number, decimals: decimals),
      ],
      rows: rows,
      summed: const {colDr, colCr},
    );
  }

  // ---------- PDF: type line, its parties, type total; grand total ----------
  Future<void> exportToPdf() async {
    final list = types;
    if (list.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final document = PdfDocument();
    document.pageSettings.margins.all = 20;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    g.drawString('.:: $reportTitle ::.', PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    g.drawString(
        'Date: $periodText   Amount: $currency   '
        '${filterText.isEmpty ? '' : '$filterText   '}'
        'Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12),
        format: PdfStringFormat(alignment: PdfTextAlignment.center));

    final bold = PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold);
    final right = PdfStringFormat(alignment: PdfTextAlignment.right);
    final grid = PdfGrid();
    grid.columns.add(count: 5);
    final header = grid.headers.add(1)[0];
    const titles = ['Type / Type Group Name', 'Type Name', 'Party Name', colDr, colCr];
    for (int i = 0; i < titles.length; i++) {
      header.cells[i].value = titles[i];
      header.cells[i].style.font = bold;
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      if (i >= 3) header.cells[i].stringFormat = right;
    }

    for (final t in list) {
      final tr = grid.rows.add();
      tr.style.font = bold;
      tr.style.backgroundBrush = PdfSolidBrush(PdfColor(241, 245, 249));
      tr.cells[0].value = t.typeName;
      tr.cells[0].columnSpan = 3;
      tr.cells[3].value = money(t.dr(dollar));
      tr.cells[3].stringFormat = right;
      tr.cells[4].value = money(t.cr(dollar));
      tr.cells[4].stringFormat = right;
      for (final p in partiesOf(t)) {
        final pr = grid.rows.add();
        pr.cells[0].value = '   ${p.typeGroupName}';
        pr.cells[1].value = p.typeName;
        pr.cells[2].value = p.name;
        pr.cells[3].value = money(p.dr(dollar));
        pr.cells[3].stringFormat = right;
        pr.cells[4].value = money(p.cr(dollar));
        pr.cells[4].stringFormat = right;
      }
    }
    final total = grid.rows.add();
    total.style.font = bold;
    total.style.backgroundBrush = PdfBrushes.lightGray;
    total.cells[0].value = 'Tot: ${list.length}';
    total.cells[0].columnSpan = 3;
    total.cells[3].value = money(totalDr);
    total.cells[3].stringFormat = right;
    total.cells[4].value = money(totalCr);
    total.cells[4].stringFormat = right;

    grid.columns[0].width = width * 0.24;
    grid.columns[1].width = width * 0.14;
    grid.columns[2].width = width * 0.30;
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1),
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 36, width, page.getClientSize().height - 36));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}

/// Screen grid: Type | Dr. Amount | Cr. Amount, a [+] on each line opens a
/// detail table of its parties with a Total line; footer Tot: N + totals.
class TrialBalanceView extends StatelessWidget {
  final TrialBalanceReport report;
  const TrialBalanceView({super.key, required this.report});

  static const double _typeW = 220, _amtW = 150, _rowH = 26;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: report,
      builder: (context, _) {
        final list = report.types;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _mainHeader(),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (context, i) => _typeBlock(list[i], i),
              ),
            ),
            _footer(list.length),
          ],
        );
      },
    );
  }

  TextStyle get _bold => TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary);
  TextStyle get _plain => TextStyle(fontSize: 12, color: AppColors.textPrimary);

  Widget _cell(String text, double width, {bool right = false, TextStyle? style, Color? color, bool box = true}) =>
      Container(
        width: width,
        height: _rowH,
        alignment: right ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: color,
          border: box ? Border(right: BorderSide(color: AppColors.border)) : null,
        ),
        child: Text(text, overflow: TextOverflow.ellipsis, style: style ?? _plain),
      );

  Widget _search(String column, double width) => ReportColumnSearch(
        key: ValueKey('search $column'),
        width: width,
        text: report.typedOf(column),
        onChanged: (text) => report.setTyped(column, text),
      );

  Widget _mainHeader() => Container(
        decoration: BoxDecoration(
          color: AppColors.tableRowAlt,
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: 28,
              height: 30,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: 16,
                tooltip: report.expanded.isEmpty ? 'Open all' : 'Close all',
                icon: Icon(report.expanded.isEmpty ? Icons.unfold_more : Icons.unfold_less, color: AppColors.primary),
                onPressed: () => report.expandAll(report.expanded.isEmpty),
              ),
            ),
            _cell('Type', _typeW - 28, style: _bold),
            _cell('Dr. Amount', _amtW, right: true, style: _bold),
            _cell('Cr. Amount', _amtW, right: true, style: _bold),
            const Spacer(),
          ]),
          Row(children: [
            const SizedBox(width: 28),
            _search('Type', _typeW - 28),
            _search('Dr', _amtW),
            _search('Cr', _amtW),
          ]),
        ]),
      );

  Widget _typeBlock(TrialBalanceType t, int index) {
    final open = report.expanded.contains(t.key);
    final bg = index.isEven ? AppColors.surface : AppColors.tableRowAlt;
    return Column(
      key: ValueKey(t.key),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => report.toggle(t.key),
          child: Container(
            decoration: BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Row(children: [
              SizedBox(
                width: 28,
                height: _rowH,
                child: Icon(open ? Icons.indeterminate_check_box_outlined : Icons.add_box_outlined,
                    size: 16, color: AppColors.textMuted),
              ),
              _cell(t.typeName, _typeW - 28),
              _cell(report.money(t.dr(report.dollar)), _amtW, right: true),
              _cell(report.money(t.cr(report.dollar)), _amtW, right: true),
            ]),
          ),
        ),
        if (open) _details(t),
      ],
    );
  }

  static const double _gW = 170, _tW = 120, _pW = 200, _dW = 130;

  Widget _details(TrialBalanceType t) {
    final parties = report.partiesOf(t);
    final dr = parties.fold(0.0, (s, p) => s + p.dr(report.dollar));
    final cr = parties.fold(0.0, (s, p) => s + p.cr(report.dollar));
    final head = Color.lerp(AppColors.tableRowAlt, AppColors.primary, 0.08);
    Widget line(List<Widget> cells, {Color? color}) => Container(
          decoration: BoxDecoration(color: color, border: Border(bottom: BorderSide(color: AppColors.border))),
          child: Row(mainAxisSize: MainAxisSize.min, children: cells),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(28, 4, 8, 8),
      decoration: BoxDecoration(border: Border.all(color: AppColors.border)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line([
              _cell('Type Group Name', _gW, style: _bold),
              _cell('Type Name', _tW, style: _bold),
              _cell('Party Name', _pW, style: _bold),
              _cell('Close Dr', _dW, right: true, style: _bold),
              _cell('Close Cr', _dW, right: true, style: _bold),
            ], color: head),
            line([
              _search('${t.key}|${TrialBalanceReport.colGroup}', _gW),
              _search('${t.key}|${TrialBalanceReport.colType}', _tW),
              _search('${t.key}|${TrialBalanceReport.colParty}', _pW),
              _search('${t.key}|${TrialBalanceReport.colDr}', _dW),
              _search('${t.key}|${TrialBalanceReport.colCr}', _dW),
            ], color: head),
            for (int i = 0; i < parties.length; i++)
              line([
                _cell(parties[i].typeGroupName, _gW),
                _cell(parties[i].typeName, _tW),
                _cell(parties[i].name, _pW),
                _cell(report.money(parties[i].dr(report.dollar)), _dW, right: true),
                _cell(report.money(parties[i].cr(report.dollar)), _dW, right: true),
              ], color: i.isEven ? AppColors.surface : AppColors.tableRowAlt),
            line([
              _cell('Total :', _gW + _tW + _pW, right: true, style: _bold),
              _cell(report.money(dr), _dW, right: true, style: _bold),
              _cell(report.money(cr), _dW, right: true, style: _bold),
            ], color: head),
          ],
        ),
      ),
    );
  }

  Widget _footer(int count) => Container(
        decoration: BoxDecoration(
          color: AppColors.tableRowAlt,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(children: [
          _cell('Tot: $count', _typeW, right: true, style: _bold),
          _cell(report.money(report.totalDr), _amtW, right: true, style: _bold),
          _cell(report.money(report.totalCr), _amtW, right: true, style: _bold),
          const Spacer(),
        ]),
      );
}

// =====================================================================
// TRIAL BALANCE NEW
// =====================================================================

/// TRIAL BALANCE NEW: one line per party.
///
/// Data from GET rough-entry/report/trial-balance?fromDate=&toDate=
///   Opening     = Party Master opening balance + entries before the From Date
///   Transaction = entries from the From Date to the To Date (Dr / Cr)
///   Closing     = Opening + Transaction (> 0 = Dr, < 0 = Cr)
/// Rs and $ side by side, each from its own amounts.
class TrialBalanceNewApi {
  TrialBalanceNewApi._();
  static final TrialBalanceNewApi to = TrialBalanceNewApi._();

  final RxBool isLoading = false.obs;

  /// [partyCodes]: Party filter of the Report screen (empty = all).
  /// [all] = every party (Trial Balance); else parties with a zero closing
  /// are left out (Trial Balance New).
  Future<List<Map<String, dynamic>>?> fetch(
      {DateTime? fromDate, DateTime? toDate, List<int>? partyCodes, bool all = false}) async {
    final dc = Get.find<DefaultController>();
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/trial-balance',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          if (fromDate != null) 'fromDate': _apiDate.format(fromDate),
          if (toDate != null) 'toDate': _apiDate.format(toDate),
          if (partyCodes != null && partyCodes.isNotEmpty) 'parties': partyCodes.join(','),
          if (all) 'all': '1',
        },
      );
      final data = res.data is Map ? res.data as Map : const {};
      return ((data['rows'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      log('TrialBalanceNewApi.fetch error: $e');
      String msg = 'Could not load the Trial Balance report.';
      if (e is DioException) {
        final d = e.response?.data;
        if (d is Map && d['message'] != null) {
          msg = d['message'].toString();
        } else if (e.response?.statusCode == 404) {
          msg = 'This report is not available on the server yet. Please restart the API server.';
        }
      }
      errorDialog(messageText: msg);
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}

enum _TbT { text, rs, dollar }

class _TbCol {
  final String key;

  /// Grid column name (unique) = Excel title.
  final String label;

  /// Text in the grid header (under the DETAILS / OPENING / ... band).
  final String header;
  final _TbT type;
  const _TbCol(this.key, this.label, this.header, this.type);
}

class TrialBalanceNewDataGridSource extends DataGridSource {
  final String reportTitle;

  /// Every party (Trial Balance); false = zero-closing parties left out (Trial Balance New).
  final bool allParties;
  TrialBalanceNewDataGridSource({this.reportTitle = 'Trial Balance New', this.allParties = false});

  static const List<_TbCol> _cols = [
    _TbCol('Group', 'Group', 'Group', _TbT.text),
    _TbCol('Type', 'Type', 'Type', _TbT.text),
    _TbCol('Party', 'Party', 'Party', _TbT.text),
    _TbCol('PanNo', 'PanNo', 'PanNo', _TbT.text),
    _TbCol('Address', 'Address', 'Address', _TbT.text),
    _TbCol('OpDrRs', 'Op Dr. Amount', 'Dr. Amount', _TbT.rs),
    _TbCol('OpDrDollar', 'Op Dr. \$', 'Dr. \$', _TbT.dollar),
    _TbCol('OpCrRs', 'Op Cr. Amount', 'Cr. Amount', _TbT.rs),
    _TbCol('OpCrDollar', 'Op Cr. \$', 'Cr. \$', _TbT.dollar),
    _TbCol('TrDrRs', 'Tr Dr. Amount', 'Dr. Amount', _TbT.rs),
    _TbCol('TrDrDollar', 'Tr Dr. \$', 'Dr. \$', _TbT.dollar),
    _TbCol('TrCrRs', 'Tr Cr. Amount', 'Cr. Amount', _TbT.rs),
    _TbCol('TrCrDollar', 'Tr Cr. \$', 'Cr. \$', _TbT.dollar),
    _TbCol('ClDrRs', 'Cl Dr. Amount', 'Dr. Amount', _TbT.rs),
    _TbCol('ClDrDollar', 'Cl Dr. \$', 'Dr. \$', _TbT.dollar),
    _TbCol('ClCrRs', 'Cl Cr. Amount', 'Cr. Amount', _TbT.rs),
    _TbCol('ClCrDollar', 'Cl Cr. \$', 'Cr. \$', _TbT.dollar),
  ];

  /// Column names of each band (for the stacked header).
  static const List<String> detailsColumns = ['Group', 'Type', 'Party', 'PanNo', 'Address'];
  static const List<String> openingColumns = ['Op Dr. Amount', 'Op Dr. \$', 'Op Cr. Amount', 'Op Cr. \$'];
  static const List<String> transactionColumns = ['Tr Dr. Amount', 'Tr Dr. \$', 'Tr Cr. Amount', 'Tr Cr. \$'];
  static const List<String> closingColumns = ['Cl Dr. Amount', 'Cl Dr. \$', 'Cl Cr. Amount', 'Cl Cr. \$'];
  static List<String> get summedColumns => [...openingColumns, ...transactionColumns, ...closingColumns];

  List<String> get columnNames => _cols.map((c) => c.label).toList();
  String headerOf(String label) => _colByLabel(label)?.header ?? label;

  List<Map<String, dynamic>> _data = const [];
  bool loaded = false;
  bool get hasData => _data.isNotEmpty;
  DateTime? fromDate;
  DateTime? toDate;

  List<DataGridRow> _rows = [];
  @override
  List<DataGridRow> get rows => _rows;

  void setData(List<Map<String, dynamic>> data, {DateTime? from, DateTime? to}) {
    _data = data;
    fromDate = from;
    toDate = to;
    loaded = true;
    refresh();
  }

  void clearFilter() {
    _data = const [];
    loaded = false;
    refresh();
  }

  void refresh() {
    _rows = _data
        .map((l) => DataGridRow(cells: [
              for (final c in _cols)
                DataGridCell<dynamic>(
                  columnName: c.label,
                  value: switch (c.type) {
                    _TbT.text => _s(l[c.key]),
                    _TbT.rs => Dec.roundAmountRs(_d(l[c.key])),
                    _TbT.dollar => Dec.roundAmountDollar(_d(l[c.key])),
                  },
                ),
            ]))
        .toList();
    dropStaleGridFilters(this, columnNames);
    notifyListeners();
  }

  _TbCol? _colByLabel(String label) => _cols.firstWhereOrNull((c) => c.label == label);
  bool _isNumber(String label) => _colByLabel(label)?.type != _TbT.text;
  Alignment alignOf(String label) => _isNumber(label) ? Alignment.centerRight : Alignment.centerLeft;
  int _decimalsOf(String label) => _colByLabel(label)?.type == _TbT.dollar ? Dec.amountDollar : Dec.amountRs;
  String money(String label, double v) => Dec.numberFormat(_decimalsOf(label)).format(v);

  String textOf(String label, dynamic v) {
    if (v == null) return '';
    if (_isNumber(label) && v is num) return money(label, v.toDouble());
    return v.toString();
  }

  String get periodText {
    final f = DateFormat('dd-MM-yyyy');
    if (fromDate == null && toDate == null) return 'All Dates';
    return '${fromDate != null ? f.format(fromDate!) : '...'} to ${toDate != null ? f.format(toDate!) : '...'}';
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.surface : AppColors.tableRowAlt,
      cells: row.getCells().map<Widget>((c) {
        return Container(
          alignment: alignOf(c.columnName),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            textOf(c.columnName, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget? buildTableSummaryCellWidget(GridTableSummaryRow summaryRow, GridSummaryColumn? summaryColumn,
      RowColumnIndex rowColumnIndex, String summaryValue) {
    if (summaryColumn == null) return null;
    String text = summaryValue;
    if (summaryColumn.name == 'count') {
      text = 'Tot: ${double.tryParse(summaryValue)?.toInt() ?? summaryValue}';
    } else {
      final v = double.tryParse(summaryValue);
      if (v != null) text = money(summaryColumn.columnName, v);
    }
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    );
  }

  // ---------- Excel ----------
  Future<void> exportToExcel({List<String> info = const []}) => exportReportExcel(
        title: reportTitle,
        info: ['Date: $periodText', ...info, gridFilterText(this)],
        columns: _cols
            .map((c) => switch (c.type) {
                  _TbT.text => ReportCol(c.label, ReportColKind.text),
                  _TbT.rs => ReportCol(c.label, ReportColKind.number, decimals: Dec.amountRs),
                  _TbT.dollar => ReportCol(c.label, ReportColKind.number, decimals: Dec.amountDollar),
                })
            .toList(),
        rows: visibleReportRows(this),
        summed: summedColumns.toSet(),
      );

  // ---------- PDF (landscape; PanNo / Address left out to fit) ----------
  Future<void> exportToPdf() async {
    final shown = visibleReportRows(this);
    if (shown.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final printed = _cols.where((c) => c.key != 'PanNo' && c.key != 'Address').toList();
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 15;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    g.drawString('.:: $reportTitle ::.', PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    g.drawString('Date: $periodText   Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));

    final bold = PdfStandardFont(PdfFontFamily.helvetica, 7, style: PdfFontStyle.bold);
    final right = PdfStringFormat(alignment: PdfTextAlignment.right);
    final center = PdfStringFormat(alignment: PdfTextAlignment.center);
    final grid = PdfGrid();
    grid.columns.add(count: printed.length);
    final headers = grid.headers.add(2);
    final band = headers[0], header = headers[1];
    for (int i = 0; i < printed.length; i++) {
      for (final h in [band, header]) {
        h.cells[i].style.font = bold;
        h.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      }
      header.cells[i].value = printed[i].header;
      if (printed[i].type != _TbT.text) header.cells[i].stringFormat = right;
    }
    // 3 text columns, then 4 per band
    band.cells[0].value = 'DETAILS';
    band.cells[0].columnSpan = 3;
    for (final e in {3: 'OPENING BALANCE', 7: 'TRANSACTION', 11: 'CLOSING BALANCE'}.entries) {
      band.cells[e.key].value = e.value;
      band.cells[e.key].columnSpan = 4;
      band.cells[e.key].stringFormat = center;
    }

    for (final r in shown) {
      final byName = {for (final c in r.getCells()) c.columnName: c.value};
      final pr = grid.rows.add();
      for (int i = 0; i < printed.length; i++) {
        pr.cells[i].value = textOf(printed[i].label, byName[printed[i].label]);
        if (printed[i].type != _TbT.text) pr.cells[i].stringFormat = right;
      }
    }
    final total = grid.rows.add();
    total.style.font = bold;
    total.style.backgroundBrush = PdfBrushes.lightGray;
    for (int i = 0; i < printed.length; i++) {
      final c = printed[i];
      if (i == 0) {
        total.cells[i].value = 'Tot: ${shown.length}';
      } else if (c.type != _TbT.text) {
        double s = 0;
        for (final r in shown) {
          final v = r.getCells().firstWhereOrNull((x) => x.columnName == c.label)?.value;
          if (v is num) s += v.toDouble();
        }
        total.cells[i].value = money(c.label, s);
        total.cells[i].stringFormat = right;
      } else {
        total.cells[i].value = '';
      }
    }
    grid.columns[0].width = width * 0.10;
    grid.columns[1].width = width * 0.07;
    grid.columns[2].width = width * 0.13;
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1),
      font: PdfStandardFont(PdfFontFamily.helvetica, 7),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 34, width, page.getClientSize().height - 34));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}
