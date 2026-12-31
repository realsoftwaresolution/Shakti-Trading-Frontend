import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/payment/payment_mst_model.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';

class PaymentDataGridSource extends DataGridSource {
  List<DataGridRow> _dataGridRows = [];
  final DefaultController defaultController = Get.find<DefaultController>();

  PaymentDataGridSource(RxList<PaymentMstModel> partyList) {
    _dataGridRows = partyList
        .where((e) => e.companyCode == defaultController.companyCode.value)
        .map(_buildDataRow)
        .toList();
  }

  static double _amount(dynamic v) =>
      v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0.0);

  static DataGridRow _buildDataRow(PaymentMstModel payment) {
    return DataGridRow(cells: [
      DataGridCell<int>(columnName: 'Id', value: payment.paymentMstID),
      DataGridCell<String>(
          columnName: 'Date',
          value: payment.paymentDate == null ? '' : formatDateFromString(payment.paymentDate!)),
      DataGridCell<String>(columnName: 'Day', value: payment.paymentDay ?? ''),
      DataGridCell<String>(columnName: 'Cheque No.', value: payment.chequeNo ?? ''),
      DataGridCell<String>(columnName: 'Party', value: getPartyName(payment.partyCode)),
      DataGridCell<String>(columnName: 'Account', value: getPartyName(payment.accountCode)),
      DataGridCell<String>(columnName: 'Rate Type', value: payment.rateType ?? ''),
      DataGridCell<double>(columnName: 'Ex.Rate', value: _amount(payment.exRate)),
      DataGridCell<double>(columnName: 'Jama AmtRs', value: _amount(payment.jAmtRs)),
      DataGridCell<double>(columnName: r'Jama Amt $', value: _amount(payment.jAmtDollar)),
      DataGridCell<double>(columnName: 'Udhar AmtRs', value: _amount(payment.uAmtRs)),
      DataGridCell<double>(columnName: r'Udhar Amt $', value: _amount(payment.uAmtDollar)),
      DataGridCell<String>(columnName: 'Remarks', value: payment.remarks1 ?? ''),
      DataGridCell<double>(columnName: 'Acc. AmtRs', value: _amount(payment.aAmtRs)),
      DataGridCell<double>(columnName: r'Acc. Amt $', value: _amount(payment.aAmtDollar)),
    ]);
  }

  void updateDataSource(List<PaymentMstModel> newData) {
    _dataGridRows = newData.map(_buildDataRow).toList();

    // Notify the DataGrid about the changes
    notifyListeners();
  }

  void resetData() {
    updateDataSource(
        defaultController.paymentMstList); // Reset to original data
  }

  // List<PartyMstModel> partyMstList = [...]; // Your list of PartyMstModel objects

  // String formatDateWithTime(String date) {
  //   // Parse the date string into a DateTime object
  //   DateTime parsedDate = DateTime.parse(date);
  //
  //   // Format the DateTime object into the desired format
  //   String formattedDate =
  //       DateFormat('dd-MM-yyyy hh:mm:ss a').format(parsedDate);
  //
  //   return formattedDate;
  // }

  @override
  Widget? buildTableSummaryCellWidget(
      GridTableSummaryRow summaryRow,
      GridSummaryColumn? summaryColumn,
      RowColumnIndex rowColumnIndex,
      String summaryValue) {
    // Check if it's the first column to show "Total" label
    bool isFirstColumn = false;
    // if (summaryColumn!.name == 'Date') {
    //   isFirstColumn = true;
    // }
    return Container(
      alignment: /*isFirstColumn ? Alignment.centerLeft : */
          Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Text(
        /*isFirstColumn ? 'Total' :*/
        Dec.formatSummary(summaryColumn?.columnName, summaryValue),
        // isFirstColumn ? summaryValue : double.parse(summaryValue).toStringAsFixed(2), // 'Total' in the first column
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  List<DataGridRow> get rows => _dataGridRows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    // Alternate row colors based on the index of the row
    int rowIndex = rows.indexOf(row);

    return DataGridRowAdapter(
      color: rowIndex % 2 == 0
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
              color: AppColors.textPrimary,
            ),
          ),
        );
      }).toList(),
    );
  }
}
