import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/column_search_field.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/report/stock_report.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// ROUGH STOCK / POLISH STOCK - BRANCH WISE and MANAGER WISE SUMMARY.
///
/// Same data as the Rough / Polish Stock reports (GET rough-entry/report/stock,
/// one row per manager + stock group, each with the manager's BranchCode /
/// BranchName). One line per branch (or manager) with its closing stock; a
/// line opens to the lines of the Rough / Polish Stock report (every column)
/// with a Total line. Branch wise lines also show the Manager.
///
///   Stock = Purchase + Import + Transfer In - Transfer Out - Sale - Memo (not returned)
enum _T { text, integer, weight, money, rate }

class _Col {
  final String key;
  final String label;
  final _T type;
  final double width;
  const _Col(this.key, this.label, this.type, [this.width = 100]);
  bool get summed => type == _T.integer || type == _T.weight || type == _T.money;
  bool get isText => type == _T.text;
}

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
String _s(dynamic v) => v == null ? '' : v.toString().trim();

/// One branch / manager line and the stock lines it opens to.
class StockSummaryGroup {
  final String key;
  final String name;

  /// Manager wise: branch of the manager.
  final String branch;
  final List<Map<String, dynamic>> lines;
  final Map<String, double> totals;
  StockSummaryGroup(this.key, this.name, this.branch, this.lines, this.totals);
}

class StockSummaryReport extends ChangeNotifier {
  final bool polish;

  /// true = one line per branch, false = one line per manager.
  final bool branchWise;
  final String reportTitle;
  StockSummaryReport({required this.polish, required this.branchWise, required this.reportTitle});

  List<Map<String, dynamic>> _data = const [];
  List<String> warnings = const [];
  bool loaded = false;
  bool get hasData => _data.isNotEmpty;

  /// Groups opened to their lines.
  final Set<String> expanded = {};

  /// Text typed under the column names. The branch / manager list uses the
  /// column key, the lines of a group '<group key>|<column key>'.
  final Map<String, String> _typed = {};
  String typedOf(String column) => _typed[column] ?? '';
  void setTyped(String column, String text) {
    _typed[column] = text;
    refresh();
  }

  void clearTyped() {
    _typed.clear();
    refresh();
  }

  String get filterText => typedFilterText(_typed, (key) {
        if (key == 'name') return groupLabel;
        if (key == 'branch') return 'Branch';
        return [...summaryColumns, ...detailColumns].firstWhere((c) => c.key == key).label;
      });

  bool _found(String column, _Col c, Map<String, dynamic> m) {
    final typed = typedOf(column);
    return typed.isEmpty || columnTextFound(typed, textOf(c, m), c.isText ? null : _d(m[c.key]));
  }

  bool _groupFound(StockSummaryGroup g) =>
      columnTextFound(typedOf('name'), g.name) &&
      (branchWise || columnTextFound(typedOf('branch'), g.branch)) &&
      summaryColumns.every((c) => _found(c.key, c, g.totals));

  /// The group with only the lines that match the text typed in its own table,
  /// and their totals (the opened table, Excel and PDF).
  StockSummaryGroup shownGroup(StockSummaryGroup g) {
    final prefix = '${g.key}|';
    if (!_typed.entries.any((e) => e.key.startsWith(prefix) && e.value.trim().isNotEmpty)) return g;
    final cols = detailColumns;
    final lines = g.lines.where((l) => cols.every((c) => _found('$prefix${c.key}', c, l))).toList();
    return StockSummaryGroup(g.key, g.name, g.branch, lines, _total(lines));
  }

  // ---------- filters (set from the report screen; empty = all) ----------
  bool withStockOnly = true;
  List<String> branches = [];
  List<String> roughTypes = [];
  List<String> shapes = [];
  List<String> clarities = [];
  List<String> colors = [];

  void setData(StockReportResult r) {
    _data = r.rows;
    warnings = r.warnings;
    loaded = true;
    refresh();
  }

  void clear() {
    _data = const [];
    warnings = const [];
    loaded = false;
    _typed.clear();
    expanded.clear();
    refresh();
  }

  void clearFilter() {
    _typed.clear();
    branches = [];
    roughTypes = [];
    shapes = [];
    clarities = [];
    colors = [];
    refresh();
  }

  /// Distinct values of a field in the loaded data (for the filter dropdowns).
  List<String> valuesOf(String key) {
    final set = <String>{};
    for (final r in _data) {
      final v = _s(r[key]);
      if (v.isNotEmpty) set.add(v);
    }
    return set.toList()..sort(_byName);
  }

  /// Names in brackets ("(No manager)", "(No branch)") last.
  static int _byName(String a, String b) {
    final x = a.startsWith('('), y = b.startsWith('(');
    if (x != y) return x ? 1 : -1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  bool _inFilter(Map<String, dynamic> r) {
    bool ok(List<String> picked, String key) => picked.isEmpty || picked.contains(_s(r[key]));
    if (!ok(branches, 'BranchName')) return false;
    if (polish) return ok(shapes, 'Shape') && ok(clarities, 'Clarity') && ok(colors, 'Color');
    return ok(roughTypes, 'RoughType');
  }

  // ---------- columns ----------
  bool _any(String key) => _data.any((r) => _d(r[key]).abs() > 0.0000001);
  bool get hasDollar => _any('AmountDollar');

  /// Columns of the lines a group opens to = columns of the Rough / Polish
  /// Stock report (Manager Wise view); the Manager only on branch wise.
  List<_Col> get detailColumns => [
        if (branchWise) const _Col('ManagerName', 'Manager', _T.text, 130),
        if (polish) ...const [
          _Col('Shape', 'Shape', _T.text, 110),
          _Col('Clarity', 'Clarity', _T.text, 80),
          _Col('Charni', 'Charni', _T.text, 80),
          _Col('PolishType', 'Polish Type', _T.text, 90),
          _Col('Color', 'Color', _T.text, 70),
        ] else ...const [
          _Col('InvoiceNo', 'Invoice No', _T.text, 90),
          _Col('InvoiceDate', 'Inv Date', _T.text, 85),
          _Col('PartyName', 'Party', _T.text, 150),
          _Col('RoughType', 'Rough Type', _T.text, 110),
          _Col('Quality', 'Quality', _T.text, 90),
          _Col('Charni', 'Charni', _T.text, 80),
        ],
        const _Col('PurWt', 'Pur Wt', _T.weight),
        if (polish && _any('ImportWt')) const _Col('ImportWt', 'Import Wt', _T.weight),
        const _Col('TrInWt', 'Trf In Wt', _T.weight),
        const _Col('TrOutWt', 'Trf Out Wt', _T.weight),
        const _Col('SaleWt', 'Sale Wt', _T.weight),
        const _Col('MemoWt', 'Memo Wt', _T.weight),
        const _Col('StockPc', 'Stock Pcs', _T.integer, 80),
        const _Col('StockWt', 'Stock Wt', _T.weight, 110),
        const _Col('RateRs', 'Avg Rate', _T.rate, 110),
        const _Col('AmountRs', 'Stock Amt', _T.money, 130),
        if (hasDollar) const _Col('RateDollar', 'Avg Rate \$', _T.rate, 110),
        if (hasDollar) const _Col('AmountDollar', 'Stock Amt \$', _T.money, 130),
      ];

  /// Number columns of a branch / manager line (closing stock).
  List<_Col> get summaryColumns => [
        const _Col('StockPc', 'Stock Pcs', _T.integer, 90),
        const _Col('StockWt', 'Stock Wt', _T.weight, 130),
        const _Col('RateRs', 'Avg Rate', _T.rate, 120),
        const _Col('AmountRs', 'Stock Amt', _T.money, 150),
        if (hasDollar) const _Col('RateDollar', 'Avg Rate \$', _T.rate, 120),
        if (hasDollar) const _Col('AmountDollar', 'Stock Amt \$', _T.money, 150),
      ];

  String get groupLabel => branchWise ? 'Branch' : 'Manager';
  String get viewName => branchWise ? 'Branch Wise' : 'Manager Wise';

  // ---------- groups ----------
  static const _sumKeys = ['PurWt', 'ImportWt', 'TrInWt', 'TrOutWt', 'SaleWt', 'MemoWt', 'StockPc', 'StockWt', 'AmountRs', 'AmountDollar'];

  List<StockSummaryGroup> _groups = const [];
  List<StockSummaryGroup> get groups => _groups;
  Map<String, double> _grand = const {};
  Map<String, double> get grandTotals => _grand;
  int get lineCount => _groups.fold(0, (s, g) => s + g.lines.length);

  static Map<String, double> _total(Iterable<Map<String, dynamic>> lines) {
    final t = {for (final k in _sumKeys) k: 0.0};
    for (final l in lines) {
      for (final k in _sumKeys) {
        t[k] = t[k]! + _d(l[k]);
      }
    }
    _rates(t);
    return t;
  }

  /// Avg Rate = Stock Amt / Stock Wt (average purchase rate of the stock left).
  static void _rates(Map<String, dynamic> t) {
    final wt = _d(t['StockWt']);
    t['RateRs'] = wt.abs() > 0.0000001 ? _d(t['AmountRs']) / wt : 0.0;
    t['RateDollar'] = wt.abs() > 0.0000001 ? _d(t['AmountDollar']) / wt : 0.0;
  }

  static double _pow10(int n) {
    double p = 1;
    for (int i = 0; i < n; i++) {
      p *= 10;
    }
    return p;
  }

  void refresh() {
    final keys = detailColumns.where((c) => c.isText).toList();
    final eps = 0.5 / _pow10(Dec.weight);
    // branch / manager -> lines added up by the detail key columns
    final byGroup = <String, Map<String, Map<String, dynamic>>>{};
    final groupName = <String, String>{};
    final groupBranch = <String, String>{};
    for (final r in _data.where(_inFilter)) {
      final branch = _s(r['BranchName']).isEmpty ? '(No branch)' : _s(r['BranchName']);
      final gKey = branchWise ? 'B:${_s(r['BranchCode'])}:$branch' : 'M:${_s(r['ManagerId'])}';
      groupName[gKey] = branchWise ? branch : _s(r['ManagerName']);
      groupBranch[gKey] = branch;
      final lines = byGroup.putIfAbsent(gKey, () => {});
      final k = keys.map((c) => _s(r[c.key])).join('\u0001');
      final line = lines.putIfAbsent(k, () => {for (final c in keys) c.key: _s(r[c.key]), for (final s in _sumKeys) s: 0.0});
      for (final s in _sumKeys) {
        line[s] = _d(line[s]) + _d(r[s]);
      }
    }
    final list = <StockSummaryGroup>[];
    byGroup.forEach((gKey, map) {
      var lines = map.values.toList();
      for (final l in lines) {
        _rates(l);
      }
      // a line with no stock left is hidden (weights rounded to the company's decimals)
      if (withStockOnly) lines = lines.where((l) => _d(l['StockWt']).abs() >= eps).toList();
      if (lines.isEmpty && withStockOnly) return;
      lines.sort((a, b) {
        for (final c in keys) {
          final x = _byName(_s(a[c.key]), _s(b[c.key]));
          if (x != 0) return x;
        }
        return 0;
      });
      list.add(StockSummaryGroup(gKey, groupName[gKey] ?? '', groupBranch[gKey] ?? '', lines, _total(lines)));
    });
    list.sort((a, b) {
      final x = _byName(a.name, b.name);
      return x != 0 ? x : _byName(a.branch, b.branch);
    });
    _groups = list.where(_groupFound).toList();
    _grand = _total(_groups.expand((g) => g.lines));
    expanded.removeWhere((k) => !list.any((g) => g.key == k));
    notifyListeners();
  }

  void toggle(String key) {
    if (!expanded.remove(key)) expanded.add(key);
    notifyListeners();
  }

  void expandAll(bool open) {
    expanded.clear();
    if (open) expanded.addAll(_groups.map((g) => g.key));
    notifyListeners();
  }

  // ---------- numbers ----------
  int _decimalsOf(_Col c) {
    switch (c.type) {
      case _T.weight:
        return Dec.weight;
      case _T.money:
        return c.key.contains('Dollar') ? Dec.amountDollar : Dec.amountRs;
      case _T.rate:
        return c.key.contains('Dollar') ? Dec.rateDollar : Dec.rateRs;
      default:
        return 0;
    }
  }

  /// Value of a column, rounded to the Company Master decimals.
  dynamic valueOf(_Col c, Map<String, dynamic> m) {
    if (c.type == _T.text) return _s(m[c.key]);
    if (c.type == _T.integer) return _d(m[c.key]).round();
    return Dec.round(_d(m[c.key]), _decimalsOf(c));
  }

  String textOf(_Col c, Map<String, dynamic> m) {
    if (c.type == _T.text) return _s(m[c.key]);
    final n = _d(m[c.key]);
    if (c.type == _T.integer) return n.round().toString();
    if (n == 0 && c.type != _T.weight) return '-';
    return Dec.numberFormat(_decimalsOf(c)).format(n);
  }

  /// Name of a group as printed: manager wise adds the branch.
  String titleOf(StockSummaryGroup g) => branchWise ? g.name : '${g.name}  (${g.branch})';

  // ---------- Excel: every line under its branch / manager, with totals ----------
  Future<void> exportToExcel({List<String> info = const []}) {
    final cols = detailColumns;
    ReportCol rc(_Col c) {
      switch (c.type) {
        case _T.text:
          return ReportCol(c.label, ReportColKind.text);
        case _T.integer:
          return ReportCol(c.label, ReportColKind.integer);
        default:
          return ReportCol(c.label, ReportColKind.number, decimals: _decimalsOf(c));
      }
    }

    DataGridRow row(Map<String, dynamic> l) =>
        DataGridRow(cells: [for (final c in cols) DataGridCell<dynamic>(columnName: c.label, value: valueOf(c, l))]);
    return exportGroupedReportExcel(
      title: reportTitle,
      view: viewName,
      info: [
        ...info,
        if (!withStockOnly) 'All Groups',
        if (filterText.isNotEmpty) filterText,
      ],
      columns: cols.map(rc).toList(),
      groups: [
        for (final g in _groups.map(shownGroup).where((g) => g.lines.isNotEmpty))
          ReportExportGroup('$groupLabel: ${titleOf(g)}', g.lines.map(row).toList()),
      ],
      summed: cols.where((c) => c.summed).map((c) => c.label).toSet(),
      averages: {
        'Avg Rate': const ['Stock Amt', 'Stock Wt'],
        'Avg Rate \$': const ['Stock Amt \$', 'Stock Wt'],
      },
    );
  }

  // ---------- PDF: branch / manager line, its lines, Total; grand total ----------
  Future<void> exportToPdf({String managers = '', List<String> info = const []}) async {
    final list = _groups.map(shownGroup).where((g) => g.lines.isNotEmpty).toList();
    if (list.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final cols = detailColumns;
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 15;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    g.drawString('.:: $reportTitle ::.', PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    final who = managers.isEmpty ? 'All Managers' : 'Manager: $managers';
    g.drawString('$who   Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    final filters = [...info.where((e) => e.trim().isNotEmpty && !e.startsWith('Manager:')), if (!withStockOnly) 'All Groups', if (filterText.isNotEmpty) filterText]
        .join('   ');
    double top = 34;
    if (filters.isNotEmpty) {
      g.drawString(filters, PdfStandardFont(PdfFontFamily.helvetica, 8),
          bounds: Rect.fromLTWH(0, 30, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));
      top = 46;
    }

    final font = PdfStandardFont(PdfFontFamily.helvetica, 7);
    final bold = PdfStandardFont(PdfFontFamily.helvetica, 7, style: PdfFontStyle.bold);
    final right = PdfStringFormat(alignment: PdfTextAlignment.right);
    final textCols = cols.where((c) => c.isText).length;

    final grid = PdfGrid();
    grid.repeatHeader = true;
    grid.columns.add(count: cols.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < cols.length; i++) {
      header.cells[i].value = cols[i].label;
      header.cells[i].style.font = bold;
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      if (!cols[i].isText) header.cells[i].stringFormat = right;
    }

    void totalRow(String label, Map<String, double> t, PdfBrush brush) {
      final tr = grid.rows.add();
      tr.style.font = bold;
      tr.style.backgroundBrush = brush;
      tr.cells[0].value = label;
      if (textCols > 1) tr.cells[0].columnSpan = textCols;
      for (int i = textCols; i < cols.length; i++) {
        tr.cells[i].value = cols[i].summed || cols[i].type == _T.rate ? textOf(cols[i], t) : '';
        tr.cells[i].stringFormat = right;
      }
    }

    for (final grp in list) {
      final gr = grid.rows.add();
      gr.style.font = bold;
      gr.style.backgroundBrush = PdfSolidBrush(PdfColor(219, 234, 254));
      gr.cells[0].value = '$groupLabel: ${titleOf(grp)}   (${grp.lines.length} line${grp.lines.length == 1 ? '' : 's'})';
      gr.cells[0].columnSpan = cols.length;
      for (final l in grp.lines) {
        final pr = grid.rows.add();
        for (int i = 0; i < cols.length; i++) {
          pr.cells[i].value = textOf(cols[i], l);
          if (!cols[i].isText) pr.cells[i].stringFormat = right;
        }
      }
      totalRow('Total ${grp.name}', grp.totals, PdfSolidBrush(PdfColor(241, 245, 249)));
    }
    totalRow('Grand Total (${list.length} ${branchWise ? 'branches' : 'managers'})', _total(list.expand((g) => g.lines)), PdfBrushes.lightGray);

    grid.style = PdfGridStyle(cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1), font: font);
    grid.draw(page: page, bounds: Rect.fromLTWH(0, top, width, page.getClientSize().height - top));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}

/// Screen: Branch (or Manager | Branch) | Stock Pcs | Stock Wt | Avg Rate |
/// Stock Amt ($); a [+] on each line opens its stock lines with a Total line.
/// Footer = grand total.
class StockSummaryView extends StatelessWidget {
  final StockSummaryReport report;
  const StockSummaryView({super.key, required this.report});

  static const double _iconW = 28, _nameW = 200, _branchW = 150, _rowH = 26;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: report,
      builder: (context, _) {
        final list = report.groups;
        final cols = report.summaryColumns;
        final width = _iconW + _nameW + (report.branchWise ? 0.0 : _branchW) + cols.fold(0.0, (s, c) => s + c.width);
        return LayoutBuilder(builder: (context, constraints) {
          final w = width > constraints.maxWidth ? width : constraints.maxWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _toolbar(list.length),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _mainHeader(cols),
                        Expanded(
                          child: list.isEmpty
                              ? Center(
                                  child: Text('No stock for the selected filters.',
                                      style: TextStyle(fontSize: 13, color: AppColors.textMuted)))
                              : ListView.builder(
                                  itemCount: list.length,
                                  itemBuilder: (context, i) => _groupBlock(list[i], i, cols, w),
                                ),
                        ),
                        _footer(list.length, cols),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        });
      },
    );
  }

  TextStyle get _bold => TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary);
  TextStyle get _plain => TextStyle(fontSize: 12, color: AppColors.textPrimary);

  Widget _cell(String text, double width, {bool right = false, TextStyle? style, Color? color}) => Container(
        width: width,
        height: _rowH,
        alignment: right ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: color, border: Border(right: BorderSide(color: AppColors.border))),
        child: Text(text, overflow: TextOverflow.ellipsis, style: style ?? _plain),
      );

  TextStyle _numStyle(_Col c, Map<String, dynamic> m, TextStyle base) {
    final negative = c.key == 'StockWt' && _d(m['StockWt']) < 0;
    return negative ? base.copyWith(color: Colors.red.shade700) : base;
  }

  Widget _toolbar(int count) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Row(children: [
          TextButton.icon(
            onPressed: count == 0 ? null : () => report.expandAll(true),
            icon: const Icon(Icons.unfold_more, size: 16),
            label: const Text('Expand All', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: report.expanded.isEmpty ? null : () => report.expandAll(false),
            icon: const Icon(Icons.unfold_less, size: 16),
            label: const Text('Collapse All', style: TextStyle(fontSize: 12)),
          ),
          const Spacer(),
          Text('${report.groupLabel == 'Branch' ? 'Branches' : 'Managers'}: $count   Lines: ${report.lineCount}',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ]),
      );

  Widget _search(String column, double width) => ReportColumnSearch(
        key: ValueKey('search $column'),
        width: width,
        text: report.typedOf(column),
        onChanged: (text) => report.setTyped(column, text),
      );

  Widget _mainHeader(List<_Col> cols) => Container(
        decoration: BoxDecoration(color: AppColors.tableRowAlt, border: Border(bottom: BorderSide(color: AppColors.border))),
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: _iconW,
              height: 30,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: 16,
                tooltip: report.expanded.isEmpty ? 'Expand All' : 'Collapse All',
                icon: Icon(report.expanded.isEmpty ? Icons.unfold_more : Icons.unfold_less, color: AppColors.primary),
                onPressed: () => report.expandAll(report.expanded.isEmpty),
              ),
            ),
            _cell(report.groupLabel, _nameW, style: _bold),
            if (!report.branchWise) _cell('Branch', _branchW, style: _bold),
            for (final c in cols) _cell(c.label, c.width, right: true, style: _bold),
          ]),
          Row(children: [
            const SizedBox(width: _iconW),
            _search('name', _nameW),
            if (!report.branchWise) _search('branch', _branchW),
            for (final c in cols) _search(c.key, c.width),
          ]),
        ]),
      );

  Widget _groupBlock(StockSummaryGroup g, int index, List<_Col> cols, double width) {
    final open = report.expanded.contains(g.key);
    final bg = index.isEven ? AppColors.surface : AppColors.tableRowAlt;
    return Column(
      key: ValueKey(g.key),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => report.toggle(g.key),
          child: Container(
            width: width,
            decoration: BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: AppColors.border))),
            child: Row(children: [
              SizedBox(
                width: _iconW,
                height: _rowH,
                child: Icon(open ? Icons.indeterminate_check_box_outlined : Icons.add_box_outlined,
                    size: 16, color: AppColors.textMuted),
              ),
              _cell(g.name, _nameW, style: open ? _bold : null),
              if (!report.branchWise) _cell(g.branch, _branchW),
              for (final c in cols)
                _cell(report.textOf(c, g.totals), c.width,
                    right: true, style: _numStyle(c, g.totals, c.key == 'StockWt' ? _bold : _plain)),
            ]),
          ),
        ),
        if (open) _details(g),
      ],
    );
  }

  Widget _details(StockSummaryGroup group) {
    final g = report.shownGroup(group);
    final cols = report.detailColumns;
    final textW = cols.where((c) => c.isText).fold(0.0, (s, c) => s + c.width);
    final head = Color.lerp(AppColors.tableRowAlt, AppColors.primary, 0.08);
    Widget line(List<Widget> cells, {Color? color}) => Container(
          decoration: BoxDecoration(color: color, border: Border(bottom: BorderSide(color: AppColors.border))),
          child: Row(mainAxisSize: MainAxisSize.min, children: cells),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(_iconW, 4, 8, 8),
      decoration: BoxDecoration(border: Border.all(color: AppColors.border)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line([for (final c in cols) _cell(c.label, c.width, right: !c.isText, style: _bold)], color: head),
            line([for (final c in cols) _search('${g.key}|${c.key}', c.width)], color: head),
            if (g.lines.isEmpty)
              line([_cell('No stock lines', textW, style: TextStyle(fontSize: 12, color: AppColors.textMuted))]),
            for (int i = 0; i < g.lines.length; i++)
              line([
                for (final c in cols)
                  _cell(report.textOf(c, g.lines[i]), c.width,
                      right: !c.isText,
                      style: c.isText ? null : _numStyle(c, g.lines[i], c.key == 'StockWt' ? _bold : _plain)),
              ], color: i.isEven ? AppColors.surface : AppColors.tableRowAlt),
            line([
              _cell('Total (${g.lines.length}) :', textW, right: true, style: _bold),
              for (final c in cols.where((c) => !c.isText))
                _cell(c.summed || c.type == _T.rate ? report.textOf(c, g.totals) : '', c.width,
                    right: true, style: _numStyle(c, g.totals, _bold)),
            ], color: head),
          ],
        ),
      ),
    );
  }

  Widget _footer(int count, List<_Col> cols) => Container(
        decoration: BoxDecoration(color: AppColors.tableRowAlt, border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(children: [
          _cell('Total ($count)', _iconW + _nameW + (report.branchWise ? 0.0 : _branchW), right: true, style: _bold),
          for (final c in cols)
            _cell(report.textOf(c, report.grandTotals), c.width,
                right: true, style: _numStyle(c, report.grandTotals, _bold)),
        ]),
      );
}
