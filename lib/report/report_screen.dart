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
import 'package:real_web_rough_entry_system/report/memo_pending_report_datagrid.dart';
import 'package:real_web_rough_entry_system/report/party_outstanding_report.dart';
import 'package:real_web_rough_entry_system/report/report_master.dart';
import 'package:real_web_rough_entry_system/report/stock_report.dart';
import 'package:real_web_rough_entry_system/report/trade_details_report.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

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
  bool get _isServerReport => _isPartyReport || _isDetailsReport || _isStockReport;
  bool get _isAsOnReport => _partySource?.asOn ?? false;
  bool get _isMemoPending => _selectedTypeReport.value == 'MEMO PENDING';

  /// Grid source of the report on screen (null = no grid).
  DataGridSource? get _gridSource =>
      _isMemoPending ? memoPendingDataGridSource : (_partySource ?? _detailSource ?? _stockSource);

  /// Party / Broker filters do something for this report.
  bool get _partyBrokerUsed => _isMemoPending || _isPartyReport || (_detailSource?.supportsPartyBroker ?? false);

  /// Rough Type filter does something for this report.
  bool get _roughUsed => _isMemoPending || (_detailSource?.supportsRoughType ?? false);

  /// Names of the picked rough types (the details reports filter by name).
  List<String> get _selectedRoughNames => _selectedTypeRoughs
      .map((c) => defaultController.roughModel
          .firstWhereOrNull((r) => r.roughTypeCode.toString() == c)
          ?.roughTypeName
          ?.trim())
      .whereType<String>()
      .where((n) => n.isNotEmpty)
      .toList();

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
    final roughNames = _selectedRoughNames;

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
      src.roughTypeNames = roughNames;
      src.invoiceWise = _invoiceWise.value;
      src.refresh();
    }

    for (final src in _stockSources.values) {
      src.view = _stockView.value;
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
    final stock = _stockSource;
    if (stock != null) {
      final data = await _stockApi.fetch(polish: stock.polish, all: stock.all, managerIds: _stockManagerIdsToLoad);
      if (!mounted) return;
      if (data != null) stock.setData(data);
      setState(() {});
    }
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
    setState(() {});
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
    if (report?.screenKey != _selectedTypeReport.value) _clearGridFilters(_gridSource);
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

  void _resetFilters() {
    // header (column) filters and sorting of the grid too
    _clearGridFilters(_gridSource);
    memoPendingDataGridSource.clearFilter();
    for (final src in _stockSources.values) {
      src.clearFilter();
    }
    for (final src in _partySources.values) {
      src.clearFilter();
    }
    for (final src in _detailSources.values) {
      src.clearFilter();
    }

    fromDate = null;
    toDate = null;
    fromDateController.clear();
    toDateController.clear();

    _selectedTypeParties.clear();
    _selectedTypeBrokers.clear();
    _selectedTypeRoughs.clear();
    final hadManagers = _selectedStockManagers.isNotEmpty;
    _selectedStockManagers.clear();

    setState(() {});
    // As On Date report: back to today
    if (_isAsOnReport) _onReportChanged(_selectedReport.value);
    // Stock report: load again for every manager
    if (hadManagers && _isStockReport) _loadServerReport();
  }

  void _printPdf() {
    if (_partySource != null) {
      _partySource!.exportToPdf();
    } else if (_detailSource != null) {
      _detailSource!.exportToPdf();
    } else if (_stockSource != null) {
      _stockSource!.exportToPdf(managers: _stockManagerNames);
    } else {
      infoDialog(messageText: 'PDF Print is available for the Outstanding, Details, Party and Stock reports.');
    }
  }

  /// Filters used, for the Excel heading.
  List<String> get _filterInfo {
    final out = <String>[];
    String names(List<String> picked, List<AppDropdownItem<String>> items) =>
        picked.map((v) => items.firstWhereOrNull((i) => i.value == v)?.label ?? v).join(', ');
    final fmt = DateFormat('dd-MM-yyyy');
    if (!_isStockReport && !_isPartyReport && (fromDate != null || toDate != null)) {
      out.add('Date: ${fromDate != null ? fmt.format(fromDate!) : '...'} to ${toDate != null ? fmt.format(toDate!) : '...'}');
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
      add('Rough Type', stock.roughTypes);
      add('Invoice', stock.invoices);
      if (!stock.withStockOnly) out.add('All Groups');
      return out;
    }
    if (_partyBrokerUsed && _selectedTypeParties.isNotEmpty) {
      out.add('Party: ${names(_selectedTypeParties, multiDropdownItemsParty)}');
    }
    if (_partyBrokerUsed && _selectedTypeBrokers.isNotEmpty) {
      out.add('Broker: ${names(_selectedTypeBrokers, multiDropdownItemsBroker)}');
    }
    if (_roughUsed && _selectedTypeRoughs.isNotEmpty) {
      out.add('Rough Type: ${names(_selectedTypeRoughs, dropdownItemsRough)}');
    }
    return out;
  }

  void _exportExcel() {
    final info = _filterInfo;
    if (_partySource != null) {
      _partySource!.exportToExcel(info: info);
    } else if (_detailSource != null) {
      _detailSource!.exportToExcel(info: info);
    } else if (_stockSource != null) {
      _stockSource!.exportToExcel(info: info);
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
      if (_isAsOnReport) _loadServerReport();
    }
  }

  int get _recordCount {
    switch (_selectedTypeReport.value) {
      case 'MEMO PENDING':
        return memoPendingDataGridSource.rows.length;
      default:
        return _partySource?.rows.length ?? _detailSource?.rows.length ?? _stockSource?.rows.length ?? 0;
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
              final bool stock = _isStockReport;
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
                        },
                      )
                    : null,
              );

              final partyFilterField = Obx(
                () => AppDropdown<String>(
                  label: 'Party Filter',
                  isMultiSelect: true,
                  isEnabled: _partyBrokerUsed,
                  selectedValues: _selectedTypeParties.toList(),
                  dropdownItems: multiDropdownItemsParty,
                  hintText: _partyBrokerUsed ? 'All Parties...' : 'Not used for this report',
                  onMultiChanged: (values) {
                    _selectedTypeParties.assignAll(values);
                    final selectedInt = _selectedTypeParties.map((p) => int.parse(p)).toList();
                    memoPendingDataGridSource.setSelectedParties(selectedInt.isNotEmpty ? selectedInt : null);
                    for (final src in _partySources.values) {
                      src.setSelectedParties(selectedInt.isNotEmpty ? selectedInt : null);
                    }
                    for (final src in _detailSources.values) {
                      src.selectedParties = selectedInt.isNotEmpty ? selectedInt : null;
                      src.refresh();
                    }
                    setState(() {});
                  },
                ),
              );

              final brokerFilterField = Obx(
                () => AppDropdown<String>(
                  label: 'Broker Filter',
                  isMultiSelect: true,
                  isEnabled: _partyBrokerUsed,
                  selectedValues: _selectedTypeBrokers.toList(),
                  dropdownItems: multiDropdownItemsBroker,
                  hintText: _partyBrokerUsed ? 'All Brokers...' : 'Not used for this report',
                  onMultiChanged: (values) {
                    _selectedTypeBrokers.assignAll(values);
                    final selectedInt = _selectedTypeBrokers.map((b) => int.parse(b)).toList();
                    memoPendingDataGridSource.setSelectedBrokers(selectedInt.isNotEmpty ? selectedInt : null);
                    for (final src in _partySources.values) {
                      src.setSelectedBrokers(selectedInt.isNotEmpty ? selectedInt : null);
                    }
                    for (final src in _detailSources.values) {
                      src.selectedBrokers = selectedInt.isNotEmpty ? selectedInt : null;
                      src.refresh();
                    }
                    setState(() {});
                  },
                ),
              );

              final roughFilterField = Obx(
                () => AppDropdown<String>(
                  label: 'Rough Type Filter',
                  isMultiSelect: true,
                  isEnabled: _roughUsed,
                  selectedValues: _selectedTypeRoughs.toList(),
                  dropdownItems: dropdownItemsRough,
                  hintText: _roughUsed ? 'All Rough Types...' : 'Not used for this report',
                  onMultiChanged: (values) {
                    _selectedTypeRoughs.assignAll(values);
                    final selectedInt = _selectedTypeRoughs.map((r) => int.parse(r)).toList();
                    memoPendingDataGridSource.setSelectedRoughs(selectedInt);
                    // Rough Purchase / Purchase / Sales details filter by rough type too
                    final names = _selectedRoughNames;
                    for (final src in _detailSources.values) {
                      src.roughTypeNames = names;
                      src.refresh();
                    }
                    setState(() {});
                  },
                ),
              );

              // Stock reports: Manager + spec filters in place of Party / Broker / Rough
              Widget partyField = partyFilterField;
              Widget brokerField = brokerFilterField;
              Widget roughField = roughFilterField;
              final stockSrc = _stockSource;
              if (stockSrc != null) {
                partyField = Obx(
                  () => AppDropdown<String>(
                    label: 'Manager Filter',
                    isMultiSelect: true,
                    selectedValues: _selectedStockManagers.toList(),
                    dropdownItems: _stockManagerItems,
                    hintText: _isUserTypeUser ? 'My Stock' : 'All Managers...',
                    onMultiChanged: (values) {
                      _selectedStockManagers.assignAll(values);
                      _loadServerReport();
                    },
                  ),
                );
                if (stockSrc.all) {
                  brokerField = _stockFilterDropdown(
                      'Type Filter', 'Rough + Polish...', 'Kind', stockSrc.kinds, (s, v) => s.kinds = v);
                  roughField = _stockFilterDropdown(
                      'Rough Type / Shape Filter', 'All Items...', 'Item', stockSrc.items, (s, v) => s.items = v);
                } else if (stockSrc.polish) {
                  brokerField = _stockFilterDropdown(
                      'Shape Filter', 'All Shapes...', 'Shape', stockSrc.shapes, (s, v) => s.shapes = v);
                  roughField = _stockFilterDropdown(
                      'Clarity Filter', 'All Clarities...', 'Clarity', stockSrc.clarities, (s, v) => s.clarities = v);
                } else {
                  brokerField = _stockFilterDropdown(
                      'Rough Type Filter', 'All Rough Types...', 'RoughType', stockSrc.roughTypes, (s, v) => s.roughTypes = v);
                  roughField = _stockFilterDropdown(
                      'Invoice Filter', 'All Invoices...', 'InvoiceNo', stockSrc.invoices, (s, v) => s.invoices = v);
                }
              }

              if (constraints.maxWidth >= 1000) {
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(flex: 2, child: typeField),
                        const SizedBox(width: 12),
                        Expanded(flex: 3, child: reportField),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: fromDateField),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: toDateField),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: partyField),
                        const SizedBox(width: 12),
                        Expanded(child: brokerField),
                        const SizedBox(width: 12),
                        Expanded(child: roughField),
                      ],
                    ),
                  ],
                );
              } else if (constraints.maxWidth >= 650) {
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(flex: 2, child: typeField),
                        const SizedBox(width: 12),
                        Expanded(flex: 3, child: reportField),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: fromDateField),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: toDateField),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: partyField),
                        const SizedBox(width: 12),
                        Expanded(child: brokerField),
                      ],
                    ),
                    const SizedBox(height: 10),
                    roughField,
                  ],
                );
              } else {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    typeField,
                    const SizedBox(height: 10),
                    reportField,
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: fromDateField),
                        const SizedBox(width: 10),
                        Expanded(child: toDateField),
                      ],
                    ),
                    const SizedBox(height: 10),
                    partyField,
                    const SizedBox(height: 10),
                    brokerField,
                    const SizedBox(height: 10),
                    roughField,
                  ],
                );
              }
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
          (_isStockReport && _stockApi.isLoading.value);
      final StockView stockView = _stockView.value;
      final bool withStockOnly = _withStockOnly.value;
      final stockSrc = _stockSource;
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
                : (_detailSource?.canSwitchView ?? false)
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _optionChip('Item Wise', !invoiceWise, () => _setInvoiceWise(false)),
                          _optionChip((_detailSource?.isImport ?? false) ? 'Entry Wise' : 'Invoice Wise', invoiceWise,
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
            default:
              if (_stockSource != null) return _buildStockReportGrid(_stockSource!);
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
          // _noteBar(src.isImport
          //     ? (src.invoiceWise
          //         ? 'Import entries: Less Amount = Wt x Less Rate, Round Of = Amount - Final Amt. Filter by date above.'
          //         : 'Import items, one line per item with its entry and Kapan No. Filter by date above.')
          //     : src.invoiceWise
          //         ? '$what invoices as saved: Amount = items total, Final Amt = invoice amount after charges / round off. '
          //             'Filter by invoice date, party and broker above.'
          //         : '$what items, one line per item with its invoice. Filter by invoice date, party and broker above.'),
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