import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/credit-debit/credit_debit_model.dart';
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart' show ReportDate;
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Any number from the API (int, double or text) as a double.
double ledgerNum(dynamic v) =>
    v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);

/// Date of a ledger row (calendar date only, as stored on the server).
DateTime? ledgerDate(String? s) {
  if (s == null || s.isEmpty) return null;
  final d = DateTime.tryParse(s);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// "1,234.50 Cr" / "1,234.50 Dr" with the Amount ₹ (or Amount $) decimals of Company Master.
String ledgerCrDr(double v, {bool dollar = false}) {
  final text = Dec.numberFormat(dollar ? Dec.amountDollar : Dec.amountRs).format(v.abs());
  if (v == 0) return text;
  return '$text ${v > 0 ? 'Cr' : 'Dr'}';
}

/// Decimals of a ledger amount column: $ columns use Amount $, the rest Amount ₹.
int ledgerDecimals(String col) => col.contains(r'$') ? Dec.amountDollar : Dec.amountRs;

/// Party Ledger transactions grid.
///
/// Rows are sorted by date, and "Closing Rs" is the running balance starting
/// from the opening balance (+ = Cr, - = Dr). Amounts use the Company Master
/// decimal settings (Dec.amountRs). Print PDF and Export Excel use the rows the
/// grid shows (after the grid's own column filters and sorting).
class CreditDebitDataGrid extends DataGridSource {
  CreditDebitDataGrid([List<CreditDebitMstModel> data = const [], double openingBalance = 0]) {
    setData(data, openingBalance: openingBalance);
  }

  static const List<String> columns = [
    'Id',
    'Date',
    'Particulars',
    'Inv No',
    'Cr Rs',
    r'Cr $',
    'Dr Rs',
    r'Dr $',
    'Closing Rs',
    r'Closing $',
    'Remarks 1',
    'Remarks 2',
  ];

  /// Columns with a total in the summary row / PDF / Excel.
  static const List<String> summedColumns = ['Cr Rs', r'Cr $', 'Dr Rs', r'Dr $'];

  static const _left = {'Particulars', 'Inv No', 'Remarks 1', 'Remarks 2'};
  static const _center = {'Date'};

  /// Column colours (same as the desktop ledger): Cr grey, Dr pink, Closing yellow.
  static Color? tintOf(String col) {
    if (col.startsWith('Cr ')) return AppColors.isDark ? const Color(0x33CBD5E1) : const Color(0xFFE5E7EB);
    if (col.startsWith('Dr ')) return AppColors.isDark ? const Color(0x33F9A8B8) : const Color(0xFFFFE4E8);
    if (col.startsWith('Closing ')) return AppColors.isDark ? const Color(0x33FDE68A) : const Color(0xFFFEF9C3);
    return null;
  }

  List<DataGridRow> _rows = [];

  /// + = Cr, - = Dr
  double openingBalance = 0;
  double openingDollar = 0;

  @override
  List<DataGridRow> get rows => _rows;

  bool get hasData => _rows.isNotEmpty;

  void setData(List<CreditDebitMstModel> data, {double openingBalance = 0, double openingDollar = 0}) {
    this.openingBalance = openingBalance;
    this.openingDollar = openingDollar;
    final list = data.toList()
      ..sort((a, b) {
        final da = ledgerDate(a.invDate) ?? DateTime(0);
        final db = ledgerDate(b.invDate) ?? DateTime(0);
        final c = da.compareTo(db);
        if (c != 0) return c;
        return (a.creditDebitMstID ?? 0).compareTo(b.creditDebitMstID ?? 0);
      });

    double running = openingBalance;
    double runningD = openingDollar;
    _rows = list.map<DataGridRow>((e) {
      final cr = ledgerNum(e.creditRs);
      final dr = ledgerNum(e.debitRs);
      final crD = ledgerNum(e.creditDollar);
      final drD = ledgerNum(e.debitDollar);
      running += cr - dr;
      runningD += crD - drD;
      return DataGridRow(cells: [
        DataGridCell<int>(columnName: 'Id', value: e.creditDebitMstID ?? e.mstID),
        DataGridCell<ReportDate?>(columnName: 'Date', value: ReportDate.of(ledgerDate(e.invDate))),
        DataGridCell<String>(columnName: 'Particulars', value: _particulars(e)),
        DataGridCell<String>(columnName: 'Inv No', value: e.invoiceNo ?? ''),
        DataGridCell<double>(columnName: 'Cr Rs', value: cr),
        DataGridCell<double>(columnName: r'Cr $', value: crD),
        DataGridCell<double>(columnName: 'Dr Rs', value: dr),
        DataGridCell<double>(columnName: r'Dr $', value: drD),
        DataGridCell<double>(columnName: 'Closing Rs', value: Dec.roundAmountRs(running)),
        DataGridCell<double>(columnName: r'Closing $', value: Dec.roundAmountDollar(runningD)),
        DataGridCell<String>(columnName: 'Remarks 1', value: e.remarks1 ?? ''),
        DataGridCell<String>(columnName: 'Remarks 2', value: e.remarks2 ?? ''),
      ]);
    }).toList();
    // the grid throws for a filter on a column it does not have
    dropStaleGridFilters(this, columns);
    notifyListeners();
  }

  void clear() => setData(const []);

  String _particulars(CreditDebitMstModel e) {
    final party = Get.find<DefaultController>()
        .partyMstList
        .firstWhereOrNull((p) => p.partyCode != null && p.partyCode == e.perPartyCode);
    final name = party?.partyName ?? '';
    if (name.isNotEmpty) return name;
    return e.formName ?? e.traType ?? e.formType ?? '';
  }

  // ---------- display ----------
  static Alignment alignOf(String col) => _left.contains(col)
      ? Alignment.centerLeft
      : _center.contains(col)
          ? Alignment.center
          : Alignment.centerRight;

  static String textOf(String col, dynamic v) {
    if (v == null) return '';
    if (v is ReportDate) return v.toString();
    if (col.startsWith('Closing') && v is num) return ledgerCrDr(v.toDouble(), dollar: col.contains(r'$'));
    if (col == 'Id') return '$v';
    if (v is num) return Dec.numberFormat(ledgerDecimals(col)).format(v);
    return v.toString();
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final col = c.columnName;
        Color color = AppColors.textPrimary;
        if (col.startsWith('Closing') && c.value is num && (c.value as num) != 0) {
          color = (c.value as num) < 0 ? AppColors.danger : AppColors.success;
        }
        return Container(
          alignment: alignOf(col),
          color: tintOf(col),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            textOf(col, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: col.startsWith('Closing') ? FontWeight.w600 : FontWeight.normal,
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
      text = summaryColumn.name == 'count'
          ? '${v.toInt()} Entries'
          : Dec.numberFormat(ledgerDecimals(summaryColumn.columnName)).format(v);
    }
    return Container(
      alignment: summaryColumn.name == 'count' ? Alignment.centerLeft : alignOf(summaryColumn.columnName),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    );
  }

  // ---------- totals of the shown rows ----------
  double _sum(List<DataGridRow> shown, String col) => shown.fold(0.0, (p, r) {
        final v = r.getCells().firstWhereOrNull((c) => c.columnName == col)?.value;
        return p + (v is num ? v.toDouble() : 0.0);
      });

  List<String> _summary(List<DataGridRow> shown) {
    final cr = _sum(shown, 'Cr Rs');
    final dr = _sum(shown, 'Dr Rs');
    final crD = _sum(shown, r'Cr $');
    final drD = _sum(shown, r'Dr $');
    final f = Dec.numberFormat(Dec.amountRs);
    final fd = Dec.numberFormat(Dec.amountDollar);
    return [
      'Opening: Rs ${ledgerCrDr(openingBalance)} / \$ ${ledgerCrDr(openingDollar, dollar: true)}',
      'Credit Total: Rs ${f.format(cr)} / \$ ${fd.format(crD)}',
      'Debit Total: Rs ${f.format(dr)} / \$ ${fd.format(drD)}',
      'Balance: Rs ${ledgerCrDr(openingBalance + cr - dr)} / \$ ${ledgerCrDr(openingDollar + crD - drD, dollar: true)}',
    ];
  }

  // ---------- Excel ----------
  Future<void> exportToExcel(String partyName, dynamic fromDate, dynamic toDate) {
    final shown = visibleReportRows(this);
    return exportReportExcel(
      title: 'Party Ledger',
      view: partyName,
      fileTitle: 'Party Ledger $partyName',
      info: [
        'From $fromDate To $toDate',
        _summary(shown).join('   '),
        r'Closing Rs / Closing $: + = Cr, - = Dr',
        gridFilterText(this),
      ],
      // decimals are read when exporting, so a changed setting is used
      columns: columns
          .where((c) => c != 'Id')
          .map((c) => c == 'Date'
              ? ReportCol(c, ReportColKind.date)
              : _left.contains(c)
                  ? ReportCol(c, ReportColKind.text)
                  : ReportCol(c, ReportColKind.number, decimals: ledgerDecimals(c)))
          .toList(),
      rows: shown,
      summed: summedColumns.toSet(),
    );
  }

  // ---------- PDF ----------
  static PdfBrush? _pdfTint(String col) {
    if (col.startsWith('Cr ')) return PdfSolidBrush(PdfColor(229, 231, 235));
    if (col.startsWith('Dr ')) return PdfSolidBrush(PdfColor(255, 228, 232));
    if (col.startsWith('Closing ')) return PdfSolidBrush(PdfColor(254, 249, 195));
    return null;
  }

  Future<void> exportToPdf(BuildContext context, String partyName, dynamic fromDate, dynamic toDate) async {
    final shown = visibleReportRows(this);
    if (shown.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final cols = columns.where((c) => c != 'Id').toList();
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 20;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    final titleFont = PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold);
    final subFont = PdfStandardFont(PdfFontFamily.helvetica, 9);
    final center = PdfStringFormat(alignment: PdfTextAlignment.center);
    g.drawString('.:: Party Ledger ::. $partyName', titleFont, bounds: Rect.fromLTWH(0, 0, width, 20), format: center);
    final filter = gridFilterText(this);
    g.drawString(
        'From $fromDate To $toDate   ${filter.isEmpty ? '' : '$filter   '}'
        'Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        subFont,
        bounds: Rect.fromLTWH(0, 20, width, 14),
        format: center);
    final sumFont = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
    final summary = _summary(shown);
    g.drawString(summary.take(2).join('      '), sumFont, bounds: Rect.fromLTWH(0, 34, width, 12), format: center);
    g.drawString(summary.skip(2).join('      '), sumFont, bounds: Rect.fromLTWH(0, 46, width, 12), format: center);

    PdfStringFormat fmt(String col) => PdfStringFormat(
        alignment: alignOf(col) == Alignment.centerLeft
            ? PdfTextAlignment.left
            : alignOf(col) == Alignment.center
                ? PdfTextAlignment.center
                : PdfTextAlignment.right);

    final grid = PdfGrid();
    grid.columns.add(count: cols.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < cols.length; i++) {
      header.cells[i].value = cols[i];
      header.cells[i].style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      header.cells[i].stringFormat = fmt(cols[i]);
    }
    for (final r in shown) {
      final byName = {for (final c in r.getCells()) c.columnName: c.value};
      final pr = grid.rows.add();
      for (int i = 0; i < cols.length; i++) {
        pr.cells[i].value = textOf(cols[i], byName[cols[i]]);
        pr.cells[i].stringFormat = fmt(cols[i]);
        final tint = _pdfTint(cols[i]);
        if (tint != null) pr.cells[i].style.backgroundBrush = tint;
      }
    }
    final total = grid.rows.add();
    total.style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
    total.style.backgroundBrush = PdfBrushes.lightGray;
    for (int i = 0; i < cols.length; i++) {
      final col = cols[i];
      if (i == 0) {
        total.cells[i].value = 'Total (${shown.length})';
      } else if (summedColumns.contains(col)) {
        total.cells[i].value = Dec.numberFormat(ledgerDecimals(col)).format(_sum(shown, col));
        total.cells[i].stringFormat = fmt(col);
      } else {
        total.cells[i].value = '';
      }
    }
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 3, right: 3, top: 2, bottom: 2),
      font: PdfStandardFont(PdfFontFamily.helvetica, 9),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 62, width, page.getClientSize().height - 62));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(
      name: 'Party Ledger $partyName',
      onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes),
    );
  }
}
