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
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// CASH AND BANK report.
///
/// Data from GET rough-entry/report/cash-bank?fromDate=&toDate=&books=...
/// One line per ledger entry of a Cash / Bank party (the "Book" of the
/// Payment screen):
///   Payment = money out of the book (Udhar), Receive = money in (Jama),
///   Balance = Opening + Receive - Payment, running over all selected books.
class CashBankBook {
  final int code;
  final String name;
  final String kind; // CASH / BANK
  CashBankBook(this.code, this.name, this.kind);
}

class CashBankResult {
  final List<CashBankBook> books;
  final double openingRs;
  final double openingDollar;
  final double closingRs;
  final double closingDollar;
  final List<Map<String, dynamic>> rows;
  CashBankResult(this.books, this.openingRs, this.openingDollar, this.closingRs, this.closingDollar, this.rows);
}

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
String _s(dynamic v) => v == null ? '' : v.toString().trim();
final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

class CashBankReportApi {
  CashBankReportApi._();
  static final CashBankReportApi to = CashBankReportApi._();

  final RxBool isLoading = false.obs;

  /// Cash / Bank books of the company (for the Book filter), filled by every load.
  final RxList<CashBankBook> books = <CashBankBook>[].obs;

  /// [partyCodes] / [expenseIds] / [expGroupCodes]: dropdown filters of the
  /// Report screen (empty = all), applied on the server.
  Future<CashBankResult?> fetch(
      {DateTime? fromDate,
      DateTime? toDate,
      List<int>? bookCodes,
      List<int>? partyCodes,
      List<int>? expenseIds,
      List<int>? expGroupCodes}) async {
    final dc = Get.find<DefaultController>();
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/cash-bank',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          if (fromDate != null) 'fromDate': _apiDate.format(fromDate),
          if (toDate != null) 'toDate': _apiDate.format(toDate),
          if (bookCodes != null && bookCodes.isNotEmpty) 'books': bookCodes.join(','),
          if (partyCodes != null && partyCodes.isNotEmpty) 'parties': partyCodes.join(','),
          if (expenseIds != null && expenseIds.isNotEmpty) 'expenses': expenseIds.join(','),
          if (expGroupCodes != null && expGroupCodes.isNotEmpty) 'expGroups': expGroupCodes.join(','),
        },
      );
      final data = res.data is Map ? res.data as Map : const {};
      final bookList = ((data['books'] as List?) ?? const [])
          .whereType<Map>()
          .map((b) => CashBankBook(int.tryParse('${b['PartyCode']}') ?? 0, _s(b['PartyName']), _s(b['Kind'])))
          .where((b) => b.code > 0)
          .toList();
      books.assignAll(bookList);
      final rows = ((data['rows'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final opening = data['opening'] is Map ? data['opening'] as Map : const {};
      final closing = data['closing'] is Map ? data['closing'] as Map : const {};
      return CashBankResult(bookList, _d(opening['Rs']), _d(opening['Dollar']), _d(closing['Rs']),
          _d(closing['Dollar']), rows);
    } catch (e) {
      log('CashBankReportApi.fetch error: $e');
      String msg = 'Could not load the Cash And Bank report.';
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

enum _T { text, date, dollar, rs }

class _Col {
  final String key;

  /// Grid column name (unique) = Excel / PDF title.
  final String label;

  /// Text in the grid header (under the Payment / Receive / Balance band).
  final String header;
  final _T type;
  const _Col(this.key, this.label, this.header, this.type);
}

class CashBankDataGridSource extends DataGridSource {
  final String reportTitle;
  CashBankDataGridSource({this.reportTitle = 'Cash And Bank'});

  static const String colDate = 'Date';
  static const String colPayDollar = 'Payment \$';
  static const String colPayRs = 'Payment Rs';
  static const String colRecDollar = 'Receive \$';
  static const String colRecRs = 'Receive Rs';
  static const String colBalDollar = 'Balance \$';
  static const String colBalRs = 'Balance Rs';

  static const List<_Col> _cols = [
    _Col('Date', colDate, 'Date', _T.date),
    _Col('Book', 'Book', 'Book', _T.text),
    _Col('Party', 'Party', 'Party', _T.text),
    _Col('PayDollar', colPayDollar, 'Dollar', _T.dollar),
    _Col('PayRs', colPayRs, 'Rs', _T.rs),
    _Col('RecDollar', colRecDollar, 'Dollar', _T.dollar),
    _Col('RecRs', colRecRs, 'Rs', _T.rs),
    _Col('BalDollar', colBalDollar, 'Dollar', _T.dollar),
    _Col('BalRs', colBalRs, 'Rs', _T.rs),
    _Col('Remarks1', 'Remarks1', 'Remarks1', _T.text),
    _Col('Remarks2', 'Remarks2', 'Remarks2', _T.text),
  ];

  /// Columns added up in the footer / Excel / PDF total line.
  static const List<String> summedColumns = [colPayDollar, colPayRs, colRecDollar, colRecRs];

  /// Footer shows the closing balance in these (not a sum).
  static const List<String> balanceColumns = [colBalDollar, colBalRs];

  List<String> get columnNames => _cols.map((c) => c.label).toList();
  String headerOf(String label) => _colByLabel(label)?.header ?? label;

  List<Map<String, dynamic>> _data = const [];
  bool loaded = false;
  bool get hasData => _data.isNotEmpty;
  double openingRs = 0, openingDollar = 0, closingRs = 0, closingDollar = 0;

  /// Period of the loaded data (for the headings).
  DateTime? fromDate;
  DateTime? toDate;

  /// Names of the books picked in the Book filter ('' = all).
  String bookNames = '';

  List<DataGridRow> _rows = [];
  @override
  List<DataGridRow> get rows => _rows;

  void setData(CashBankResult r, {DateTime? from, DateTime? to, String books = ''}) {
    _data = r.rows;
    openingRs = r.openingRs;
    openingDollar = r.openingDollar;
    closingRs = r.closingRs;
    closingDollar = r.closingDollar;
    fromDate = from;
    toDate = to;
    bookNames = books;
    loaded = true;
    refresh();
  }

  void clearFilter() {
    _data = const [];
    loaded = false;
    openingRs = openingDollar = closingRs = closingDollar = 0;
    refresh();
  }

  void refresh() {
    _rows = _data
        .map((l) => DataGridRow(cells: [
              for (final c in _cols)
                DataGridCell<dynamic>(
                  columnName: c.label,
                  value: switch (c.type) {
                    _T.text => _s(l[c.key]),
                    _T.date => ReportDate.of(DateTime.tryParse(_s(l[c.key]))),
                    _T.dollar => Dec.roundAmountDollar(_d(l[c.key])),
                    _T.rs => Dec.roundAmountRs(_d(l[c.key])),
                  },
                ),
            ]))
        .toList();
    dropStaleGridFilters(this, columnNames);
    notifyListeners();
  }

  // ---------- display ----------
  _Col? _colByLabel(String label) => _cols.firstWhereOrNull((c) => c.label == label);

  bool _isNumber(String label) {
    final t = _colByLabel(label)?.type;
    return t == _T.dollar || t == _T.rs;
  }

  Alignment alignOf(String label) {
    final t = _colByLabel(label)?.type;
    if (t == _T.date) return Alignment.center;
    return _isNumber(label) ? Alignment.centerRight : Alignment.centerLeft;
  }

  int _decimalsOf(String label) => _colByLabel(label)?.type == _T.dollar ? Dec.amountDollar : Dec.amountRs;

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

  String get openingText =>
      'Opening Balance  \$ ${money(colBalDollar, openingDollar)}   Rs ${money(colBalRs, openingRs)}';
  String get closingText =>
      'Closing Balance  \$ ${money(colBalDollar, closingDollar)}   Rs ${money(colBalRs, closingRs)}';

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final isBal = balanceColumns.contains(c.columnName);
        final negative = isBal && c.value is num && (c.value as num) < 0;
        final isPay = c.columnName == colPayDollar || c.columnName == colPayRs;
        return Container(
          alignment: alignOf(c.columnName),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          // Payment columns tinted like the desktop report
          color: isPay ? const Color(0x14EF4444) : null,
          child: Text(
            textOf(c.columnName, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBal ? FontWeight.bold : FontWeight.normal,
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
    String text = summaryValue;
    if (summaryColumn.name == 'count') {
      text = 'Tot: ${double.tryParse(summaryValue)?.toInt() ?? summaryValue}';
    } else if (summaryColumn.columnName == colBalDollar) {
      text = money(colBalDollar, closingDollar);
    } else if (summaryColumn.columnName == colBalRs) {
      text = money(colBalRs, closingRs);
    } else {
      final v = double.tryParse(summaryValue);
      if (v != null) text = money(summaryColumn.columnName, v);
    }
    return Container(
      alignment: summaryColumn.name == 'count' ? Alignment.centerLeft : Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    );
  }

  // ---------- Excel ----------
  List<ReportCol> get _exportColumns => _cols
      .map((c) => switch (c.type) {
            _T.text => ReportCol(c.label, ReportColKind.text),
            _T.date => ReportCol(c.label, ReportColKind.date),
            _T.dollar => ReportCol(c.label, ReportColKind.number, decimals: Dec.amountDollar),
            _T.rs => ReportCol(c.label, ReportColKind.number, decimals: Dec.amountRs),
          })
      .toList();

  Future<void> exportToExcel({List<String> info = const []}) => exportReportExcel(
        title: reportTitle,
        info: [
          'Date: $periodText',
          'Book: ${bookNames.isEmpty ? 'All' : bookNames}',
          openingText,
          closingText,
          ...info,
          gridFilterText(this),
        ],
        columns: _exportColumns,
        rows: visibleReportRows(this),
        summed: summedColumns.toSet(),
      );

  // ---------- PDF ----------
  Future<void> exportToPdf() async {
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

    g.drawString('.:: $reportTitle ::.', PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    g.drawString(
        'Date: $periodText   Book: ${bookNames.isEmpty ? 'All' : bookNames}   '
        'Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12),
        format: PdfStringFormat(alignment: PdfTextAlignment.center));
    g.drawString('$openingText        $closingText', PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 30, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));

    PdfStringFormat cellFormat(String label) {
      final a = alignOf(label);
      return PdfStringFormat(
          alignment: a == Alignment.centerLeft
              ? PdfTextAlignment.left
              : (a == Alignment.center ? PdfTextAlignment.center : PdfTextAlignment.right));
    }

    final grid = PdfGrid();
    grid.columns.add(count: _cols.length);
    final headers = grid.headers.add(2);
    final band = headers[0];
    final header = headers[1];
    final bold = PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold);
    for (int i = 0; i < _cols.length; i++) {
      for (final h in [band, header]) {
        h.cells[i].style.font = bold;
        h.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      }
      header.cells[i].value = _cols[i].header;
      header.cells[i].stringFormat = cellFormat(_cols[i].label);
    }
    // Payment / Receive / Balance bands over their Dollar + Rs columns
    final center = PdfStringFormat(alignment: PdfTextAlignment.center);
    band.cells[0].value = 'MAIN';
    band.cells[0].columnSpan = 3;
    for (final e in {3: 'Payment', 5: 'Receive', 7: 'Balance'}.entries) {
      band.cells[e.key].value = e.value;
      band.cells[e.key].columnSpan = 2;
      band.cells[e.key].stringFormat = center;
    }
    band.cells[9].value = 'Remarks';
    band.cells[9].columnSpan = 2;

    for (final r in shown) {
      final pr = grid.rows.add();
      final cells = r.getCells();
      for (int i = 0; i < cells.length; i++) {
        pr.cells[i].value = textOf(cells[i].columnName, cells[i].value);
        pr.cells[i].stringFormat = cellFormat(cells[i].columnName);
      }
    }
    final total = grid.rows.add();
    total.style.font = bold;
    total.style.backgroundBrush = PdfBrushes.lightGray;
    for (int i = 0; i < _cols.length; i++) {
      final label = _cols[i].label;
      if (i == 0) {
        total.cells[i].value = 'Tot: ${shown.length}';
      } else if (summedColumns.contains(label)) {
        double s = 0;
        for (final r in shown) {
          final v = r.getCells()[i].value;
          if (v is num) s += v.toDouble();
        }
        total.cells[i].value = money(label, s);
        total.cells[i].stringFormat = cellFormat(label);
      } else if (label == colBalDollar) {
        total.cells[i].value = money(label, closingDollar);
        total.cells[i].stringFormat = cellFormat(label);
      } else if (label == colBalRs) {
        total.cells[i].value = money(label, closingRs);
        total.cells[i].stringFormat = cellFormat(label);
      } else {
        total.cells[i].value = '';
      }
    }
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1),
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 46, width, page.getClientSize().height - 46));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}
