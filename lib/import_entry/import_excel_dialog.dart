import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One item read from the "IN PROGRAM" Excel (names as written in the Excel).
class ImportExcelRow {
  final int excelRow;
  final String size; // -> Charni
  final String clarity;
  final String shape;
  final String color;
  final int pcs;
  final double wt;
  final double rate;
  final double lessPer;

  ImportExcelRow({
    required this.excelRow,
    required this.size,
    required this.clarity,
    required this.shape,
    required this.color,
    required this.pcs,
    required this.wt,
    required this.rate,
    required this.lessPer,
  });

  static double _d(dynamic v) => v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0.0);

  factory ImportExcelRow.fromJson(Map<String, dynamic> j) => ImportExcelRow(
        excelRow: _d(j['ExcelRow']).toInt(),
        size: (j['Size'] ?? '').toString().trim(),
        clarity: (j['Clarity'] ?? '').toString().trim(),
        shape: (j['Shape'] ?? '').toString().trim(),
        color: (j['Color'] ?? '').toString().trim(),
        pcs: _d(j['Pcs']).toInt(),
        wt: _d(j['Wt']),
        rate: _d(j['Rate']),
        lessPer: _d(j['LessPer']),
      );
}

/// What the server read from the Excel.
class ImportExcelResult {
  final List<ImportExcelRow> rows;
  final int blocks;
  final int skippedNoCt;
  final double totalWt;

  ImportExcelResult({required this.rows, required this.blocks, required this.skippedNoCt, required this.totalWt});
}

/// A master value for the mapping dropdowns (code as used on the Import screen).
class ImportMasterOption {
  final String code;
  final String name;

  /// Other names the master is known by (Clarity Alias, Shape Rep Code).
  final List<String> aliases;

  /// Charni size range (From Size / To Size).
  final double? fromSize;
  final double? toSize;

  const ImportMasterOption(this.code, this.name, {this.aliases = const [], this.fromSize, this.toSize});
}

/// The user's choices in the dialog. Each map: Excel name -> master code
/// ('' = leave empty).
class ImportExcelChoice {
  final String polishTypeCode;
  final Map<String, String> charni;
  final Map<String, String> clarity;
  final Map<String, String> shape;
  final Map<String, String> color;
  final bool replaceItems;

  ImportExcelChoice({
    required this.polishTypeCode,
    required this.charni,
    required this.clarity,
    required this.shape,
    required this.color,
    required this.replaceItems,
  });
}

class _Kind {
  final String key; // saved-mapping key
  final String title;
  final List<ImportMasterOption> options;
  final String Function(ImportExcelRow) nameOf;
  final Map<String, String?> chosen = {}; // Excel name -> code (null = not chosen yet)
  final Map<String, int> count = {};

  _Kind(this.key, this.title, this.options, this.nameOf);
}

/// Shows what was read from the Excel and lets the user match every Excel
/// name to a master (Charni / Clarity / Shape / Color) and pick the Polish
/// Type. Names are matched automatically when they are the same as a master
/// name; choices made here are remembered for the next upload.
Future<ImportExcelChoice?> showImportExcelDialog({
  required ImportExcelResult result,
  required List<ImportMasterOption> polishTypes,
  required List<ImportMasterOption> charnis,
  required List<ImportMasterOption> clarities,
  required List<ImportMasterOption> shapes,
  required List<ImportMasterOption> colors,
  String? defaultPolishType,
  bool hasItems = false,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final kinds = [
    _Kind('charni', 'Charni (Excel size)', charnis, (r) => r.size),
    _Kind('clarity', 'Clarity', clarities, (r) => r.clarity),
    _Kind('shape', 'Shape', shapes, (r) => r.shape),
    _Kind('color', 'Color', colors, (r) => r.color),
  ];
  for (final k in kinds) {
    for (final r in result.rows) {
      final name = k.nameOf(r);
      k.count[name] = (k.count[name] ?? 0) + 1;
    }
    for (final name in k.count.keys) {
      final saved = prefs.getString(_prefKey(k.key, name));
      if (saved != null && (saved.isEmpty || k.options.any((o) => o.code == saved))) {
        k.chosen[name] = saved;
      } else {
        k.chosen[name] = _autoMatch(name, k.options);
      }
    }
  }
  // Polish Type starts as HPHT (matched by name, any case); the user can change it.
  final hpht = polishTypes
      .where((o) => o.name.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_.]'), '') == 'HPHT')
      .map((o) => o.code)
      .firstOrNull;
  final savedPolish = prefs.getString('importExcel.polishType');
  String? polishType = [hpht, defaultPolishType, savedPolish]
      .firstWhere((c) => c != null && c.isNotEmpty && polishTypes.any((o) => o.code == c), orElse: () => null);
  bool replace = false;

  final choice = await Get.dialog<ImportExcelChoice>(
    StatefulBuilder(builder: (context, setState) {
      final missing = kinds.fold<int>(0, (p, k) => p + k.chosen.values.where((v) => v == null).length);
      final noRate = result.rows.where((r) => r.rate <= 0).length;
      final canAdd = polishType != null && missing == 0 && result.rows.isNotEmpty;

      Widget dropdown(List<ImportMasterOption> options, String? value, ValueChanged<String?> onChanged,
          {bool allowEmpty = true}) {
        return DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          isDense: true,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            border: const OutlineInputBorder(),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: value == null ? AppColors.danger : AppColors.borderLight),
            ),
            hintText: 'Select',
          ),
          items: [
            if (allowEmpty)
              DropdownMenuItem<String>(
                value: '',
                child: Text('(leave empty)', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ),
            for (final o in options)
              DropdownMenuItem<String>(value: o.code, child: Text(o.name, style: const TextStyle(fontSize: 13))),
          ],
          onChanged: onChanged,
        );
      }

      Widget kindSection(_Kind k) {
        final names = k.count.keys.toList();
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(k.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              for (final name in names)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 170,
                        child: Text(name.isEmpty ? '(blank in Excel)' : name,
                            style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
                      ),
                      SizedBox(
                        width: 70,
                        child: Text('${k.count[name]} row${k.count[name] == 1 ? '' : 's'}',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ),
                      const Icon(Icons.arrow_forward_rounded, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: dropdown(k.options, k.chosen[name], (v) => setState(() => k.chosen[name] = v)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      }

      return Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.upload_file_rounded, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text('Import from Excel',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${result.rows.length} items, ${result.totalWt.toStringAsFixed(Dec.weight)} ct from ${result.blocks} size blocks.'
                  '${result.skippedNoCt > 0 ? ' ${result.skippedNoCt} rows without CT were skipped.' : ''}',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                if (noRate > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$noRate items have no Rate in the Excel - enter it on those rows before saving.',
                        style: TextStyle(fontSize: 13, color: AppColors.danger)),
                  ),
                const Divider(height: 20),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 248,
                              child: Text('Polish Type (all items) *',
                                  style: TextStyle(
                                      fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              child: dropdown(polishTypes, polishType, (v) => setState(() => polishType = v),
                                  allowEmpty: false),
                            ),
                          ],
                        ),
                        for (final k in kinds) kindSection(k),
                        const SizedBox(height: 14),
                        _preview(result.rows, kinds),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 20),
                if (hasItems)
                  CheckboxListTile(
                    value: replace,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Remove the items already in the list', style: TextStyle(fontSize: 13)),
                    onChanged: (v) => setState(() => replace = v ?? false),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        missing > 0
                            ? '$missing name${missing == 1 ? '' : 's'} still to match (red).'
                            : (polishType == null ? 'Select Polish Type.' : ''),
                        style: TextStyle(fontSize: 12, color: AppColors.danger),
                      ),
                    ),
                    TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: Text('Add ${result.rows.length} items'),
                      onPressed: !canAdd
                          ? null
                          : () {
                              Map<String, String> picked(_Kind k) =>
                                  k.chosen.map((name, code) => MapEntry(name, code ?? ''));
                              Get.back(
                                result: ImportExcelChoice(
                                  polishTypeCode: polishType!,
                                  charni: picked(kinds[0]),
                                  clarity: picked(kinds[1]),
                                  shape: picked(kinds[2]),
                                  color: picked(kinds[3]),
                                  replaceItems: replace,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }),
    barrierDismissible: false,
  );

  if (choice != null) {
    // remember the matches for the next upload
    for (final k in kinds) {
      for (final e in k.chosen.entries) {
        if (e.value != null) await prefs.setString(_prefKey(k.key, e.key), e.value!);
      }
    }
    await prefs.setString('importExcel.polishType', choice.polishTypeCode);
  }
  return choice;
}

String _prefKey(String kind, String name) =>
    'importExcel.$kind.${name.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '')}';

/// Upper case, no spaces, no leading dots / plus signs: ".+6.5-8" -> "6.5-8".
String _norm(String s) => s.toUpperCase().replaceAll(RegExp(r'\s+'), '').replaceFirst(RegExp(r'^[.+]+'), '');

double? _asNum(String s) {
  final t = _norm(s);
  if (!RegExp(r'^[0-9]*\.?[0-9]+$').hasMatch(t)) return null;
  return double.tryParse(t.startsWith('.') ? '0$t' : t);
}

bool _same(double? a, double? b) => a != null && b != null && (a - b).abs() < 0.0000001;

/// "6.5-8" -> (6.5, 8), "2" / "0.18" -> (2, null); null when it is not a size.
(double, double?)? _sizeRange(String s) {
  final t = _norm(s);
  final m = RegExp(r'^([0-9]*\.?[0-9]+)(?:-([0-9]*\.?[0-9]+))?$').firstMatch(t);
  if (m == null) return null;
  double p(String x) => double.parse(x.startsWith('.') ? '0$x' : x);
  return (p(m.group(1)!), m.group(2) == null ? null : p(m.group(2)!));
}

/// Finds the master for an Excel name. In order, the first rule that gives
/// exactly ONE master wins:
///   1. same name (case / spaces ignored)          4. same number (0.18 = .18 = 0.180)
///   2. same name without leading "." / "+"         5. Charni size: "6.5-8" = From 6.5 To 8,
///   3. same Alias / Rep Code                           "2" / "0.18" = From Size
/// Null when nothing (or more than one master) matches - the user picks it.
String? _autoMatch(String name, List<ImportMasterOption> options) {
  if (name.trim().isEmpty) return null;
  String? one(bool Function(ImportMasterOption o) test) {
    final hit = options.where(test).toList();
    return hit.length == 1 ? hit.first.code : null;
  }

  final up = name.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
  final n = _norm(name);
  final v = _asNum(name);
  final range = _sizeRange(name);
  return one((o) => o.name.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ') == up) ??
      one((o) => _norm(o.name) == n) ??
      one((o) => o.aliases.any((a) => a.trim().isNotEmpty && _norm(a) == n)) ??
      (v == null ? null : one((o) => _same(_asNum(o.name), v))) ??
      (range == null
          ? null
          : one((o) => _same(o.fromSize, range.$1) && (range.$2 == null || _same(o.toSize, range.$2))));
}

/// Read-only list of what will be added (Excel values, before rounding).
Widget _preview(List<ImportExcelRow> rows, List<_Kind> kinds) {
  String nameOf(_Kind k, String excelName) {
    final code = k.chosen[excelName];
    if (code == null) return '?';
    if (code.isEmpty) return '-';
    for (final o in k.options) {
      if (o.code == code) return o.name;
    }
    return '?';
  }

  TextStyle st({bool bold = false, Color? color}) =>
      TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: color ?? AppColors.textPrimary);
  Widget cell(String t, {bool bold = false, bool right = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(t, textAlign: right ? TextAlign.right : TextAlign.left, style: st(bold: bold, color: color)),
      );
  const heads = ['Excel Row', 'Charni', 'Clarity', 'Shape', 'Color', 'Pcs', 'Wt', 'Rate', 'Less %'];

  return ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text('Items preview (${rows.length})',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder(horizontalInside: BorderSide(color: AppColors.borderLight, width: 1)),
          children: [
            TableRow(children: [
              for (int i = 0; i < heads.length; i++) cell(heads[i], bold: true, right: i == 0 || i >= 5),
            ]),
            for (final r in rows)
              TableRow(children: [
                cell('${r.excelRow}', right: true, color: AppColors.textSecondary),
                cell(nameOf(kinds[0], r.size)),
                cell(nameOf(kinds[1], r.clarity)),
                cell(nameOf(kinds[2], r.shape)),
                cell(nameOf(kinds[3], r.color)),
                cell('${r.pcs}', right: true),
                cell(r.wt.toStringAsFixed(Dec.weight), right: true),
                cell(r.rate.toStringAsFixed(Dec.rateRs), right: true, color: r.rate > 0 ? null : AppColors.danger),
                cell(r.lessPer.toString(), right: true),
              ]),
          ],
        ),
      ),
    ],
  );
}
