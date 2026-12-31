import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// The text field under each column name of a search list ([AppDataGrid]).
class _Source extends DataGridSource {
  _Source(List<List<Object?>> data) {
    _rows = [
      for (final r in data)
        DataGridRow(cells: [
          DataGridCell<int>(columnName: 'ID', value: r[0] as int),
          DataGridCell<String>(columnName: 'Party', value: r[1] as String?),
          DataGridCell<double>(columnName: 'Amount', value: r[2] as double?),
          DataGridCell<bool>(columnName: 'Active', value: r[3] as bool),
        ]),
    ];
  }
  late final List<DataGridRow> _rows;

  @override
  List<DataGridRow> get rows => _rows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) => DataGridRowAdapter(
      cells: [for (final c in row.getCells()) Text('${c.value}')]);
}

const _data = [
  [1, 'Shree Diamond', 1234.5, true],
  [2, 'Om Gems', 10.0, false],
  [12, 'Shreeji Export', 0.7999999999, true],
  [20, 'Ratna', null, true],
  [21, null, -105.25, false],
];

Finder _field(String column) => find.descendant(
    of: find.byKey(ValueKey('grid_column_search_$column')), matching: find.byType(TextField));

void main() {
  late _Source source;
  late StateSetter rebuild;
  late List<DataGridRow> selected;
  late int sorted;
  bool showColumnSearch = true;
  double width = 1000;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    source = _Source(_data);
    selected = [];
    sorted = 0;
    final controller = DataGridController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: StatefulBuilder(builder: (context, set) {
              rebuild = set;
              return AppDataGrid(
                source: source,
                controller: controller,
                showColumnSearch: showColumnSearch,
                onSelectionChanged: (added, _) => selected.addAll(added),
                onCellDoubleTap: (d) => sorted++,
                columns: [
                  for (final c in ['ID', 'Party', 'Amount', 'Active'])
                    AppDataGrid.buildColumn(columnName: c, labelText: c, width: 250),
                ],
              );
            }),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    showColumnSearch = true;
    width = 1000;
  });

  List<int> ids() => source.effectiveRows.map((r) => r.getCells().first.value as int).toList();

  Future<void> type(WidgetTester tester, String column, String text) async {
    await tester.enterText(_field(column), text);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
  }

  testWidgets('text, number and tick columns', (tester) async {
    await open(tester);
    Future<void> check(String column, String text, List<int> expected) async {
      await type(tester, column, text);
      expect(ids(), expected, reason: '$column "$text"');
      await type(tester, column, '');
      expect(ids(), [1, 2, 12, 20, 21], reason: '$column cleared after "$text"');
    }

    await check('Party', 'shree', [1, 12]);
    await check('Party', 'GEMS', [2]);
    await check('Party', 'zzz', []);
    await check('ID', '2', [2, 12, 20, 21]);
    await check('ID', '20', [20]);
    await check('Amount', '1,234', [1]);
    await check('Amount', '1,234.500', [1]);
    await check('Amount', '34', [1]);
    await check('Amount', '10.0', [2]);
    await check('Amount', '10.', [2]);
    await check('Amount', '0.8', [12]); // shown as 0.8000000
    await check('Amount', '-105', [21]);
    await check('Amount', '-105.25', [21]);
    await check('Amount', 'abc', []);
    await check('Active', 'y', [1, 12, 20]);
    await check('Active', 'false', [2, 21]);
    await check('Active', 'x', []);
  });

  testWidgets('more than one column, and a new source from a rebuild', (tester) async {
    await open(tester);
    await type(tester, 'Party', 'shree');
    await type(tester, 'ID', '2');
    expect(ids(), [12]);
    rebuild(() => source = _Source([..._data, [32, 'Shree New', 5.0, true]]));
    await tester.pumpAndSettle();
    expect(ids(), [12, 32]);
    expect(tester.widget<TextField>(_field('Party')).controller!.text, 'shree');
    await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('grid_column_search_Party')), matching: find.byIcon(Icons.close)));
    await tester.pumpAndSettle();
    expect(ids(), [2, 12, 20, 21, 32]);
  });

  testWidgets('focus stays in the field while typing', (tester) async {
    await open(tester);
    await tester.tap(_field('Party'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    final node = tester.widget<TextField>(_field('Party')).focusNode!;
    expect(node.hasFocus, isTrue, reason: 'focus at once, not after the double click time');
    for (final t in ['s', 'sh', 'shz', 'sh']) {
      tester.testTextInput.enterText(t);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(node.hasFocus, isTrue);
    }
    expect(ids(), [1, 12]);
    rebuild(() => source = _Source(_data));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(tester.widget<TextField>(_field('Amount')).focusNode!.hasFocus, isTrue);
  });

  testWidgets('double click in the field does not sort; no row gets selected', (tester) async {
    await open(tester);
    await tester.tap(_field('Party'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(_field('Party'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(source.sortedColumns, isEmpty);
    expect(sorted, 0);

    await tester.tap(find.text('Om Gems'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(selected.length, 1);
    await type(tester, 'Party', 'ratna');
    await type(tester, 'Party', '');
    expect(selected.length, 1);
  });

  testWidgets('filter popup takes over a typed column, Clear All clears both', (tester) async {
    await open(tester);
    await type(tester, 'ID', '2');
    await type(tester, 'Active', 'yes');
    expect(ids(), [12, 20]);
    expect(find.text('Active Filters:'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('grid_filter_icon_ID')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    tester.takeException(); // the wide test font does not fit the popup's buttons
    final range = find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));
    expect(tester.widget<TextField>(range.at(0)).controller!.text, '');
    await tester.enterText(range.at(0), '20');
    await tester.tap(find.text('Apply Range Filter'));
    await tester.pumpAndSettle();
    expect(ids(), [20]);
    expect(tester.widget<TextField>(_field('ID')).controller!.text, '');
    await tester.tap(find.text('Clear All'));
    await tester.pumpAndSettle();
    expect(ids(), [1, 2, 12, 20, 21]);
    expect(tester.widget<TextField>(_field('Active')).controller!.text, '');
  });

  testWidgets('tick list of the popup works on a tick column', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('grid_filter_icon_Active')));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byType(Checkbox)).at(1)); // false
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(ids(), [1, 12, 20]);
  });

  testWidgets('text stays when the column is scrolled away and back', (tester) async {
    width = 400;
    await open(tester);
    await type(tester, 'ID', '2');
    final scroll = tester
        .stateList<ScrollableState>(find.descendant(of: find.byType(SfDataGrid), matching: find.byType(Scrollable)))
        .firstWhere((s) => s.position.axis == Axis.horizontal && s.position.maxScrollExtent > 300)
        .position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_field('ID').hitTestable(), findsNothing);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(_field('ID')).controller!.text, '2');
    expect(ids(), [2, 12, 20, 21]);
  });

  testWidgets('can be turned off', (tester) async {
    showColumnSearch = false;
    await open(tester);
    expect(find.byType(TextField), findsNothing);
  });
}
