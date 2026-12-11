import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/party-ledger/credit_debit_datagrid.dart' show ledgerDate;
import 'package:real_web_rough_entry_system/party-ledger/outstanding_payment_details_model.dart';
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart' show ReportDate;
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Unpaid invoices of the party (Party Ledger screen, bottom grid).
/// Amounts use the Amount ₹ decimals of Company Master (Dec.amountRs).
class OutstandingPaymentDataGrid extends DataGridSource {
  OutstandingPaymentDataGrid([List<OutstandingPaymentDetails> data = const []]) {
    setData(data);
  }

  static const List<String> columns = [
    'Inv No',
    'Inv Date',
    'Due Days',
    'Due Date',
    'Trn Type',
    'Dr/Cr',
    'Amt Rs',
    r'Amt $',
    'Balance Rs',
    'Bal Rs Dr/Cr',
    r'Balance $',
    r'Bal $ Dr/Cr',
    'Status',
    'Avg Days',
    'Late Days',
  ];

  static const List<String> summedColumns = ['Amt Rs', r'Amt $', 'Balance Rs', r'Balance $'];

  static const _left = {'Inv No'};
  static const _center = {'Inv Date', 'Due Date', 'Trn Type', 'Dr/Cr', 'Bal Rs Dr/Cr', r'Bal $ Dr/Cr', 'Status'};
  static const _days = {'Due Days', 'Avg Days', 'Late Days'};

  List<DataGridRow> _rows = [];

  @override
  List<DataGridRow> get rows => _rows;

  bool get hasData => _rows.isNotEmpty;

  void setData(List<OutstandingPaymentDetails> data) {
    final list = data.where((e) => e.status == 'UNPAID').toList()
      ..sort((a, b) => (ledgerDate(a.orgInvDate) ?? DateTime(0)).compareTo(ledgerDate(b.orgInvDate) ?? DateTime(0)));
    _rows = list
        .map<DataGridRow>((e) => DataGridRow(cells: [
              DataGridCell<String>(columnName: 'Inv No', value: e.invNo ?? ''),
              DataGridCell<ReportDate?>(columnName: 'Inv Date', value: ReportDate.of(ledgerDate(e.orgInvDate))),
              DataGridCell<int>(columnName: 'Due Days', value: e.dueDays ?? 0),
              DataGridCell<ReportDate?>(columnName: 'Due Date', value: ReportDate.of(ledgerDate(e.dueDate))),
              DataGridCell<String>(columnName: 'Trn Type', value: e.traType ?? ''),
              DataGridCell<String>(columnName: 'Dr/Cr', value: e.drCr ?? ''),
              DataGridCell<double>(columnName: 'Amt Rs', value: e.amtRs ?? 0.0),
              DataGridCell<double>(columnName: r'Amt $', value: e.amtDollar ?? 0.0),
              DataGridCell<double>(columnName: 'Balance Rs', value: e.bAmtRs ?? 0.0),
              DataGridCell<String>(columnName: 'Bal Rs Dr/Cr', value: e.bRDrCr ?? ''),
              DataGridCell<double>(columnName: r'Balance $', value: e.bAmtDollar ?? 0.0),
              DataGridCell<String>(columnName: r'Bal $ Dr/Cr', value: e.bDDrCr ?? ''),
              DataGridCell<String>(columnName: 'Status', value: e.status ?? ''),
              DataGridCell<int>(columnName: 'Avg Days', value: (e.avgDays ?? 0).round()),
              DataGridCell<int>(columnName: 'Late Days', value: (e.lateDays ?? 0).round()),
            ]))
        .toList();
    dropStaleGridFilters(this, columns);
    notifyListeners();
  }

  void clear() => setData(const []);

  static int _decimals(String col) => col.contains(r'$') ? Dec.amountDollar : Dec.amountRs;

  static Alignment alignOf(String col) => _left.contains(col)
      ? Alignment.centerLeft
      : _center.contains(col)
          ? Alignment.center
          : Alignment.centerRight;

  static String textOf(String col, dynamic v) {
    if (v == null) return '';
    if (v is ReportDate) return v.toString();
    if (_days.contains(col)) return '${(v as num).toInt()}';
    if (v is num) return Dec.numberFormat(_decimals(col)).format(v);
    return v.toString();
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final col = c.columnName;
        final late = col == 'Late Days' && c.value is num && (c.value as num) > 0;
        return Container(
          alignment: alignOf(col),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            textOf(col, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: late || col == 'Status' ? AppColors.danger : AppColors.textPrimary,
              fontWeight: late || col.startsWith('Balance') || col == 'Status' ? FontWeight.bold : FontWeight.normal,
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
          ? '${v.toInt()} Invoices'
          : Dec.numberFormat(_decimals(summaryColumn.columnName)).format(v);
    }
    return Container(
      alignment: summaryColumn.name == 'count' ? Alignment.centerLeft : alignOf(summaryColumn.columnName),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    );
  }

  double _sum(List<DataGridRow> shown, String col) => shown.fold(0.0, (p, r) {
        final v = r.getCells().firstWhereOrNull((c) => c.columnName == col)?.value;
        return p + (v is num ? v.toDouble() : 0.0);
      });

  // ---------- Excel ----------
  Future<void> exportToExcel(String partyName, dynamic fromDate, dynamic toDate) => exportReportExcel(
        title: 'Outstanding Invoices',
        view: partyName,
        fileTitle: 'Outstanding Invoices $partyName',
        info: ['From $fromDate To $toDate', gridFilterText(this)],
        columns: columns
            .map((c) => (c == 'Inv Date' || c == 'Due Date')
                ? ReportCol(c, ReportColKind.date)
                : _days.contains(c)
                    ? ReportCol(c, ReportColKind.integer)
                    : summedColumns.contains(c)
                        ? ReportCol(c, ReportColKind.number, decimals: _decimals(c))
                        : ReportCol(c, ReportColKind.text, center: _center.contains(c)))
            .toList(),
        rows: visibleReportRows(this),
        summed: summedColumns.toSet(),
      );

  // ---------- PDF ----------
  Future<void> exportToPdf(BuildContext context, String partyName, dynamic fromDate, dynamic toDate) async {
    final shown = visibleReportRows(this);
    if (shown.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 20;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;
    final center = PdfStringFormat(alignment: PdfTextAlignment.center);

    g.drawString('.:: Outstanding Invoices ::. $partyName',
        PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 20), format: center);
    final filter = gridFilterText(this);
    g.drawString(
        'From $fromDate To $toDate   ${filter.isEmpty ? '' : '$filter   '}'
        'Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 9),
        bounds: Rect.fromLTWH(0, 20, width, 14),
        format: center);

    PdfStringFormat fmt(String col) => PdfStringFormat(
        alignment: alignOf(col) == Alignment.centerLeft
            ? PdfTextAlignment.left
            : alignOf(col) == Alignment.center
                ? PdfTextAlignment.center
                : PdfTextAlignment.right);

    final grid = PdfGrid();
    grid.columns.add(count: columns.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < columns.length; i++) {
      header.cells[i].value = columns[i].replaceFirst(RegExp(r'^Bal (Rs|\$) '), '');
      header.cells[i].style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
      header.cells[i].stringFormat = fmt(columns[i]);
    }
    for (final r in shown) {
      final byName = {for (final c in r.getCells()) c.columnName: c.value};
      final pr = grid.rows.add();
      for (int i = 0; i < columns.length; i++) {
        pr.cells[i].value = textOf(columns[i], byName[columns[i]]);
        pr.cells[i].stringFormat = fmt(columns[i]);
      }
    }
    final total = grid.rows.add();
    total.style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
    total.style.backgroundBrush = PdfBrushes.lightGray;
    for (int i = 0; i < columns.length; i++) {
      final col = columns[i];
      if (i == 0) {
        total.cells[i].value = 'Total (${shown.length})';
      } else if (summedColumns.contains(col)) {
        total.cells[i].value = Dec.numberFormat(_decimals(col)).format(_sum(shown, col));
        total.cells[i].stringFormat = fmt(col);
      } else {
        total.cells[i].value = '';
      }
    }
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 3, right: 3, top: 2, bottom: 2),
      font: PdfStandardFont(PdfFontFamily.helvetica, 9),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 40, width, page.getClientSize().height - 40));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(
      name: 'Outstanding Invoices $partyName',
      onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes),
    );
  }
}
