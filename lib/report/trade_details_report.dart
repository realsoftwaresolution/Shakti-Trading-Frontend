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
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart';
import 'package:real_web_rough_entry_system/report/report_export.dart';
import 'package:real_web_rough_entry_system/services/api_service.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';

/// PURCHASE DETAILS (Rough + Polish Purchase) and SALES DETAILS (Polish Sale).
/// Data from GET rough-entry/report/purchase-details and /sales-details:
///   invoices = one row per invoice, items = one row per item.
/// The screen shows either "Item Wise" or "Invoice Wise".
/// importEntry = Import screen entries (Import Details report).
/// memoIssue / memoReceive = Memo Issue / Memo Receive reports
///   (GET rough-entry/report/memo-issue and /memo-receive).
/// memoPending = Memo Pending report (GET rough-entry/report/memo-pending):
///   Memo Issue items with Pending Wt left (same rule as the Memo Issue report).
/// branchTransfer / internalTransfer = Branch Transfer / Internal Stock Transfer
///   reports (GET rough-entry/report/branch-transfer and /internal-transfer);
///   every item has Status Pending / Confirm (Transfer Confirm screen).
enum TradeDetailsKind { purchase, sale, importEntry, memoIssue, memoReceive, memoPending, branchTransfer, internalTransfer }

class TradeDetailsData {
  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> items;
  TradeDetailsData(this.invoices, this.items);
}

class TradeDetailsApi {
  TradeDetailsApi._();
  static final TradeDetailsApi to = TradeDetailsApi._();

  final RxBool isLoading = false.obs;

  /// [purchaseType] (purchase only): 'ROUGH' / 'POLISH' = only that purchase.
  Future<TradeDetailsData?> fetch(TradeDetailsKind kind, {String? purchaseType}) async {
    final dc = Get.find<DefaultController>();
    final path = switch (kind) {
      TradeDetailsKind.purchase => 'purchase-details',
      TradeDetailsKind.sale => 'sales-details',
      TradeDetailsKind.importEntry => 'import-details',
      TradeDetailsKind.memoIssue => 'memo-issue',
      TradeDetailsKind.memoReceive => 'memo-receive',
      TradeDetailsKind.memoPending => 'memo-pending',
      TradeDetailsKind.branchTransfer => 'branch-transfer',
      TradeDetailsKind.internalTransfer => 'internal-transfer',
    };
    isLoading.value = true;
    try {
      final res = await ApiService.to.dio.get(
        '${ApiService.to.baseUrl}rough-entry/report/$path',
        queryParameters: {
          'companyCode': dc.companyCode.value,
          if (purchaseType != null) 'type': purchaseType,
        },
      );
      final data = res.data is Map ? res.data as Map : const {};
      List<Map<String, dynamic>> listOf(dynamic v) =>
          (v is List ? v : const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      return TradeDetailsData(listOf(data['invoices']), listOf(data['items']));
    } catch (e) {
      log('TradeDetailsApi.fetch($kind) error: $e');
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

enum _ColType { text, date, integer, days, weight, money, rate }

class _Col {
  final String key; // field in the server row
  final String label; // column title (also the grid column name)
  final _ColType type;
  _Col(this.key, this.label, this.type);

  bool get summed => type == _ColType.integer || type == _ColType.weight || type == _ColType.money;
}

// Amounts, rates and weights use the Company Master decimal settings (Dec).

double _d(dynamic v) => v == null ? 0.0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0.0);
int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse(v.toString()) ?? 0);

class TradeDetailsDataGridSource extends DataGridSource {
  final TradeDetailsKind kind;
  final String reportTitle;

  /// Purchase only: 'ROUGH' / 'POLISH' = only Rough / Polish Purchase (null = both).
  final String? purchaseType;

  /// true = always Invoice Wise (Summary report), false = always Item Wise
  /// (Details report), null = the user switches between the two.
  final bool? fixedInvoiceWise;

  TradeDetailsDataGridSource(this.kind, this.reportTitle, {this.purchaseType, this.fixedInvoiceWise}) {
    refresh();
  }

  bool get canSwitchView => fixedInvoiceWise == null;
  bool get isRough => purchaseType == 'ROUGH';
  bool get isPolish => purchaseType == 'POLISH';
  bool get showKind => isPurchase && purchaseType == null;

  bool get isPurchase => kind == TradeDetailsKind.purchase;
  bool get isImport => kind == TradeDetailsKind.importEntry;
  bool get isMemoIssue => kind == TradeDetailsKind.memoIssue;
  bool get isMemoReceive => kind == TradeDetailsKind.memoReceive;
  bool get isMemoPending => kind == TradeDetailsKind.memoPending;
  bool get isMemo => isMemoIssue || isMemoReceive || isMemoPending;
  bool get isBranchTransfer => kind == TradeDetailsKind.branchTransfer;
  bool get isTransfer => isBranchTransfer || kind == TradeDetailsKind.internalTransfer;

  /// Name of one line in Invoice Wise view (grid count, Excel / PDF heading).
  String get docWord => isTransfer
      ? 'Transfer'
      : isImport
          ? 'Entry'
          : ((isMemoIssue || isMemoPending) ? 'Memo' : (isMemoReceive ? 'Entry' : 'Invoice'));
  String get docWords => isTransfer
      ? 'Transfers'
      : isImport
          ? 'Entries'
          : ((isMemoIssue || isMemoPending) ? 'Memos' : (isMemoReceive ? 'Entries' : 'Invoices'));

  TradeDetailsData _data = TradeDetailsData(const [], const []);
  bool get hasData => _data.invoices.isNotEmpty || _data.items.isNotEmpty;

  void setData(TradeDetailsData d) {
    _data = d;
    refresh();
  }

  // filters (set from the report screen)
  DateTime? fromDate;
  DateTime? toDate;
  List<int>? selectedParties;
  List<int>? selectedBrokers;

  /// Manager filter (CounterMstID of the user; empty = all).
  List<int> managerIds = [];

  /// Item filters (codes / values picked in the dropdowns; empty = all).
  /// Item Wise: the item itself must match; Invoice Wise: the invoice must have
  /// a matching item.
  List<int> roughTypeCodes = []; // see [supportsRoughType]
  List<int> shapeCodes = []; // see [supportsSpec]
  List<int> clarityCodes = []; // ClarityMstID
  List<int> colorCodes = [];
  List<String> kapanNos = []; // Import only

  /// Transfers: To Manager (CounterMstID) and Status ('Pending' / 'Confirm'); empty = all.
  List<int> toManagerIds = [];
  List<String> statuses = [];
  bool _invoiceWiseChoice = false;

  /// Rough Purchase / Purchase (both) / Sales / Memo items carry a Rough Type.
  bool get supportsRoughType => (isPurchase && !isPolish) || kind == TradeDetailsKind.sale || isMemo || isTransfer;

  /// Polish Purchase / Sales / Import / Memo items carry Shape / Clarity / Color.
  bool get supportsSpec =>
      (isPurchase && !isRough) || kind == TradeDetailsKind.sale || isImport || isMemo || isTransfer;

  /// Import entries carry a Kapan No.
  bool get supportsKapan => isImport;

  /// Import entries and transfers have no party / broker.
  bool get supportsPartyBroker => !isImport && !isTransfer;

  /// Transfers: From / To Manager and Pending / Confirm status.
  bool get supportsStatus => isTransfer;
  bool get supportsToManager => isTransfer;

  /// Kapan Nos of the loaded data (for the Kno dropdown).
  List<String> get kapanValues {
    final set = <String>{};
    for (final r in [..._data.items, ..._data.invoices]) {
      final v = (r['KapanNo'] ?? '').toString().trim();
      if (v.isNotEmpty) set.add(v);
    }
    return set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Invoice Wise (one line per invoice) or Item Wise (one line per item).
  bool get invoiceWise => fixedInvoiceWise ?? _invoiceWiseChoice;
  set invoiceWise(bool v) => _invoiceWiseChoice = v;

  void setInvoiceWise(bool v) {
    _invoiceWiseChoice = v;
    refresh();
  }

  void clearFilter() {
    fromDate = null;
    toDate = null;
    selectedParties = null;
    selectedBrokers = null;
    managerIds = [];
    roughTypeCodes = [];
    shapeCodes = [];
    clarityCodes = [];
    colorCodes = [];
    kapanNos = [];
    toManagerIds = [];
    statuses = [];
    refresh();
  }

  // ---------- columns ----------
  bool _anyDollar(List<Map<String, dynamic>> rows) =>
      rows.any((r) => _d(r['AmountDollar']) != 0 || _d(r['PendingAmountDollar']) != 0);

  /// Import Details: Entry Wise (one line per Import entry) or Item Wise.
  List<_Col> _importColumns(List<Map<String, dynamic>> rows) {
    // the items table may have no Pcs column -> show Pcs only when there is data
    final pcs = rows.any((r) => _i(r['Pcs']) != 0);
    return [
      _Col('InvoiceNo', 'ID', _ColType.text),
      _Col('InvoiceDate', 'Date', _ColType.date),
      _Col('ManagerName', 'Manager', _ColType.text),
      _Col('KapanNo', 'Kapan No', _ColType.text),
      if (!invoiceWise) _Col('SrNo', 'Sr', _ColType.integer),
      if (!invoiceWise) _Col('PolishType', 'Polish Type', _ColType.text),
      if (!invoiceWise) _Col('Shape', 'Shape', _ColType.text),
      if (!invoiceWise) _Col('Clarity', 'Clarity', _ColType.text),
      if (!invoiceWise) _Col('Charni', 'Charni', _ColType.text),
      if (!invoiceWise) _Col('Color', 'Color', _ColType.text),
      if (pcs) _Col('Pcs', 'Pcs', _ColType.integer),
      _Col('Wt', 'Wt', _ColType.weight),
      _Col('LessRate', 'Less Rate', _ColType.rate),
      _Col('LessAmount', 'Less Amount', _ColType.money),
      _Col('Rate', 'Rate', _ColType.rate),
      _Col('Amount', 'Amount', _ColType.money),
      _Col('FinalAmount', 'Final Amt', _ColType.money),
      _Col('RoundOf', 'Round Of', _ColType.money),
    ];
  }

  /// Memo Issue: issued Wt and what came back on Memo Receive (Rec / Sale /
  /// Out / Loss) with the Wt still pending. Memo Receive: what came back,
  /// with the Memo No it was issued on.
  List<_Col> _memoColumns(List<Map<String, dynamic>> rows) {
    final dollar = _anyDollar(rows);
    // Out / Sale / Loss columns only when something was saved in them
    bool any(String k) => rows.any((r) => _d(r[k]) != 0);
    final sale = any('SaleWt'), out = any('OutWt'), loss = any('LossWt');
    final spec = <_Col>[
      _Col('SrNo', 'Sr', _ColType.integer),
      _Col('StoneType', 'Stone Type', _ColType.text),
      _Col('PurchaseInvNo', 'Pur Invoice', _ColType.text),
      _Col('ItemType', 'Rough Type', _ColType.text),
      _Col('QualityClarity', 'Quality / Clarity', _ColType.text),
      _Col('Shape', 'Shape', _ColType.text),
      _Col('Color', 'Color', _ColType.text),
      _Col('Charni', 'Charni', _ColType.text),
    ];
    if (isMemoPending) {
      // what is still with the party: Pending Pcs / Wt / Amount per item or memo
      return [
        _Col('InvoiceNo', 'Memo No', _ColType.text),
        _Col('InvoiceDate', 'Memo Date', _ColType.date),
        _Col('Days', 'Days', _ColType.days),
        _Col('PartyName', 'Party', _ColType.text),
        _Col('BrokerName', 'Broker', _ColType.text),
        _Col('ManagerName', 'Manager', _ColType.text),
        if (invoiceWise) _Col('RateType', 'Rs/\$', _ColType.text),
        if (invoiceWise) _Col('Items', 'Items', _ColType.integer),
        if (!invoiceWise) ...spec,
        _Col('Pcs', 'Issue Pcs', _ColType.integer),
        _Col('Wt', 'Issue Wt', _ColType.weight),
        _Col('RecPcs', 'Rec Pcs', _ColType.integer),
        _Col('RecWt', 'Rec Wt', _ColType.weight),
        if (sale) _Col('SaleWt', 'Sale Wt', _ColType.weight),
        if (out) _Col('OutWt', 'Out Wt', _ColType.weight),
        if (loss) _Col('LossWt', 'Loss Wt', _ColType.weight),
        _Col('PendingPcs', 'Pending Pcs', _ColType.integer),
        _Col('PendingWt', 'Pending Wt', _ColType.weight),
        _Col('PendingRate', invoiceWise ? 'Avg Rate' : 'Rate', _ColType.rate),
        _Col('PendingAmountRs', 'Pending Amount', _ColType.money),
        if (dollar && !invoiceWise) _Col('RateDollar', 'Rate \$', _ColType.rate),
        if (dollar) _Col('PendingAmountDollar', 'Pending Amount \$', _ColType.money),
        if (invoiceWise) _Col('DueDate', 'Due Date', _ColType.date),
        _Col('Status', 'Status', _ColType.text),
        if (!invoiceWise) _Col('Description', 'Description', _ColType.text),
      ];
    }
    if (isMemoIssue) {
      return [
        _Col('InvoiceNo', 'Memo No', _ColType.text),
        _Col('InvoiceDate', 'Memo Date', _ColType.date),
        _Col('PartyName', 'Party', _ColType.text),
        _Col('BrokerName', 'Broker', _ColType.text),
        _Col('ManagerName', 'Manager', _ColType.text),
        if (invoiceWise) _Col('RateType', 'Rs/\$', _ColType.text),
        if (!invoiceWise) ...spec,
        _Col('Pcs', 'Pcs', _ColType.integer),
        _Col('Wt', 'Issue Wt', _ColType.weight),
        _Col('RecPcs', 'Rec Pcs', _ColType.integer),
        _Col('RecWt', 'Rec Wt', _ColType.weight),
        if (sale) _Col('SaleWt', 'Sale Wt', _ColType.weight),
        if (out) _Col('OutWt', 'Out Wt', _ColType.weight),
        if (loss) _Col('LossWt', 'Loss Wt', _ColType.weight),
        _Col('PendingWt', 'Pending Wt', _ColType.weight),
        if (invoiceWise) _Col('AvgRate', 'Avg Rate', _ColType.rate) else _Col('RateRs', 'Rate', _ColType.rate),
        _Col('AmountRs', 'Amount', _ColType.money),
        if (dollar && !invoiceWise) _Col('RateDollar', 'Rate \$', _ColType.rate),
        if (dollar) _Col('AmountDollar', 'Amount \$', _ColType.money),
        if (invoiceWise) _Col('DueDate', 'Due Date', _ColType.date),
        _Col('Status', 'Status', _ColType.text),
        if (!invoiceWise) _Col('Description', 'Description', _ColType.text),
      ];
    }
    return [
      _Col('InvoiceNo', 'Rec No', _ColType.text),
      _Col('InvoiceDate', 'Rec Date', _ColType.date),
      _Col('PartyName', 'Party', _ColType.text),
      _Col('BrokerName', 'Broker', _ColType.text),
      _Col('ManagerName', 'Manager', _ColType.text),
      _Col('MemoNo', 'Memo No', _ColType.text),
      if (!invoiceWise) _Col('MemoDate', 'Memo Date', _ColType.date),
      if (!invoiceWise) ...spec,
      _Col('Pcs', 'Pcs', _ColType.integer),
      _Col('IssueWt', 'Issue Wt', _ColType.weight),
      _Col('RecPcs', 'Rec Pcs', _ColType.integer),
      _Col('RecWt', 'Rec Wt', _ColType.weight),
      if (sale) _Col('SaleWt', 'Sale Wt', _ColType.weight),
      if (out) _Col('OutWt', 'Out Wt', _ColType.weight),
      if (loss) _Col('LossWt', 'Loss Wt', _ColType.weight),
      if (invoiceWise) _Col('AvgRate', 'Avg Rate', _ColType.rate) else _Col('RateRs', 'Rate', _ColType.rate),
      _Col('AmountRs', 'Amount', _ColType.money),
      if (dollar && !invoiceWise) _Col('RateDollar', 'Rate \$', _ColType.rate),
      if (dollar) _Col('AmountDollar', 'Amount \$', _ColType.money),
    ];
  }

  /// Branch Transfer / Internal Stock Transfer: Transfer Wise (one line per
  /// transfer, Pending / Confirm Wt) or Item Wise (Status of each item).
  List<_Col> _transferColumns() {
    final branch = isBranchTransfer;
    final head = <_Col>[
      _Col('InvoiceNo', 'Transfer No', _ColType.text),
      _Col('InvoiceDate', 'Transfer Date', _ColType.date),
      _Col('ManagerName', 'From Manager', _ColType.text),
      if (branch) _Col('FromBranch', 'From Branch', _ColType.text),
      _Col('ToManagerName', 'To Manager', _ColType.text),
      if (branch) _Col('ToBranch', 'To Branch', _ColType.text),
    ];
    if (invoiceWise) {
      return [
        ...head,
        _Col('Items', 'Items', _ColType.integer),
        _Col('Pcs', 'Pcs', _ColType.integer),
        _Col('Wt', 'Wt', _ColType.weight),
        _Col('PendingWt', 'Pending Wt', _ColType.weight),
        _Col('ConfirmWt', 'Confirm Wt', _ColType.weight),
        _Col('AvgRate', 'Avg Rate', _ColType.rate),
        _Col('AmountRs', 'Amount', _ColType.money),
        _Col('Status', 'Status', _ColType.text),
        _Col('ConfirmDate', 'Confirm Date', _ColType.date),
      ];
    }
    return [
      ...head,
      _Col('SrNo', 'Sr', _ColType.integer),
      _Col('StoneType', 'Stone Type', _ColType.text),
      _Col('PurchaseInvNo', 'Pur Invoice', _ColType.text),
      _Col('ItemType', 'Rough / Polish Type', _ColType.text),
      _Col('QualityClarity', 'Quality / Clarity', _ColType.text),
      _Col('Shape', 'Shape', _ColType.text),
      _Col('Color', 'Color', _ColType.text),
      _Col('Charni', 'Charni', _ColType.text),
      _Col('Pcs', 'Pcs', _ColType.integer),
      _Col('Wt', 'Wt', _ColType.weight),
      _Col('RateRs', 'Rate', _ColType.rate),
      _Col('AmountRs', 'Amount', _ColType.money),
      _Col('Status', 'Status', _ColType.text),
      _Col('ConfirmDate', 'Confirm Date', _ColType.date),
      _Col('ConfirmBy', 'Confirm By', _ColType.text),
    ];
  }

  List<_Col> get columns {
    final rows = invoiceWise ? _data.invoices : _data.items;
    if (isTransfer) return _transferColumns();
    if (isImport) return _importColumns(rows);
    if (isMemo) return _memoColumns(rows);
    final dollar = _anyDollar(rows);
    if (invoiceWise) {
      return [
        if (showKind) _Col('KindLabel', 'Type', _ColType.text),
        _Col('InvoiceNo', 'Invoice No', _ColType.text),
        _Col('InvoiceDate', 'Inv Date', _ColType.date),
        _Col('PartyName', 'Party', _ColType.text),
        _Col('BrokerName', 'Broker', _ColType.text),
        _Col('ManagerName', 'Manager', _ColType.text),
        _Col('RateType', 'Rs/\$', _ColType.text),
        _Col('Pcs', 'Pcs', _ColType.integer),
        _Col('Wt', 'Wt', _ColType.weight),
        _Col('AvgRate', 'Avg Rate', _ColType.rate),
        _Col('AmountRs', 'Amount', _ColType.money),
        // Net Rs Amount (Polish Sale: NetRsAmount; Purchase: NetAmtRs)
        _Col('NetAmountRs', 'Net Amt', _ColType.money),
        if (!isPurchase) _Col('GstAmountRs', 'GST', _ColType.money),
        _Col('RoundOfRs', 'Round Of', _ColType.money),
        _Col('FinalAmountRs', 'Final Amt', _ColType.money),
        if (dollar) _Col('AmountDollar', 'Amount \$', _ColType.money),
        _Col('DueDate', 'Due Date', _ColType.date),
      ];
    }
    return [
      if (showKind) _Col('KindLabel', 'Type', _ColType.text),
      _Col('InvoiceNo', 'Invoice No', _ColType.text),
      _Col('InvoiceDate', 'Inv Date', _ColType.date),
      _Col('PartyName', 'Party', _ColType.text),
      _Col('BrokerName', 'Broker', _ColType.text),
      _Col('SrNo', 'Sr', _ColType.integer),
      if (!isPurchase) _Col('StoneType', 'Stone Type', _ColType.text),
      if (!isPurchase) _Col('PurchaseInvNo', 'Pur Invoice', _ColType.text),
      _Col('ItemType', isRough || !isPurchase ? 'Rough Type' : isPolish ? 'Polish Type' : 'Rough / Polish Type',
          _ColType.text),
      _Col('QualityClarity', isRough ? 'Quality' : isPolish ? 'Clarity' : 'Quality / Clarity', _ColType.text),
      // rough items have no shape / color
      if (!isRough) _Col('Shape', 'Shape', _ColType.text),
      if (!isRough) _Col('Color', 'Color', _ColType.text),
      _Col('Charni', 'Charni', _ColType.text),
      _Col('Pcs', 'Pcs', _ColType.integer),
      _Col('Wt', 'Wt', _ColType.weight),
      _Col('RateRs', 'Rate', _ColType.rate),
      _Col('AmountRs', 'Amount', _ColType.money),
      if (dollar) _Col('RateDollar', 'Rate \$', _ColType.rate),
      if (dollar) _Col('AmountDollar', 'Amount \$', _ColType.money),
      if (!isPurchase) _Col('Description', 'Description', _ColType.text),
    ];
  }

  // ---------- rows ----------
  List<DataGridRow> _rows = [];
  List<_Col> _cols = [];

  @override
  List<DataGridRow> get rows => _rows;

  List<_Col> get currentColumns => _cols;

  bool _inFilter(Map<String, dynamic> r) {
    final d = DateTime.tryParse((r['InvoiceDate'] ?? '').toString());
    if (fromDate != null) {
      final start = DateTime(fromDate!.year, fromDate!.month, fromDate!.day);
      if (d == null || d.isBefore(start)) return false;
    }
    if (toDate != null) {
      final end = DateTime(toDate!.year, toDate!.month, toDate!.day, 23, 59, 59);
      if (d == null || d.isAfter(end)) return false;
    }
    if (managerIds.isNotEmpty && !managerIds.contains(_i(r['ManagerId']))) return false;
    if (supportsToManager && toManagerIds.isNotEmpty && !toManagerIds.contains(_i(r['ToManagerId']))) return false;
    if (supportsPartyBroker) {
      // Import entries / transfers have no party / broker
      if (selectedParties != null && selectedParties!.isNotEmpty && !selectedParties!.contains(_i(r['PartyCode']))) {
        return false;
      }
      if (selectedBrokers != null && selectedBrokers!.isNotEmpty && !selectedBrokers!.contains(_i(r['BrokerCode']))) {
        return false;
      }
    }
    if (_itemFilterOn) {
      // item: its own values; invoice: has an item that matches
      if (invoiceWise) return _invoicesWithItem.contains(_docKey(r));
      return _itemMatches(r);
    }
    return true;
  }

  bool get _roughOn => supportsRoughType && roughTypeCodes.isNotEmpty;
  bool get _specOn => supportsSpec && (shapeCodes.isNotEmpty || clarityCodes.isNotEmpty || colorCodes.isNotEmpty);
  bool get _kapanOn => supportsKapan && kapanNos.isNotEmpty;
  // Status of the item (Transfer Wise: the transfer has an item with that status)
  bool get _statusOn => supportsStatus && statuses.isNotEmpty;
  bool get _itemFilterOn => _roughOn || _specOn || _kapanOn || _statusOn;
  Set<String> _invoicesWithItem = {};
  String _docKey(Map<String, dynamic> r) => '${r['Kind']}|${r['DocId']}';
  bool _itemMatches(Map<String, dynamic> r) {
    // Polish items have no rough type (RoughTypeCode null), rough items no shape / clarity / color
    if (_roughOn && !roughTypeCodes.contains(_i(r['RoughTypeCode']))) return false;
    if (supportsSpec) {
      if (shapeCodes.isNotEmpty && !shapeCodes.contains(_i(r['ShapeCode']))) return false;
      if (clarityCodes.isNotEmpty && !clarityCodes.contains(_i(r['ClarityCode']))) return false;
      if (colorCodes.isNotEmpty && !colorCodes.contains(_i(r['ColorCode']))) return false;
    }
    if (_kapanOn && !kapanNos.contains((r['KapanNo'] ?? '').toString().trim())) return false;
    if (_statusOn && !statuses.contains((r['Status'] ?? '').toString().trim())) return false;
    return true;
  }

  dynamic _cellValue(_Col c, Map<String, dynamic> r) {
    switch (c.type) {
      case _ColType.date:
        return ReportDate.of(DateTime.tryParse((r[c.key] ?? '').toString()));
      case _ColType.integer:
      case _ColType.days:
        return _i(r[c.key]);
      case _ColType.weight:
      case _ColType.money:
      case _ColType.rate:
        return _d(r[c.key]);
      case _ColType.text:
        if (c.key == 'KindLabel') return r['Kind'] == 'POLISH' ? 'Polish' : 'Rough';
        return (r[c.key] ?? '').toString();
    }
  }

  void refresh() {
    _cols = columns;
    _invoicesWithItem = _itemFilterOn ? _data.items.where(_itemMatches).map(_docKey).toSet() : {};
    final source = (invoiceWise ? _data.invoices : _data.items).where(_inFilter);
    _rows = source
        .map((r) => DataGridRow(cells: [
              for (final c in _cols) DataGridCell<dynamic>(columnName: c.label, value: _cellValue(c, r)),
            ]))
        .toList();
    // a grid column filter on a column this view does not have would break the grid
    dropStaleGridFilters(this, _cols.map((c) => c.label));
    notifyListeners();
  }

  // ---------- Excel ----------
  String get viewName => canSwitchView ? (invoiceWise ? '$docWord Wise' : 'Item Wise') : '';

  List<ReportCol> get exportColumns => _cols.map((c) {
        switch (c.type) {
          case _ColType.date:
            return ReportCol(c.label, ReportColKind.date);
          case _ColType.integer:
          case _ColType.days:
            return ReportCol(c.label, ReportColKind.integer);
          case _ColType.weight:
            return ReportCol(c.label, ReportColKind.number, decimals: Dec.weight);
          case _ColType.money:
          case _ColType.rate:
            return ReportCol(c.label, ReportColKind.number, decimals: Dec.forLabel(c.key));
          case _ColType.text:
            return ReportCol(c.label, ReportColKind.text, center: c.label == 'Rs/\$');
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

  // ---------- display ----------
  _Col? _colByLabel(String label) => _cols.firstWhereOrNull((c) => c.label == label);

  Alignment alignOf(String label) {
    final c = _colByLabel(label);
    if (c == null) return Alignment.centerLeft;
    switch (c.type) {
      case _ColType.date:
        return Alignment.center;
      case _ColType.text:
        return label == 'Rs/\$' ? Alignment.center : Alignment.centerLeft;
      default:
        return Alignment.centerRight;
    }
  }

  String textOf(String label, dynamic v) {
    final c = _colByLabel(label);
    if (v == null) return '';
    if (v is ReportDate) return v.toString();
    if (c == null) return v.toString();
    switch (c.type) {
      case _ColType.weight:
        return Dec.numberFormat(Dec.weight).format(v);
      case _ColType.money:
      case _ColType.rate:
        return (v as num) == 0 && c.key.contains('Dollar') ? '-' : Dec.numberFormat(Dec.forLabel(c.key)).format(v);
      default:
        return v.toString();
    }
  }

  /// Columns with a total in the summary row.
  List<String> get summedColumns => _cols.where((c) => c.summed && c.key != 'SrNo').map((c) => c.label).toList();

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final bold = c.columnName == 'Final Amt' ||
            (c.columnName == 'Amount' && !invoiceWise) ||
            (c.columnName == 'Pending Wt' && (c.value is num) && (c.value as num) > 0) ||
            (c.columnName == 'Pending Amount' && isMemoPending) ||
            (isTransfer && c.columnName == 'Status' && c.value == 'Pending');
        return Container(
          alignment: alignOf(c.columnName),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            textOf(c.columnName, c.value),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              color: AppColors.textPrimary,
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
      final type = _colByLabel(summaryColumn.columnName)?.type;
      if (summaryColumn.name == 'count') {
        text = '${v.toInt()} ${invoiceWise ? docWords : 'Items'}';
      } else if (type == _ColType.integer) {
        text = v.toInt().toString();
      } else if (type == _ColType.weight) {
        text = Dec.numberFormat(Dec.weight).format(v);
      } else {
        text = Dec.numberFormat(Dec.forLabel(summaryColumn.columnName)).format(v);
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

    final view = canSwitchView ? ' ($viewName)' : '';
    final heading = '.:: $reportTitle$view ::.';
    g.drawString(heading, PdfStandardFont(PdfFontFamily.helvetica, 13, style: PdfFontStyle.bold),
        bounds: Rect.fromLTWH(0, 0, width, 18), format: PdfStringFormat(alignment: PdfTextAlignment.center));
    final fmt = DateFormat('dd-MMM-yy');
    final range = (fromDate != null || toDate != null)
        ? '${isTransfer ? 'Transfer' : (isMemoIssue || isMemoPending) ? 'Memo' : isMemoReceive ? 'Receive' : 'Invoice'} Date: ${fromDate != null ? fmt.format(fromDate!) : '...'} to ${toDate != null ? fmt.format(toDate!) : '...'}   '
        : '';
    g.drawString('${range}Printed: ${DateFormat('dd-MMM-yy hh:mm a').format(DateTime.now())}',
        PdfStandardFont(PdfFontFamily.helvetica, 8),
        bounds: Rect.fromLTWH(0, 18, width, 12), format: PdfStringFormat(alignment: PdfTextAlignment.center));

    PdfStringFormat cellFormat(String label) {
      final a = alignOf(label);
      return PdfStringFormat(
          alignment: a == Alignment.centerLeft
              ? PdfTextAlignment.left
              : a == Alignment.center
                  ? PdfTextAlignment.center
                  : PdfTextAlignment.right);
    }

    final grid = PdfGrid();
    grid.columns.add(count: _cols.length);
    final header = grid.headers.add(1)[0];
    for (int i = 0; i < _cols.length; i++) {
      header.cells[i].value = _cols[i].label;
      header.cells[i].style.font = PdfStandardFont(PdfFontFamily.helvetica, 8, style: PdfFontStyle.bold);
      header.cells[i].style.backgroundBrush = PdfSolidBrush(PdfColor(226, 232, 240));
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
        total.cells[i].value = _cols[i].type == _ColType.integer ? s.toInt().toString() : textOf(label, s);
        total.cells[i].stringFormat = cellFormat(label);
      } else {
        total.cells[i].value = '';
      }
    }
    grid.style = PdfGridStyle(
      cellPadding: PdfPaddings(left: 2, right: 2, top: 1, bottom: 1),
      font: PdfStandardFont(PdfFontFamily.helvetica, 8),
    );
    grid.draw(page: page, bounds: Rect.fromLTWH(0, 34, width, page.getClientSize().height - 34));

    final bytes = await document.save();
    document.dispose();
    await Printing.layoutPdf(onLayout: (pdf.PdfPageFormat format) async => Uint8List.fromList(bytes));
  }
}
