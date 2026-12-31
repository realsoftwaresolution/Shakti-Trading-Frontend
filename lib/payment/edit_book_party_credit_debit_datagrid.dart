import 'package:flutter/widgets.dart';
import 'package:real_web_rough_entry_system/payment/payment_allocation_grid.dart';
import 'package:real_web_rough_entry_system/payment/payment_details_model.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// Book party rows of a saved payment
/// The book side is the opposite of the payment: Jama is taken from the
/// payment's Udhar amount and Udhar from its Jama amount.
class EditBookPartyCreditDebitDataGrid extends PaymentAllocationGrid<PaymentDetailsModel> {
  EditBookPartyCreditDebitDataGrid(
    super.entries,
    this._accountDataGridController,
    TextEditingController udharDebitController,
    TextEditingController bookUdharController,
    TextEditingController bookCreditController,
    TextEditingController jamaCreditController, {
    super.dollarHeader,
    super.onDollarChanged,
  }) : super(
          jamaRsController: udharDebitController,
          udharRsController: jamaCreditController,
          jamaBalanceController: bookCreditController,
          udharBalanceController: bookUdharController,
        );

  final DataGridController _accountDataGridController;

  @override
  void afterSubmit(RowColumnIndex rowColumnIndex) {
    if (rowColumnIndex.rowIndex != rows.length - 1) return;
    // Payment is Udhar -> account Udhar Rs, else account Jama Rs
    _accountDataGridController
        .beginEdit(RowColumnIndex(0, jamaRsController.text.isNotEmpty ? 5 : 3));
  }
}
