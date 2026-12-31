import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// Remembers which payment entry each grid row was built from.
///
/// One invoice can have both a PARTY and a BROKER entry with the same Inv No
/// and MstID, so a row must never be looked up by those values.
final Expando<Object> _rowEntries = Expando<Object>('paymentGridRow');

DataGridRow linkPaymentRow(DataGridRow row, Object entry) {
  _rowEntries[row] = entry;
  return row;
}

T? paymentEntryOf<T extends Object>(DataGridRow row) => _rowEntries[row] as T?;

bool _limitDialogActive = false;

/// Alert for an amount above the row's balance. Enter or OK closes it.
///
/// The grid takes the focus back to the cell while the alert is open, so the
/// Enter that closes it also submits the cell again. Until shortly after the
/// alert has closed, further calls are ignored so that it can't open twice.
Future<void> showPaymentLimitDialog(String messageText) async {
  if (_limitDialogActive || Get.overlayContext == null) return;
  _limitDialogActive = true;

  bool closed = false;
  void close() {
    if (closed) return;
    closed = true;
    Get.back();
  }

  bool onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      close();
      return true;
    }
    return false;
  }

  HardwareKeyboard.instance.addHandler(onKey);
  try {
    await Get.defaultDialog(
      title: 'Alert',
      content: Text(messageText),
      barrierDismissible: false,
      onConfirm: close,
      textConfirm: 'OK',
    );
  } finally {
    closed = true;
    HardwareKeyboard.instance.removeHandler(onKey);
    Timer(const Duration(milliseconds: 300), () => _limitDialogActive = false);
  }
}
