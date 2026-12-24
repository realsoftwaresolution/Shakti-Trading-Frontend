import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;
import 'package:universal_html/html.dart' as html;

/// What a report column holds, for the Excel export.
enum ReportColKind { text, date, integer, number }

/// One column of a report as it is exported.
class ReportCol {
  /// Column title = the grid column name.
  final String label;
  final ReportColKind kind;

  /// Decimal places of a number column (Company Master decimals).
  final int decimals;

  /// Right / centre aligned text (dates, status) in the sheet.
  final bool center;

  const ReportCol(this.label, this.kind, {this.decimals = 0, this.center = false});
}

/// Rows the grid shows right now: the report's own filters, then the grid's
/// column filters and sorting. Print PDF and Export Excel use these, so they
/// match the screen.
List<DataGridRow> visibleReportRows(DataGridSource source) {
  if (source.filterConditions.isEmpty && source.sortedColumns.isEmpty) return source.rows;
  return source.effectiveRows;
}

/// Grid column filters / sorting of [source] that do not fit [columns] any
/// more (the view changed) are removed. SfDataGrid throws for a filter on a
/// column it does not have, so call this before the new rows are shown.
void dropStaleGridFilters(DataGridSource source, Iterable<String> columns) {
  final names = columns.toSet();
  for (final c in source.filterConditions.keys.toList()) {
    if (!names.contains(c)) source.clearFilters(columnName: c);
  }
  source.sortedColumns.removeWhere((s) => !names.contains(s.name));
}

/// Short text of the grid column filters, for the export heading.
String gridFilterText(DataGridSource source) {
  final cols = source.filterConditions.keys.toList();
  if (cols.isEmpty) return '';
  return 'Column filter: ${cols.join(', ')}';
}

/// Writes [rows] to an .xlsx and downloads it ('<title> yyyy-MM-dd.xlsx').
///
/// Sheet: title (report + view), [info] lines (filters used), the column
/// titles, one line per row and a Total line with the sums of [summed].
/// Numbers stay numbers in Excel, shown with each column's decimals.
Future<void> exportReportExcel({
  required String title,
  String view = '',
  List<String> info = const [],
  required List<ReportCol> columns,
  required List<DataGridRow> rows,
  Set<String> summed = const {},
  String? fileTitle,
  int? totalCount,
  bool Function(DataGridRow row)? inTotal,
  bool Function(DataGridRow row)? boldRow,
}) async {
  if (rows.isEmpty) {
    infoDialog(messageText: 'No data available to export.');
    return;
  }
  final workbook = xlsio.Workbook();
  try {
    final sheet = workbook.worksheets[0];
    sheet.name = _sheetName(title);
    final n = columns.length;
    int r = 1;

    // ---- heading ----
    final head = sheet.getRangeByIndex(r, 1, r, n < 1 ? 1 : n);
    head.merge();
    head.setText(view.isEmpty ? title : '$title ($view)');
    head.cellStyle.bold = true;
    head.cellStyle.fontSize = 13;
    head.cellStyle.hAlign = xlsio.HAlignType.center;
    r++;
    final lines = [
      ...info.where((l) => l.trim().isNotEmpty),
      'Printed: ${DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now())}',
    ];
    for (final l in lines) {
      final range = sheet.getRangeByIndex(r, 1, r, n < 1 ? 1 : n);
      range.merge();
      range.setText(l);
      range.cellStyle.fontSize = 9;
      range.cellStyle.hAlign = xlsio.HAlignType.center;
      r++;
    }
    r++;

    // ---- column titles ----
    final headerRow = r;
    for (int c = 0; c < n; c++) {
      final cell = sheet.getRangeByIndex(r, c + 1);
      cell.setText(columns[c].label);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#E2E8F0';
      cell.cellStyle.hAlign = _align(columns[c]);
      cell.cellStyle.borders.all.lineStyle = xlsio.LineStyle.thin;
    }
    r++;

    // ---- rows ----
    final sums = List<double>.filled(n, 0);
    for (final row in rows) {
      final byName = {for (final cell in row.getCells()) cell.columnName: cell.value};
      for (int c = 0; c < n; c++) {
        final col = columns[c];
        final v = byName[col.label];
        final cell = sheet.getRangeByIndex(r, c + 1);
        _write(cell, col, v);
        if (boldRow != null && boldRow(row)) {
          cell.cellStyle.bold = true;
          cell.cellStyle.backColor = '#E2E8F0';
        }
        if (summed.contains(col.label) && v is num && (inTotal == null || inTotal(row))) sums[c] += v.toDouble();
      }
      r++;
    }

    // ---- total ----
    final first = sheet.getRangeByIndex(r, 1);
    first.setText('Total (${totalCount ?? rows.length})');
    for (int c = 0; c < n; c++) {
      final col = columns[c];
      final cell = sheet.getRangeByIndex(r, c + 1);
      if (c > 0 && summed.contains(col.label)) {
        cell.setNumber(sums[c]);
        cell.numberFormat = _numberFormat(col.kind == ReportColKind.integer ? 0 : col.decimals);
        cell.cellStyle.hAlign = xlsio.HAlignType.right;
      }
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#F1F5F9';
      cell.cellStyle.borders.top.lineStyle = xlsio.LineStyle.thin;
    }

    for (int c = 1; c <= n; c++) {
      sheet.autoFitColumn(c);
    }
    sheet.getRangeByIndex(headerRow + 1, 1).freezePanes();

    final bytes = workbook.saveAsStream();
    final name = '${_safeFileName(fileTitle ?? title)} ${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';
    await _download(bytes, name);
  } catch (e) {
    errorDialog(messageText: 'Could not create the Excel file: $e');
  } finally {
    workbook.dispose();
  }
}

/// One group of a grouped export: a heading line, its rows and a Total line.
class ReportExportGroup {
  final String label;
  final List<DataGridRow> rows;
  const ReportExportGroup(this.label, this.rows);
}

/// Like [exportReportExcel], with the rows under a heading per group, a Total
/// line after each group and a Grand Total at the end.
/// [averages]: rate column -> [amount column, weight column]; its Total is
/// amount / weight (average rate) instead of empty.
Future<void> exportGroupedReportExcel({
  required String title,
  String view = '',
  List<String> info = const [],
  required List<ReportCol> columns,
  required List<ReportExportGroup> groups,
  Set<String> summed = const {},
  Map<String, List<String>> averages = const {},
  String? fileTitle,
}) async {
  if (groups.isEmpty) {
    infoDialog(messageText: 'No data available to export.');
    return;
  }
  final workbook = xlsio.Workbook();
  try {
    final sheet = workbook.worksheets[0];
    sheet.name = _sheetName(title);
    final n = columns.length < 1 ? 1 : columns.length;
    final index = {for (int c = 0; c < columns.length; c++) columns[c].label: c};
    int r = 1;

    final head = sheet.getRangeByIndex(r, 1, r, n);
    head.merge();
    head.setText(view.isEmpty ? title : '$title ($view)');
    head.cellStyle.bold = true;
    head.cellStyle.fontSize = 13;
    head.cellStyle.hAlign = xlsio.HAlignType.center;
    r++;
    for (final l in [
      ...info.where((l) => l.trim().isNotEmpty),
      'Printed: ${DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now())}',
    ]) {
      final range = sheet.getRangeByIndex(r, 1, r, n);
      range.merge();
      range.setText(l);
      range.cellStyle.fontSize = 9;
      range.cellStyle.hAlign = xlsio.HAlignType.center;
      r++;
    }
    r++;

    final headerRow = r;
    for (int c = 0; c < columns.length; c++) {
      final cell = sheet.getRangeByIndex(r, c + 1);
      cell.setText(columns[c].label);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#E2E8F0';
      cell.cellStyle.hAlign = _align(columns[c]);
      cell.cellStyle.borders.all.lineStyle = xlsio.LineStyle.thin;
    }
    r++;

    // first number column: the Total text is written in the columns before it
    final firstNumber = columns.indexWhere((c) => c.kind == ReportColKind.number || c.kind == ReportColKind.integer);

    void totalLine(String label, List<double> sums, String color) {
      final first = sheet.getRangeByIndex(r, 1);
      first.setText(label);
      for (int c = 0; c < columns.length; c++) {
        final col = columns[c];
        final cell = sheet.getRangeByIndex(r, c + 1);
        double? v;
        if (summed.contains(col.label)) {
          v = sums[c];
        } else if (averages.containsKey(col.label)) {
          final a = index[averages[col.label]![0]], w = index[averages[col.label]![1]];
          if (a != null && w != null) v = sums[w].abs() > 0.0000001 ? sums[a] / sums[w] : 0.0;
        }
        if (v != null && (firstNumber < 0 || c >= firstNumber)) {
          cell.setNumber(v);
          cell.numberFormat = _numberFormat(col.kind == ReportColKind.integer ? 0 : col.decimals);
          cell.cellStyle.hAlign = xlsio.HAlignType.right;
        }
        cell.cellStyle.bold = true;
        cell.cellStyle.backColor = color;
        cell.cellStyle.borders.top.lineStyle = xlsio.LineStyle.thin;
      }
      r++;
    }

    final grand = List<double>.filled(columns.length, 0);
    int lines = 0;
    for (final g in groups) {
      final range = sheet.getRangeByIndex(r, 1, r, n);
      range.merge();
      range.setText(g.label);
      range.cellStyle.bold = true;
      range.cellStyle.backColor = '#DBEAFE';
      r++;
      final sums = List<double>.filled(columns.length, 0);
      for (final row in g.rows) {
        final byName = {for (final cell in row.getCells()) cell.columnName: cell.value};
        for (int c = 0; c < columns.length; c++) {
          final col = columns[c];
          final v = byName[col.label];
          _write(sheet.getRangeByIndex(r, c + 1), col, v);
          if (v is num) {
            sums[c] += v.toDouble();
            grand[c] += v.toDouble();
          }
        }
        r++;
        lines++;
      }
      totalLine('Total (${g.rows.length})', sums, '#F1F5F9');
    }
    totalLine('Grand Total (${groups.length} groups, $lines lines)', grand, '#CBD5E1');

    for (int c = 1; c <= n; c++) {
      sheet.autoFitColumn(c);
    }
    sheet.getRangeByIndex(headerRow + 1, 1).freezePanes();

    final bytes = workbook.saveAsStream();
    final name = '${_safeFileName(fileTitle ?? title)} ${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx';
    await _download(bytes, name);
  } catch (e) {
    errorDialog(messageText: 'Could not create the Excel file: $e');
  } finally {
    workbook.dispose();
  }
}

void _write(xlsio.Range cell, ReportCol col, dynamic v) {
  if (v == null) return;
  switch (col.kind) {
    case ReportColKind.number:
    case ReportColKind.integer:
      if (v is num) {
        cell.setNumber(v.toDouble());
        cell.numberFormat = _numberFormat(col.kind == ReportColKind.integer ? 0 : col.decimals);
        cell.cellStyle.hAlign = xlsio.HAlignType.right;
        return;
      }
      break;
    case ReportColKind.date:
      final DateTime? d = v is DateTime ? v : (v is ReportDate ? v.date : null);
      if (d != null) {
        cell.setDateTime(d);
        cell.numberFormat = 'dd-mm-yyyy';
        cell.cellStyle.hAlign = xlsio.HAlignType.center;
        return;
      }
      break;
    case ReportColKind.text:
      break;
  }
  cell.setText(v.toString());
  cell.cellStyle.hAlign = _align(col);
}

xlsio.HAlignType _align(ReportCol c) {
  if (c.center || c.kind == ReportColKind.date) return xlsio.HAlignType.center;
  if (c.kind == ReportColKind.text) return xlsio.HAlignType.left;
  return xlsio.HAlignType.right;
}

String _numberFormat(int decimals) => decimals > 0 ? '#,##0.${'0' * decimals}' : '#,##0';

String _safeFileName(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-').trim();

String _sheetName(String s) {
  final t = s.replaceAll(RegExp(r'[\\/:*?\[\]]'), ' ').trim();
  if (t.isEmpty) return 'Report';
  return t.length > 31 ? t.substring(0, 31) : t;
}

Future<void> _download(List<int> bytes, String name) async {
  if (kIsWeb) {
    final blob = html.Blob(
        [Uint8List.fromList(bytes)], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final a = html.AnchorElement(href: url)..setAttribute('download', name);
    html.document.body?.append(a);
    a.click();
    a.remove();
    html.Url.revokeObjectUrl(url);
  } else {
    Directory? dir;
    try {
      dir = await getDownloadsDirectory();
    } catch (_) {}
    dir ??= await getApplicationDocumentsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    infoDialog(messageText: 'Excel saved: ${file.path}');
  }
}
