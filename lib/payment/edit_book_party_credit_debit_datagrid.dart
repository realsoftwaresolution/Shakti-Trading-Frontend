import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/payment/payment_details_model.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';

class EditBookPartyCreditDebitDataGrid extends DataGridSource {
  List<DataGridRow> _dataGridRows = [];
  final DefaultController defaultController = Get.find<DefaultController>();
  final DataGridController _accountDataGridController;
  final TextEditingController udharDebitController;
  final TextEditingController bookUdharController;
  final TextEditingController bookCreditController;
  final TextEditingController jamaCreditController;

  dynamic newCellValue;
  TextEditingController editingController = TextEditingController();

  EditBookPartyCreditDebitDataGrid(
      RxList<PaymentDetailsModel> paymentDetData,
      this._accountDataGridController,
      this.udharDebitController,
      this.bookUdharController,
      this.bookCreditController,
      this.jamaCreditController) {
    // Convert the RxList to a standard list for calculations
    List<PaymentDetailsModel> dataList = paymentDetData.toList();

    // Populate the data grid rows
    _dataGridRows = dataList.map<DataGridRow>((data) {   if (data.drCr!.toUpperCase() == 'DR') {
      data.oAmtRs = (data.bAmtRs ?? 0.00) +
          (data.uAmtRs ?? 0.00) -
          (data.jAmtRs ?? 0.00);
    } else if (data.drCr!.toUpperCase() == 'CR') {
      data.oAmtRs = (data.bAmtRs ?? 0.00) +
          (data.jAmtRs ?? 0.00) -
          (data.uAmtRs ?? 0.00);
    }
      return DataGridRow(cells: [
        DataGridCell<int>(columnName: 'Id', value: data.mstID),
        DataGridCell<String>(
            columnName: 'Due Date', value: formatDateFromString(data.dueDate!)),
        DataGridCell<String>(columnName: 'Inv No', value: data.invNo),
        DataGridCell<double>(columnName: 'Jama Rs', value: data.jAmtRs),
        DataGridCell<double>(columnName: 'Udhar Rs', value:data.uAmtRs),
        DataGridCell<double>(columnName: 'Out AmtRs', value: data.oAmtRs),
        DataGridCell<String>(columnName: 'Trn Type', value: data.trnType),
        DataGridCell<String>(columnName: 'TraType', value: data.traType),
        DataGridCell<String>(
            columnName: 'Inv Date', value: formatDateFromString(data.dueDate!)),
        DataGridCell<String>(columnName: 'Dr/Cr', value: data.drCr),
        DataGridCell<double>(columnName: 'Amt Rs', value: data.amtRs),
      ]);
    }).toList();
  }

  @override
  List<DataGridRow> get rows => _dataGridRows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    // Alternate row colors based on the index of the row
    int rowIndex = rows.indexOf(row);

    // Check if the row is the summary row
    bool isSummaryRow =
        row.getCells().any((cell) => cell.value.toString().contains('Total'));

    return DataGridRowAdapter(
      color: isSummaryRow
          ? (AppColors.isDark ? const Color(0xFF334155) : Colors.grey[300])
          : rowIndex % 2 == 0
              ? AppColors.tableRowAlt
              : AppColors.surface,
      cells: row.getCells().map<Widget>((dataGridCell) {
        return Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 5.0),
          child: Text(
            Dec.formatCell(dataGridCell.columnName, dataGridCell.value),
            style: TextStyle(
              fontSize: 12,
              color: isSummaryRow
                  ? (AppColors.isDark ? Colors.white : Colors.black87)
                  : AppColors.textPrimary,
              fontWeight: isSummaryRow
                  ? FontWeight.bold
                  : FontWeight.normal, // Bold for summary row
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget? buildEditWidget(DataGridRow dataGridRow,
      RowColumnIndex rowColumnIndex, GridColumn column, CellSubmit submitCell) {
    final String displayText = dataGridRow
        .getCells()
        .firstWhereOrNull((DataGridCell dataGridCell) =>
    dataGridCell.columnName == column.columnName)
        ?.value
        ?.toString() ??
        '';

    // Reset new cell values to avoid persisting previous values
    newCellValue = null;

    return Container(
      constraints: const BoxConstraints(
        minHeight: 0,
        minWidth: 0,
        maxHeight: double.infinity,
        maxWidth: double.infinity,
      ),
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
        inputFormatters: [Dec.inputFormatter(Dec.amountRs)],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (String value) {
          if (value.isNotEmpty) {
            newCellValue = value;
          }
        },
        onSubmitted: (String value) {
          submitCell();
        },
      ),
    );
  }

  bool _limitDialogShown = false;

  /// Jama Rs / Udhar Rs typed on a row can't be more than that row's
  /// Out AmtRs (the balance before this payment). The cell stays in edit
  /// mode until a valid amount is entered.
  @override
  Future<bool> canSubmitCell(DataGridRow dataGridRow,
      RowColumnIndex rowColumnIndex, GridColumn column) async {
    if (column.columnName != 'Jama Rs' && column.columnName != 'Udhar Rs') {
      return true;
    }
    if (newCellValue == null) return true;
    final double entered = double.tryParse(newCellValue.toString()) ?? 0.0;

    final int? key = dataGridRow
        .getCells()
        .firstWhereOrNull((cell) => cell.columnName == 'Id')
        ?.value as int?;
    if (key == null) return true;
    final row = defaultController.bookPartyPaymentDetailsList
        .firstWhereOrNull((data) => data.mstID == key);
    if (row == null) return true;

    final dynamic b = row.bAmtRs;
    final double bAmt = b is num ? b.toDouble() : (double.tryParse('${b ?? ''}') ?? 0.0);
    final double outAmt = Dec.roundAmountRs(bAmt.abs());
    if (Dec.roundAmountRs(entered) <= outAmt) return true;

    if (!_limitDialogShown) {
      _limitDialogShown = true;
      infoDialog(
          messageText:
              '${column.columnName} (${entered.toStringAsFixed(Dec.amountRs)}) cannot be greater than Out AmtRs (${outAmt.toStringAsFixed(Dec.amountRs)}).');
      Future.delayed(const Duration(milliseconds: 800), () => _limitDialogShown = false);
    }
    return false;
  }

  @override
  Future<void> onCellSubmit(DataGridRow dataGridRow,
      RowColumnIndex rowColumnIndex, GridColumn column) async {
    final int? paymentMstId = dataGridRow
        .getCells()
        .firstWhere((cell) => cell.columnName == 'Id',
        orElse: () =>
        const DataGridCell<String>(columnName: 'Id', value: null))
        .value;

    if (paymentMstId == null) {
      return; // Handle the case where the ID is null
    }

    final int originalIndex = defaultController.bookPartyPaymentDetailsList
        .indexWhere((data) => data.mstID == paymentMstId);

    if (originalIndex == -1) {
      infoDialog(
          messageText: "Data not found in the list for Id: $paymentMstId");
      return; // Data not found, so we exit the method
    }

    final PaymentDetailsModel currentData =
    defaultController.bookPartyPaymentDetailsList[originalIndex];

    // Parse the initial value from jamaCreditController.text
    double initialDebitValue =
        double.tryParse(udharDebitController.text) ?? 0.0;
    double initialCreditValue =
        double.tryParse(jamaCreditController.text) ?? 0.0;
    // currentData.oAmtRs = currentData.bAmtRs;

    if (column.columnName == 'Jama Rs') {
      if (newCellValue != null) {
        if (currentData.drCr!.toUpperCase() == 'DR') {
          currentData.jAmtRs = double.tryParse(newCellValue) ?? 0.0;
          currentData.uAmtRs = 0.0;
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.uAmtRs ?? 0.00) -
              (double.tryParse(newCellValue) ?? 0.0);
        } else if (currentData.drCr!.toUpperCase() == 'CR') {
          currentData.jAmtRs = double.tryParse(newCellValue) ?? 0.0;
          currentData.uAmtRs = 0.0;
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (double.tryParse(newCellValue) ?? 0.0) -
              (currentData.uAmtRs ?? 0.00);
        }
        if (kDebugMode) {
          print('CURRENT JAMT Jama Rs: ${currentData.jAmtRs}');
          print('CURRENT UAMT Jama Rs: ${currentData.uAmtRs}');
          print('CURRENT Invoice No: ${currentData.invNo}');
          print('CURRENT BAmt: ${currentData.bAmtRs}');
          print('CURRENT OAmt Rs: ${currentData.oAmtRs}');
        }
      } else {
        // currentData.jAmtRs = 0.0;
        currentData.uAmtRs = 0.0;
        if (currentData.drCr!.toUpperCase() == 'DR') {
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.uAmtRs ?? 0.00) -
              (currentData.jAmtRs ?? 0.0);
        } else if (currentData.drCr!.toUpperCase() == 'CR') {
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.jAmtRs ?? 0.00) -
              (currentData.uAmtRs ?? 0.0);
        }
      }
    } else if (column.columnName == 'Udhar Rs') {
      if (newCellValue != null) {
        if (currentData.drCr!.toUpperCase() == 'DR') {
          currentData.uAmtRs = double.tryParse(newCellValue);
          currentData.jAmtRs = 0.0;
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (double.tryParse(newCellValue) ?? 0.0) -
              (currentData.jAmtRs ?? 0.00);
        } else if (currentData.drCr!.toUpperCase() == 'CR') {
          currentData.uAmtRs = double.tryParse(newCellValue);
          currentData.jAmtRs = 0.0;
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.jAmtRs ?? 0.00) -
              (double.tryParse(newCellValue) ?? 0.0);
        }

        /// Need to Refactor this Logic
        // Need to Refactor this Logic
        if (kDebugMode) {
          print('CURRENT JAMT Udhar Rs: ${currentData.jAmtRs}');
          print('CURRENT UAMT Udhar Rs: ${currentData.uAmtRs}');
          print('CURRENT Invoice No: ${currentData.invNo}');
          print('CURRENT BAmt: ${currentData.bAmtRs}');
          print('CURRENT OAmt Rs: ${currentData.oAmtRs}');
        }
      } else {
        currentData.jAmtRs = 0.0;
        if (currentData.drCr!.toUpperCase() == 'DR') {
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.uAmtRs ?? 0.00) -
              (currentData.jAmtRs ?? 0.0);
        } else if (currentData.drCr!.toUpperCase() == 'CR') {
          currentData.oAmtRs = (currentData.bAmtRs ?? 0.00) +
              (currentData.jAmtRs ?? 0.00) -
              (currentData.uAmtRs ?? 0.0);
        }
      }
    }

    // Update the grid row with the new data
    _dataGridRows[rowColumnIndex.rowIndex] = DataGridRow(cells: [
      DataGridCell<int>(columnName: 'Id', value: currentData.mstID),
      DataGridCell<String>(
          columnName: 'Due Date',
          value: formatDateFromString(currentData.dueDate!)),
      DataGridCell<String>(columnName: 'Inv No', value: currentData.invNo),
      DataGridCell<double>(
          columnName: 'Jama Rs', value: currentData.jAmtRs),
      DataGridCell<double>(
          columnName: 'Udhar Rs', value: currentData.uAmtRs),
      DataGridCell<double>(
          columnName: 'Out AmtRs', value: currentData.oAmtRs!.abs()),
      DataGridCell<String>(columnName: 'Trn Type', value: currentData.trnType),
      DataGridCell<String>(columnName: 'TraType', value: currentData.traType),
      DataGridCell<String>(
          columnName: 'Inv Date',
          value: formatDateFromString(currentData.dueDate!)),
      DataGridCell<String>(columnName: 'Dr/Cr', value: currentData.drCr),
      DataGridCell<double>(columnName: 'Amt Rs', value: currentData.amtRs),
    ]);

    if (column.columnName == 'Jama Rs') {
      double sumJamaRs = _dataGridRows.fold(0.0, (sum, row) {
        final DataGridCell jamaCell =
        row.getCells().firstWhere((cell) => cell.columnName == 'Jama Rs');
        return sum + (jamaCell.value ?? 0.0);
      });

      double updatedDebitValue = initialDebitValue - sumJamaRs;
      bookCreditController.text = updatedDebitValue.toString();
    } else if (column.columnName == 'Udhar Rs') {
      double sumUdharRs = _dataGridRows.fold(0.0, (sum, row) {
        final DataGridCell udharCell =
        row.getCells().firstWhere((cell) => cell.columnName == 'Udhar Rs');
        return sum + (udharCell.value ?? 0.0);
      });

      double updatedCreditValue = initialCreditValue - sumUdharRs;
      bookUdharController.text = updatedCreditValue.toString();
    }

    newCellValue = null;

    bool isLastRow = rowColumnIndex.rowIndex == (_dataGridRows.length - 1);

    if (isLastRow) {
      if (udharDebitController.text.isNotEmpty) {
        _accountDataGridController.beginEdit(RowColumnIndex(0, 4));
      } else {
        _accountDataGridController.beginEdit(RowColumnIndex(0, 3));
      }
    }

    // Notify listeners to refresh the DataGrid
    notifyListeners();
  }

  @override
  Widget? buildTableSummaryCellWidget(
      GridTableSummaryRow summaryRow,
      GridSummaryColumn? summaryColumn,
      RowColumnIndex rowColumnIndex,
      String summaryValue) {
    // Check if it's the first column to show "Total" label
    // bool isFirstColumn = rowColumnIndex.columnIndex == 0;

    return Container(
      alignment: /*isFirstColumn ? Alignment.centerLeft : */
          Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Text(
        /*isFirstColumn ? 'Total' :*/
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