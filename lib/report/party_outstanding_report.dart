import 'dart:developer';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';

/// PARTY PAYABLE    = what we have to pay parties (Rough + Polish Purchase)
/// PARTY RECEIVABLE = what parties have to pay us (Polish Sale)
///
/// One row per invoice from the server (GET rough-entry/report/party-payable
/// and /party-receivable):
///   Invoice Amt  = party ledger amount of the invoice
///   Paid / Recd  = payments made against the invoice (Payment screen)
///   Balance      = Invoice Amt - Paid / Recd
///   Overdue Days = days after the due date while a balance is left
enum PartyOutstandingKind { payable, receivable }

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0);

class PartyOutstandingRow {
  final String type; // ROUGH / POLISH / SALE
  final int docId;
  final String invoiceNo;
  final DateTime? invoiceDate;
  final int partyCode;
  final String partyName;
  final int brokerCode;
  final String brokerName;
  final int pcs;
  final double wt;
  /// Net Rs Amount of the invoice (Polish Sale: NetRsAmount).
  final double netAmt;

  /// Brokerage % and Rs amount of the invoice (Polish Sale: BroPer / BroRsAmount).
  final double broPer;
  final double broAmt;
  final double invoiceAmt;
  final double paidAmt;
  final double balanceAmt;
  final int dueDays;
  final DateTime? dueDate;
  final int overdueDays;
  final String status; // PAID / PARTLY PAID / UNPAID / EXTRA PAID

  /// Party ledger total of the invoice (null = no ledger row).
  final double? ledgerAmt;

  /// Ledger total differs from the invoice (old duplicate ledger rows).
  final bool ledgerMismatch;

  PartyOutstandingRow({
    required this.type,
    required this.docId,
    required this.invoiceNo,
    required this.invoiceDate,
    required this.partyCode,
    required this.partyName,
    required this.brokerCode,
    required this.brokerName,
    required this.pcs,
    required this.wt,
    this.netAmt = 0,
    this.broPer = 0,
    this.broAmt = 0,
    required this.invoiceAmt,
    required this.paidAmt,
    required this.balanceAmt,
    required this.dueDays,
    required this.dueDate,
    required this.overdueDays,
    required this.status,
    this.ledgerAmt,
    this.ledgerMismatch = false,
  });

  /// still something to pay / receive (or paid too much)
  bool get isPending => status != 'PAID';

  /// The invoice has a brokerage (listed in the BROKER section).
  bool get hasBrokerage => broAmt.abs() > 0.0001 || broPer.abs() > 0.0001;

  String get typeLabel {
    if (type == 'ROUGH') return 'Rough Purchase';
    if (type == 'POLISH') return 'Polish Purchase';
    if (type == 'SALE') return 'Polish Sale';
    return type;
  }

  factory PartyOutstandingRow.fromJson(Map<String, dynamic> j) => PartyOutstandingRow(
        type: (j['Type'] ?? '').toString(),
        docId: _i(j['DocId']),
        invoiceNo: (j['InvoiceNo'] ?? '').toString(),
        invoiceDate: DateTime.tryParse((j['InvoiceDate'] ?? '').toString()),
        partyCode: _i(j['PartyCode']),
        partyName: (j['PartyName'] ?? '').toString(),
        brokerCode: _i(j['BrokerCode']),
        brokerName: (j['BrokerName'] ?? '').toString(),
        pcs: _i(j['Pcs']),
        wt: _d(j['Wt']),
        netAmt: _d(j['NetAmt']),
        broPer: _d(j['BroPer']),
        broAmt: _d(j['BroAmt']),
        invoiceAmt: _d(j['InvoiceAmt']),
        paidAmt: _d(j['PaidAmt']),
        balanceAmt: _d(j['BalanceAmt']),
        dueDays: _i(j['DueDays']),
        dueDate: DateTime.tryParse((j['DueDate'] ?? '').toString()),
        overdueDays: _i(j['OverdueDays']),
        status: (j['Status'] ?? '').toString(),
        ledgerAmt: j['LedgerAmt'] == null ? null : _d(j['LedgerAmt']),
        ledgerMismatch: j['LedgerMismatch'] == true,
      );
}

/// Loads the two reports for the selected company.
class PartyOutstandingApi {
  PartyOutstandingApi._();
  static final PartyOutstandingApi to = PartyOutstandingApi._();

  final RxBool isLoading = false.obs;

  /// Invoices of the selected company. [asOnDate]: balances as they were on
  /// that date (invoices and payments up to that date). Null on error.
  /// [purchaseType] (payable only): 'ROUGH' / 'POLISH' = only that purchase.
  Future<List<PartyOutstandingRow>?> fetch(PartyOutstandingKind kind,
      {DateTime? asOnDate, String? purchaseType}) async {
    final dc = Get.find<DefaultController>();
    final path = kind == PartyOutstandingKind.payable ? 'party-payable' : 'party-receivable';
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/$path',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          if (asOnDate != null) 'asOnDate': DateFormat('yyyy-MM-dd').format(asOnDate),
          if (purchaseType != null) 'type': purchaseType,
        },
      );
      final data = res.data is List ? res.data as List : const [];
      return data.whereType<Map>().map((e) => PartyOutstandingRow.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (e) {
      log('PartyOutstandingApi.load($kind) error: $e');
      String msg = 'Could not load the report.';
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

// Amounts and weights use the Company Master decimal settings (Dec).
final DateFormat _date = DateFormat('dd-MMM-yy');

String _fmtDate(DateTime? d) => d == null ? '' : _date.format(d);

/// A date cell: shows dd-MMM-yy (also in the column filter) but sorts by date.
class ReportDate implements Comparable<ReportDate> {
  final DateTime date;
  ReportDate(this.date);

  static ReportDate? of(DateTime? d) => d == null ? null : ReportDate(DateTime(d.year, d.month, d.day));

  @override
  int compareTo(ReportDate other) => date.compareTo(other.date);

  @override
  bool operator ==(Object other) => other is ReportDate && other.date == date;

  @override
  int get hashCode => date.hashCode;

  @override
  String toString() => _fmtDate(date);
}

/// Grid source for both reports, invoice wise or party wise.
class PartyOutstandingDataGridSource extends DataGridSource {
  final PartyOutstandingKind kind;

  /// Report name shown on the PDF.
  final String reportTitle;

  /// Balances as on a date (the screen's To Date) instead of today.
  final bool asOn;

  /// false = outstanding report: only invoices with a balance, no "All Invoices".
  final bool allowAllInvoices;

  /// Payable only: 'ROUGH' / 'POLISH' = only Rough / Polish Purchase (null = both).
  final String? purchaseType;

  /// Invoice wise in two sections, like the desktop report:
  ///   Outstanding: BROKER = one row per invoice with a brokerage
  ///                         (Invoice Amt / Balance = brokerage amount)
  ///   Outstanding: PARTY  = the invoices
  /// Each section has a header row with its count and totals; tap it to
  /// collapse / expand. Used by the Sale Outstanding reports.
  final bool brokerRows;

  PartyOutstandingDataGridSource(
    this.kind, {
    String? title,
    this.asOn = false,
    this.allowAllInvoices = true,
    this.purchaseType,
    this.brokerRows = false,
  }) : reportTitle = title ?? (kind == PartyOutstandingKind.payable ? 'Party Payable' : 'Party Receivable') {
    refresh();
  }

  /// Invoices loaded from the server for this report.
  List<PartyOutstandingRow> data = [];

  /// Date the As On Date data was loaded for.
  DateTime? loadedAsOn;

  bool get hasData => data.isNotEmpty;

  void setData(List<PartyOutstandingRow> rows, {DateTime? asOnDate}) {
    data = rows;
    loadedAsOn = asOnDate;
    refresh();
  }

  // filters (set from the report screen)
  DateTime? fromDate;
  DateTime? toDate;
  List<int>? selectedParties;
  List<int>? selectedBrokers;
  bool pendingOnly = true;
  bool partyWise = false;

  bool get isPayable => kind == PartyOutstandingKind.payable;

  /// "Type" column (Rough / Polish) only when both purchases are in the report.
  bool get showType => isPayable && purchaseType == null;
  String get title => reportTitle;
  String get paidLabel => isPayable ? 'Paid Amt' : 'Received Amt';

  /// "Net Amt" column (Net Rs Amount of the invoice) on the sale reports.
  bool get showNet => !isPayable;

  /// BROKER / PARTY sections and the "Bro %" column (invoice wise only).
  bool get showBrokerage => brokerRows && !partyWise;

  static const String brokerGroup = 'BROKER';
  static const String partyGroup = 'PARTY';
  static const String brokerageStatus = 'BROKERAGE';

  /// section header row -> its section
  final Map<DataGridRow, String> _headerOf = {};
  /// detail row of the BROKER section
  final Set<DataGridRow> _brokerDetail = {};
  /// collapsed sections
  final Set<String> _collapsed = {};
  /// all rows of each section, also while it is collapsed
  final Map<String, List<DataGridRow>> _sectionRows = {};

  bool isHeaderRow(DataGridRow row) => _headerOf.containsKey(row);
  bool isBrokerRow(DataGridRow row) => _brokerDetail.contains(row);
  /// a BROKER or PARTY row (not a section header): what the totals count
  bool isDetailRow(DataGridRow row) => !isHeaderRow(row);

  /// Rows of both sections, collapsed or not (section headers are not counted).
  int get recordCount =>
      _headerOf.isEmpty ? _rows.length : _sectionRows.values.fold(0, (p, l) => p + l.length);

  /// Rows that the totals add up: the shown BROKER / PARTY rows plus every
  /// row of a collapsed section (the total does not change on collapse).
  /// With a column filter only the rows found are added up.
  List<DataGridRow> _totalRows(List<DataGridRow> shown) => [
        ...shown.where(isDetailRow),
        if (filterConditions.isEmpty)
          for (final g in _collapsed) ...?_sectionRows[g],
      ];

  /// Rows for PDF / Excel: as shown, with collapsed sections written out in full.
  List<DataGridRow> get exportRows {
    final out = <DataGridRow>[];
    for (final r in visibleReportRows(this)) {
      out.add(r);
      final g = _headerOf[r];
      if (g != null && filterConditions.isEmpty && _collapsed.contains(g)) out.addAll(_sectionRows[g] ?? const []);
    }
    return out;
  }

  /// Tap on a section header: collapse / expand that section.
  void toggleSection(DataGridRow row) {
    final g = _headerOf[row];
    if (g == null) return;
    if (!_collapsed.remove(g)) _collapsed.add(g);
    refresh();
  }

  List<DataGridRow> _rows = [];
  List<PartyOutstandingRow> _filtered = [];

  @override
  List<DataGridRow> get rows => _rows;

  /// Shown invoices whose party ledger does not match the invoice amount.
  List<PartyOutstandingRow> get ledgerMismatches => _filtered.where((r) => r.ledgerMismatch).toList();

  /// Invoice rows after the filters (used for the record count / PDF).
  List<PartyOutstandingRow> get filteredInvoices => _filtered;

  void setFromDate(DateTime? d) {
    fromDate = d;
    refresh();
  }

  void setToDate(DateTime? d) {
    toDate = d;
    refresh();
  }

  void setSelectedParties(List<int>? v) {
    selectedParties = v;
    refresh();
  }

  void setSelectedBrokers(List<int>? v) {
    selectedBrokers = v;
    refresh();
  }

  void setPendingOnly(bool v) {
    pendingOnly = v;
    refresh();
  }

  void setPartyWise(bool v) {
    partyWise = v;
    refresh();
  }

  void clearFilter() {
    fromDate = null;
    toDate = null;
    selectedParties = null;
    selectedBrokers = null;
    refresh();
  }

  bool _inFilter(PartyOutstandingRow r) {
    if ((pendingOnly || !allowAllInvoices) && !r.isPending) return false;
    final d = r.invoiceDate;
    // As On Date: the date is applied on the server, not as a range here
    if (!asOn && fromDate != null) {
      final start = DateTime(fromDate!.year, fromDate!.month, fromDate!.day);
      if (d == null || d.isBefore(start)) return false;
    }
    if (!asOn && toDate != null) {
      final end = DateTime(toDate!.year, toDate!.month, toDate!.day, 23, 59, 59);
      if (d == null || d.isAfter(end)) return false;
    }
    if (selectedParties != null && selectedParties!.isNotEmpty && !selectedParties!.contains(r.partyCode)) {
      return false;
    }
    if (selectedBrokers != null && selectedBrokers!.isNotEmpty && !selectedBrokers!.contains(r.brokerCode)) {
      return false;
    }
    return true;
  }

  void refresh() {
    _filtered = data.where(_inFilter).toList();
    _headerOf.clear();
    _brokerDetail.clear();
    _sectionRows.clear();
    _rows = partyWise ? _partyRows(_filtered) : _invoiceRows(_filtered);
    // a grid column filter on a column this view does not have would break the grid
    dropStaleGridFilters(this, partyWise ? partyColumns : invoiceColumns);
    notifyListeners();
  }

  // ---------- Excel ----------
  String get viewName => partyWise ? 'Party Wise' : 'Invoice Wise';

  /// Report date range / As On date and Pending only, for the PDF / Excel heading.
  String get rangeText {
    final parts = <String>[];
    if (asOn) {
      parts.add('As On Date: ${_fmtDate(loadedAsOn ?? DateTime.now())}');
    } else if (fromDate != null || toDate != null) {
      parts.add('Invoice Date: ${fromDate != null ? _fmtDate(fromDate) : '...'} to ${toDate != null ? _fmtDate(toDate) : '...'}');
    }
    parts.add((pendingOnly || !allowAllInvoices) ? 'Pending only' : 'All invoices');
    return parts.join('   ');
  }

  List<ReportCol> get exportColumns => (partyWise ? partyColumns : invoiceColumns).map((c) {
        if (c == 'Inv Date' || c == 'Due Date') return ReportCol(c, ReportColKind.date);
        if (c == 'Bro %') return ReportCol(c, ReportColKind.number, decimals: 2);
        if (c == 'Overdue Days' || c == 'Max Overdue Days' || c == 'Invoices') {
          return ReportCol(c, ReportColKind.integer, center: c == 'Invoices');
        }
        if (_left.contains(c) || c == 'Status') return ReportCol(c, ReportColKind.text, center: c == 'Status');
        return ReportCol(c, ReportColKind.number, decimals: c == 'Wt' ? Dec.weight : Dec.forLabel(c));
      }).toList();

  Future<void> exportToExcel({List<String> info = const []}) => exportReportExcel(
        title: reportTitle,
        view: viewName,
        info: [rangeText, ...info, gridFilterText(this)],
        columns: exportColumns,
        rows: exportRows,
        summed: summedColumns.toSet(),
        totalCount: exportRows.where(isDetailRow).length,
        // section headers are shown but not added into the totals
        inTotal: isDetailRow,
        boldRow: isHeaderRow,
      );

  // ---------- invoice wise ----------
  List<String> get invoiceColumns => [
        if (showType) 'Type',
        'Invoice No',
        'Inv Date',
        'Party',
        'Broker',
        if (showBrokerage) 'Bro %',
        'Wt',
        if (showNet) 'Net Amt',
        'Invoice Amt',
        paidLabel,
        'Balance',
        'Due Date',
        'Overdue Days',
        'Status',
      ];

  DataGridRow _invoiceRow(PartyOutstandingRow r) => DataGridRow(cells: [
        if (showType) DataGridCell<String>(columnName: 'Type', value: r.type == 'ROUGH' ? 'Rough' : 'Polish'),
        DataGridCell<String>(columnName: 'Invoice No', value: r.invoiceNo),
        DataGridCell<ReportDate?>(columnName: 'Inv Date', value: ReportDate.of(r.invoiceDate)),
        DataGridCell<String>(columnName: 'Party', value: r.partyName),
        DataGridCell<String>(columnName: 'Broker', value: r.brokerName),
        if (showBrokerage) const DataGridCell<double?>(columnName: 'Bro %', value: null),
        DataGridCell<double>(columnName: 'Wt', value: r.wt),
        if (showNet) DataGridCell<double>(columnName: 'Net Amt', value: r.netAmt),
        DataGridCell<double>(columnName: 'Invoice Amt', value: r.invoiceAmt),
        DataGridCell<double>(columnName: paidLabel, value: r.paidAmt),
        DataGridCell<double>(columnName: 'Balance', value: r.balanceAmt),
        DataGridCell<ReportDate?>(columnName: 'Due Date', value: ReportDate.of(r.dueDate)),
        DataGridCell<int>(columnName: 'Overdue Days', value: r.overdueDays),
        DataGridCell<String>(columnName: 'Status', value: r.status),
      ]);

  /// BROKER section row of an invoice (like the desktop report): Invoice Amt
  /// = the invoice amount, Balance = the brokerage amount still outstanding.
  DataGridRow _brokerRow(PartyOutstandingRow r) => DataGridRow(cells: [
        if (showType) DataGridCell<String>(columnName: 'Type', value: r.type == 'ROUGH' ? 'Rough' : 'Polish'),
        DataGridCell<String>(columnName: 'Invoice No', value: r.invoiceNo),
        DataGridCell<ReportDate?>(columnName: 'Inv Date', value: ReportDate.of(r.invoiceDate)),
        DataGridCell<String>(columnName: 'Party', value: r.partyName),
        DataGridCell<String>(columnName: 'Broker', value: r.brokerName),
        DataGridCell<double?>(columnName: 'Bro %', value: r.broPer),
        DataGridCell<double>(columnName: 'Wt', value: r.wt),
        if (showNet) DataGridCell<double>(columnName: 'Net Amt', value: r.netAmt),
        DataGridCell<double>(columnName: 'Invoice Amt', value: r.invoiceAmt),
        DataGridCell<double?>(columnName: paidLabel, value: null),
        DataGridCell<double>(columnName: 'Balance', value: r.broAmt),
        DataGridCell<ReportDate?>(columnName: 'Due Date', value: ReportDate.of(r.dueDate)),
        const DataGridCell<int?>(columnName: 'Overdue Days', value: null),
        const DataGridCell<String>(columnName: 'Status', value: brokerageStatus),
      ]);

  /// Section header: "Outstanding: BROKER", its count and totals.
  DataGridRow _headerRow(String group, List<DataGridRow> details) {
    double sum(String col) => details.fold(0.0, (p, row) {
          final v = row.getCells().firstWhere((c) => c.columnName == col).value;
          return v is num ? p + v.toDouble() : p;
        });
    final open = !_collapsed.contains(group);
    final n = details.length;
    final what = group == brokerGroup ? 'Brokerage' : 'Invoice';
    return DataGridRow(cells: [
      if (showType) const DataGridCell<String>(columnName: 'Type', value: ''),
      DataGridCell<String>(columnName: 'Invoice No', value: '${open ? '▾' : '▸'} $group'),
      const DataGridCell<ReportDate?>(columnName: 'Inv Date', value: null),
      DataGridCell<String>(columnName: 'Party', value: '$n $what${n == 1 ? '' : 's'}'),
      const DataGridCell<String>(columnName: 'Broker', value: ''),
      const DataGridCell<double?>(columnName: 'Bro %', value: null),
      DataGridCell<double>(columnName: 'Wt', value: sum('Wt')),
      if (showNet) DataGridCell<double>(columnName: 'Net Amt', value: sum('Net Amt')),
      DataGridCell<double>(columnName: 'Invoice Amt', value: sum('Invoice Amt')),
      DataGridCell<double>(columnName: paidLabel, value: sum(paidLabel)),
      DataGridCell<double>(columnName: 'Balance', value: sum('Balance')),
      const DataGridCell<ReportDate?>(columnName: 'Due Date', value: null),
      const DataGridCell<int?>(columnName: 'Overdue Days', value: null),
      const DataGridCell<String>(columnName: 'Status', value: ''),
    ]);
  }

  List<DataGridRow> _invoiceRows(List<PartyOutstandingRow> list) {
    if (!showBrokerage) return list.map(_invoiceRow).toList();
    final brokers = list.where((r) => r.hasBrokerage).map(_brokerRow).toList();
    final parties = list.map(_invoiceRow).toList();
    _brokerDetail.addAll(brokers);
    final out = <DataGridRow>[];
    for (final (group, details) in [(brokerGroup, brokers), (partyGroup, parties)]) {
      if (details.isEmpty) continue;
      final head = _headerRow(group, details);
      _headerOf[head] = group;
      _sectionRows[group] = details;
      out.add(head);
      if (!_collapsed.contains(group)) out.addAll(details);
    }
    return out;
  }

  int _sectionOf(DataGridRow row) {
    final g = _headerOf[row];
    if (g != null) return g == brokerGroup ? 0 : 1;
    return isBrokerRow(row) ? 0 : 1;
  }

  /// Sorting stays inside each section: BROKER first, then PARTY, each
  /// header on top of its rows.
  @override
  int compare(DataGridRow? a, DataGridRow? b, SortColumnDetails sortColumn) {
    if (_headerOf.isEmpty || a == null || b == null) return super.compare(a, b, sortColumn);
    final sa = _sectionOf(a), sb = _sectionOf(b);
    if (sa != sb) return sa.compareTo(sb);
    final ha = isHeaderRow(a), hb = isHeaderRow(b);
    if (ha || hb) return ha == hb ? 0 : (ha ? -1 : 1);
    return super.compare(a, b, sortColumn);
  }

  /// Totals row = BROKER + PARTY rows (each section's own totals are in its
  /// header row), like the desktop report.
  @override
  String calculateSummaryValue(
      GridTableSummaryRow summaryRow, GridSummaryColumn? summaryColumn, RowColumnIndex rowColumnIndex) {
    if (_headerOf.isEmpty || summaryColumn == null) {
      return super.calculateSummaryValue(summaryRow, summaryColumn, rowColumnIndex);
    }
    final rows = _totalRows(effectiveRows);
    if (summaryColumn.name == 'count') return rows.length.toString();
    double s = 0;
    for (final row in rows) {
      final v = row.getCells().firstWhere((c) => c.columnName == summaryColumn.columnName,
          orElse: () => const DataGridCell<Object?>(columnName: '', value: null)).value;
      if (v is num) s += v.toDouble();
    }
    return s.toString();
  }

  // ---------- party wise ----------
  List<String> get partyColumns => [
        'Party',
        'Invoices',
        'Wt',
        if (showNet) 'Net Amt',
        'Invoice Amt',
        paidLabel,
        'Balance',
        'Overdue Amt',
        'Max Overdue Days',
      ];

  List<DataGridRow> _partyRows(List<PartyOutstandingRow> list) {
    final groups = <int, List<PartyOutstandingRow>>{};
    for (final r in list) {
      groups.putIfAbsent(r.partyCode, () => []).add(r);
    }
    final rows = groups.values.map((g) {
      double sum(double Function(PartyOutstandingRow) f) => g.fold(0.0, (p, r) => p + f(r));
      final overdue = g.where((r) => r.overdueDays > 0);
      return _PartyTotal(
        party: g.first.partyName.isEmpty ? 'Party #${g.first.partyCode}' : g.first.partyName,
        count: g.length,
        wt: sum((r) => r.wt),
        net: sum((r) => r.netAmt),
        inv: sum((r) => r.invoiceAmt),
        paid: sum((r) => r.paidAmt),
        bal: sum((r) => r.balanceAmt),
        overdueAmt: overdue.fold(0.0, (p, r) => p + r.balanceAmt),
        maxOverdue: overdue.fold(0, (p, r) => r.overdueDays > p ? r.overdueDays : p),
      );
    }).toList()
      ..sort((a, b) => b.bal.compareTo(a.bal)); // biggest balance first

    return rows
        .map((p) => DataGridRow(cells: [
              DataGridCell<String>(columnName: 'Party', value: p.party),
              DataGridCell<int>(columnName: 'Invoices', value: p.count),
              DataGridCell<double>(columnName: 'Wt', value: p.wt),
              if (showNet) DataGridCell<double>(columnName: 'Net Amt', value: p.net),
              DataGridCell<double>(columnName: 'Invoice Amt', value: p.inv),
              DataGridCell<double>(columnName: paidLabel, value: p.paid),
              DataGridCell<double>(columnName: 'Balance', value: p.bal),
              DataGridCell<double>(columnName: 'Overdue Amt', value: p.overdueAmt),
              DataGridCell<int>(columnName: 'Max Overdue Days', value: p.maxOverdue),
            ]))
        .toList();
  }

  // ---------- display ----------
  static const _left = {'Type', 'Invoice No', 'Party', 'Broker'};
  static const _center = {'Inv Date', 'Due Date', 'Status', 'Invoices'};

  static Alignment alignOf(String col) => _left.contains(col)
      ? Alignment.centerLeft
      : _center.contains(col)
          ? Alignment.center
          : Alignment.centerRight;

  String textOf(String col, dynamic v) {
    if (v == null) return '';
    if (v is DateTime) return _fmtDate(v);
    if (v is ReportDate) return v.toString();
    // whole numbers first: on the web an int is also a double
    if (col == 'Overdue Days' || col == 'Max Overdue Days' || col == 'Invoices') {
      final n = (v as num).toInt();
      return n == 0 && col != 'Invoices' ? '-' : '$n';
    }
    if (col == 'Wt') return Dec.numberFormat(Dec.weight).format(v);
    if (col == 'Bro %') return '${(v as num).toStringAsFixed(2)}%';
    if (v is num) return Dec.numberFormat(Dec.forLabel(col)).format(v);
    return v.toString();
  }

  Color _statusColor(String s) {
    if (s == 'PAID') return const Color(0xFF16A34A);
    if (s == 'PARTLY PAID') return const Color(0xFFD97706);
    if (s == 'EXTRA PAID') return const Color(0xFF7C3AED);
    if (s == brokerageStatus) return const Color(0xFF2563EB);
    return const Color(0xFFDC2626); // UNPAID
  }

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    final bool head = isHeaderRow(row);
    return DataGridRowAdapter(
      color: head ? const Color(0xFFE2E8F0) : (i.isEven ? AppColors.tableRowAlt : AppColors.surface),
      cells: row.getCells().map<Widget>((c) {
        final col = c.columnName;
        final text = textOf(col, c.value);
        Widget child;
        if (head) {
          // section header ("▾ BROKER", count, totals), bold
          child = Text(
            text,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          );
        } else if (col == 'Status' && text.isEmpty) {
          child = const SizedBox.shrink();
        } else if (col == 'Status') {
          final color = _statusColor(text);
          child = Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          );
        } else {
          final bool overdue = (col == 'Overdue Days' || col == 'Max Overdue Days' || col == 'Overdue Amt') &&
              c.value is num &&
              (c.value as num) > 0;
          final bool balance = col == 'Balance';
          child = Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: balance || overdue ? FontWeight.bold : FontWeight.normal,
              color: overdue ? const Color(0xFFDC2626) : AppColors.textPrimary,
            ),
          );
        }
        return Container(
          alignment: alignOf(col),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: child,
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
        text = '${v.toInt()} ${partyWise ? 'Parties' : (_headerOf.isNotEmpty ? 'Entries' : 'Invoices')}';
      } else if (summaryColumn.name == 'Invoices') {
        text = v.toInt().toString();
      } else if (summaryColumn.name == 'Wt') {
        text = Dec.numberFormat(Dec.weight).format(v);
      } else {
        text = Dec.numberFormat(Dec.forLabel(summaryColumn.name)).format(v);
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

  /// Totals shown in the summary row (column -> sum).
  List<String> get summedColumns => partyWise
      ? ['Invoices', 'Wt', if (showNet) 'Net Amt', 'Invoice Amt', paidLabel, 'Balance', 'Overdue Amt']
      : ['Wt', if (showNet) 'Net Amt', 'Invoice Amt', paidLabel, 'Balance'];

  // section headers are not counted in the totals
  bool _inTotal(DataGridRow r) => isDetailRow(r);

  // ---------- PDF ----------
  Future<void> exportToPdf() async {
    final shown = exportRows;
    if (shown.isEmpty) {
      infoDialog(messageText: 'No data available to print.');
      return;
    }
    final columns = partyWise ? partyColumns : invoiceColumns;
    final document = PdfDocument();
    document.pageSettings.orientation = PdfPageOrientation.landscape;
    document.pageSettings.margins.all = 20;
    final page = document.pages.add();
    final g = page.graphics;
    final width = page.getClientSize().width;

    final titleFont = PdfStandardFont(PdfFontFamily.helvetica, 14, style: PdfFontStyle.bold);
    final subFont = PdfStandardFont(PdfFontFamily.helvetica, 9);
    final heading = '.:: $title (${partyWise ? 'Party Wise' : 'Invoice Wise'}) ::.';
    g.drawString(heading, titleFont,
        bounds: Rect.fromLTWH(0, 0, width, 20), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    final String range;
    if (asOn) {
      range = 'As On Date: ${_fmtDate(loadedAsOn ?? DateTime.now())}   ';
    } else if (fromDate != null || toDate != null) {
      range = 'Invoice Date: ${fromDate != null ? _fmtDate(fromDate) : '...'} to ${toDate != null ? _fmtDate(toDate) : '...'}   ';
    } else {
      range = '';
    }
    final showing = (pendingOnly || !allowAllInvoices) ? 'Pending only' : 'All invoices';
    final sub = '$range$showing   Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}';
    g.drawString(sub, subFont,
        bounds: Rect.fromLTWH(0, 20, width, 14), format: PdfStringFormat(alignment: PdfTextAlignment.center));

    final grid = PdfGrid();
    grid.columns.add(count: columns.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < columns.length; i++) {
      header.cells[i].value = columns[i];
      header.cells[i].style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
    }
    PdfStringFormat fmt(String col) => PdfStringFormat(
        alignment: alignOf(col) == Alignment.centerLeft
            ? PdfTextAlignment.left
            : alignOf(col) == Alignment.center
                ? PdfTextAlignment.center
                : PdfTextAlignment.right);
    for (final r in shown) {
      final pr = grid.rows.add();
      if (isHeaderRow(r)) {
        pr.style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
        pr.style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
      }
      final cells = r.getCells();
      for (int i = 0; i < cells.length; i++) {
        pr.cells[i].value = textOf(cells[i].columnName, cells[i].value);
        pr.cells[i].stringFormat = fmt(cells[i].columnName);
      }
    }
    // totals
    final total = grid.rows.add();
    total.style.font = PdfStandardFont(PdfFontFamily.helvetica, 9, style: PdfFontStyle.bold);
    total.style.backgroundBrush = PdfBrushes.lightGray;
    for (int i = 0; i < columns.length; i++) {
      final col = columns[i];
      if (i == 0) {
        total.cells[i].value = 'Total (${shown.where(_inTotal).length})';
      } else if (summedColumns.contains(col)) {
        double s = 0;
        for (final r in shown.where(_inTotal)) {
          final v = r.getCells()[i].value;
          if (v is num) s += v.toDouble();
        }
        total.cells[i].value = col == 'Invoices' ? s.toInt().toString() : textOf(col, s);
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
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}

class _PartyTotal {
  final String party;
  final int count;
  final double wt;
  final double net;
  final double inv;
  final double paid;
  final double bal;
  final double overdueAmt;
  final int maxOverdue;

  _PartyTotal({
    required this.party,
    required this.count,
    required this.wt,
    this.net = 0,
    required this.inv,
    required this.paid,
    required this.bal,
    required this.overdueAmt,
    required this.maxOverdue,
  });
}
