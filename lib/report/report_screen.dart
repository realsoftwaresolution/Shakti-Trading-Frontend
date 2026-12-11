import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:real_web_rough_entry_system/report/cash_bank_report.dart';
import 'package:real_web_rough_entry_system/report/memo_pending_report_datagrid.dart';
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart';
import 'package:real_web_rough_entry_system/report/report_master.dart';
import 'package:real_web_rough_entry_system/report/stock_report.dart';
import 'package:real_web_rough_entry_system/report/stock_summary_report.dart';
import 'package:real_web_rough_entry_system/report/trade_details_report.dart';
import 'package:real_web_rough_entry_system/report/trial_balance_report.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// Dropdown filters of the Report screen (desktop: Party, Bank, Bro, Man,
/// Kno, Shape, Clarity, Color, Expense, ExpGrp). Each report shows only the
/// ones it uses, see [_ReportScreenState._activeFilters].
/// status / toManager: Branch Transfer and Internal Stock Transfer reports.
enum _RF {
  party, bank, broker, status, manager, toManager, kno, roughType, shape, clarity, color, expense, expGroup,
  stockType, stockItem, stockInvoice, stockBranch
}

class ReportScreen extends StatefulWidget {
  final bool showHeader;

  const ReportScreen({super.key, required this.showHeader});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  DateTime? fromDate;
  DateTime? toDate;
  final TextEditingController fromDateController = TextEditingController();
  final TextEditingController toDateController = TextEditingController();

  /// Screen key of the selected report (from ReportMst.WebKey, e.g.
  /// 'PARTY PAYABLE'); empty when nothing is selected or the report is not
  /// built in the web app.
  final RxString _selectedTypeReport = ''.obs;

  // Type + Report dropdowns (ReportTypeMst / ReportMst from the database)
  final ReportMasterApi _reportMaster = ReportMasterApi.to;
  final RxnInt _selectedReportTypeCode = RxnInt();
  final Rxn<ReportItem> _selectedReport = Rxn<ReportItem>();
  final RxList<String> _selectedTypeParties = <String>[].obs;
  final RxList<String> _selectedTypeBrokers = <String>[].obs;
  final RxList<String> _selectedTypeRoughs = <String>[].obs;
  // dropdown filters after the To Date (codes as text; empty = all)
  final RxList<String> _selectedManagers = <String>[].obs;
  final RxList<String> _selectedShapes = <String>[].obs;
  final RxList<String> _selectedClarities = <String>[].obs;
  final RxList<String> _selectedColors = <String>[].obs;
  final RxList<String> _selectedKapans = <String>[].obs;
  final RxList<String> _selectedExpenses = <String>[].obs;
  final RxList<String> _selectedExpGroups = <String>[].obs;
  // Branch / Internal Stock Transfer: Pending / Confirm and To Manager
  final RxList<String> _selectedStatuses = <String>[].obs;
  final RxList<String> _selectedToManagers = <String>[].obs;

  final DataGridController _dataGridController = DataGridController();

  late MemoPendingReportDataGridSource memoPendingDataGridSource;
  // Rough / Polish / All Stock (worked out on the server, per manager)
  final Map<String, StockReportDataGridSource> _stockSources = {
    'STOCK': StockReportDataGridSource(polish: false, reportTitle: 'Rough Stock'),
    'POLISH STOCK': StockReportDataGridSource(polish: true, reportTitle: 'Polish Stock'),
    'ALL STOCK': StockReportDataGridSource(polish: true, all: true, reportTitle: 'All Stock'),
  };
  final StockReportApi _stockApi = StockReportApi.to;
  final RxList<String> _selectedStockManagers = <String>[].obs;
  final Rx<StockView> _stockView = StockView.combined.obs;
  final RxBool _withStockOnly = true.obs;
  // Rough / Polish Stock - Branch Wise / Manager Wise Summary (same data as the
  // stock reports; a branch / manager line opens to its stock lines)
  final Map<String, StockSummaryReport> _summarySources = {
    'ROUGH STOCK BRANCH SUMMARY':
        StockSummaryReport(polish: false, branchWise: true, reportTitle: 'Rough Stock Branch Wise Summary'),
    'ROUGH STOCK MANAGER SUMMARY':
        StockSummaryReport(polish: false, branchWise: false, reportTitle: 'Rough Stock Manager Wise Summary'),
    'POLISH STOCK BRANCH SUMMARY':
        StockSummaryReport(polish: true, branchWise: true, reportTitle: 'Polish Stock Branch Wise Summary'),
    'POLISH STOCK MANAGER SUMMARY':
        StockSummaryReport(polish: true, branchWise: false, reportTitle: 'Polish Stock Manager Wise Summary'),
  };

  // Cash And Bank (ledger of the Payment screen's Cash / Bank books)
  final CashBankDataGridSource _cashBankSource = CashBankDataGridSource();
  final CashBankReportApi _cashBankApi = CashBankReportApi.to;
  final RxList<String> _selectedBooks = <String>[].obs;

  // Trial Balance Closing TypeWise Summary (closing Dr / Cr per party type)
  final TrialBalanceReport _trialBalance = TrialBalanceReport();
  final TrialBalanceApi _trialBalanceApi = TrialBalanceApi.to;
  // Trial Balance New (opening / transaction / closing per party)
  //  'TRIAL BALANCE' = every party, 'TRIAL BALANCE NEW' = zero-closing parties left out
  final Map<String, TrialBalanceNewDataGridSource> _trialBalanceSources = {
    'TRIAL BALANCE': TrialBalanceNewDataGridSource(reportTitle: 'Trial Balance', allParties: true),
    'TRIAL BALANCE NEW': TrialBalanceNewDataGridSource(reportTitle: 'Trial Balance New'),
  };
  TrialBalanceNewDataGridSource get _trialBalanceNew =>
      _trialBalanceSources[_selectedTypeReport.value] ?? _trialBalanceSources['TRIAL BALANCE NEW']!;
  final TrialBalanceNewApi _trialBalanceNewApi = TrialBalanceNewApi.to;

  // Reports worked out on the server, by screen key (ReportMst.WebKey):
  //  outstanding (Party Payable / Receivable, Purchase / Sale OutStanding [As On Date])
  final Map<String, PartyOutstandingDataGridSource> _partySources = {
    'PARTY PAYABLE': PartyOutstandingDataGridSource(PartyOutstandingKind.payable, title: 'Party Payable'),
    'PARTY RECEIVABLE': PartyOutstandingDataGridSource(PartyOutstandingKind.receivable, title: 'Party Receivable'),
    // Purchase: Rough and Polish separately
    'ROUGH PURCHASE OUTSTANDING': PartyOutstandingDataGridSource(PartyOutstandingKind.payable,
        title: 'Rough Purchase Outstanding', allowAllInvoices: false, purchaseType: 'ROUGH'),
    'POLISH PURCHASE OUTSTANDING': PartyOutstandingDataGridSource(PartyOutstandingKind.payable,
        title: 'Polish Purchase Outstanding', allowAllInvoices: false, purchaseType: 'POLISH'),
    'ROUGH PURCHASE OUTSTANDING AS ON': PartyOutstandingDataGridSource(PartyOutstandingKind.payable,
        title: 'Rough Purchase Outstanding As On Date', asOn: true, allowAllInvoices: false, purchaseType: 'ROUGH'),
    'POLISH PURCHASE OUTSTANDING AS ON': PartyOutstandingDataGridSource(PartyOutstandingKind.payable,
        title: 'Polish Purchase Outstanding As On Date', asOn: true, allowAllInvoices: false, purchaseType: 'POLISH'),
    // Sales
    'SALE OUTSTANDING': PartyOutstandingDataGridSource(PartyOutstandingKind.receivable,
        title: 'Sale Outstanding', allowAllInvoices: false),
    'SALE OUTSTANDING AS ON': PartyOutstandingDataGridSource(PartyOutstandingKind.receivable,
        title: 'Sale Outstanding As On Date', asOn: true, allowAllInvoices: false),
  };
  //  summary (one line per invoice) / details (one line per item)
  final Map<String, TradeDetailsDataGridSource> _detailSources = {
    'ROUGH PURCHASE SUMMARY': TradeDetailsDataGridSource(TradeDetailsKind.purchase, 'Rough Purchase Summary',
        purchaseType: 'ROUGH', fixedInvoiceWise: true),
    'POLISH PURCHASE SUMMARY': TradeDetailsDataGridSource(TradeDetailsKind.purchase, 'Polish Purchase Summary',
        purchaseType: 'POLISH', fixedInvoiceWise: true),
    'ROUGH PURCHASE DETAILS': TradeDetailsDataGridSource(TradeDetailsKind.purchase, 'Rough Purchase Details',
        purchaseType: 'ROUGH', fixedInvoiceWise: false),
    'POLISH PURCHASE DETAILS': TradeDetailsDataGridSource(TradeDetailsKind.purchase, 'Polish Purchase Details',
        purchaseType: 'POLISH', fixedInvoiceWise: false),
    // Sales Details: Item Wise / Invoice Wise switch
    'SALES DETAILS': TradeDetailsDataGridSource(TradeDetailsKind.sale, 'Sales Details'),
    // Import Details (Import type): Item Wise / Entry Wise switch
    'IMPORT DETAILS': TradeDetailsDataGridSource(TradeDetailsKind.importEntry, 'Import Details'),
    // Memo Issue (with received / pending Wt) and Memo Receive: Item Wise / Memo (Entry) Wise switch
    'MEMO ISSUE': TradeDetailsDataGridSource(TradeDetailsKind.memoIssue, 'Memo Issue Details'),
    'MEMO RECEIVE': TradeDetailsDataGridSource(TradeDetailsKind.memoReceive, 'Memo Receive Details'),
    // Branch Transfer / Internal Stock Transfer (Status Pending / Confirm): Item Wise / Transfer Wise switch
    'BRANCH TRANSFER': TradeDetailsDataGridSource(TradeDetailsKind.branchTransfer, 'Branch Transfer Details'),
    'INTERNAL TRANSFER':
        TradeDetailsDataGridSource(TradeDetailsKind.internalTransfer, 'Internal Stock Transfer Details'),
  };

  // view options of those reports
  final RxBool _partyWise = false.obs;
  final RxBool _pendingOnly = true.obs;
  final RxBool _invoiceWise = false.obs;
  final PartyOutstandingApi _partyApi = PartyOutstandingApi.to;
  final TradeDetailsApi _detailsApi = TradeDetailsApi.to;

  PartyOutstandingDataGridSource? get _partySource => _partySources[_selectedTypeReport.value];
  TradeDetailsDataGridSource? get _detailSource => _detailSources[_selectedTypeReport.value];
  bool get _isPartyReport => _partySource != null;
  bool get _isDetailsReport => _detailSource != null;
  StockReportDataGridSource? get _stockSource => _stockSources[_selectedTypeReport.value];
  bool get _isStockReport => _stockSource != null;
  StockSummaryReport? get _summarySource => _summarySources[_selectedTypeReport.value];
  bool get _isStockSummary => _summarySource != null;

  /// Stock reports and stock summaries: stock as of now, picked managers loaded from the server.
  bool get _isAnyStock => _isStockReport || _isStockSummary;
  bool get _isCashBank => _selectedTypeReport.value == 'CASH BANK';
  bool get _isTrialBalance => _selectedTypeReport.value == 'TRIAL BALANCE TYPEWISE';
  bool get _isTrialBalanceNew => _trialBalanceSources.containsKey(_selectedTypeReport.value);
  bool get _isServerReport =>
      _isPartyReport ||
      _isDetailsReport ||
      _isStockReport ||
      _isStockSummary ||
      _isCashBank ||
      _isTrialBalance ||
      _isTrialBalanceNew;
  bool get _isAsOnReport => _partySource?.asOn ?? false;
  bool get _isMemoPending => _selectedTypeReport.value == 'MEMO PENDING';

  /// Grid source of the report on screen (null = no grid).
  DataGridSource? get _gridSource =>
      _isMemoPending
          ? memoPendingDataGridSource
          : _isTrialBalanceNew
              ? _trialBalanceNew
              : (_isCashBank ? _cashBankSource : (_partySource ?? _detailSource ?? _stockSource));

  /// Dropdown filters shown for the selected report: only the fields that the
  /// report really has (and filters on).
  List<_RF> get _activeFilters {
    if (_isMemoPending) return const [_RF.party, _RF.broker, _RF.roughType];
    if (_isPartyReport) return const [_RF.party, _RF.broker];
    final d = _detailSource;
    if (d != null) {
      return [
        if (d.supportsStatus) _RF.status,
        if (d.supportsPartyBroker) ...[_RF.party, _RF.broker],
        _RF.manager,
        if (d.supportsToManager) _RF.toManager,
        if (d.supportsKapan) _RF.kno,
        if (d.supportsRoughType) _RF.roughType,
        if (d.supportsSpec) ...[_RF.shape, _RF.clarity, _RF.color],
      ];
    }
    final st = _stockSource;
    if (st != null) {
      if (st.all) return const [_RF.manager, _RF.stockType, _RF.stockItem];
      if (st.polish) return const [_RF.manager, _RF.shape, _RF.clarity, _RF.color];
      return const [_RF.manager, _RF.roughType, _RF.stockInvoice];
    }
    final sm = _summarySource;
    if (sm != null) {
      return sm.polish
          ? const [_RF.stockBranch, _RF.manager, _RF.shape, _RF.clarity, _RF.color]
          : const [_RF.stockBranch, _RF.manager, _RF.roughType];
    }
    if (_isCashBank) return const [_RF.bank, _RF.party, _RF.expense, _RF.expGroup];
    if (_isTrialBalance || _isTrialBalanceNew) return const [_RF.party];
    return const [];
  }

  /// Reports whose dropdown filters are applied on the server (load again on change).
  bool get _serverFiltered => _isAnyStock || _isCashBank || _isTrialBalance || _isTrialBalanceNew;

  static List<int> _ints(Iterable<String> v) => v.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toList();

  /// Removes the grid's own column filters and sorting (header filter icons).
  void _clearGridFilters(DataGridSource? s) {
    if (s == null) return;
    try {
      if (s.filterConditions.isNotEmpty) s.clearFilters();
      if (s.sortedColumns.isNotEmpty) {
        s.sortedColumns.clear();
        s.sort();
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    memoPendingDataGridSource = MemoPendingReportDataGridSource();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadReportMaster();
      if (defaultController.userModelList.isEmpty) defaultController.getUserData();
      if (defaultController.partyMstList.isEmpty) {
        defaultController.getPartyData();
      }
      if (defaultController.roughModel.isEmpty) {
        defaultController.getRoughData();
      }
      // masters of the dropdown filters
      if (defaultController.shapeModelList.isEmpty) defaultController.getShapeData();
      if (defaultController.clarityModelList.isEmpty) defaultController.getClarityData();
      if (defaultController.colorModelList.isEmpty) defaultController.getColorData();
      if (defaultController.expenseModelList.isEmpty) defaultController.getExpenseData();
      if (defaultController.expenseGroupModelList.isEmpty) defaultController.getExpenseGroupData();
      _loadMemoData();
    });
  }

  /// Memo Pending is built from the Memo Issue lists; they were only loaded by
  /// the Memo Issue / Receive screens, so the report was empty when opened first.
  Future<void> _loadMemoData() async {
    await Future.wait([defaultController.getMemoIssueData(), defaultController.getMemoIssueDetailsData()]);
    if (!mounted) return;
    memoPendingDataGridSource.refresh();
    setState(() {});
  }

  @override
  void dispose() {
    fromDateController.dispose();
    toDateController.dispose();
    super.dispose();
  }

  void _applyFilters() {
    final partiesInt = _selectedTypeParties.map((p) => int.tryParse(p) ?? 0).toList();
    final brokersInt = _selectedTypeBrokers.map((b) => int.tryParse(b) ?? 0).toList();
    final roughsInt = _selectedTypeRoughs.map((r) => int.tryParse(r) ?? 0).toList();

    memoPendingDataGridSource.setFromDate(fromDate);
    memoPendingDataGridSource.setToDate(toDate);
    memoPendingDataGridSource.setSelectedParties(partiesInt.isNotEmpty ? partiesInt : null);
    memoPendingDataGridSource.setSelectedBrokers(brokersInt.isNotEmpty ? brokersInt : null);
    memoPendingDataGridSource.setSelectedRoughs(roughsInt);

    for (final src in _partySources.values) {
      src.fromDate = fromDate;
      src.toDate = toDate;
      src.selectedParties = partiesInt.isNotEmpty ? partiesInt : null;
      src.selectedBrokers = brokersInt.isNotEmpty ? brokersInt : null;
      src.pendingOnly = _pendingOnly.value;
      src.partyWise = _partyWise.value;
      src.refresh();
    }
    for (final src in _detailSources.values) {
      src.fromDate = fromDate;
      src.toDate = toDate;
      src.selectedParties = partiesInt.isNotEmpty ? partiesInt : null;
      src.selectedBrokers = brokersInt.isNotEmpty ? brokersInt : null;
      src.managerIds = _ints(_selectedManagers);
      src.roughTypeCodes = roughsInt.where((e) => e > 0).toList();
      src.shapeCodes = _ints(_selectedShapes);
      src.clarityCodes = _ints(_selectedClarities);
      src.colorCodes = _ints(_selectedColors);
      src.kapanNos = _selectedKapans.toList();
      src.toManagerIds = _ints(_selectedToManagers);
      src.statuses = _selectedStatuses.toList();
      src.invoiceWise = _invoiceWise.value;
      src.refresh();
    }

    for (final src in _stockSources.values) {
      src.view = _stockView.value;
      src.withStockOnly = _withStockOnly.value;
      src.refresh();
    }
    for (final src in _summarySources.values) {
      src.withStockOnly = _withStockOnly.value;
      src.refresh();
    }
    setState(() {});
  }

  /// Outstanding / details reports come from the server: load fresh data,
  /// then the filters are applied on screen. As On Date reports are loaded
  /// for the To Date (today when empty).
  Future<void> _loadServerReport() async {
    final party = _partySource;
    if (party != null) {
      final asOnDate = party.asOn ? (toDate ?? DateTime.now()) : null;
      final rows = await _partyApi.fetch(party.kind, asOnDate: asOnDate, purchaseType: party.purchaseType);
      if (!mounted) return;
      if (rows != null) party.setData(rows, asOnDate: asOnDate);
      setState(() {});
      return;
    }
    final details = _detailSource;
    if (details != null) {
      final data = await _detailsApi.fetch(details.kind, purchaseType: details.purchaseType);
      if (!mounted) return;
      if (data != null) details.setData(data);
      setState(() {});
      return;
    }
    if (_isCashBank) {
      final books = _selectedBooks.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toList();
      final from = fromDate, to = toDate;
      final data = await _cashBankApi.fetch(
          fromDate: from,
          toDate: to,
          bookCodes: books,
          partyCodes: _ints(_selectedTypeParties),
          expenseIds: _ints(_selectedExpenses),
          expGroupCodes: _ints(_selectedExpGroups));
      if (!mounted) return;
      if (data != null) _cashBankSource.setData(data, from: from, to: to, books: _selectedBookNames);
      setState(() {});
      return;
    }
    if (_isTrialBalanceNew) {
      final src = _trialBalanceNew;
      final from = fromDate, to = toDate;
      final data = await _trialBalanceNewApi.fetch(
          fromDate: from, toDate: to, partyCodes: _ints(_selectedTypeParties), all: src.allParties);
      if (!mounted) return;
      if (data != null) src.setData(data, from: from, to: to);
      setState(() {});
      return;
    }
    if (_isTrialBalance) {
      final from = fromDate, to = toDate;
      final data = await _trialBalanceApi.fetch(fromDate: from, toDate: to, partyCodes: _ints(_selectedTypeParties));
      if (!mounted) return;
      if (data != null) _trialBalance.setData(data, from: from, to: to);
      setState(() {});
      return;
    }
    final stock = _stockSource;
    if (stock != null) {
      final data = await _stockApi.fetch(polish: stock.polish, all: stock.all, managerIds: _stockManagerIdsToLoad);
      if (!mounted) return;
      if (data != null) stock.setData(data);
      setState(() {});
      return;
    }
    final summary = _summarySource;
    if (summary != null) {
      final data = await _stockApi.fetch(polish: summary.polish, managerIds: _stockManagerIdsToLoad);
      if (!mounted) return;
      if (data != null) summary.setData(data);
      setState(() {});
    }
  }

  // ==================== CASH AND BANK (books) ====================

  /// Cash / Bank books for the Book filter (from the report data; the party
  /// list as long as the report was not loaded yet).
  List<AppDropdownItem<String>> get _bookItems {
    if (_cashBankApi.books.isNotEmpty) {
      return _cashBankApi.books
          .map((b) => AppDropdownItem<String>(value: b.code.toString(), label: b.name, subtitle: b.kind))
          .toList();
    }
    return defaultController.partyMstList
        .where((p) =>
            (p.typeCode == 3 || p.typeCode == 4) && p.companyCode == defaultController.companyCode.value)
        .map((p) => AppDropdownItem<String>(
            value: p.partyCode.toString(), label: p.partyName ?? '', subtitle: p.typeCode == 3 ? 'CASH' : 'BANK'))
        .toList();
  }

  String get _selectedBookNames {
    if (_selectedBooks.isEmpty) return '';
    final items = _bookItems;
    return _selectedBooks.map((v) => items.firstWhereOrNull((i) => i.value == v)?.label ?? v).join(', ');
  }

  // ==================== STOCK (managers) ====================

  bool get _isUserTypeUser {
    final grp = defaultController.currentUserGrp.value.trim().toUpperCase();
    return grp == 'USER' || !defaultController.isAdmin;
  }

  /// Managers whose stock may be shown (same rule as the From Manager on the
  /// Sale screen): a USER sees only himself, a branch admin his branch, else all.
  List<dynamic> get _stockManagerUsers {
    final users = defaultController.userModelList.where((u) => u.counterMstId != null).toList();
    if (_isUserTypeUser) {
      return users.where((u) => u.counterMstId == defaultController.currentUserId.value).toList();
    }
    final branch = defaultController.effectiveBranchCode;
    if (branch > 0) return users.where((u) => u.branchCode == branch).toList();
    return users;
  }

  List<AppDropdownItem<String>> get _stockManagerItems => _stockManagerUsers.map((u) {
        final id = u.counterMstId as int;
        final name = (u.userName ?? '').toString().trim();
        final login = (u.loginName ?? '').toString().trim();
        return AppDropdownItem<String>(
          value: id.toString(),
          label: name.isNotEmpty ? name : (login.isNotEmpty ? login : 'User #$id'),
        );
      }).toList();

  /// Ids sent to the server: the picked managers, else what this user may see
  /// (null = every manager).
  List<int>? get _stockManagerIdsToLoad {
    final picked = _selectedStockManagers.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toList();
    if (picked.isNotEmpty) return picked;
    if (_isUserTypeUser) {
      final id = defaultController.currentUserId.value;
      return [id > 0 ? id : -1];
    }
    if (defaultController.effectiveBranchCode > 0) {
      final ids = _stockManagerUsers.map((u) => u.counterMstId as int).toList();
      return ids.isEmpty ? [-1] : ids;
    }
    return null;
  }

  String get _stockManagerNames {
    if (_selectedStockManagers.isEmpty) return '';
    final items = _stockManagerItems;
    return _selectedStockManagers
        .map((v) => items.firstWhereOrNull((i) => i.value == v)?.label ?? v)
        .join(', ');
  }

  void _setStockView(StockView v) {
    _stockView.value = v;
    for (final src in _stockSources.values) {
      src.view = v;
      src.refresh();
    }
    setState(() {});
  }

  void _setWithStockOnly(bool v) {
    _withStockOnly.value = v;
    for (final src in _stockSources.values) {
      src.withStockOnly = v;
      src.refresh();
    }
    for (final src in _summarySources.values) {
      src.withStockOnly = v;
      src.refresh();
    }
    setState(() {});
  }

  /// Branch / spec filter of a stock summary, on the values of the loaded stock.
  Widget _summaryFilterDropdown(String label, String hint, String key, List<String> selected,
      void Function(StockSummaryReport src, List<String> values) apply) {
    final src = _summarySource;
    final values = src?.valuesOf(key) ?? const <String>[];
    return AppDropdown<String>(
      key: ValueKey('summary-$key-${src?.reportTitle}-${values.length}'),
      label: label,
      isMultiSelect: true,
      selectedValues: List<String>.from(selected),
      dropdownItems: values.map((v) => AppDropdownItem<String>(value: v, label: v)).toList(),
      hintText: hint,
      onMultiChanged: (vals) {
        final s = _summarySource;
        if (s == null) return;
        apply(s, List<String>.from(vals));
        s.refresh();
        setState(() {});
      },
    );
  }

  Widget _stockFilterDropdown(String label, String hint, String key, List<String> selected,
      void Function(StockReportDataGridSource src, List<String> values) apply) {
    final src = _stockSource;
    final values = src?.valuesOf(key) ?? const <String>[];
    return AppDropdown<String>(
      key: ValueKey('stock-$key-${src?.reportTitle}-${values.length}'),
      label: label,
      isMultiSelect: true,
      selectedValues: List<String>.from(selected),
      dropdownItems: values.map((v) => AppDropdownItem<String>(value: v, label: v)).toList(),
      hintText: hint,
      onMultiChanged: (vals) {
        final s = _stockSource;
        if (s == null) return;
        apply(s, List<String>.from(vals));
        s.refresh();
        setState(() {});
      },
    );
  }

  // ==================== TYPE / REPORT ====================

  Future<void> _loadReportMaster() async {
    await _reportMaster.load();
    if (!mounted) return;
    // keep the selection if it is still there, else pick the first type that has reports
    final sel = _selectedReport.value;
    if (sel != null && !_reportMaster.reports.any((r) => r.code == sel.code)) {
      _onReportChanged(null);
    }
    if (_selectedReportTypeCode.value == null ||
        !_reportMaster.types.any((t) => t.code == _selectedReportTypeCode.value)) {
      final firstWithReports = _reportMaster.types
          .firstWhereOrNull((t) => _reportMaster.reports.any((r) => r.typeCode == t.code));
      _selectedReportTypeCode.value =
          firstWithReports?.code ?? (_reportMaster.types.isEmpty ? null : _reportMaster.types.first.code);
    }
    setState(() {});
  }

  void _onTypeChanged(int? code) {
    if (code == _selectedReportTypeCode.value) return;
    _selectedReportTypeCode.value = code;
    _onReportChanged(null); // reports of the new type are shown, pick again
  }

  void _onReportChanged(ReportItem? report) {
    final wasAsOn = _isAsOnReport;
    // the column filters / sorting of the report being left must not stay on it
    if (report?.screenKey != _selectedTypeReport.value) {
      _clearGridFilters(_gridSource);
      // every report starts with nothing picked in its dropdown filters (= all)
      _clearDropdownFilters();
    }
    _selectedReport.value = report;
    _selectedTypeReport.value = report?.screenKey ?? '';
    // leaving an As On Date report: its date is not a To Date for other reports
    if (wasAsOn && !_isAsOnReport) {
      toDate = null;
      toDateController.clear();
    }
    // As On Date reports: the To Date is the "as on" date, today by default
    if (_isAsOnReport && toDate == null) {
      toDate = DateTime.now();
      toDateController.text = DateFormat('dd-MM-yyyy').format(toDate!);
    }
    _applyFilters();
    if (_isServerReport) _loadServerReport();
  }

  List<AppDropdownItem<int>> get _typeDropdownItems => _reportMaster.types.map((t) {
        final n = _reportMaster.reports.where((r) => r.typeCode == t.code).length;
        return AppDropdownItem<int>(
          value: t.code,
          label: t.name,
          subtitle: n == 0 ? 'No reports' : '$n report${n == 1 ? '' : 's'}',
        );
      }).toList();

  List<AppDropdownItem<int>> get _reportDropdownItems =>
      _reportMaster.reportsOfType(_selectedReportTypeCode.value).map((r) {
        String? sub;
        if (!r.isAvailable) {
          sub = 'Not available in web yet';
        } else if (r.heading.isNotEmpty && r.heading.toLowerCase() != r.name.toLowerCase()) {
          sub = r.heading;
        }
        return AppDropdownItem<int>(value: r.code, label: r.name, subtitle: sub);
      }).toList();

  void _showReport() {
    _applyFilters();
    if (_isServerReport) _loadServerReport();
  }

  /// Dropdown filters back to nothing selected (= all).
  void _clearDropdownFilters() {
    _selectedTypeParties.clear();
    _selectedTypeBrokers.clear();
    _selectedTypeRoughs.clear();
    _selectedManagers.clear();
    _selectedShapes.clear();
    _selectedClarities.clear();
    _selectedColors.clear();
    _selectedKapans.clear();
    _selectedExpenses.clear();
    _selectedExpGroups.clear();
    _selectedStatuses.clear();
    _selectedToManagers.clear();
    _selectedStockManagers.clear();
    _selectedBooks.clear();
    for (final src in _stockSources.values) {
      src.kinds = [];
      src.items = [];
      src.shapes = [];
      src.clarities = [];
      src.colors = [];
      src.roughTypes = [];
      src.invoices = [];
    }
    for (final src in _summarySources.values) {
      src.branches = [];
      src.roughTypes = [];
      src.shapes = [];
      src.clarities = [];
      src.colors = [];
    }
  }

  void _resetFilters() {
    // header (column) filters and sorting of the grid too
    _clearGridFilters(_gridSource);
    memoPendingDataGridSource.clearFilter();
    for (final src in _stockSources.values) {
      src.clearFilter();
    }
    for (final src in _summarySources.values) {
      src.clearFilter();
    }
    for (final src in _partySources.values) {
      src.clearFilter();
    }
    for (final src in _detailSources.values) {
      src.clearFilter();
    }
    _trialBalance.clear();
    for (final src in _trialBalanceSources.values) {
      src.clearFilter();
    }

    fromDate = null;
    toDate = null;
    fromDateController.clear();
    toDateController.clear();

    final hadManagers = _selectedStockManagers.isNotEmpty;
    _clearDropdownFilters();

    setState(() {});
    // As On Date report: back to today
    if (_isAsOnReport) _onReportChanged(_selectedReport.value);
    // Stock report: load again for every manager
    if (hadManagers && _isAnyStock) _loadServerReport();
    // Cash And Bank: all dates and books again
    if (_isCashBank || _isTrialBalance || _isTrialBalanceNew) _loadServerReport();
  }

  void _printPdf() {
    if (_isTrialBalanceNew) {
      _trialBalanceNew.exportToPdf();
    } else if (_isTrialBalance) {
      _trialBalance.exportToPdf();
    } else if (_isCashBank) {
      _cashBankSource.exportToPdf();
    } else if (_partySource != null) {
      _partySource!.exportToPdf();
    } else if (_detailSource != null) {
      _detailSource!.exportToPdf();
    } else if (_stockSource != null) {
      _stockSource!.exportToPdf(
          managers: _stockManagerNames.isEmpty ? (_isUserTypeUser ? 'My Stock' : '') : _stockManagerNames,
          info: _filterInfo);
    } else if (_summarySource != null) {
      _summarySource!.exportToPdf(
          managers: _stockManagerNames.isEmpty ? (_isUserTypeUser ? 'My Stock' : '') : _stockManagerNames,
          info: _filterInfo);
    } else {
      infoDialog(messageText: 'PDF Print is available for the Outstanding, Details, Party, Stock and Cash And Bank reports.');
    }
  }

  /// Filters used, for the Excel heading.
  List<String> get _filterInfo {
    final out = <String>[];
    String names(List<String> picked, List<AppDropdownItem<String>> items) =>
        picked.map((v) => items.firstWhereOrNull((i) => i.value == v)?.label ?? v).join(', ');
    final fmt = DateFormat('dd-MM-yyyy');
    if (_isCashBank || _isTrialBalance || _isTrialBalanceNew) {
      // dates and books are added by the report itself
      for (final f in _activeFilters) {
        final def = _filterDef(f);
        if (f == _RF.bank || def == null || def.selected == null || def.selected!.isEmpty) continue;
        out.add('${def.label}: ${names(def.selected!, def.items)}');
      }
      return out;
    }
    if (!_isStockReport && !_isPartyReport && (fromDate != null || toDate != null)) {
      out.add('Date: ${fromDate != null ? fmt.format(fromDate!) : '...'} to ${toDate != null ? fmt.format(toDate!) : '...'}');
    }
    final summary = _summarySource;
    if (summary != null) {
      out.add('Manager: ${_stockManagerNames.isEmpty ? (_isUserTypeUser ? 'My Stock' : 'All Managers') : _stockManagerNames}');
      void add(String label, List<String> v) {
        if (v.isNotEmpty) out.add('$label: ${v.join(', ')}');
      }
      add('Branch', summary.branches);
      add('Rough Type', summary.roughTypes);
      add('Shape', summary.shapes);
      add('Clarity', summary.clarities);
      add('Color', summary.colors);
      return out;
    }
    final stock = _stockSource;
    if (stock != null) {
      out.add('Manager: ${_stockManagerNames.isEmpty ? (_isUserTypeUser ? 'My Stock' : 'All Managers') : _stockManagerNames}');
      void add(String label, List<String> v) {
        if (v.isNotEmpty) out.add('$label: ${v.join(', ')}');
      }
      add('Type', stock.kinds);
      add('Rough Type / Shape', stock.items);
      add('Shape', stock.shapes);
      add('Clarity', stock.clarities);
      add('Color', stock.colors);
      add('Rough Type', stock.roughTypes);
      add('Invoice', stock.invoices);
      if (!stock.withStockOnly) out.add('All Groups');
      return out;
    }
    for (final f in _activeFilters) {
      final def = _filterDef(f);
      if (def == null || def.selected == null || def.selected!.isEmpty) continue;
      out.add('${def.label}: ${names(def.selected!, def.items)}');
    }
    return out;
  }

  void _exportExcel() {
    final info = _filterInfo;
    if (_isTrialBalanceNew) {
      _trialBalanceNew.exportToExcel(info: info);
    } else if (_isTrialBalance) {
      _trialBalance.exportToExcel(info: info);
    } else if (_isCashBank) {
      _cashBankSource.exportToExcel(info: info);
    } else if (_partySource != null) {
      _partySource!.exportToExcel(info: info);
    } else if (_detailSource != null) {
      _detailSource!.exportToExcel(info: info);
    } else if (_stockSource != null) {
      _stockSource!.exportToExcel(info: info);
    } else if (_summarySource != null) {
      _summarySource!.exportToExcel(info: info);
    } else if (_isMemoPending) {
      memoPendingDataGridSource.exportToExcel(info: info);
    } else {
      infoDialog(messageText: 'Please select a report first.');
    }
  }

  void _exitScreen() {
    tabController.removeTab(tabController.currentIndex.value);
  }

  Future<void> _pickFromDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: fromDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        fromDate = picked;
        fromDateController.text = DateFormat('dd-MM-yyyy').format(picked);
      });
      _applyFilters();
      // Cash And Bank: opening balance and rows are worked out for the dates
      if (_isCashBank || _isTrialBalance || _isTrialBalanceNew) _loadServerReport();
    }
  }

  Future<void> _pickToDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: toDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        toDate = picked;
        toDateController.text = DateFormat('dd-MM-yyyy').format(picked);
      });
      _applyFilters();
      // As On Date report: balances are worked out again for the new date
      if (_isAsOnReport || _isCashBank || _isTrialBalance || _isTrialBalanceNew) _loadServerReport();
    }
  }

  int get _recordCount {
    switch (_selectedTypeReport.value) {
      case 'MEMO PENDING':
        return memoPendingDataGridSource.rows.length;
      case 'CASH BANK':
        return _cashBankSource.rows.length;
      case 'TRIAL BALANCE TYPEWISE':
        return _trialBalance.types.length;
      case 'TRIAL BALANCE':
      case 'TRIAL BALANCE NEW':
        return _trialBalanceNew.rows.length;
      default:
        return _partySource?.rows.length ??
            _detailSource?.rows.length ??
            _stockSource?.rows.length ??
            _summarySource?.groups.length ??
            0;
    }
  }

  List<AppDropdownItem<String>> get multiDropdownItemsParty {
    return defaultController.partyMstList
        .where((partyType) =>
            (partyType.typeCode == 1 || partyType.typeCode == 2) &&
            partyType.companyCode == defaultController.companyCode.value)
        .map((partyType) {
      return AppDropdownItem<String>(
        value: partyType.partyCode.toString(),
        label: partyType.partyName ?? '',
      );
    }).toList();
  }

  List<AppDropdownItem<String>> get multiDropdownItemsBroker {
    return defaultController.partyMstList
        .where((partyType) =>
            partyType.typeCode == 5 &&
            partyType.companyCode == defaultController.companyCode.value)
        .map((partyType) {
      return AppDropdownItem<String>(
        value: partyType.partyCode.toString(),
        label: partyType.partyName ?? '',
      );
    }).toList();
  }

  List<AppDropdownItem<String>> get dropdownItemsRough {
    return defaultController.roughModel.map((rough) {
      return AppDropdownItem<String>(
        value: rough.roughTypeCode.toString(),
        label: rough.roughTypeName ?? '',
      );
    }).toList();
  }

  // ==================== DROPDOWN FILTERS (after the To Date) ====================

  /// Every party of the company (Cash And Bank: other party of the entry;
  /// Trial Balance: one line per party, any type).
  List<AppDropdownItem<String>> get _allPartyItems => defaultController.partyMstList
      .where((p) => p.companyCode == defaultController.companyCode.value && p.partyCode != null)
      .map((p) => AppDropdownItem<String>(value: p.partyCode.toString(), label: p.partyName ?? ''))
      .toList();

  /// Every user (Manager of the entry = the user who saved it).
  List<AppDropdownItem<String>> get _allManagerItems =>
      defaultController.userModelList.where((u) => u.counterMstId != null).map((u) {
        final id = u.counterMstId as int;
        final name = (u.userName ?? '').toString().trim();
        final login = (u.loginName ?? '').toString().trim();
        return AppDropdownItem<String>(
            value: id.toString(), label: name.isNotEmpty ? name : (login.isNotEmpty ? login : 'User #$id'));
      }).toList();

  List<AppDropdownItem<String>> get _shapeItems => defaultController.shapeModelList
      .where((m) => m.shapeCode != null)
      .map((m) => AppDropdownItem<String>(value: m.shapeCode.toString(), label: m.shapeName ?? ''))
      .toList();

  List<AppDropdownItem<String>> get _clarityItems => defaultController.clarityModelList
      .where((m) => m.clarityMstID != null)
      .map((m) => AppDropdownItem<String>(value: m.clarityMstID.toString(), label: m.clarityName ?? ''))
      .toList();

  List<AppDropdownItem<String>> get _colorItems => defaultController.colorModelList
      .where((m) => m.colorCode != null)
      .map((m) => AppDropdownItem<String>(value: m.colorCode.toString(), label: m.colorName ?? ''))
      .toList();

  List<AppDropdownItem<String>> get _expenseItems => defaultController.expenseModelList
      .where((m) => m.expMstId != null)
      .map((m) => AppDropdownItem<String>(
          value: m.expMstId.toString(), label: m.expName ?? '', subtitle: m.expGroupName))
      .toList();

  List<AppDropdownItem<String>> get _expGroupItems => defaultController.expenseGroupModelList
      .where((m) => m.expGroupCode != null)
      .map((m) => AppDropdownItem<String>(value: m.expGroupCode.toString(), label: m.expGroupName ?? ''))
      .toList();

  /// Status of a transfer item (Transfer Confirm screen).
  static final List<AppDropdownItem<String>> _statusItems = [
    AppDropdownItem<String>(value: 'Pending', label: 'Pending', subtitle: 'Not confirmed yet'),
    AppDropdownItem<String>(value: 'Confirm', label: 'Confirm', subtitle: 'Confirmed by the To Manager'),
  ];

  List<AppDropdownItem<String>> get _kapanItems => (_detailSource?.kapanValues ?? const <String>[])
      .map((k) => AppDropdownItem<String>(value: k, label: k))
      .toList();

  /// Label, picked values and items of a dropdown filter (null = stock spec
  /// filter, built by [_stockFilterDropdown]).
  _FilterDef? _filterDef(_RF f) {
    final serverParty = _isCashBank || _isTrialBalance || _isTrialBalanceNew;
    switch (f) {
      case _RF.party:
        return _FilterDef('Party', 'All Parties...', _selectedTypeParties,
            serverParty ? _allPartyItems : multiDropdownItemsParty);
      case _RF.bank:
        return _FilterDef('Bank / Cash', 'All Books...', _selectedBooks, _bookItems);
      case _RF.broker:
        return _FilterDef('Broker', 'All Brokers...', _selectedTypeBrokers, multiDropdownItemsBroker);
      case _RF.status:
        return _FilterDef('Status', 'Pending + Confirm...', _selectedStatuses, _statusItems);
      case _RF.manager:
        if (_detailSource?.isTransfer ?? false) {
          return _FilterDef('From Manager', 'All Managers...', _selectedManagers, _allManagerItems);
        }
        return _isAnyStock
            ? _FilterDef('Manager', _isUserTypeUser ? 'My Stock' : 'All Managers...', _selectedStockManagers,
                _stockManagerItems)
            : _FilterDef('Manager', 'All Managers...', _selectedManagers, _allManagerItems);
      case _RF.toManager:
        return _FilterDef('To Manager', 'All Managers...', _selectedToManagers, _allManagerItems);
      case _RF.kno:
        return _FilterDef('Kapan No', 'All Kapans...', _selectedKapans, _kapanItems);
      case _RF.roughType:
        return _isAnyStock
            ? null
            : _FilterDef('Rough Type', 'All Rough Types...', _selectedTypeRoughs, dropdownItemsRough);
      case _RF.shape:
        return _isAnyStock ? null : _FilterDef('Shape', 'All Shapes...', _selectedShapes, _shapeItems);
      case _RF.clarity:
        return _isAnyStock
            ? null
            : _FilterDef('Clarity', 'All Clarities...', _selectedClarities, _clarityItems);
      case _RF.color:
        return _isAnyStock ? null : _FilterDef('Color', 'All Colors...', _selectedColors, _colorItems);
      case _RF.expense:
        return _FilterDef('Expense', 'All Expenses...', _selectedExpenses, _expenseItems);
      case _RF.expGroup:
        return _FilterDef('Exp Group', 'All Groups...', _selectedExpGroups, _expGroupItems);
      case _RF.stockType:
      case _RF.stockItem:
      case _RF.stockInvoice:
      case _RF.stockBranch:
        return null;
    }
  }

  /// A picked value changed: reports filtered on the server load again, the
  /// others filter the loaded rows.
  void _onDropdownFilterChanged() {
    if (_serverFiltered) {
      _loadServerReport();
    } else {
      _applyFilters();
    }
  }

  Widget _filterField(_RF f) {
    // Stock summaries: Branch / spec filters on the values of the loaded stock
    if (_isStockSummary && f != _RF.manager) {
      final sm = _summarySource!;
      switch (f) {
        case _RF.stockBranch:
          return _summaryFilterDropdown('Branch', 'All Branches...', 'BranchName', sm.branches, (s, v) => s.branches = v);
        case _RF.roughType:
          return _summaryFilterDropdown(
              'Rough Type', 'All Rough Types...', 'RoughType', sm.roughTypes, (s, v) => s.roughTypes = v);
        case _RF.shape:
          return _summaryFilterDropdown('Shape', 'All Shapes...', 'Shape', sm.shapes, (s, v) => s.shapes = v);
        case _RF.clarity:
          return _summaryFilterDropdown('Clarity', 'All Clarities...', 'Clarity', sm.clarities, (s, v) => s.clarities = v);
        case _RF.color:
          return _summaryFilterDropdown('Color', 'All Colors...', 'Color', sm.colors, (s, v) => s.colors = v);
        default:
          return const SizedBox.shrink();
      }
    }
    // Rough / Polish / All Stock: spec filters on the values of the loaded stock
    if (_isStockReport && f != _RF.manager) {
      final st = _stockSource!;
      switch (f) {
        case _RF.stockType:
          return _stockFilterDropdown('Type', 'Rough + Polish...', 'Kind', st.kinds, (s, v) => s.kinds = v);
        case _RF.stockItem:
          return _stockFilterDropdown('Rough Type / Shape', 'All Items...', 'Item', st.items, (s, v) => s.items = v);
        case _RF.shape:
          return _stockFilterDropdown('Shape', 'All Shapes...', 'Shape', st.shapes, (s, v) => s.shapes = v);
        case _RF.clarity:
          return _stockFilterDropdown('Clarity', 'All Clarities...', 'Clarity', st.clarities, (s, v) => s.clarities = v);
        case _RF.color:
          return _stockFilterDropdown('Color', 'All Colors...', 'Color', st.colors, (s, v) => s.colors = v);
        case _RF.roughType:
          return _stockFilterDropdown(
              'Rough Type', 'All Rough Types...', 'RoughType', st.roughTypes, (s, v) => s.roughTypes = v);
        case _RF.stockInvoice:
          return _stockFilterDropdown('Invoice', 'All Invoices...', 'InvoiceNo', st.invoices, (s, v) => s.invoices = v);
        default:
          return const SizedBox.shrink();
      }
    }
    return Obx(() {
      final def = _filterDef(f);
      if (def == null || def.selected == null) return const SizedBox.shrink();
      final selected = def.selected!;
      final picked = selected.toList(); // read here so the field rebuilds
      // the book list is filled by the first load
      final booksLoaded = f == _RF.bank ? _cashBankApi.books.length : 0;
      return AppDropdown<String>(
        key: ValueKey('rf-${f.name}-${_selectedTypeReport.value}-${def.items.length}-$booksLoaded'),
        label: def.label,
        isMultiSelect: true,
        selectedValues: picked,
        dropdownItems: def.items,
        hintText: def.hint,
        onMultiChanged: (values) {
          selected.assignAll(values);
          _onDropdownFilterChanged();
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => AppKeyboardShortcutHandler(
        onSave: _showReport,
        onCancel: _resetFilters,
        onPrint: _printPdf,
        onExit: _exitScreen,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              if (widget.showHeader) const Header(title: 'Reports & Inquiries'),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFiltersCard(),
                      const SizedBox(height: 8),
                      _buildActionBar(),
                      const SizedBox(height: 8),
                      Expanded(child: _buildDataGridCard()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFiltersCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.filter_alt_rounded, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Report Selection & Filter Parameters',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Obx(() => _selectedReport.value != null
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _selectedReport.value!.name,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : const SizedBox.shrink()),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final typeField = Obx(
                () => AppDropdown<int>(
                  key: ValueKey('type-${_selectedReportTypeCode.value}-${_reportMaster.types.length}'),
                  label: 'Type *',
                  value: _selectedReportTypeCode.value,
                  hintText: _reportMaster.isLoading.value ? 'Loading...' : 'Select Type...',
                  prefixIcon: Icon(Icons.category_outlined, size: 16, color: AppColors.primary),
                  dropdownItems: _typeDropdownItems,
                  onChanged: _onTypeChanged,
                ),
              );

              final reportField = Obx(() {
                final items = _reportDropdownItems;
                final typeChosen = _selectedReportTypeCode.value != null;
                return AppDropdown<int>(
                  key: ValueKey('report-${_selectedReportTypeCode.value}-${_selectedReport.value?.code}-${items.length}'),
                  label: 'Report *',
                  value: _selectedReport.value?.code,
                  hintText: _reportMaster.isLoading.value
                      ? 'Loading...'
                      : !typeChosen
                          ? 'Select Type first'
                          : items.isEmpty
                              ? 'No reports in this type'
                              : 'Select Report...',
                  isEnabled: typeChosen && items.isNotEmpty,
                  prefixIcon: Icon(Icons.analytics_outlined, size: 16, color: AppColors.primary),
                  dropdownItems: items,
                  onChanged: (code) =>
                      _onReportChanged(_reportMaster.reports.firstWhereOrNull((r) => r.code == code)),
                );
              });

              final bool asOn = _isAsOnReport;
              // Stock reports: stock as of now, dates not used
              final bool stock = _isAnyStock;
              final fromDateField = AppTextField(
                label: 'From Date',
                controller: fromDateController,
                readOnly: true,
                // As On Date reports use only the To Date ("As On Date")
                enabled: !asOn && !stock,
                hintText: (asOn || stock) ? 'Not used' : null,
                onTap: (asOn || stock) ? null : _pickFromDate,
                prefixIcon: Icon(Icons.calendar_today_rounded, size: 15, color: AppColors.textMuted),
                suffixIcon: fromDate != null
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 15),
                        onPressed: () {
                          setState(() {
                            fromDate = null;
                            fromDateController.clear();
                          });
                          _applyFilters();
                          if (_isCashBank || _isTrialBalance || _isTrialBalanceNew) _loadServerReport();
                        },
                      )
                    : null,
              );

              final toDateField = AppTextField(
                label: asOn ? 'As On Date' : 'To Date',
                controller: toDateController,
                readOnly: true,
                enabled: !stock,
                hintText: stock ? 'Not used' : null,
                onTap: stock ? null : _pickToDate,
                prefixIcon: Icon(Icons.calendar_today_rounded, size: 15, color: AppColors.textMuted),
                suffixIcon: toDate != null && !asOn
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 15),
                        onPressed: () {
                          setState(() {
                            toDate = null;
                            toDateController.clear();
                          });
                          _applyFilters();
                          if (_isCashBank || _isTrialBalance || _isTrialBalanceNew) _loadServerReport();
                        },
                      )
                    : null,
              );

              // Dropdown filters of this report, right after the To Date
              // (only the ones the report uses; nothing picked = all)
              final filterFields = _activeFilters.map(_filterField).toList();
              final fields = <Widget>[typeField, reportField, fromDateField, toDateField, ...filterFields];

              const gap = 12.0;
              final w = constraints.maxWidth;
              final int perRow = ((w + gap) / (190 + gap)).floor().clamp(1, 8).toInt();
              final fieldWidth = ((w - gap * (perRow - 1)) / perRow).floorToDouble();
              return Wrap(
                spacing: gap,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [for (final f in fields) SizedBox(width: fieldWidth, child: f)],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar() {
    return Obx(() {
      final isPdfSupported = _isServerReport;
      // every report with a grid (Memo Pending too)
      final bool isExcelSupported = _isServerReport || _isMemoPending;
      // read here so the bar rebuilds when they change
      final bool partyWise = _partyWise.value;
      final bool pendingOnly = _pendingOnly.value;
      final bool invoiceWise = _invoiceWise.value;
      final bool partyLoading = (_isPartyReport && _partyApi.isLoading.value) ||
          (_isDetailsReport && _detailsApi.isLoading.value) ||
          (_isAnyStock && _stockApi.isLoading.value) ||
          (_isCashBank && _cashBankApi.isLoading.value) ||
          (_isTrialBalance && _trialBalanceApi.isLoading.value) ||
          (_isTrialBalanceNew && _trialBalanceNewApi.isLoading.value);
      final StockView stockView = _stockView.value;
      final bool withStockOnly = _withStockOnly.value;
      final stockSrc = _stockSource;
      final summarySrc = _summarySource;
      final bool allowAllInvoices = _partySource?.allowAllInvoices ?? false;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 750;

            final buttons = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppButton(
                  text: 'Show Report',
                  icon: Icons.search_rounded,
                  variant: AppButtonVariant.primary,
                  isLoading: partyLoading,
                  onPressed: _showReport,
                ),
                AppButton(
                  text: 'Reset Filters',
                  icon: Icons.refresh_rounded,
                  variant: AppButtonVariant.secondary,
                  onPressed: _resetFilters,
                ),
                if (isPdfSupported)
                  AppButton(
                    text: 'Print PDF',
                    icon: Icons.print_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: _printPdf,
                  ),
                if (isExcelSupported)
                  AppButton(
                    text: 'Export Excel',
                    icon: Icons.grid_on_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: _exportExcel,
                  ),
                AppButton(
                  text: 'Exit',
                  icon: Icons.close_rounded,
                  variant: AppButtonVariant.danger,
                  onPressed: _exitScreen,
                ),
              ],
            );

            final recordBadge = _selectedTypeReport.value.isNotEmpty
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.tableRowAlt,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.format_list_bulleted_rounded, size: 14, color: AppColors.textMuted),
                        const SizedBox(width: 6),
                        Text(
                          'Total Records: $_recordCount',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink();

            final Widget? partyOptions = _isPartyReport
                ? Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _optionChip('Invoice Wise', !partyWise, () => _setPartyWise(false)),
                      _optionChip('Party Wise', partyWise, () => _setPartyWise(true)),
                      if (allowAllInvoices) ...[
                        const SizedBox(width: 6),
                        _optionChip('Pending Only', pendingOnly, () => _setPendingOnly(true)),
                        _optionChip('All Invoices', !pendingOnly, () => _setPendingOnly(false)),
                      ],
                    ],
                  )
                : stockSrc != null
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (!_isUserTypeUser)
                            _optionChip('Manager Wise', stockView == StockView.managerWise,
                                () => _setStockView(StockView.managerWise)),
                          _optionChip(stockSrc.all ? 'Item Wise' : (stockSrc.polish ? 'Spec Wise' : 'Invoice Wise'),
                              stockView == StockView.combined, () => _setStockView(StockView.combined)),
                          _optionChip(
                              stockSrc.all ? 'Type Wise' : (stockSrc.polish ? 'Shape / Clarity' : 'Rough Type Wise'),
                              stockView == StockView.summary,
                              () => _setStockView(StockView.summary)),
                          const SizedBox(width: 6),
                          _optionChip('With Stock', withStockOnly, () => _setWithStockOnly(true)),
                          _optionChip('All Groups', !withStockOnly, () => _setWithStockOnly(false)),
                        ],
                      )
                : summarySrc != null
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _optionChip('With Stock', withStockOnly, () => _setWithStockOnly(true)),
                          _optionChip('All Groups', !withStockOnly, () => _setWithStockOnly(false)),
                        ],
                      )
                : (_detailSource?.canSwitchView ?? false)
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _optionChip('Item Wise', !invoiceWise, () => _setInvoiceWise(false)),
                          _optionChip('${_detailSource?.docWord ?? 'Invoice'} Wise', invoiceWise,
                              () => _setInvoiceWise(true)),
                        ],
                      )
                    : null;

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buttons,
                  if (partyOptions != null) ...[
                    const SizedBox(height: 8),
                    partyOptions,
                  ],
                  if (_selectedTypeReport.value.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerLeft, child: recordBadge),
                  ],
                ],
              );
            }

            return Row(
              children: [
                buttons,
                if (partyOptions != null) ...[
                  const SizedBox(width: 16),
                  Flexible(child: partyOptions),
                ],
                const Spacer(),
                recordBadge,
              ],
            );
          },
        ),
      );
    });
  }

  Widget _buildDataGridCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Obx(() {
          final selected = _selectedReport.value;
          if (selected != null && _selectedTypeReport.value.isEmpty) {
            return _reportPlaceholder(
              Icons.construction_rounded,
              selected.name,
              'This report is not available in the web app yet.',
            );
          }
          if (selected == null && _reportMaster.error.value.isNotEmpty) {
            return _reportPlaceholder(Icons.error_outline_rounded, 'Report list not loaded', _reportMaster.error.value,
                onRetry: _loadReportMaster);
          }
          if (_selectedTypeReport.value.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.analytics_outlined, size: 54, color: AppColors.textMuted.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  Text(
                    'No Report Selected',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Please select a Type and then a Report from the dropdowns above.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            );
          }

          switch (_selectedTypeReport.value) {
            case 'MEMO PENDING':
              return _buildMemoPendingDataGrid();
            case 'CASH BANK':
              return _buildCashBankGrid();
            case 'TRIAL BALANCE TYPEWISE':
              return _buildTrialBalanceGrid();
            case 'TRIAL BALANCE':
            case 'TRIAL BALANCE NEW':
              return _buildTrialBalanceNewGrid();
            default:
              if (_stockSource != null) return _buildStockReportGrid(_stockSource!);
              if (_summarySource != null) return _buildStockSummaryGrid(_summarySource!);
              if (_partySource != null) return _buildPartyOutstandingDataGrid(_partySource!);
              if (_detailSource != null) return _buildDetailsDataGrid(_detailSource!);
              // WebKey set in the database but no screen for it in this app version
              return _reportPlaceholder(
                Icons.construction_rounded,
                selected?.name ?? _selectedTypeReport.value,
                'This report is not available in the web app yet.',
              );
          }
        }),
      ),
    );
  }

  Widget _gridHeader(String label, {Alignment alignment = Alignment.center}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      alignment: alignment,
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildStockReportGrid(StockReportDataGridSource src) {
    return Obx(() {
      final loading = _stockApi.isLoading.value;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (src.loaded && !src.hasData) {
        return _reportPlaceholder(
            Icons.inventory_2_outlined, src.reportTitle, 'No stock found for the selected managers.');
      }
      final columns = src.currentColumns.map((c) => c.label).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppDataGrid(
              // new columns when the view changes
              key: ValueKey('${src.reportTitle}-${src.view}-${columns.length}'),
              controller: _dataGridController,
              source: src,
              columnWidthMode: ColumnWidthMode.fill,
              rowHeight: 25,
              headerRowHeight: 30,
              allowSorting: true,
              allowMultiColumnSorting: true,
              showSortNumbers: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              selectionMode: SelectionMode.singleDeselect,
              columns: <GridColumn>[
                for (final c in columns)
                  GridColumn(columnName: c, label: _gridHeader(c, alignment: src.alignOf(c))),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: <GridSummaryColumn>[
                    GridSummaryColumn(name: 'count', columnName: columns.first, summaryType: GridSummaryType.count),
                    for (final c in src.summedColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
            ),
          ),
          if (src.warnings.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: const Color(0xFFFFF7ED),
              child: Text(
                src.warnings.join('  '),
                style: const TextStyle(fontSize: 11, color: Color(0xFFC2410C), fontWeight: FontWeight.w600),
              ),
            ),
          _noteBar('Stock Wt = Pur Wt + Import Wt (polish) + Trf In Wt - Trf Out Wt - Sale Wt - Memo Wt '
              '(memo not received back). Same stock as the Pen Wt on the Sale, Memo Issue and Transfer screens. '
              'Transfer In counts after Confirm. Avg Rate = average purchase rate of the stock left.'),
        ],
      );
    });
  }

  Widget _buildStockSummaryGrid(StockSummaryReport src) {
    return Obx(() {
      final loading = _stockApi.isLoading.value;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (src.loaded && !src.hasData) {
        return _reportPlaceholder(
            Icons.inventory_2_outlined, src.reportTitle, 'No stock found for the selected managers.');
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: StockSummaryView(report: src)),
          if (src.warnings.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: const Color(0xFFFFF7ED),
              child: Text(
                src.warnings.join('  '),
                style: const TextStyle(fontSize: 11, color: Color(0xFFC2410C), fontWeight: FontWeight.w600),
              ),
            ),
          _noteBar('Click a ${src.branchWise ? 'branch' : 'manager'} to see its stock lines (same columns as the '
              '${src.polish ? 'Polish' : 'Rough'} Stock report). Stock Wt = Pur Wt + Import Wt (polish) + Trf In Wt '
              '- Trf Out Wt - Sale Wt - Memo Wt (memo not received back). Branch = branch of the manager in User Master. '
              'Avg Rate = average purchase rate of the stock left.'),
        ],
      );
    });
  }

  Widget _buildCashBankGrid() {
    return Obx(() {
      final loading = _cashBankApi.isLoading.value;
      final src = _cashBankSource;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (src.loaded && !src.hasData) {
        return _reportPlaceholder(Icons.account_balance_wallet_outlined, src.reportTitle,
            'No Cash / Bank entries for the selected dates and books.\n${src.openingText}');
      }
      final columns = src.columnNames;
      final band = Color.lerp(AppColors.tableRowAlt, AppColors.primary, 0.08);
      Widget bandCell(String text) => Container(
            alignment: Alignment.center,
            color: band,
            child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // opening / closing balance of the period
          Expanded(
            child: AppDataGrid(
              key: const ValueKey('cash-bank-grid'),
              controller: _dataGridController,
              source: src,
              columnWidthMode: ColumnWidthMode.fill,
              rowHeight: 25,
              headerRowHeight: 30,
              allowSorting: true,
              allowMultiColumnSorting: true,
              showSortNumbers: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              selectionMode: SelectionMode.singleDeselect,
              stackedHeaderRows: [
                StackedHeaderRow(cells: [
                  StackedHeaderCell(columnNames: const ['Date', 'Book', 'Party'], child: bandCell('MAIN')),
                  StackedHeaderCell(
                      columnNames: const [CashBankDataGridSource.colPayDollar, CashBankDataGridSource.colPayRs],
                      child: bandCell('Payment')),
                  StackedHeaderCell(
                      columnNames: const [CashBankDataGridSource.colRecDollar, CashBankDataGridSource.colRecRs],
                      child: bandCell('Receive')),
                  StackedHeaderCell(
                      columnNames: const [CashBankDataGridSource.colBalDollar, CashBankDataGridSource.colBalRs],
                      child: bandCell('Balance')),
                  StackedHeaderCell(columnNames: const ['Remarks1', 'Remarks2'], child: bandCell('Remarks')),
                ]),
              ],
              columns: <GridColumn>[
                for (final c in columns)
                  GridColumn(columnName: c, label: _gridHeader(src.headerOf(c), alignment: src.alignOf(c))),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: <GridSummaryColumn>[
                    GridSummaryColumn(name: 'count', columnName: columns.first, summaryType: GridSummaryType.count),
                    for (final c in CashBankDataGridSource.summedColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                    // closing balance (not a sum)
                    for (final c in CashBankDataGridSource.balanceColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
            ),
          ),
          _noteBar('Payment = money paid out of the Cash / Bank book (Udhar on the Payment screen).  '
              'Receive = money received into it (Jama).  Balance = Opening + Receive - Payment, running over the '
              'selected books.  Opening = book opening balance + entries before the From Date.'),
        ],
      );
    });
  }

  // ==================== TRIAL BALANCE ====================

  Widget _buildTrialBalanceGrid() {
    return Obx(() {
      final loading = _trialBalanceApi.isLoading.value;
      final src = _trialBalance;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (src.loaded && !src.hasData) {
        return _reportPlaceholder(Icons.account_balance_outlined, src.reportTitle,
            'No closing balances for the selected dates.');
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: TrialBalanceView(report: src)),
          _noteBar('Closing = party opening balance (Party Master) + every ledger entry up to the To Date. '
              'More than zero = Dr, less than zero = Cr. Click a type to see its parties.'),
        ],
      );
    });
  }

  Widget _buildTrialBalanceNewGrid() {
    return Obx(() {
      final loading = _trialBalanceNewApi.isLoading.value;
      final src = _trialBalanceNew;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (src.loaded && !src.hasData) {
        return _reportPlaceholder(Icons.account_balance_outlined, src.reportTitle,
            'No balances or entries for the selected dates.');
      }
      final columns = src.columnNames;
      final band = Color.lerp(AppColors.tableRowAlt, AppColors.primary, 0.08);
      Widget bandCell(String text) => Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            color: band,
            child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppDataGrid(
              key: ValueKey('trial-balance-grid-${src.reportTitle}'),
              controller: _dataGridController,
              source: src,
              columnWidthMode: ColumnWidthMode.fill,
              rowHeight: 25,
              headerRowHeight: 30,
              allowSorting: true,
              allowMultiColumnSorting: true,
              showSortNumbers: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              selectionMode: SelectionMode.singleDeselect,
              stackedHeaderRows: [
                StackedHeaderRow(cells: [
                  StackedHeaderCell(columnNames: TrialBalanceNewDataGridSource.detailsColumns, child: bandCell('DETAILS')),
                  StackedHeaderCell(
                      columnNames: TrialBalanceNewDataGridSource.openingColumns, child: bandCell('OPENING BALANCE')),
                  StackedHeaderCell(
                      columnNames: TrialBalanceNewDataGridSource.transactionColumns, child: bandCell('TRANSACTION')),
                  StackedHeaderCell(
                      columnNames: TrialBalanceNewDataGridSource.closingColumns, child: bandCell('CLOSING BALANCE')),
                ]),
              ],
              columns: <GridColumn>[
                for (final c in columns)
                  GridColumn(columnName: c, label: _gridHeader(src.headerOf(c), alignment: src.alignOf(c))),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: <GridSummaryColumn>[
                    GridSummaryColumn(name: 'count', columnName: 'Party', summaryType: GridSummaryType.count),
                    for (final c in TrialBalanceNewDataGridSource.summedColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
            ),
          ),
          _noteBar('Opening = party opening balance (Party Master) + entries before the From Date.  '
              'Transaction = entries from the From Date to the To Date.  '
              'Closing = Opening + Transaction (more than zero = Dr, less than zero = Cr).  Rs and \$ separately.'
              '${src.allParties ? '  Every party is listed.' : '  Parties with a zero closing balance are not shown.'}'),
        ],
      );
    });
  }

  Widget _buildMemoPendingDataGrid() {
    return AppDataGrid(
      controller: _dataGridController,
      source: memoPendingDataGridSource,
      columnWidthMode: ColumnWidthMode.fill,
      rowHeight: 25,
      headerRowHeight: 30,
      allowSorting: true,
      allowMultiColumnSorting: true,
      showSortNumbers: true,
      allowFiltering: true,
      allowColumnsResizing: true,
      selectionMode: SelectionMode.singleDeselect,
      columns: <GridColumn>[
        GridColumn(columnName: 'Id', label: _gridHeader('ID', alignment: Alignment.center)),
        GridColumn(columnName: 'Date', label: _gridHeader('Date', alignment: Alignment.center)),
        GridColumn(columnName: 'Rough', label: _gridHeader('Rough', alignment: Alignment.centerLeft)),
        GridColumn(columnName: 'Iss Wt', label: _gridHeader('Iss Wt', alignment: Alignment.centerRight)),
        GridColumn(columnName: 'Rate', label: _gridHeader('Rate', alignment: Alignment.centerRight)),
        GridColumn(columnName: 'Amount', label: _gridHeader('Amount', alignment: Alignment.centerRight)),
        GridColumn(columnName: 'Party', label: _gridHeader('Party', alignment: Alignment.centerLeft)),
        GridColumn(columnName: 'Broker', label: _gridHeader('Broker', alignment: Alignment.centerLeft)),
      ],
    );
  }

  // ==================== PARTY PAYABLE / RECEIVABLE ====================

  void _setPartyWise(bool v) {
    _partyWise.value = v;
    for (final src in _partySources.values) {
      src.setPartyWise(v);
    }
    setState(() {});
  }

  void _setPendingOnly(bool v) {
    _pendingOnly.value = v;
    for (final src in _partySources.values) {
      src.setPendingOnly(v);
    }
    setState(() {});
  }

  void _setInvoiceWise(bool v) {
    _invoiceWise.value = v;
    for (final src in _detailSources.values) {
      src.setInvoiceWise(v);
    }
    setState(() {});
  }

  Widget _optionChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textPrimary,
          )),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: (_) => onTap(),
    );
  }

  /// One line under the grid that says how the numbers are worked out.
  Widget _partyReportNote(PartyOutstandingDataGridSource src) {
    final what = !src.isPayable
        ? 'Polish Sale invoices - amount the party has to pay us.'
        : src.purchaseType == 'ROUGH'
            ? 'Rough Purchase invoices - amount we have to pay the party.'
            : src.purchaseType == 'POLISH'
                ? 'Polish Purchase invoices - amount we have to pay the party.'
                : 'Rough Purchase + Polish Purchase invoices - amount we have to pay the party.';
    final paid = src.isPayable ? 'Paid' : 'Received';
    final asOnText = src.asOn
        ? '  As On ${DateFormat('dd-MM-yyyy').format(src.loadedAsOn ?? toDate ?? DateTime.now())}: only invoices and '
            'payments up to that date are counted, overdue days are counted up to that date.'
        : '';
    return _noteBar('$what  Balance = Invoice Amt - $paid Amt (payments from the Payment screen).  '
        'Overdue Days = days after the Due Date with balance left.$asOnText');
  }

  /// Invoices whose party ledger adds up to a different amount (old duplicate
  /// ledger rows from edits made before the single save).
  Widget _ledgerWarning(PartyOutstandingDataGridSource src) {
    final list = src.ledgerMismatches;
    final names = list.take(6).map((r) => r.invoiceNo).join(', ');
    final more = list.length > 6 ? ' and ${list.length - 6} more' : '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      color: const Color(0xFFFFF7ED),
      child: Text(
        '${list.length} invoice(s) have extra old entries in the party ledger: $names$more. '
        'Invoice Amt here is the invoice amount; the Payment screen still shows the ledger amount for these.',
        style: const TextStyle(fontSize: 11, color: Color(0xFFC2410C), fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _noteBar(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      color: AppColors.tableRowAlt,
      child: Text(text, style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
    );
  }

  Widget _buildDetailsDataGrid(TradeDetailsDataGridSource src) {
    return Obx(() {
      final loading = _detailsApi.isLoading.value;
      if (loading && !src.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final columns = src.currentColumns.map((c) => c.label).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppDataGrid(
              // new columns when the view changes
              key: ValueKey('${src.reportTitle}-${src.invoiceWise}-${columns.length}'),
              controller: _dataGridController,
              source: src,
              columnWidthMode: ColumnWidthMode.fill,
              rowHeight: 25,
              headerRowHeight: 30,
              allowSorting: true,
              allowMultiColumnSorting: true,
              showSortNumbers: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              selectionMode: SelectionMode.singleDeselect,
              columns: <GridColumn>[
                for (final c in columns)
                  GridColumn(columnName: c, label: _gridHeader(c, alignment: src.alignOf(c))),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: <GridSummaryColumn>[
                    GridSummaryColumn(name: 'count', columnName: columns.first, summaryType: GridSummaryType.count),
                    for (final c in src.summedColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
            ),
          ),
          if (src.isTransfer)
            _noteBar('Status: Pending = not confirmed yet on the Transfer Confirm screen, Confirm = confirmed by the '
                'To Manager. Transfer Wise: Partly Confirm = some items confirmed; with a Status filter, transfers '
                'that have an item with that status are shown (see Pending Wt / Confirm Wt).'),
        ],
      );
    });
  }

  Widget _buildPartyOutstandingDataGrid(PartyOutstandingDataGridSource src) {
    return Obx(() {
      final loading = _partyApi.isLoading.value;
      final hasData = src.hasData;
      if (loading && !hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final columns = src.partyWise ? src.partyColumns : src.invoiceColumns;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppDataGrid(
              // new columns when the view changes
              key: ValueKey('${src.reportTitle}-${src.partyWise}'),
              controller: _dataGridController,
              source: src,
              columnWidthMode: ColumnWidthMode.fill,
              rowHeight: 25,
              headerRowHeight: 30,
              allowSorting: true,
              allowMultiColumnSorting: true,
              showSortNumbers: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              selectionMode: SelectionMode.singleDeselect,
              columns: <GridColumn>[
                for (final c in columns)
                  GridColumn(
                    columnName: c,
                    label: _gridHeader(c, alignment: PartyOutstandingDataGridSource.alignOf(c)),
                  ),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: <GridSummaryColumn>[
                    GridSummaryColumn(name: 'count', columnName: columns.first, summaryType: GridSummaryType.count),
                    for (final c in src.summedColumns)
                      GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
            ),
          ),
          // if (src.ledgerMismatches.isNotEmpty) _ledgerWarning(src),
          // _partyReportNote(src),
        ],
      );
    });
  }

  Widget _reportPlaceholder(IconData icon, String title, String message, {VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textMuted.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              AppButton(text: 'Retry', icon: Icons.refresh_rounded, variant: AppButtonVariant.outline, onPressed: onRetry),
            ],
          ],
        ),
      ),
    );
  }
}

/// One dropdown filter of the Report screen.
class _FilterDef {
  final String label;
  final String hint;
  final RxList<String>? selected;
  final List<AppDropdownItem<String>> items;
  _FilterDef(this.label, this.hint, this.selected, this.items);
}
