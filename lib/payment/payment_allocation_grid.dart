import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/payment/payment_grid_helper.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

double _d(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0.0);

/// The payment's Ex.Rate and Amount [$], read by the grids.
class PaymentDollarHeader {
  const PaymentDollarHeader({
    required this.exRate,
    required this.jamaRs,
    required this.udharRs,
    required this.jamaDollar,
    required this.udharDollar,
  });

  final double Function() exRate;
  final double Function() jamaRs;
  final double Function() udharRs;
  final double Function() jamaDollar;
  final double Function() udharDollar;
}

/// Amounts of one outstanding row. [entry] is a PendingPaymentModel (new
/// payment) or a PaymentDetailsModel (edit); both have the same fields.
class PaymentRowAmounts {
  PaymentRowAmounts._();

  static bool _isCr(dynamic entry) => '${entry.drCr}'.toUpperCase() == 'CR';

  /// Older invoices have no $ amount in the ledger. They have no $ outstanding,
  /// so there is nothing to check a $ payment against.
  static bool hasDollar(dynamic entry) => _d(entry.amtDollar) > 0;

  /// $ outstanding before this payment (0 when the invoice has no $ amount,
  /// below 0 when more $ was paid than the invoice had).
  static double balanceDollar(dynamic entry) {
    if (!hasDollar(entry)) return 0.0;
    final double b = _d(entry.bAmtDollar).abs();
    final bool balanceIsCr = '${entry.bDDrCr}'.toUpperCase() == 'CR';
    return b == 0 || balanceIsCr == _isCr(entry) ? b : -b;
  }

  /// Works out Out AmtRs / Out Amt $ after the amounts typed on the row.
  static void updateOutstanding(dynamic entry) {
    final double sign = _isCr(entry) ? 1 : -1;
    entry.oAmtRs = Dec.roundAmountRs(
        _d(entry.bAmtRs) + sign * (_d(entry.jAmtRs) - _d(entry.uAmtRs)));
    entry.oAmtDollar = hasDollar(entry)
        ? Dec.roundAmountDollar(balanceDollar(entry) +
            sign * (_d(entry.jAmtDollar) - _d(entry.uAmtDollar)))
        : 0.0;
  }

  static double sum(Iterable<dynamic> entries, double Function(dynamic) amount) =>
      entries.fold(0.0, (s, e) => s + amount(e));

  static double jamaRs(dynamic e) => _d(e.jAmtRs);
  static double udharRs(dynamic e) => _d(e.uAmtRs);
  static double jamaDollar(dynamic e) => _d(e.jAmtDollar);
  static double udharDollar(dynamic e) => _d(e.uAmtDollar);

  /// Row $ = row Rs / Ex.Rate, not more than the invoice's $ outstanding. When
  /// the rows use up the whole Rs amount, the last one takes the rounding
  /// difference, so that no $ 0.01 stays on account.
  static void fillDollar(dynamic entry, List<dynamic> entries,
      PaymentDollarHeader header, {required bool isJama}) {
    final rsOf = isJama ? jamaRs : udharRs;
    final dollarOf = isJama ? jamaDollar : udharDollar;
    final double rs = rsOf(entry);
    final double ex = header.exRate();
    double value = dollarOf(entry);
    if (rs <= 0) {
      value = 0.0;
    } else if (ex > 0) {
      value = Dec.roundAmountDollar(rs / ex);
      final double headerRs = isJama ? header.jamaRs() : header.udharRs();
      if (Dec.roundAmountRs(headerRs - sum(entries, rsOf)) == 0) {
        final double headerDollar = isJama ? header.jamaDollar() : header.udharDollar();
        final double rest = Dec.roundAmountDollar(
            headerDollar - (sum(entries, dollarOf) - dollarOf(entry)));
        final double rounding = math.pow(10, -Dec.amountDollar) * (entries.length + 1.0);
        if (rest > 0 && (rest - value).abs() <= rounding) value = rest;
      }
      if (hasDollar(entry)) value = math.min(value, math.max(0.0, balanceDollar(entry)));
    }
    if (isJama) {
      entry.jAmtDollar = value;
    } else {
      entry.uAmtDollar = value;
    }
  }

  /// Fills the $ of every row that has a Rs amount. True if a row changed.
  static bool fillAllDollars(List<dynamic> entries, PaymentDollarHeader header) {
    if (header.exRate() <= 0) return false;
    bool changed = false;
    for (final e in entries) {
      final double j = jamaDollar(e), u = udharDollar(e);
      if (jamaRs(e) > 0) fillDollar(e, entries, header, isJama: true);
      if (udharRs(e) > 0) fillDollar(e, entries, header, isJama: false);
      if (j != jamaDollar(e) || u != udharDollar(e)) changed = true;
    }
    return changed;
  }
}

/// Outstanding rows of a party with Jama / Udhar in Rs and $. Used by the Book
/// and Account grids, for a new payment and for an edit.
abstract class PaymentAllocationGrid<T extends Object> extends DataGridSource {
  PaymentAllocationGrid(
    Iterable<T> entries, {
    required this.jamaRsController,
    required this.udharRsController,
    required this.jamaBalanceController,
    required this.udharBalanceController,
    this.dollarHeader,
    this.onDollarChanged,
    this.onEnter,
  }) : _entries = entries.toList() {
    _dataGridRows = [for (final e in _entries) _buildDataRow(e)];
  }

  final List<T> _entries;
  List<DataGridRow> _dataGridRows = [];

  /// Jama / Udhar amount [Rs] that the rows' amounts are taken from
  final TextEditingController jamaRsController;
  final TextEditingController udharRsController;

  /// What is left of them on account
  final TextEditingController jamaBalanceController;
  final TextEditingController udharBalanceController;

  final PaymentDollarHeader? dollarHeader;
  final VoidCallback? onDollarChanged;

  /// Enter was pressed in a cell of [entry]. [next] is the entry of the row below it as
  /// shown (sorted / filtered), null on the last row.
  final void Function(Object entry, Object? next, String column)? onEnter;

  /// Amount typed in the open cell of a row (null = nothing typed). Kept with the
  /// entry, because the form can build a new source while the cell is open.
  static final Expando<String> _typedOf = Expando<String>('paymentTypedAmount');

  /// Forgets what was typed on a row, so that its open cell can close unchanged.
  static void clearTyped(Object entry) => _typedOf[entry] = null;

  bool _isEditing = false;

  /// The open cell is being submitted by Enter, not by a click elsewhere
  bool _byEnter = false;

  /// The grid submits on the Enter key itself, before the text field does.
  bool _takeByEnter() {
    final keys = HardwareKeyboard.instance;
    final bool byEnter = _byEnter ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.enter) ||
        keys.isLogicalKeyPressed(LogicalKeyboardKey.numpadEnter);
    _byEnter = false;
    return byEnter;
  }
  final TextEditingController editingController = TextEditingController();

  static bool _isJama(String column) => column.startsWith('Jama');
  static bool _isDollar(String column) => column.endsWith(r'$');

  DataGridRow _buildDataRow(T entry) {
    final dynamic e = entry;
    PaymentRowAmounts.updateOutstanding(e);
    return linkPaymentRow(
        DataGridRow(cells: [
          DataGridCell<int>(columnName: 'Id', value: e.mstID),
          DataGridCell<String>(columnName: 'Due Date', value: formatDateFromString(e.dueDate!)),
          DataGridCell<String>(columnName: 'Inv No', value: e.invNo),
          DataGridCell<double>(columnName: 'Jama Rs', value: _d(e.jAmtRs)),
          DataGridCell<double>(columnName: r'Jama $', value: _d(e.jAmtDollar)),
          DataGridCell<double>(columnName: 'Udhar Rs', value: _d(e.uAmtRs)),
          DataGridCell<double>(columnName: r'Udhar $', value: _d(e.uAmtDollar)),
          DataGridCell<double>(columnName: 'Out AmtRs', value: _d(e.oAmtRs).abs()),
          DataGridCell<double>(columnName: r'Out Amt $', value: _d(e.oAmtDollar)),
          DataGridCell<String>(columnName: 'Trn Type', value: e.trnType),
          DataGridCell<String>(columnName: 'TraType', value: e.traType),
          DataGridCell<String>(columnName: 'Inv Date', value: formatDateFromString(e.orgInvDate ?? e.dueDate!)),
          DataGridCell<String>(columnName: 'Dr/Cr', value: e.drCr),
          DataGridCell<double>(columnName: 'Amt Rs', value: _d(e.amtRs)),
          DataGridCell<double>(columnName: r'Amt $', value: _d(e.amtDollar)),
        ]),
        entry);
  }

  @override
  List<DataGridRow> get rows => _dataGridRows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    return DataGridRowAdapter(
      color: rows.indexOf(row) % 2 == 0 ? AppColors.tableRowAlt : AppColors.surface,
      cells: [
        for (final cell in row.getCells())
          Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 5.0),
            child: Text(
              Dec.formatCell(cell.columnName, cell.value),
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
      ],
    );
  }

  /// $ can be typed on a row once the payment itself has a $ amount.
  @override
  bool onCellBeginEdit(
      DataGridRow dataGridRow, RowColumnIndex rowColumnIndex, GridColumn column) {
    final header = dollarHeader;
    if (!_isDollar(column.columnName)) return true;
    if (header == null) return false;
    return (_isJama(column.columnName) ? header.jamaDollar() : header.udharDollar()) > 0;
  }

  @override
  Widget? buildEditWidget(DataGridRow dataGridRow, RowColumnIndex rowColumnIndex,
      GridColumn column, CellSubmit submitCell) {
    final String displayText = Dec.text(
        dataGridRow
            .getCells()
            .firstWhereOrNull((cell) => cell.columnName == column.columnName)
            ?.value,
        _isDollar(column.columnName) ? Dec.amountDollar : Dec.amountRs,
        empty: '');
    final T? entry = paymentEntryOf<T>(dataGridRow);
    if (entry != null) _typedOf[entry] = null;
    _isEditing = true;

    return Container(
      alignment: Alignment.centerLeft,
      child: TextField(
        autofocus: true,
        controller: editingController..text = displayText,
        textAlign: TextAlign.left,
        style: const TextStyle(fontSize: 12),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.all(4),
        ),
        inputFormatters: [
          Dec.inputFormatter(_isDollar(column.columnName) ? Dec.amountDollar : Dec.amountRs)
        ],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (value) {
          if (entry != null) _typedOf[entry] = value;
        },
        onSubmitted: (_) {
          _byEnter = true;
          submitCell();
        },
      ),
    );
  }

  /// An amount typed on a row can't be more than that row's own outstanding
  /// (before this payment). The cell stays open until the amount is valid.
  @override
  Future<bool> canSubmitCell(
      DataGridRow dataGridRow, RowColumnIndex rowColumnIndex, GridColumn column) async {
    final String name = column.columnName;
    final dynamic entry = paymentEntryOf<T>(dataGridRow);
    final String? typed = entry == null ? null : _typedOf[entry as Object];
    if (typed == null) return true;

    final bool dollar = _isDollar(name);
    if (dollar && !PaymentRowAmounts.hasDollar(entry)) return true;

    final int decimals = dollar ? Dec.amountDollar : Dec.amountRs;
    final double entered = Dec.round(_d(typed), decimals);
    final double limit = dollar
        ? math.max(0.0, Dec.round(PaymentRowAmounts.balanceDollar(entry), decimals))
        : Dec.round(_d(entry.bAmtRs).abs(), decimals);
    if (entered <= limit) return true;
    _byEnter = false;

    showPaymentLimitDialog('$name (${entered.toStringAsFixed(decimals)}) cannot be greater than '
        '${dollar ? r'Out Amt $' : 'Out AmtRs'} (${limit.toStringAsFixed(decimals)}).');
    return false;
  }

  @override
  void onCellCancelEdit(
      DataGridRow dataGridRow, RowColumnIndex rowColumnIndex, GridColumn column) {
    _isEditing = false;
  }

  @override
  Future<void> onCellSubmit(
      DataGridRow dataGridRow, RowColumnIndex rowColumnIndex, GridColumn column) async {
    _isEditing = false;
    final bool byEnter = _takeByEnter();
    // Before the change: a new amount can move the row in a sorted list
    final int below = effectiveRows.indexOf(dataGridRow) + 1;
    final Object? next = below > 0 && below < effectiveRows.length
        ? paymentEntryOf<Object>(effectiveRows[below])
        : null;
    final T? entry = paymentEntryOf<T>(dataGridRow);
    final int index = entry == null ? -1 : _entries.indexOf(entry);
    if (entry == null || index == -1) {
      infoDialog(messageText: 'Data not found in the list for this row.');
      return;
    }

    // Enter without typing leaves the row as it is
    final String? typed = _typedOf[entry];
    if (typed != null) {
      _apply(entry, column.columnName, _d(typed));
      _typedOf[entry] = null;
      _dataGridRows[index] = _buildDataRow(entry);
      for (int i = 0; i < _amountColumnEnd; i++) {
        notifyDataSourceListeners(rowColumnIndex: RowColumnIndex(rowColumnIndex.rowIndex, i));
      }
      _updateBalances();
      onDollarChanged?.call();
    }
    afterSubmit(rowColumnIndex);
    _refreshWhenClosed();
    if (byEnter) onEnter?.call(entry, next, column.columnName);
  }

  /// Columns up to and including Out Amt $: the ones an amount can change.
  static const int _amountColumnEnd = 9;

  /// A click on another cell submits this one and then opens the clicked one.
  /// Refreshing the whole grid in between throws away the clicked cell: the grid
  /// then waits for a cell that is not on screen and no cell opens any more. So
  /// refresh after that, and only if no other cell was opened.
  void _refreshWhenClosed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isEditing) notifyListeners();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _apply(dynamic e, String column, double value) {
    final bool jama = _isJama(column);
    if (_isDollar(column)) {
      final double v = Dec.roundAmountDollar(value);
      jama ? e.jAmtDollar = v : e.uAmtDollar = v;
    } else {
      final double v = Dec.roundAmountRs(value);
      jama ? e.jAmtRs = v : e.uAmtRs = v;
      final header = dollarHeader;
      if (header != null) {
        PaymentRowAmounts.fillDollar(e, _entries, header, isJama: jama);
      }
    }
    // A row is either Jama or Udhar
    if (jama) {
      e.uAmtRs = 0.0;
      e.uAmtDollar = 0.0;
    } else {
      e.jAmtRs = 0.0;
      e.jAmtDollar = 0.0;
    }
  }

  void _updateBalances() {
    void update(TextEditingController total, TextEditingController left, double used) {
      if (total.text.isEmpty) return;
      left.text = (_d(total.text) - used).toStringAsFixed(Dec.amountRs);
    }

    update(jamaRsController, jamaBalanceController,
        PaymentRowAmounts.sum(_entries, PaymentRowAmounts.jamaRs));
    update(udharRsController, udharBalanceController,
        PaymentRowAmounts.sum(_entries, PaymentRowAmounts.udharRs));
  }

  /// Called after a row was submitted (the Book grid moves on to the Account grid).
  void afterSubmit(RowColumnIndex rowColumnIndex) {}

  @override
  Widget? buildTableSummaryCellWidget(GridTableSummaryRow summaryRow,
      GridSummaryColumn? summaryColumn, RowColumnIndex rowColumnIndex, String summaryValue) {
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Text(
        Dec.formatSummary(summaryColumn?.columnName, summaryValue),
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
