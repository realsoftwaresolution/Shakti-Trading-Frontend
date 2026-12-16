import 'dart:developer';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// ROUGH STOCK, POLISH STOCK and ALL STOCK reports.
///
/// Data from GET rough-entry/report/stock?type=ROUGH|POLISH|ALL&managerIds=...
/// The server works the stock out with the same rule as the Pen Wt shown on
/// the Sale / Memo Issue / Transfer screens (_helpers/manager-stock.js):
///   Stock = Purchase + Import + Transfer In - Transfer Out - Sale - Memo (not returned)
/// one row per manager + stock group.
class StockReportResult {
  final List<Map<String, dynamic>> rows;
  final List<String> warnings;
  StockReportResult(this.rows, this.warnings);
}

class StockReportApi {
  StockReportApi._();
  static final StockReportApi to = StockReportApi._();

  final RxBool isLoading = false.obs;

  /// [all] = All Stock (Rough + Polish together); otherwise [polish] picks the type.
  Future<StockReportResult?> fetch({required bool polish, bool all = false, List<int>? managerIds}) async {
    final dc = Get.find<DefaultController>();
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/stock',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          'type': all ? 'ALL' : (polish ? 'POLISH' : 'ROUGH'),
          if (managerIds != null && managerIds.isNotEmpty) 'managerIds': managerIds.join(','),
        },
      );
      final data = res.data is Map ? res.data as Map : const {};
      final rows = ((data['rows'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final warnings = ((data['warnings'] as List?) ?? const []).map((e) => e.toString()).toList();
      return StockReportResult(rows, warnings);
    } catch (e) {
      log('StockReportApi.fetch error: $e');
      String msg = 'Could not load the stock report.';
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

enum _T { text, integer, weight, money, rate }

class _Col {
  final String key;
  final String label;
  final _T type;
  const _Col(this.key, this.label, this.type);
  bool get summed => type == _T.integer || type == _T.weight || type == _T.money;
}

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0);
String _s(dynamic v) => v == null ? '' : v.toString().trim();

/// View of the stock report = which columns a line is made of.
enum StockView {
  /// one line per manager + full group (spec / invoice)
  managerWise,

  /// same groups, all selected managers added together
  combined,

  /// Rough: Rough Type only / Polish: Shape + Clarity only / All: Type + Item
  summary,
}

class StockReportDataGridSource extends DataGridSource {
  final bool polish;
  final String reportTitle;

  /// All Stock: Rough + Polish rows together (Kind = ROUGH / POLISH)
  final bool all;
  StockReportDataGridSource({required this.polish, required this.reportTitle, this.all = false}) {
    refresh();
  }

  List<Map<String, dynamic>> _data = const [];
  List<String> warnings = const [];
  bool loaded = false;
  bool get hasData => _data.isNotEmpty;

  void setData(StockReportResult r) {
    _data = r.rows;
    for (final row in _data) {
      row['KindLabel'] = _kindLabel(row);
    }
    warnings = r.warnings;
    loaded = true;
    refresh();
  }

  // ---------- filters (set from the report screen) ----------
  StockView view = StockView.combined;
  bool withStockOnly = true;

  /// names picked in the spec filters (empty = all)
  List<String> shapes = [];
  List<String> clarities = [];
  List<String> colors = [];
  List<String> roughTypes = [];
  List<String> invoices = [];
  List<String> kinds = []; // All Stock: 'Rough' / 'Polish'
  List<String> items = []; // All Stock: Rough Type / Shape

  void clearFilter() {
    kinds = [];
    items = [];
    shapes = [];
    clarities = [];
    colors = [];
    roughTypes = [];
    invoices = [];
    refresh();
  }

  /// Distinct values of a field in the loaded data (for the filter dropdowns).
  List<String> valuesOf(String key) {
    final set = <String>{};
    for (final r in _data) {
      final v = key == 'Kind' ? _kindLabel(r) : _s(r[key]);
      if (v.isNotEmpty) set.add(v);
    }
    final list = set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  bool _inFilter(Map<String, dynamic> r) {
    bool ok(List<String> picked, String key) => picked.isEmpty || picked.contains(_s(r[key]));
    if (all) return (kinds.isEmpty || kinds.contains(_kindLabel(r))) && ok(items, 'Item');
    if (polish) return ok(shapes, 'Shape') && ok(clarities, 'Clarity') && ok(colors, 'Color');
    return ok(roughTypes, 'RoughType') && ok(invoices, 'InvoiceNo');
  }

  // ---------- columns ----------
  static String _kindLabel(Map<String, dynamic> r) => _s(r['Kind']).toUpperCase() == 'ROUGH' ? 'Rough' : 'Polish';

  List<_Col> get _keyCols {
    final manager = view == StockView.managerWise ? [const _Col('ManagerName', 'Manager', _T.text)] : <_Col>[];
    if (all) {
      if (view == StockView.summary) {
        return const [_Col('KindLabel', 'Type', _T.text), _Col('Item', 'Rough Type / Shape', _T.text)];
      }
      return [
        ...manager,
        const _Col('KindLabel', 'Type', _T.text),
        const _Col('InvoiceNo', 'Invoice No', _T.text),
        const _Col('PartyName', 'Party', _T.text),
        const _Col('Item', 'Rough Type / Shape', _T.text),
        const _Col('QualityClarity', 'Quality / Clarity', _T.text),
        const _Col('Charni', 'Charni', _T.text),
        const _Col('PolishType', 'Polish Type', _T.text),
        const _Col('Color', 'Color', _T.text),
      ];
    }
    if (polish) {
      if (view == StockView.summary) {
        return const [_Col('Shape', 'Shape', _T.text), _Col('Clarity', 'Clarity', _T.text)];
      }
      return [
        ...manager,
        const _Col('Shape', 'Shape', _T.text),
        const _Col('Clarity', 'Clarity', _T.text),
        const _Col('Charni', 'Charni', _T.text),
        const _Col('PolishType', 'Polish Type', _T.text),
        const _Col('Color', 'Color', _T.text),
      ];
    }
    if (view == StockView.summary) return const [_Col('RoughType', 'Rough Type', _T.text)];
    return [
      ...manager,
      const _Col('InvoiceNo', 'Invoice No', _T.text),
      const _Col('InvoiceDate', 'Inv Date', _T.text),
      const _Col('PartyName', 'Party', _T.text),
      const _Col('RoughType', 'Rough Type', _T.text),
      const _Col('Quality', 'Quality', _T.text),
      const _Col('Charni', 'Charni', _T.text),
    ];
  }

  bool _any(String key) => _data.any((r) => _d(r[key]).abs() > 0.0000001);

  List<_Col> get columns => [
        ..._keyCols,
        const _Col('PurWt', 'Pur Wt', _T.weight),
        if ((polish || all) && _any('ImportWt')) const _Col('ImportWt', 'Import Wt', _T.weight),
        const _Col('TrInWt', 'Trf In Wt', _T.weight),
        const _Col('TrOutWt', 'Trf Out Wt', _T.weight),
        const _Col('SaleWt', 'Sale Wt', _T.weight),
        const _Col('MemoWt', 'Memo Wt', _T.weight),
        if ((polish || all) && _any('ReasInWt')) const _Col('ReasInWt', 'Reassort In Wt', _T.weight),
        if ((polish || all) && _any('ReasOutWt')) const _Col('ReasOutWt', 'Reassort Out Wt', _T.weight),
        const _Col('StockPc', 'Stock Pcs', _T.integer),
        const _Col('StockWt', 'Stock Wt', _T.weight),
        const _Col('RateRs', 'Avg Rate', _T.rate),
        const _Col('AmountRs', 'Stock Amt', _T.money),
        if (_any('AmountDollar')) const _Col('RateDollar', 'Avg Rate \$', _T.rate),
        if (_any('AmountDollar')) const _Col('AmountDollar', 'Stock Amt \$', _T.money),
      ];

  // ---------- rows ----------
  List<DataGridRow> _rows = [];
  List<_Col> _cols = [];
  List<Map<String, dynamic>> _lines = [];

  @override
  List<DataGridRow> get rows => _rows;
  List<_Col> get currentColumns => _cols;

  static const _sumKeys = ['PurWt', 'ImportWt', 'TrInWt', 'TrOutWt', 'SaleWt', 'MemoWt', 'ReasInWt', 'ReasOutWt', 'StockPc', 'StockWt', 'AmountRs', 'AmountDollar'];

  /// Rows added up by the key columns of the view. Rates = Amount / Stock Wt
  /// (average rate of the stock left).
  List<Map<String, dynamic>> _group(Iterable<Map<String, dynamic>> src, List<_Col> keys) {
    final map = <String, Map<String, dynamic>>{};
    for (final r in src) {
      final k = keys.map((c) => _s(r[c.key])).join('\u0001');
      final line = map.putIfAbsent(k, () => {for (final c in keys) c.key: _s(r[c.key]), for (final s in _sumKeys) s: 0.0});
      for (final s in _sumKeys) {
        line[s] = _d(line[s]) + _d(r[s]);
      }
    }
    for (final line in map.values) {
      final wt = _d(line['StockWt']);
      line['RateRs'] = wt.abs() > 0.0000001 ? _d(line['AmountRs']) / wt : 0.0;
      line['RateDollar'] = wt.abs() > 0.0000001 ? _d(line['AmountDollar']) / wt : 0.0;
    }
    return map.values.toList();
  }

  void refresh() {
    _cols = columns;
    final keys = _keyCols;
    var lines = _group(_data.where(_inFilter), keys);
    if (withStockOnly) {
      // a line with no stock left is hidden (weights are rounded to the company's decimals)
      final eps = 0.5 / _pow10(Dec.weight);
      lines = lines.where((l) => _d(l['StockWt']).abs() >= eps).toList();
    }
    lines.sort((a, b) {
      for (final c in keys) {
        final x = _s(a[c.key]).toLowerCase().compareTo(_s(b[c.key]).toLowerCase());
        if (x != 0) return x;
      }
      return 0;
    });
    _lines = lines;
    _rows = lines
        .map((l) => DataGridRow(cells: [
              for (final c in _cols)
                DataGridCell<dynamic>(
                    columnName: c.label,
                    value: c.type == _T.text
                        ? _s(l[c.key])
                        : c.type == _T.integer
                            ? _i(l[c.key])
                            : _round(c, _d(l[c.key]))),
            ]))
        .toList();
    // a grid column filter on a column this view does not have would break the grid
    dropStaleGridFilters(this, _cols.map((c) => c.label));
    notifyListeners();
  }

  // ---------- Excel ----------
  List<ReportCol> get exportColumns => _cols.map((c) {
        switch (c.type) {
          case _T.text:
            return ReportCol(c.label, ReportColKind.text);
          case _T.integer:
            return ReportCol(c.label, ReportColKind.integer);
          default:
            return ReportCol(c.label, ReportColKind.number, decimals: _decimalsOf(c));
        }
      }).toList();

  Future<void> exportToExcel({List<String> info = const []}) => exportReportExcel(
        title: reportTitle,
        view: viewName,
        info: [...info, gridFilterText(this)],
        columns: exportColumns,
        rows: visibleReportRows(this),
        summed: summedColumns.toSet(),
      );

  static double _pow10(int n) {
    double p = 1;
    for (int i = 0; i < n; i++) {
      p *= 10;
    }
    return p;
  }

  double _round(_Col c, double v) {
    switch (c.type) {
      case _T.weight:
        return Dec.roundWeight(v);
      case _T.money:
        return c.key.contains('Dollar') ? Dec.roundAmountDollar(v) : Dec.roundAmountRs(v);
      case _T.rate:
        return c.key.contains('Dollar') ? Dec.roundRateDollar(v) : Dec.roundRateRs(v);
      default:
        return v;
    }
  }

  /// Total Stock Wt of what is shown.
  double get totalStockWt => _lines.fold(0.0, (s, l) => s + _d(l['StockWt']));

  // ---------- display ----------
  _Col? _colByLabel(String label) => _cols.firstWhereOrNull((c) => c.label == label);

  Alignment alignOf(String label) {
    final c = _colByLabel(label);
    if (c == null || c.type == _T.text) return Alignment.centerLeft;
    return Alignment.centerRight;
  }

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

  String textOf(String label, dynamic v) {
    if (v == null) return '';
    final c = _colByLabel(label);
    if (c == null || c.type == _T.text) return v.toString();
    if (c.type == _T.integer) return (v as num).toInt().toString();
    final n = (v as num).toDouble();
    if (n == 0 && c.type != _T.weight) return '-';
    return Dec.numberFormat(_decimalsOf(c)).format(n);
  }

  List<String> get summedColumns => _cols.where((c) => c.summed).map((c) => c.label).toList();

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final isStock = c.columnName == 'Stock Wt';
        final negative = isStock && c.value is num && (c.value as num) < 0;
        return Container(
          alignment: alignOf(c.columnName),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            textOf(c.columnName, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isStock ? FontWeight.bold : FontWeight.normal,
              color: negative ? Colors.red.shade700 : AppColors.textPrimary,
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget? buildTableSummaryCellWidget(GridTableSummaryRow summaryRow, GridSummaryColumn? summaryColumn,
      RowColumnIndex rowColumnIndex, String summaryValue) {
    if (summaryColumn == null) return null;
    final v = double.tryParse(summaryValue);
    String text = summaryValue;
    if (v != null) {
      if (summaryColumn.name == 'count') {
        text = 'Total (${v.toInt()})';
      } else {
        text = textOf(summaryColumn.columnName, v);
      }
    }
    return Container(
      alignment: summaryColumn.name == 'count' ? Alignment.centerLeft : alignOf(summaryColumn.columnName),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    );
  }

  String get viewName {
    switch (view) {
      case StockView.managerWise:
        return 'Manager Wise';
      case StockView.combined:
        return all ? 'Item Wise' : (polish ? 'Spec Wise' : 'Invoice Wise');
      case StockView.summary:
        return all ? 'Type Wise' : (polish ? 'Shape / Clarity Wise' : 'Rough Type Wise');
    }
  }

  // ---------- PDF ----------
  /// [managers] = manager line of the heading, [info] = filters used (same as Excel)
  Future<void> exportToPdf({String managers = '', List<String> info = const []}) async {
    final shown = visibleReportRows(this);
    if (shown.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 15;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    g.drawString('.:: $reportTitle ($viewName) ::.', PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    final who = managers.isEmpty ? 'All Managers' : 'Manager: $managers';
    g.drawString('$who   Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    // filters used (spec filters + grid column filters), manager line is printed above
    final filters = [...info.where((e) => e.trim().isNotEmpty && !e.startsWith('Manager:')), gridFilterText(this)]
        .where((e) => e.trim().isNotEmpty)
        .join('   ');
    double top = 34;
    if (filters.isNotEmpty) {
      g.drawString(filters, PdfStandardFont(PdfFontFamily.helvetica, 8),
          bounds: Rect.fromLTWH(0, 30, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));
      top = 46;
    }

    PdfStringFormat cellFormat(String label) => PdfStringFormat(
        alignment: alignOf(label) == Alignment.centerLeft ? PdfTextAlignment.left : PdfTextAlignment.right);

    final grid = PdfGrid();
    grid.repeatHeader = true; // column headings on every page
    grid.columns.add(count: _cols.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < _cols.length; i++) {
      header.cells[i].value = _cols[i].label;
      header.cells[i].style.font = PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold);
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      header.cells[i].stringFormat = cellFormat(_cols[i].label);
    }
    for (final r in shown) {
      final pr = grid.rows.add();
      final cells = r.getCells();
      for (int i = 0; i < cells.length; i++) {
        pr.cells[i].value = textOf(cells[i].columnName, cells[i].value);
        pr.cells[i].stringFormat = cellFormat(cells[i].columnName);
      }
    }
    final total = grid.rows.add();
    total.style.font = PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold);
    total.style.backgroundBrush = PdfBrushes.lightGray;
    final sums = summedColumns;
    for (int i = 0; i < _cols.length; i++) {
      final label = _cols[i].label;
      if (i == 0) {
        total.cells[i].value = 'Total (${shown.length})';
      } else if (sums.contains(label)) {
        double s = 0;
        for (final r in shown) {
          final v = r.getCells()[i].value;
          if (v is num) s += v.toDouble();
        }
        total.cells[i].value = textOf(label, s);
        total.cells[i].stringFormat = cellFormat(label);
      } else {
        total.cells[i].value = '';
      }
    }
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1),
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, top, width, page.getClientSize().height - top));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}
