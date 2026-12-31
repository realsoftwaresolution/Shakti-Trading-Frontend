import 'package:flutter/widgets.dart';
import 'package:real_web_rough_entry_system/payment/payment_allocation_grid.dart';
import 'package:real_web_rough_entry_system/payment/payment_details_model.dart';

/// Account party rows of a saved payment
class EditAccountPartyCreditDebitDataGrid extends PaymentAllocationGrid<PaymentDetailsModel> {
  EditAccountPartyCreditDebitDataGrid(
    super.entries,
    TextEditingController udharDebitController,
    TextEditingController accountUdharController,
    TextEditingController accountCreditController,
    TextEditingController jamaCreditController, {
    super.dollarHeader,
    super.onDollarChanged,
    super.onEnter,
  }) : super(
          jamaRsController: jamaCreditController,
          udharRsController: udharDebitController,
          jamaBalanceController: accountCreditController,
          udharBalanceController: accountUdharController,
        );
}
