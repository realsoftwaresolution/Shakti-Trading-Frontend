import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/utils/currency_formatter.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/credit-debit/credit_debit_model.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:real_web_rough_entry_system/party-ledger/credit_debit_datagrid.dart';
import 'package:real_web_rough_entry_system/party-ledger/outstanding_payment_datagrid.dart';
import 'package:real_web_rough_entry_system/responsive.dart';

/// Party Ledger: all credit / debit entries of one party between two dates,
/// with opening balance, running closing balance and the party's unpaid invoices.
///
/// Balance = Party Master opening balance (Cr - Dr) + ledger Cr - ledger Dr.
/// A positive balance is Cr, a negative balance is Dr (same formula as the
/// party dropdown here and on the Payment screen). Amounts use the Amount ₹
/// decimals of Company Master (Dec.amountRs).
class PartyLedgerFormScreen extends StatefulWidget {
  final bool showHeader;

  const PartyLedgerFormScreen({super.key, required this.showHeader});

  @override
  State<PartyLedgerFormScreen> createState() => _PartyLedgerFormScreenState();
}

class _PartyLedgerFormScreenState extends State<PartyLedgerFormScreen> {
  final DefaultController defaultController = Get.find<DefaultController>();

  DateTime? fromDate;
  DateTime? toDate;

  final TextEditingController fromDateController = TextEditingController();
  final TextEditingController toDateController = TextEditingController();

  final FocusNode _partyFocus = FocusNode();
  final FocusNode _fromDateFocus = FocusNode();
  final FocusNode _toDateFocus = FocusNode();

  final RxString _selectedTypeParty = ''.obs;
  final RxBool _loading = false.obs;
  final RxBool _hasLedger = false.obs;
  final RxBool _hasOutstanding = false.obs;
  final RxInt _ledgerCount = 0.obs;
  final RxInt _outstandingCount = 0.obs;

  // + = Cr, - = Dr
  final RxDouble openingBalance = 0.0.obs;
  final RxDouble creditTotal = 0.0.obs;
  final RxDouble debitTotal = 0.0.obs;
  // same in $
  final RxDouble openingDollar = 0.0.obs;
  final RxDouble creditTotalDollar = 0.0.obs;
  final RxDouble debitTotalDollar = 0.0.obs;

  double get closingBalance => openingBalance.value + creditTotal.value - debitTotal.value;
  double get closingDollar => openingDollar.value + creditTotalDollar.value - debitTotalDollar.value;

  final DataGridController _dataGridController = DataGridController();
  final DataGridController _outstandingDataGridController = DataGridController();

  /// Kept for the life of the screen so the grid's column filters / sorting
  /// stay when the data is shown again.
  final CreditDebitDataGrid _ledgerSource = CreditDebitDataGrid();
  final OutstandingPaymentDataGrid _outstandingSource = OutstandingPaymentDataGrid();

  @override
  void initState() {
    super.initState();
    _setDefaultDates();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (defaultController.partyMstList.isEmpty) {
        defaultController.getPartyData();
      }
      // party type names for the badges in the dropdown (else they show "Unknown")
      if (defaultController.partyTypeMstList.isEmpty) {
        defaultController.getPartyTypeData();
      }
      // party balances in the dropdown need the ledger entries
      defaultController.getCreditDebitData();
    });
  }

  @override
  void dispose() {
    fromDateController.dispose();
    toDateController.dispose();
    _partyFocus.dispose();
    _fromDateFocus.dispose();
    _toDateFocus.dispose();
    super.dispose();
  }

  /// One year up to the end of this month: To = last day of the current
  /// month, From = first day of the month 11 months before
  /// (e.g. in Dec 2026: 01-01-2026 to 31-12-2026).
  void _setDefaultDates() {
    final now = DateTime.now();
    toDate = DateTime(now.year, now.month + 1, 0); // day 0 = last day of this month
    fromDate = DateTime(now.year, now.month - 11, 1);
    fromDateController.text = formatDateFromDateTime(fromDate!);
    toDateController.text = formatDateFromDateTime(toDate!);
  }

  int? get _partyCode => int.tryParse(_selectedTypeParty.value);

  String get _partyName {
    final code = _partyCode;
    return code == null ? '' : getPartyName(code);
  }

  String get _fromText => fromDate == null ? '' : formatDateFromDateTime(fromDate!);
  String get _toText => toDate == null ? '' : formatDateFromDateTime(toDate!);

  /// Ledger rows of the selected company (rows without a company are kept).
  bool _ofCompany(CreditDebitMstModel e) =>
      e.companyCode == null || e.companyCode == defaultController.companyCode.value;

  /// Party Master opening balance, + = Cr, - = Dr ([dollar]: the $ opening balance).
  double _partyOpening(int partyCode, {bool dollar = false}) {
    final p = defaultController.partyMstList.firstWhereOrNull((x) =>
        x.partyCode == partyCode &&
        (x.companyCode == null || x.companyCode == defaultController.companyCode.value));
    if (p == null) return 0.0;
    return dollar
        ? ledgerNum(p.creditOpBalDollar) - ledgerNum(p.debitOpBalDollar)
        : ledgerNum(p.creditOpBalRs) - ledgerNum(p.debitOpBalRs);
  }

  Future<void> _applyDateFilter() async {
    if (_loading.value) return;
    final partyCode = _partyCode;
    if (partyCode == null) {
      infoDialog(messageText: 'Please select an Account / Party first.');
      _partyFocus.requestFocus();
      return;
    }
    if (fromDate == null || toDate == null) {
      infoDialog(messageText: 'Please select both From Date and To Date');
      return;
    }
    if (fromDate!.isAfter(toDate!)) {
      infoDialog(messageText: 'From Date cannot be after To Date.');
      _fromDateFocus.requestFocus();
      return;
    }

    _loading.value = true;
    try {
      final from = DateTime(fromDate!.year, fromDate!.month, fromDate!.day);
      final to = DateTime(toDate!.year, toDate!.month, toDate!.day);

      // fresh ledger entries: payments / invoices may have been saved meanwhile
      final outstandingFuture =
          defaultController.getOutstandingPaymentDetails(partyCode: partyCode, fromDate: from, toDate: to);
      await defaultController.getCreditDebitData(force: true);
      final outstanding = (await outstandingFuture).toList();

      final partyEntries = defaultController.creditDebitDataList
          .where((e) => e.partyCode == partyCode && _ofCompany(e))
          .toList();

      double openingCr = 0, openingDr = 0, openingCrD = 0, openingDrD = 0;
      final inRange = <CreditDebitMstModel>[];
      for (final e in partyEntries) {
        final d = ledgerDate(e.invDate);
        if (d == null) continue;
        if (d.isBefore(from)) {
          openingCr += ledgerNum(e.creditRs);
          openingDr += ledgerNum(e.debitRs);
          openingCrD += ledgerNum(e.creditDollar);
          openingDrD += ledgerNum(e.debitDollar);
        } else if (!d.isAfter(to)) {
          inRange.add(e);
        }
      }

      openingBalance.value = Dec.roundAmountRs(_partyOpening(partyCode) + openingCr - openingDr);
      creditTotal.value = Dec.roundAmountRs(inRange.fold(0.0, (s, e) => s + ledgerNum(e.creditRs)));
      debitTotal.value = Dec.roundAmountRs(inRange.fold(0.0, (s, e) => s + ledgerNum(e.debitRs)));
      openingDollar.value =
          Dec.roundAmountDollar(_partyOpening(partyCode, dollar: true) + openingCrD - openingDrD);
      creditTotalDollar.value =
          Dec.roundAmountDollar(inRange.fold(0.0, (s, e) => s + ledgerNum(e.creditDollar)));
      debitTotalDollar.value = Dec.roundAmountDollar(inRange.fold(0.0, (s, e) => s + ledgerNum(e.debitDollar)));

      _ledgerSource.setData(inRange, openingBalance: openingBalance.value, openingDollar: openingDollar.value);
      _outstandingSource.setData(outstanding);
      _ledgerCount.value = _ledgerSource.rows.length;
      _outstandingCount.value = _outstandingSource.rows.length;
      _hasLedger.value = _ledgerSource.hasData;
      _hasOutstanding.value = _outstandingSource.hasData;
    } finally {
      _loading.value = false;
    }
  }

  void _removeDateFilter() {
    _ledgerSource.clear();
    _outstandingSource.clear();
    _hasLedger.value = false;
    _hasOutstanding.value = false;
    _ledgerCount.value = 0;
    _outstandingCount.value = 0;
    _selectedTypeParty.value = '';
    openingBalance.value = 0;
    creditTotal.value = 0;
    debitTotal.value = 0;
    openingDollar.value = 0;
    creditTotalDollar.value = 0;
    debitTotalDollar.value = 0;
    setState(_setDefaultDates);
    _partyFocus.requestFocus();
  }

  void _handlePrintPdf() {
    if (!_hasLedger.value) {
      infoDialog(messageText: 'No ledger data available to print.');
      return;
    }
    _ledgerSource.exportToPdf(context, _partyName, _fromText, _toText);
  }

  void _handleExportExcel() {
    if (!_hasLedger.value) {
      infoDialog(messageText: 'No ledger data available to export.');
      return;
    }
    _ledgerSource.exportToExcel(_partyName, _fromText, _toText);
  }

  void _handlePrintOutstandingPdf() {
    if (!_hasOutstanding.value) {
      infoDialog(messageText: 'No outstanding data available to print.');
      return;
    }
    _outstandingSource.exportToPdf(context, _partyName, _fromText, _toText);
  }

  void _handleExportOutstandingExcel() {
    if (!_hasOutstanding.value) {
      infoDialog(messageText: 'No outstanding data available to export.');
      return;
    }
    _outstandingSource.exportToExcel(_partyName, _fromText, _toText);
  }

  void _exit() => tabController.removeTab(tabController.currentIndex.value);

  // Dropdown list for parties (balance = Party Master opening + all ledger entries)
  List<DropdownMenuItem<String>> get dropdownItemsParty {
    final companyCode = defaultController.companyCode.value;
    final ledgerBalance = <int, double>{};
    for (final cd in defaultController.creditDebitDataList) {
      final code = cd.partyCode;
      if (code == null || !_ofCompany(cd)) continue;
      ledgerBalance[code] = (ledgerBalance[code] ?? 0) + ledgerNum(cd.creditRs) - ledgerNum(cd.debitRs);
    }

    final seenCodes = <int>{};
    return defaultController.partyMstList
        .where((p) => p.companyCode == companyCode && p.partyCode != null && seenCodes.add(p.partyCode!))
        .map((p) {
      final double balance =
          (ledgerBalance[p.partyCode] ?? 0) + ledgerNum(p.creditOpBalRs) - ledgerNum(p.debitOpBalRs);
      final bool isCr = balance >= 0;
      final Color balColor = isCr ? AppColors.success : AppColors.danger;
      final Color badgeBg = getPartyTypeColor(p.typeCode ?? 0);
      final IconData badgeIcon = getPartyTypeIcon(p.typeCode ?? 0);

      return DropdownMenuItem<String>(
        value: p.partyCode.toString(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeBg.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: badgeBg.withValues(alpha: 0.3), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 10, color: badgeBg),
                        const SizedBox(width: 3),
                        Text(
                          getPartyType(p.typeCode ?? 0),
                          style: TextStyle(fontSize: 10, color: badgeBg, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      p.partyName ?? '',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  CurrencyFormatter.formatInr(balance.abs()),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: balColor),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: balColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    isCr ? 'Cr' : 'Dr',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: balColor),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AppKeyboardShortcutHandler(
      onSave: _applyDateFilter,
      onCancel: _removeDateFilter,
      onPrint: _handlePrintPdf,
      onExit: _exit,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: Responsive.isMobile(context) ? 10 : 20,
            vertical: Responsive.isMobile(context) ? 10 : 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.showHeader) ...[
                const Header(title: 'Party Ledger'),
                const SizedBox(height: 16),
              ],
              _buildFilterCard(),
              const SizedBox(height: 16),
              _buildBalancesCard(),
              const SizedBox(height: 16),
              _buildTransactionsCard(),
              const SizedBox(height: 16),
              _buildOutstandingCard(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== SHARED PIECES ====================

  BoxDecoration get _cardDecoration => BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 4, offset: Offset(0, 2))],
      );

  Widget _cardTitle(IconData icon, Color color, Widget title) => Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(child: title),
        ],
      );

  Widget _titleText(String text) => Text(
        text,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        overflow: TextOverflow.ellipsis,
      );

  /// Card heading with its buttons, stacked on narrow screens.
  Widget _cardHeader(Widget title, Widget actions) => LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 550
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 6),
                  Align(alignment: Alignment.centerRight, child: actions),
                ],
              )
            : Row(children: [Expanded(child: title), actions]),
      );

  GridColumn _col(String name, String label, Alignment align, {bool visible = true}) => GridColumn(
        columnName: name,
        visible: visible,
        allowEditing: false,
        label: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: align,
          color: CreditDebitDataGrid.tintOf(name),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ),
      );

  GridTableSummaryRow _summaryRow(String firstColumn, List<String> summed) => GridTableSummaryRow(
        showSummaryInRow: false,
        position: GridTableSummaryRowPosition.bottom,
        columns: <GridSummaryColumn>[
          GridSummaryColumn(name: 'count', columnName: firstColumn, summaryType: GridSummaryType.count),
          for (final c in summed) GridSummaryColumn(name: c, columnName: c, summaryType: GridSummaryType.sum),
        ],
      );

  // ==================== CARD 1: FILTERS & ACTIONS ====================

  Widget _buildFilterCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.account_balance_wallet_rounded, AppColors.primary,
              _titleText('Ledger Account & Date Range Filter')),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final partyField = Obx(
                () => AppDropdown<String>(
                  label: 'Account / Party *',
                  value: _selectedTypeParty.value.isEmpty ? null : _selectedTypeParty.value,
                  items: dropdownItemsParty,
                  focusNode: _partyFocus,
                  nextFocusNode: _fromDateFocus,
                  hintText: 'Select Party',
                  onChanged: (value) {
                    if (value == null || value == _selectedTypeParty.value) return;
                    _selectedTypeParty.value = value;
                    // ledger already shown: show the new party right away
                    if (_hasLedger.value || _hasOutstanding.value) _applyDateFilter();
                  },
                ),
              );

              final fromDateField = _dateField('From Date *', fromDateController, _fromDateFocus, _pickFromDate,
                  nextFocusNode: _toDateFocus);
              final toDateField = _dateField('To Date *', toDateController, _toDateFocus, _pickToDate);

              if (constraints.maxWidth >= 750) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: partyField),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: fromDateField),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: toDateField),
                  ],
                );
              } else if (constraints.maxWidth >= 500) {
                return Column(
                  children: [
                    partyField,
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: fromDateField),
                        const SizedBox(width: 12),
                        Expanded(child: toDateField),
                      ],
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  partyField,
                  const SizedBox(height: 10),
                  fromDateField,
                  const SizedBox(height: 10),
                  toDateField,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Obx(
            () => Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  AppButton(
                    text: 'Show',
                    icon: Icons.visibility_rounded,
                    variant: AppButtonVariant.primary,
                    isLoading: _loading.value,
                    onPressed: _applyDateFilter,
                  ),
                  AppButton(
                    text: 'Reset',
                    icon: Icons.refresh_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: _removeDateFilter,
                  ),
                  AppButton(
                    text: 'Print PDF',
                    icon: Icons.print_outlined,
                    variant: AppButtonVariant.outline,
                    onPressed: _hasLedger.value ? _handlePrintPdf : null,
                  ),
                  AppButton(
                    text: 'Export Excel',
                    icon: Icons.table_view_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: _hasLedger.value ? _handleExportExcel : null,
                  ),
                  AppButton(
                    text: 'Exit',
                    icon: Icons.exit_to_app_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: _exit,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateField(String label, TextEditingController controller, FocusNode focusNode, VoidCallback onPick,
      {FocusNode? nextFocusNode}) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
          onPick();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: AppTextField(
        label: label,
        controller: controller,
        focusNode: focusNode,
        nextFocusNode: nextFocusNode,
        readOnly: true,
        prefixIcon: Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.primary),
        onTap: onPick,
      ),
    );
  }

  Future<void> _pickFromDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: fromDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    setState(() {
      fromDate = pickedDate;
      fromDateController.text = formatDateFromDateTime(pickedDate);
    });
    _toDateFocus.requestFocus();
    if (toDate != null && _partyCode != null) _applyDateFilter();
  }

  Future<void> _pickToDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: toDate ?? DateTime.now(),
      firstDate: fromDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    setState(() {
      toDate = pickedDate;
      toDateController.text = formatDateFromDateTime(pickedDate);
    });
    if (fromDate != null && _partyCode != null) _applyDateFilter();
  }

  // ==================== CARD 2: FINANCIAL BALANCES ====================
  //
  // Same boxes as the desktop ledger, each in ₹ and $:
  //   CR Opening / DR Opening, Credit Total / Debit Total and
  //   Balance on the Cr side (closing is Cr) or the Dr side (closing is Dr).

  String _rs(double v) => CurrencyFormatter.formatInr(v);
  String _usd(double v) => '\$ ${Dec.numberFormat(Dec.amountDollar).format(v)}';

  Widget _buildBalancesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.analytics_rounded, AppColors.success, _titleText('Financial Balances & Statement Summary')),
          const SizedBox(height: 14),
          Obx(() {
            final op = openingBalance.value, opD = openingDollar.value;
            final cl = closingBalance, clD = closingDollar;
            const crColor = Color(0xFF64748B); // Cr columns: grey
            const drColor = Color(0xFFE11D48); // Dr columns: pink
            final cards = <Widget>[
              _buildAmountCard('CR OPENING BALANCE', op > 0 ? op : 0, opD > 0 ? opD : 0, crColor,
                  Icons.arrow_upward_rounded),
              _buildAmountCard('DR OPENING BALANCE', op < 0 ? -op : 0, opD < 0 ? -opD : 0, drColor,
                  Icons.arrow_downward_rounded),
              _buildAmountCard('CREDIT TOTAL', creditTotal.value, creditTotalDollar.value, crColor,
                  Icons.add_circle_outline_rounded),
              _buildAmountCard('DEBIT TOTAL', debitTotal.value, debitTotalDollar.value, drColor,
                  Icons.remove_circle_outline_rounded),
              _buildAmountCard('CR BALANCE', cl > 0 ? cl : 0, clD > 0 ? clD : 0, AppColors.success,
                  Icons.account_balance_rounded,
                  strong: true),
              _buildAmountCard('DR BALANCE', cl < 0 ? -cl : 0, clD < 0 ? -clD : 0, AppColors.danger,
                  Icons.account_balance_rounded,
                  strong: true),
            ];

            return LayoutBuilder(builder: (context, constraints) {
              final perRow = constraints.maxWidth >= 1100 ? 6 : (constraints.maxWidth >= 600 ? 3 : 2);
              final rows = <Widget>[];
              for (int i = 0; i < cards.length; i += perRow) {
                final part = cards.sublist(i, (i + perRow).clamp(0, cards.length));
                rows.add(Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int j = 0; j < part.length; j++) ...[
                      if (j > 0) const SizedBox(width: 10),
                      Expanded(child: part[j]),
                    ],
                  ],
                ));
                if (i + perRow < cards.length) rows.add(const SizedBox(height: 10));
              }
              return Column(children: rows);
            });
          }),
        ],
      ),
    );
  }

  /// One balance box with the ₹ amount and the $ amount under it.
  Widget _buildAmountCard(String label, double rs, double usd, Color color, IconData icon, {bool strong = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: strong ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: strong ? 0.3 : 0.2), width: strong ? 1.2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _rs(rs),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            _usd(usd),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }

  // ==================== CARD 3: TRANSACTIONS LEDGER ====================

  Widget _buildTransactionsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            _cardTitle(Icons.receipt_rounded, AppColors.primary,
                Obx(() => _titleText('Ledger Transactions (${_ledgerCount.value})'))),
            Obx(
              () => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.print_outlined, size: 18, color: AppColors.primary),
                    tooltip: 'Print Ledger PDF',
                    splashRadius: 18,
                    onPressed: _hasLedger.value ? _handlePrintPdf : null,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.table_view_rounded, size: 18, color: AppColors.success),
                    tooltip: 'Export Ledger to Excel',
                    splashRadius: 18,
                    onPressed: _hasLedger.value ? _handleExportExcel : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Obx(
            () => _loading.value
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(color: AppColors.primary),
                  )
                : const SizedBox.shrink(),
          ),
          Obx(
            () => !_hasLedger.value
                ? _emptyState(
                    Icons.menu_book_rounded,
                    AppColors.textMuted,
                    'No ledger transactions displayed.',
                    'Select an Account and Date Range above, then click Show.',
                    height: 140,
                  )
                : SizedBox(
                    height: 350,
                    child: AppDataGrid(
                      controller: _dataGridController,
                      source: _ledgerSource,
                      columnWidthMode: ColumnWidthMode.auto,
                      navigationMode: GridNavigationMode.cell,
                      frozenColumnsCount: 2, // hidden Id + Date
                      rowHeight: 30,
                      headerRowHeight: 36,
                      allowSorting: true,
                      allowMultiColumnSorting: true,
                      showSortNumbers: true,
                      allowFiltering: true,
                      allowColumnsResizing: true,
                      selectionMode: SelectionMode.single,
                      tableSummaryRows: [_summaryRow('Date', CreditDebitDataGrid.summedColumns)],
                      columns: <GridColumn>[
                        _col('Id', 'Id', Alignment.center, visible: false),
                        _col('Date', 'Date', Alignment.center),
                        _col('Particulars', 'Particulars', Alignment.centerLeft),
                        _col('Inv No', 'Inv No', Alignment.centerLeft),
                        _col('Cr Rs', 'Cr Rs (₹)', Alignment.centerRight),
                        _col(r'Cr $', r'Cr $', Alignment.centerRight),
                        _col('Dr Rs', 'Dr Rs (₹)', Alignment.centerRight),
                        _col(r'Dr $', r'Dr $', Alignment.centerRight),
                        _col('Closing Rs', 'Closing Rs (₹)', Alignment.centerRight),
                        _col(r'Closing $', r'Closing $', Alignment.centerRight),
                        _col('Remarks 1', 'Remarks 1', Alignment.centerLeft),
                        _col('Remarks 2', 'Remarks 2', Alignment.centerLeft),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(IconData icon, Color color, String title, String? subtitle, {double height = 100}) {
    return Container(
      height: height,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 34, color: color.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }

  // ==================== CARD 4: OUTSTANDING INVOICES ====================

  Widget _buildOutstandingCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            _cardTitle(Icons.pending_actions_rounded, AppColors.warning,
                Obx(() => _titleText('Outstanding Unpaid Invoices (${_outstandingCount.value})'))),
            Obx(
              () => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(Icons.print_outlined, size: 18, color: AppColors.warning),
                    tooltip: 'Print Outstanding PDF',
                    splashRadius: 18,
                    onPressed: _hasOutstanding.value ? _handlePrintOutstandingPdf : null,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.table_view_rounded, size: 18, color: AppColors.success),
                    tooltip: 'Export Outstanding to Excel',
                    splashRadius: 18,
                    onPressed: _hasOutstanding.value ? _handleExportOutstandingExcel : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Obx(
            () => !_hasOutstanding.value
                ? _emptyState(
                    Icons.check_circle_outline_rounded,
                    AppColors.success,
                    _hasLedger.value
                        ? 'No outstanding unpaid invoices for this account.'
                        : 'Unpaid invoices of the party are shown here.',
                    null,
                  )
                : SizedBox(
                    height: 280,
                    child: AppDataGrid(
                      controller: _outstandingDataGridController,
                      source: _outstandingSource,
                      columnWidthMode: ColumnWidthMode.auto,
                      navigationMode: GridNavigationMode.cell,
                      frozenColumnsCount: 1,
                      rowHeight: 30,
                      headerRowHeight: 36,
                      allowSorting: true,
                      allowMultiColumnSorting: true,
                      showSortNumbers: true,
                      allowFiltering: true,
                      allowColumnsResizing: true,
                      selectionMode: SelectionMode.single,
                      tableSummaryRows: [_summaryRow('Inv No', OutstandingPaymentDataGrid.summedColumns)],
                      columns: <GridColumn>[
                        _col('Inv No', 'Inv No', Alignment.centerLeft),
                        _col('Inv Date', 'Inv Date', Alignment.center),
                        _col('Due Days', 'Due Days', Alignment.centerRight),
                        _col('Due Date', 'Due Date', Alignment.center),
                        _col('Trn Type', 'Trn Type', Alignment.center),
                        _col('Dr/Cr', 'Dr/Cr', Alignment.center),
                        _col('Amt Rs', 'Amt Rs (₹)', Alignment.centerRight),
                        _col(r'Amt $', r'Amt $', Alignment.centerRight),
                        _col('Balance Rs', 'Balance Rs (₹)', Alignment.centerRight),
                        _col('Bal Rs Dr/Cr', 'Dr/Cr', Alignment.center),
                        _col(r'Balance $', r'Balance $', Alignment.centerRight),
                        _col(r'Bal $ Dr/Cr', 'Dr/Cr', Alignment.center),
                        _col('Status', 'Status', Alignment.center),
                        _col('Avg Days', 'Avg Days', Alignment.centerRight),
                        _col('Late Days', 'Late Days', Alignment.centerRight),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
