import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';

/// Presses real keys in the text field under a column name. The list must stay
/// open: no key may reach the shortcuts of the screen (E / Esc = close the
/// list, F, R, Enter = open the row) or the row keys of the grid.
Future<void> checkKeysStayInField(WidgetTester tester, Finder field) async {
  AppDataGrid grid() => tester.widget<AppDataGrid>(find.byType(AppDataGrid));
  Future<void> wait() async {
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  final controller = grid().controller;
  // A row picked before: Enter would open it. (Where picking a row opens it at
  // once, nothing is picked.)
  if (controller != null && grid().onSelectionChanged == null) {
    controller.selectedIndex = 0;
    await wait();
  }
  await tester.tap(field);
  await wait();
  final selected = controller?.selectedIndex;
  final focused = FocusManager.instance.primaryFocus;
  for (final key in [
    LogicalKeyboardKey.keyE, LogicalKeyboardKey.keyF, LogicalKeyboardKey.keyR, LogicalKeyboardKey.keyN, //
    LogicalKeyboardKey.space, LogicalKeyboardKey.digit1, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.home, LogicalKeyboardKey.end, LogicalKeyboardKey.pageDown, LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter, LogicalKeyboardKey.escape,
  ]) {
    await tester.sendKeyEvent(key);
    await wait();
    expect(find.byType(AppDataGrid), findsOneWidget, reason: '${key.keyLabel}: the list must stay open');
    expect(find.byType(Dialog), findsNothing, reason: key.keyLabel);
    expect(controller?.selectedIndex, selected, reason: '${key.keyLabel}: no row may be picked');
    expect(FocusManager.instance.primaryFocus, focused, reason: '${key.keyLabel}: the cursor must stay');
  }

  // The field's own keys still work.
  await tester.enterText(field, 'abc');
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
  expect(tester.widget<TextField>(field).controller!.text, '');
  await wait();

  // Tab goes to the field of the next column, not to a row.
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await wait();
  expect(controller?.selectedIndex, selected);
  expect(FocusManager.instance.primaryFocus, isNot(focused));
  bool inField = false;
  FocusManager.instance.primaryFocus!.context!.visitAncestorElements((e) {
    final key = e.widget.key;
    if (key is ValueKey && '${key.value}'.startsWith('grid_column_search_')) inField = true;
    return !inField;
  });
  expect(inField, isTrue, reason: 'Tab: the next text field');
  expect(find.byType(AppDataGrid), findsOneWidget);
}
