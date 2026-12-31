import 'dart:async';
import 'package:real_web_rough_entry_system/common/components/focus_on_open.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:real_web_rough_entry_system/common/components/add_more_entry_dialog.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_date_field.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:real_web_rough_entry_system/import_entry/import_api.dart';
import 'package:real_web_rough_entry_system/import_entry/import_datagrid.dart';
import 'package:real_web_rough_entry_system/import_entry/import_excel_dialog.dart';
import 'package:real_web_rough_entry_system/import_entry/import_model.dart';
import 'package:real_web_rough_entry_system/user/user_model.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:universal_html/html.dart' as html;
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';

/// Import entry (Transaction menu).
///
/// Main details : ID (auto), Date, Manager, Kapan No
/// Sub details  : Polish Type, Shape, Clarity, Charni, Color, Pcs, Wt,
///                Rate, Rate %, Less Rate, Less Amount, Amount, Final Amount, Round Of
///
///   Less Rate    = Rate - Rate % of Rate   (Rate 100, Rate % 2 -> 98; not typed)
///   Less Amount  = Wt x Less Rate
///   Amount       = Less Amount
///   Final Amount = Amount (can be changed to round it)
///   Round Of     = Amount - Final Amount
class ImportFormScreen extends StatefulWidget {
  final bool showHeader;

  const ImportFormScreen({super.key, required this.showHeader});

  @override
  ImportFormScreenState createState() => ImportFormScreenState();
}

class ImportFormScreenState extends State<ImportFormScreen> {
  ScreenRights get _rights => defaultController.screenRights(const [
        'frmimportform',
        'frmimport',
        'import',
      ]);

  final DefaultController defaultController = Get.find<DefaultController>();
  final ImportApi api = ImportApi.to;

  // ==================== MAIN DETAILS ====================
  final TextEditingController idController = TextEditingController();
  final TextEditingController dateController = TextEditingController();
  final TextEditingController kapanNoController = TextEditingController();
  final Rxn<int> _selectedManagerId = Rxn<int>();
  DateTime? selectedDate;

  // ==================== SUB DETAILS ====================
  final RxString _selectedPolishType = ''.obs;
  final RxString _selectedShape = ''.obs;
  final RxString _selectedClarity = ''.obs;
  final RxString _selectedCharni = ''.obs;
  final RxString _selectedColor = ''.obs;
  final TextEditingController pcsController = TextEditingController();
  final TextEditingController wtController = TextEditingController();
  final TextEditingController lessRateController = TextEditingController();
  final TextEditingController lessAmountController = TextEditingController(text: Dec.zero(Dec.amountRs));
  final TextEditingController rateController = TextEditingController();
  final TextEditingController ratePerController = TextEditingController();
  final TextEditingController amountController = TextEditingController(text: Dec.zero(Dec.amountRs));
  final TextEditingController finalAmountController = TextEditingController(text: Dec.zero(Dec.amountRs));
  final TextEditingController roundOfController = TextEditingController(text: Dec.zero(Dec.amountRs));

  // ==================== FOCUS ====================
  final FocusNode _dateFocus = FocusNode();
  final FocusNode _managerFocus = FocusNode();
  final FocusNode _kapanNoFocus = FocusNode();
  final FocusNode _polishTypeFocus = FocusNode();
  final FocusNode _shapeFocus = FocusNode();
  final FocusNode _clarityFocus = FocusNode();
  final FocusNode _charniFocus = FocusNode();
  final FocusNode _colorFocus = FocusNode();
  final FocusNode _pcsFocus = FocusNode();
  final FocusNode _wtFocus = FocusNode();
  final FocusNode _rateFocus = FocusNode();
  final FocusNode _ratePerFocus = FocusNode();
  final FocusNode _finalAmountFocus = FocusNode();
  final FocusNode _saveFocus = FocusNode();

  final DataGridController _dataGridController = DataGridController();
  final ScrollController _tableScroll = ScrollController();
  final ScrollController _rowScroll = ScrollController();

  // Same breakpoints as Responsive (lib/responsive.dart), measured on the
  // space the tab really has (the sidebar takes part of the screen).
  static const double _mobileWidth = 700;
  static const double _tabletWidth = 1100;
  static const double _entryRowWidth = 1360; // sub details fit on one line

  /// Items on the screen. Each map keeps codes + values of one row.
  List<Map<String, dynamic>> entries = [];
  int? _editingEntryIndex;
  int _editMstId = 0;

  bool _isEnabled = false;
  bool _isSearch = false;
  bool _isFromEdit = false;
  bool _isLoadingRow = false;
  bool _isExcelLoading = false;

  // Search filter
  DateTime? fromDate;
  DateTime? toDate;
  final TextEditingController fromDateController = TextEditingController();
  final TextEditingController toDateController = TextEditingController();
  final RxBool _isFiltered = false.obs;

  double _num(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;

  // ==================== TOTALS ====================
  int get totalPcs => entries.fold(0, (p, e) => p + (int.tryParse(e['pcs']?.toString() ?? '0') ?? 0));
  double get totalWt => entries.fold(0.0, (p, e) => p + _num(e['wt']));
  double get totalLessAmount => entries.fold(0.0, (p, e) => p + _num(e['lessAmount']));
  double get totalAmount => entries.fold(0.0, (p, e) => p + _num(e['amount']));
  double get totalFinalAmount => entries.fold(0.0, (p, e) => p + _num(e['finalAmount']));
  double get totalRoundOf => entries.fold(0.0, (p, e) => p + _num(e['roundOf']));
  /// Average (weighted by Wt): Tot Less Amount / Tot Wt.
  double get avgLessRate => totalWt == 0 ? 0.0 : totalLessAmount / totalWt;

  /// Average (weighted by Wt): sum of (Wt x Rate) / Tot Wt.
  double get avgRate => totalWt == 0
      ? 0.0
      : entries.fold(0.0, (p, e) => p + _num(e['wt']) * _num(e['rate'])) / totalWt;

  /// Less Rate = Rate - Rate % of Rate (Rate 100, Rate % 2 -> 98).
  double _lessRateOf(double rate, double ratePer) => rate - rate * ratePer / 100;

  /// Bottom toolbar "+ Add" button; focused when the form opens.
  final FocusNode _toolbarAddFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Default focus on the bottom toolbar + Add button when the form opens.
    focusAddButtonOnOpen(this, _toolbarAddFocus);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (defaultController.userModelList.isEmpty) await defaultController.getUserData();
      if (defaultController.polishTypeModelList.isEmpty) defaultController.getPolishTypeData();
      if (defaultController.shapeModelList.isEmpty) defaultController.getShapeData();
      if (defaultController.clarityModelList.isEmpty) defaultController.getClarityData();
      if (defaultController.charniModelList.isEmpty) defaultController.getCharniData();
      if (defaultController.colorModelList.isEmpty) defaultController.getColorData();
      if (mounted) setState(_initManager);
    });
  }

  @override
  void dispose() {
    _toolbarAddFocus.dispose();
    for (final c in [
      idController, dateController, kapanNoController, pcsController, wtController, lessRateController,
      lessAmountController, rateController, ratePerController, amountController, finalAmountController, roundOfController,
      fromDateController, toDateController,
    ]) {
      c.dispose();
    }
    _tableScroll.dispose();
    _rowScroll.dispose();
    for (final f in [
      _dateFocus, _managerFocus, _kapanNoFocus, _polishTypeFocus, _shapeFocus, _clarityFocus, _charniFocus,
      _colorFocus, _pcsFocus, _wtFocus, _rateFocus, _ratePerFocus, _finalAmountFocus, _saveFocus,
    ]) {
      f.dispose();
    }
    super.dispose();
  }

  // ==================== MANAGER (same rule as Memo Issue / Sale) ====================
  bool get _isUserTypeUser {
    final grp = defaultController.currentUserGrp.value.trim().toUpperCase();
    return grp == 'USER' || !defaultController.isAdmin;
  }

  /// A normal user can only enter for himself; admin picks a manager.
  bool get _isManagerEnabled => !_isUserTypeUser;

  List<UserModel> get _managerUsers {
    if (_isUserTypeUser) {
      final me = defaultController.currentUserId.value;
      return defaultController.userModelList.where((u) => u.counterMstId == me).toList();
    }
    final branch = defaultController.effectiveBranchCode;
    if (branch > 0) {
      return defaultController.userModelList.where((u) => u.branchCode == branch).toList();
    }
    return defaultController.userModelList;
  }

  String _userName(UserModel u) => (u.userName != null && u.userName!.trim().isNotEmpty)
      ? u.userName!.trim()
      : (u.loginName ?? 'User #${u.counterMstId}');

  String _managerName(int? id) {
    if (id == null || id == 0) return '';
    final u = defaultController.userModelList.firstWhereOrNull((x) => x.counterMstId == id);
    return u == null ? '#$id' : _userName(u);
  }

  void _initManager() {
    if (_isUserTypeUser) {
      final me = defaultController.currentUserId.value;
      _selectedManagerId.value = me > 0 ? me : null;
      return;
    }
    final list = _managerUsers;
    if (_selectedManagerId.value != null && !list.any((u) => u.counterMstId == _selectedManagerId.value)) {
      _selectedManagerId.value = null;
    }
    if (_selectedManagerId.value == null && list.isNotEmpty) {
      _selectedManagerId.value = list.first.counterMstId;
    }
  }

  List<DropdownMenuItem<int>> get _managerItems => _managerUsers
      .where((u) => u.counterMstId != null)
      .map((u) => DropdownMenuItem<int>(
            value: u.counterMstId,
            child: Text(_userName(u), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
          ))
      .toList();

  List<AppDropdownItem<int>> get _managerAppItems => _managerUsers
      .where((u) => u.counterMstId != null)
      .map((u) => AppDropdownItem<int>(
            value: u.counterMstId!,
            label: _userName(u),
            subtitle: (u.loginName?.isNotEmpty ?? false) ? 'Login: ${u.loginName}' : null,
          ))
      .toList();

  // ==================== MASTER DROPDOWNS (same as Polish Purchase) ====================
  TextStyle get _itemStyle => TextStyle(fontSize: 13, color: AppColors.textPrimary);

  List<DropdownMenuItem<String>> get _polishTypeItems => defaultController.polishTypeModelList
      .map((p) => DropdownMenuItem<String>(
            value: p.polishTypeCode?.toString() ?? p.polishTypeName ?? '',
            child: Text(p.polishTypeName ?? '', style: _itemStyle),
          ))
      .toList();

  List<DropdownMenuItem<String>> get _shapeItems => defaultController.shapeModelList
      .map((s) => DropdownMenuItem<String>(
            value: s.shapeCode?.toString() ?? s.shapeName ?? '',
            child: Text(s.shapeName ?? '', style: _itemStyle),
          ))
      .toList();

  List<DropdownMenuItem<String>> get _clarityItems => defaultController.clarityModelList
      .map((c) => DropdownMenuItem<String>(
            value: c.clarityMstID?.toString() ?? c.clarityName ?? '',
            child: Text(c.clarityName ?? '', style: _itemStyle),
          ))
      .toList();

  List<DropdownMenuItem<String>> get _charniItems => defaultController.charniModelList
      .map((c) => DropdownMenuItem<String>(
            value: c.charniCode?.toString() ?? c.charniName ?? '',
            child: Text(c.charniName ?? '', style: _itemStyle),
          ))
      .toList();

  List<DropdownMenuItem<String>> get _colorItems => defaultController.colorModelList
      .map((c) => DropdownMenuItem<String>(
            value: c.colorCode?.toString() ?? c.colorName ?? '',
            child: Text(c.colorName ?? '', style: _itemStyle),
          ))
      .toList();

  // ==================== ITEM CALCULATION ====================
  /// Less Rate = Rate - Rate % of Rate, Less Amount = Wt x Less Rate,
  /// Amount = Less Amount, Final Amount = Amount,
  /// Round Of = Amount - Final (0 until Final is changed).
  void _recalcItem({bool keepFinal = false}) {
    final double wt = _num(wtController.text);
    final double lessRate = _lessRateOf(_num(rateController.text), _num(ratePerController.text));
    final double lessAmount = wt * lessRate;
    lessRateController.text = lessRate.toStringAsFixed(Dec.rateRs);
    lessAmountController.text = lessAmount.toStringAsFixed(Dec.amountRs);
    amountController.text = lessAmount.toStringAsFixed(Dec.amountRs);
    if (!keepFinal) finalAmountController.text = lessAmount.toStringAsFixed(Dec.amountRs);
    _recalcRoundOf();
  }

  void _recalcRoundOf() {
    final double amount = _num(amountController.text);
    final double finalAmount =
        finalAmountController.text.trim().isEmpty ? amount : _num(finalAmountController.text);
    roundOfController.text = (amount - finalAmount).toStringAsFixed(Dec.amountRs);
  }

  void _clearEntryInputs() {
    _editingEntryIndex = null;
    _selectedPolishType.value = '';
    _selectedShape.value = '';
    _selectedClarity.value = '';
    _selectedCharni.value = '';
    _selectedColor.value = '';
    pcsController.clear();
    wtController.clear();
    rateController.clear();
    ratePerController.clear();
    lessRateController.text = Dec.zero(Dec.rateRs);
    lessAmountController.text = Dec.zero(Dec.amountRs);
    amountController.text = Dec.zero(Dec.amountRs);
    finalAmountController.text = Dec.zero(Dec.amountRs);
    roundOfController.text = Dec.zero(Dec.amountRs);
  }

  void _addEntry() {
    if (!_isEnabled) return;
    if (_selectedPolishType.value.trim().isEmpty) {
      infoDialog(messageText: 'Please select Polish Type');
      _polishTypeFocus.requestFocus();
      return;
    }
    // Wt and Rate can not be empty
    final double wt = _num(wtController.text);
    if (wtController.text.trim().isEmpty || wt <= 0) {
      infoDialog(messageText: 'Please enter Wt');
      _wtFocus.requestFocus();
      return;
    }
    final double rate = _num(rateController.text);
    if (rateController.text.trim().isEmpty || rate <= 0) {
      infoDialog(messageText: 'Please enter Rate');
      _rateFocus.requestFocus();
      return;
    }
    final double ratePer = _num(ratePerController.text);
    if (ratePer < 0 || ratePer >= 100) {
      infoDialog(messageText: 'Rate % must be from 0 to less than 100');
      _ratePerFocus.requestFocus();
      return;
    }

    final double lessRate = _lessRateOf(rate, ratePer);
    final double lessAmount = wt * lessRate;
    final double amount = lessAmount;
    final double finalAmount =
        finalAmountController.text.trim().isEmpty ? amount : _num(finalAmountController.text);

    final row = <String, dynamic>{
      if (_editingEntryIndex != null) ...entries[_editingEntryIndex!],
      'kapanNo': kapanNoController.text.trim(),
      'polishTypeCode': int.tryParse(_selectedPolishType.value),
      'shapeCode': int.tryParse(_selectedShape.value),
      'clarityCode': int.tryParse(_selectedClarity.value),
      'charniCode': int.tryParse(_selectedCharni.value),
      'colorCode': int.tryParse(_selectedColor.value),
      'pcs': int.tryParse(pcsController.text.trim()) ?? 0,
      'wt': wt.toStringAsFixed(Dec.weight),
      'rate': rate.toStringAsFixed(Dec.rateRs),
      'ratePer': ratePer.toStringAsFixed(2),
      'lessRate': lessRate.toStringAsFixed(Dec.rateRs),
      'lessAmount': lessAmount.toStringAsFixed(Dec.amountRs),
      'amount': amount.toStringAsFixed(Dec.amountRs),
      'finalAmount': finalAmount.toStringAsFixed(Dec.amountRs),
      'roundOf': (amount - finalAmount).toStringAsFixed(Dec.amountRs),
    };

    final bool isNewRow = _editingEntryIndex == null;
    setState(() {
      if (!isNewRow) {
        entries[_editingEntryIndex!] = row;
      } else {
        entries.add(row);
      }
      _clearEntryInputs();
    });
    if (!isNewRow) {
      _polishTypeFocus.requestFocus();
      return;
    }
    _askAddMoreEntry();
  }

  /// After a new row is added: "Add More Entry?" - Yes goes back to Polish
  /// Type for the next row, No moves on to Save.
  Future<void> _askAddMoreEntry() async {
    final bool addMore = await showAddMoreEntryDialog();
    if (!mounted) return;
    focusAfterDialog(addMore ? _polishTypeFocus : _saveFocus);
  }

  // ==================== EXCEL UPLOAD ("IN PROGRAM" sheet) ====================
  /// Excel size -> Charni, first column -> Clarity, SHAPE, COLOR, PCS, CT -> Wt,
  /// RAT -> Rate, LESS -> Less %. The server reads the file, the dialog matches
  /// the names to the masters, then the rows are added to the items list
  /// (same calculation as typing them: Less Rate = Rate - Less % of Rate).
  Future<void> _uploadExcel() async {
    if (!_isEnabled || _isExcelLoading) return;
    if (kapanNoController.text.trim().isEmpty) {
      infoDialog(messageText: 'Please enter Kapan No');
      _kapanNoFocus.requestFocus();
      return;
    }
    final picked = await _pickExcelFile();
    if (picked == null || !mounted) return;
    if (!picked.name.toLowerCase().endsWith('.xlsx')) {
      infoDialog(messageText: 'Please select an Excel .xlsx file');
      return;
    }
    setState(() => _isExcelLoading = true);
    final result = await api.parseExcel(picked.name, picked.bytes);
    if (mounted) setState(() => _isExcelLoading = false);
    if (result == null || !mounted) return;
    if (result.rows.isEmpty) {
      infoDialog(messageText: 'No items with CT were found in the Excel');
      return;
    }

    List<ImportMasterOption> opts(List<ImportMasterOption> list) => [
          for (final o in list)
            if (o.code.isNotEmpty) o,
        ];
    final dc = defaultController;

    final choice = await showImportExcelDialog(
      result: result,
      polishTypes: opts([
        for (final p in dc.polishTypeModelList)
          ImportMasterOption(p.polishTypeCode?.toString() ?? '', p.polishTypeName ?? ''),
      ]),
      // codes are the same values the Sub Details dropdowns use
      charnis: opts([
        for (final c in dc.charniModelList)
          ImportMasterOption(c.charniCode?.toString() ?? '', c.charniName ?? '',
              fromSize: c.fromSize, toSize: c.toSize),
      ]),
      clarities: opts([
        for (final c in dc.clarityModelList)
          ImportMasterOption(c.clarityMstID?.toString() ?? '', c.clarityName ?? '',
              aliases: [if ((c.clarityAlias ?? '').trim().isNotEmpty) c.clarityAlias!]),
      ]),
      shapes: opts([
        for (final sh in dc.shapeModelList)
          ImportMasterOption(sh.shapeCode?.toString() ?? '', sh.shapeName ?? '',
              aliases: [if ((sh.repCode ?? '').trim().isNotEmpty) sh.repCode!]),
      ]),
      colors: opts([
        for (final c in dc.colorModelList) ImportMasterOption(c.colorCode?.toString() ?? '', c.colorName ?? ''),
      ]),
      defaultPolishType: _selectedPolishType.value,
      hasItems: entries.isNotEmpty,
    );
    if (choice == null || !mounted) return;
    _addExcelRows(result.rows, choice);
  }

  void _addExcelRows(List<ImportExcelRow> rows, ImportExcelChoice choice) {
    int? code(Map<String, String> map, String name) => int.tryParse(map[name] ?? '');
    final kapan = kapanNoController.text.trim();
    final added = <Map<String, dynamic>>[
      for (final r in rows)
        () {
          // same rounding as typing the values in the boxes
          final double wt = Dec.round(r.wt, Dec.weight);
          final double rate = Dec.round(r.rate, Dec.rateRs);
          final double per = Dec.round(r.lessPer, 2);
          final double lessRate = Dec.round(_lessRateOf(rate, per), Dec.rateRs);
          final double lessAmount = Dec.round(wt * lessRate, Dec.amountRs);
          return <String, dynamic>{
            'kapanNo': kapan,
            'polishTypeCode': int.tryParse(choice.polishTypeCode),
            'shapeCode': code(choice.shape, r.shape),
            'clarityCode': code(choice.clarity, r.clarity),
            'charniCode': code(choice.charni, r.size),
            'colorCode': code(choice.color, r.color),
            'pcs': r.pcs,
            'wt': wt.toStringAsFixed(Dec.weight),
            'rate': rate.toStringAsFixed(Dec.rateRs),
            'ratePer': per.toStringAsFixed(2),
            'lessRate': lessRate.toStringAsFixed(Dec.rateRs),
            'lessAmount': lessAmount.toStringAsFixed(Dec.amountRs),
            'amount': lessAmount.toStringAsFixed(Dec.amountRs),
            'finalAmount': lessAmount.toStringAsFixed(Dec.amountRs),
            'roundOf': 0.0.toStringAsFixed(Dec.amountRs),
          };
        }(),
    ];
    setState(() {
      if (choice.replaceItems) entries.clear();
      entries.addAll(added);
      _clearEntryInputs();
    });
  }

  /// Opens the browser file picker; null when nothing was picked / read.
  Future<({String name, Uint8List bytes})?> _pickExcelFile() {
    final completer = Completer<({String name, Uint8List bytes})?>();
    final input = html.FileUploadInputElement()
      ..accept = '.xlsx,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    input.onChange.listen((_) {
      final files = input.files;
      if (files == null || files.isEmpty) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.first;
      final reader = html.FileReader();
      reader.onLoadEnd.listen((_) {
        final res = reader.result;
        Uint8List? bytes;
        if (res is ByteBuffer) {
          bytes = res.asUint8List();
        } else if (res is Uint8List) {
          bytes = res;
        } else if (res is List<int>) {
          bytes = Uint8List.fromList(res);
        }
        if (!completer.isCompleted) {
          completer.complete(bytes == null ? null : (name: file.name, bytes: bytes));
        }
      });
      reader.onError.listen((_) {
        if (!completer.isCompleted) completer.complete(null);
      });
      reader.readAsArrayBuffer(file);
    });
    input.click();
    return completer.future;
  }

  void _loadEntryForEdit(int index) {
    if (!_isEnabled || index < 0 || index >= entries.length) return;
    final e = entries[index];
    setState(() {
      _editingEntryIndex = index;
      _selectedPolishType.value = e['polishTypeCode']?.toString() ?? '';
      _selectedShape.value = e['shapeCode']?.toString() ?? '';
      _selectedClarity.value = e['clarityCode']?.toString() ?? '';
      _selectedCharni.value = e['charniCode']?.toString() ?? '';
      _selectedColor.value = e['colorCode']?.toString() ?? '';
      pcsController.text = e['pcs']?.toString() ?? '0';
      wtController.text = e['wt']?.toString() ?? '';
      rateController.text = e['rate']?.toString() ?? '';
      ratePerController.text = e['ratePer']?.toString() ?? '0.00';
      finalAmountController.text = e['finalAmount']?.toString() ?? '';
      _recalcItem(keepFinal: true);
    });
    _polishTypeFocus.requestFocus();
  }

  void _removeEntry(int index) {
    if (!_isEnabled || index < 0 || index >= entries.length) return;
    Get.defaultDialog(
      title: 'Confirm Delete',
      middleText: 'Are you sure you want to remove this item?',
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: AppColors.danger,
      onConfirm: () {
        Get.back();
        // Only removed from the list; the database changes when the Import is saved.
        setState(() {
          entries.removeAt(index);
          if (_editingEntryIndex == index) {
            _clearEntryInputs();
          } else if (_editingEntryIndex != null && _editingEntryIndex! > index) {
            _editingEntryIndex = _editingEntryIndex! - 1;
          }
        });
      },
    );
  }

  /// Kapan No is shown on every row; keep the rows in line with the header.
  void _onKapanChanged(String value) {
    if (entries.isEmpty) return;
    setState(() {
      for (final e in entries) {
        e['kapanNo'] = value.trim();
      }
    });
  }

  // ==================== ADD / SAVE / DELETE / CANCEL ====================
  void _enableFields() {
    if (!_rights.canAdd) {
      infoDialog(messageText: 'You do not have permission to add a new entry here.');
      return;
    }
    if (_isFromEdit) _resetForm();
    setState(() {
      _isEnabled = true;
      selectedDate ??= DateTime.now();
      dateController.text = DateFormat('dd-MM-yyyy').format(selectedDate!);
      _initManager();
    });
    Future.delayed(const Duration(milliseconds: 100), () => _dateFocus.requestFocus());
  }

  void _enableEdit() {
    if (!_rights.canEdit) {
      infoDialog(messageText: 'You do not have permission to edit here.');
      return;
    }
    setState(() => _isEnabled = true);
  }

  Future<void> _handleSave() async {
    if (!_rights.canSave(_isFromEdit)) {
      infoDialog(messageText: 'You do not have permission to save this entry.');
      return;
    }
    if (!_isEnabled) return;
    if (selectedDate == null) {
      infoDialog(messageText: 'Please select Date');
      _dateFocus.requestFocus();
      return;
    }
    if (_selectedManagerId.value == null || _selectedManagerId.value == 0) {
      infoDialog(messageText: 'Please select Manager');
      _managerFocus.requestFocus();
      return;
    }
    if (kapanNoController.text.trim().isEmpty) {
      infoDialog(messageText: 'Please enter Kapan No');
      _kapanNoFocus.requestFocus();
      return;
    }
    if (entries.isEmpty) {
      infoDialog(messageText: 'Please add at least one item');
      _polishTypeFocus.requestFocus();
      return;
    }

    final kapan = kapanNoController.text.trim();
    final master = ImportMstModel(
      importMstID: _isFromEdit && _editMstId > 0 ? _editMstId : null,
      importDate: DateFormat('yyyy-MM-dd').format(selectedDate!),
      managerId: _selectedManagerId.value,
      kapanNo: kapan,
      totPcs: totalPcs,
      totWt: totalWt,
      totLessRate: avgLessRate,
      totLessAmt: totalLessAmount,
      totRate: avgRate,
      totAmount: totalAmount,
      totFinalAmt: totalFinalAmount,
      totRoundOf: totalRoundOf,
    );
    final items = <ImportDetModel>[
      for (int i = 0; i < entries.length; i++)
        ImportDetModel(
          importDetID: entries[i]['importDetID'] as int?,
          srNo: i + 1,
          kapanNo: kapan,
          polishTypeCode: entries[i]['polishTypeCode'] as int?,
          shapeCode: entries[i]['shapeCode'] as int?,
          clarityCode: entries[i]['clarityCode'] as int?,
          charniCode: entries[i]['charniCode'] as int?,
          colorCode: entries[i]['colorCode'] as int?,
          pcs: int.tryParse(entries[i]['pcs']?.toString() ?? '0') ?? 0,
          wt: _num(entries[i]['wt']),
          ratePer: _num(entries[i]['ratePer']),
          lessRate: _num(entries[i]['lessRate']),
          lessAmount: _num(entries[i]['lessAmount']),
          rate: _num(entries[i]['rate']),
          amount: _num(entries[i]['amount']),
          finalAmount: _num(entries[i]['finalAmount']),
          roundOf: _num(entries[i]['roundOf']),
        ),
    ];

    final ok = await api.saveImport(master, items);
    if (ok) _resetForm();
  }

  void _handleDelete() {
    if (!_rights.canDelete) {
      infoDialog(messageText: 'You do not have permission to delete here.');
      return;
    }
    if (!_isFromEdit || _editMstId <= 0) return;
    Get.defaultDialog(
      title: 'Confirm Delete',
      middleText: 'Are you sure you want to delete this Import entry?',
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: AppColors.danger,
      onConfirm: () async {
        Get.back();
        final ok = await api.deleteImport(_editMstId);
        if (ok) _resetForm();
      },
    );
  }

  void _handleCancel() {
    if (_editingEntryIndex != null) {
      setState(_clearEntryInputs);
      _polishTypeFocus.requestFocus();
      return;
    }
    _resetForm();
  }

  void _resetForm() {
    setState(() {
      _isEnabled = false;
      _isFromEdit = false;
      _editMstId = 0;
      entries.clear();
      _clearEntryInputs();
      idController.clear();
      kapanNoController.clear();
      dateController.clear();
      selectedDate = null;
      _initManager();
    });
  }

  // ==================== SEARCH ====================
  List<ImportMstModel> get _searchList {
    final list = api.importList.toList();
    if (!_isFiltered.value || fromDate == null || toDate == null) return list;
    final start = DateTime(fromDate!.year, fromDate!.month, fromDate!.day);
    final end = DateTime(toDate!.year, toDate!.month, toDate!.day, 23, 59, 59);
    return list.where((m) {
      final d = DateTime.tryParse(m.importDate ?? '');
      return d != null && !d.isBefore(start) && !d.isAfter(end);
    }).toList();
  }

  void _openSearch() {
    setState(() => _isSearch = true);
    _dataGridController.selectedRows.clear();
    api.getImportList(force: true);
  }

  Future<void> _loadForEdit(int id) async {
    if (_isLoadingRow) return;
    _isLoadingRow = true;
    try {
      final data = await api.getImportById(id);
      if (data == null || !mounted) return;
      final m = data.master;
      setState(() {
        _isSearch = false;
        _isFromEdit = true;
        _isEnabled = false;
        _editMstId = m.importMstID ?? id;
        idController.text = _editMstId.toString();
        selectedDate = DateTime.tryParse(m.importDate ?? '')?.toLocal();
        dateController.text = selectedDate != null ? DateFormat('dd-MM-yyyy').format(selectedDate!) : '';
        _selectedManagerId.value = m.managerId;
        kapanNoController.text = m.kapanNo ?? '';
        _clearEntryInputs();
        entries = [
          for (final d in data.items)
            {
              'importDetID': d.importDetID,
              'kapanNo': d.kapanNo ?? m.kapanNo ?? '',
              'polishTypeCode': d.polishTypeCode,
              'shapeCode': d.shapeCode,
              'clarityCode': d.clarityCode,
              'charniCode': d.charniCode,
              'colorCode': d.colorCode,
              'pcs': d.pcs,
              'wt': d.wt.toStringAsFixed(Dec.weight),
              'rate': d.rate.toStringAsFixed(Dec.rateRs),
              'ratePer': d.ratePer.toStringAsFixed(2),
              'lessRate': d.lessRate.toStringAsFixed(Dec.rateRs),
              'lessAmount': d.lessAmount.toStringAsFixed(Dec.amountRs),
              'amount': d.amount.toStringAsFixed(Dec.amountRs),
              'finalAmount': d.finalAmount.toStringAsFixed(Dec.amountRs),
              'roundOf': d.roundOf.toStringAsFixed(Dec.amountRs),
            },
        ];
      });
    } finally {
      _isLoadingRow = false;
      _dataGridController.selectedRows.clear();
    }
  }

  // ==================== BUILD ====================
  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Always read the loading flags so this Obx has something to listen to.
      api.isLoading.value;
      api.isDeleteLoading.value;
      return AppKeyboardShortcutHandler(
        onAdd: !_isEnabled ? _enableFields : null,
        onEdit: (_isFromEdit && !_isEnabled) ? _enableEdit : null,
        onSave: _isEnabled ? _handleSave : null,
        onDelete: (_isEnabled && _isFromEdit) ? _handleDelete : null,
        onCancel: _isSearch ? () => setState(() => _isSearch = false) : (_isEnabled ? _handleCancel : null),
        onExit: () => tabController.closeCurrentTab(),
        onSearch: () => _isSearch ? setState(() => _isSearch = false) : _openSearch(),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              if (widget.showHeader) Header(title: _isSearch ? 'Import Search' : ':: Import Entry ::'),
              Expanded(child: _isSearch ? _buildSearchView() : _buildFormView()),
            ],
          ),
        ),
      );
    });
  }

  Widget _sectionTitle(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ],
      );

  Widget _buildFormView() {
    return LayoutBuilder(builder: (context, viewConstraints) {
      final bool isMobile = viewConstraints.maxWidth < _mobileWidth;
      final double cardPad = isMobile ? 10 : 16;
      final double gap = isMobile ? 10 : 16;
      return _formBody(isMobile ? 4 : 8, cardPad, gap);
    });
  }

  /// Desktop (and tall enough): Main + Sub Details, the table heading / total
  /// and the action buttons stay in place, only the item rows scroll.
  /// Mobile / tablet: the whole form scrolls, buttons at the end (as before).
  Widget _formBody(double outerPad, double cardPad, double gap) {
    // 1. MAIN DETAILS
    final mainCard = Card(
            child: Padding(
              padding: EdgeInsets.all(cardPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(Icons.diamond_outlined, 'MainDetails'),
                  const Divider(height: 20),
                  LayoutBuilder(builder: (context, constraints) {
                    final idField = AppTextField(
                      label: 'ID :',
                      controller: idController,
                      enabled: false,
                      readOnly: true,
                      hintText: 'Auto',
                    );
                    final dateField = AppDateField(
                      label: 'Date :',
                      controller: dateController,
                      focusNode: _dateFocus,
                      enabled: _isEnabled,
                      prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
                      onSubmitted: () => (_isManagerEnabled ? _managerFocus : _kapanNoFocus).requestFocus(),
                      onDateChanged: (d) {
                        if (d != null) setState(() => selectedDate = d);
                      },
                    );
                    final managerField = Obx(() => AppDropdown<int>(
                          label: 'Manager :',
                          value: _selectedManagerId.value,
                          items: _managerItems,
                          dropdownItems: _managerAppItems,
                          focusNode: _managerFocus,
                          nextFocusNode: _kapanNoFocus,
                          isEnabled: _isEnabled && _isManagerEnabled,
                          hintText: 'Select Manager',
                          searchHint: 'Search manager...',
                          prefixIcon: const Icon(Icons.person_rounded, size: 16),
                          onChanged: (val) => _selectedManagerId.value = val,
                        ));
                    final kapanField = AppTextField(
                      label: 'Kapan No :',
                      controller: kapanNoController,
                      focusNode: _kapanNoFocus,
                      nextFocusNode: _polishTypeFocus,
                      enabled: _isEnabled,
                      hintText: 'Kapan No',
                      onChanged: _onKapanChanged,
                      onFieldSubmitted: (_) => _polishTypeFocus.requestFocus(),
                    );
                    final double w = constraints.maxWidth;
                    if (w >= _tabletWidth) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: idField),
                          const SizedBox(width: 12),
                          Expanded(flex: 3, child: dateField),
                          const SizedBox(width: 12),
                          Expanded(flex: 4, child: managerField),
                          const SizedBox(width: 12),
                          Expanded(flex: 4, child: kapanField),
                        ],
                      );
                    }
                    final idDate = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 2, child: idField),
                      const SizedBox(width: 10),
                      Expanded(flex: 3, child: dateField),
                    ]);
                    if (w >= _mobileWidth) {
                      // tablet: 2 x 2
                      return Column(children: [
                        idDate,
                        const SizedBox(height: 10),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: managerField),
                          const SizedBox(width: 10),
                          Expanded(child: kapanField),
                        ]),
                      ]);
                    }
                    // mobile: ID + Date, then Manager, then Kapan No
                    return Column(children: [
                      idDate,
                      const SizedBox(height: 10),
                      managerField,
                      const SizedBox(height: 10),
                      kapanField,
                    ]);
                  }),
                ],
              ),
            ),
          );

    // 2. SUB DETAILS (quick entry)
    final subCard = Card(
            child: Padding(
              padding: EdgeInsets.all(cardPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _sectionTitle(Icons.list_alt_rounded, 'SubDetails')),
                      if (_isEnabled)
                        AppButton(
                          text: 'Upload Excel',
                          variant: AppButtonVariant.outline,
                          icon: Icons.upload_file_rounded,
                          isLoading: _isExcelLoading,
                          onPressed: _uploadExcel,
                        ),
                    ],
                  ),
                  const Divider(height: 20),
                  Obx(() => _buildEntryRow()),
                ],
              ),
            ),
          );

    // 3. ITEMS TABLE
    Widget itemsCard({required bool fill}) => Card(
          child: Padding(
            padding: EdgeInsets.all(cardPad),
            child: _buildEntriesTable(fill: fill),
          ),
        );

    // 4. ACTIONS - always visible at the bottom
    final actionsCard = Card(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: cardPad, vertical: 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!_isEnabled)
                    AppButton(text: 'Add', focusNode: _toolbarAddFocus, icon: Icons.add_circle_outline_rounded, onPressed: _enableFields),
                  if (_isFromEdit && !_isEnabled)
                    AppButton(
                      text: 'Edit',
                      variant: AppButtonVariant.outline,
                      icon: Icons.edit_note_rounded,
                      onPressed: _enableEdit,
                    ),
                  if (_isEnabled)
                    AppButton(
                      text: 'Save',
                      icon: Icons.save_rounded,
                      focusNode: _saveFocus,
                      isLoading: api.isLoading.value,
                      onPressed: _handleSave,
                    ),
                  if (_isFromEdit)
                    AppButton(
                      text: 'Delete',
                      variant: AppButtonVariant.danger,
                      icon: Icons.delete_outline_rounded,
                      isLoading: api.isDeleteLoading.value,
                      onPressed: _isEnabled ? _handleDelete : null,
                    ),
                  if (_isEnabled)
                    AppButton(
                      text: 'Cancel',
                      variant: AppButtonVariant.outline,
                      icon: Icons.cancel_outlined,
                      onPressed: cancelThenFocusAdd(this, _toolbarAddFocus, _handleCancel),
                    ),
                  AppButton(
                    text: 'Exit',
                    variant: AppButtonVariant.secondary,
                    icon: Icons.exit_to_app_rounded,
                    onPressed: () => tabController.closeCurrentTab(),
                  ),
                  AppButton(
                    text: 'Search',
                    variant: AppButtonVariant.secondary,
                    icon: Icons.search_rounded,
                    onPressed: _openSearch,
                  ),
                ],
              ),
            ),
          );
    final actions = Padding(
      padding: EdgeInsets.fromLTRB(outerPad, gap / 2, outerPad, outerPad),
      child: actionsCard,
    );

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= _tabletWidth && box.maxHeight >= 620) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(outerPad, outerPad, outerPad, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [mainCard, SizedBox(height: gap), subCard, SizedBox(height: gap)],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: outerPad),
                child: itemsCard(fill: true),
              ),
            ),
            actions,
          ],
        );
      }
      return SingleChildScrollView(
        padding: EdgeInsets.all(outerPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            mainCard,
            SizedBox(height: gap),
            subCard,
            SizedBox(height: gap),
            itemsCard(fill: false),
            SizedBox(height: gap),
            actionsCard,
          ],
        ),
      );
    });
  }

  Widget _buildEntryRow() {
    Widget dropdown(String label, RxString value, List<DropdownMenuItem<String>> items, FocusNode focus,
        FocusNode next) {
      return AppDropdown<String>(
        label: label,
        focusNode: focus,
        nextFocusNode: next,
        isEnabled: _isEnabled,
        value: value.value.isEmpty ? null : value.value,
        items: items,
        hintText: label,
        onChanged: (val) => value.value = val ?? '',
      );
    }

    final polishType = dropdown('Polish Type', _selectedPolishType, _polishTypeItems, _polishTypeFocus, _shapeFocus);
    final shape = dropdown('Shape', _selectedShape, _shapeItems, _shapeFocus, _clarityFocus);
    final clarity = dropdown('Clarity', _selectedClarity, _clarityItems, _clarityFocus, _charniFocus);
    final charni = dropdown('Charni (+/-)', _selectedCharni, _charniItems, _charniFocus, _colorFocus);
    final color = dropdown('Color', _selectedColor, _colorItems, _colorFocus, _pcsFocus);

    final pcs = AppTextField(
      label: 'Pcs',
      controller: pcsController,
      focusNode: _pcsFocus,
      nextFocusNode: _wtFocus,
      enabled: _isEnabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      hintText: '0',
      onFieldSubmitted: (_) => _wtFocus.requestFocus(),
    );
    final wt = AppTextField(
      label: 'Wt *',
      controller: wtController,
      focusNode: _wtFocus,
      nextFocusNode: _rateFocus,
      enabled: _isEnabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [Dec.inputFormatter(Dec.weight)],
      hintText: Dec.zero(Dec.weight),
      onChanged: (_) => setState(() => _recalcItem()),
      onFieldSubmitted: (_) => _rateFocus.requestFocus(),
    );
    final rate = AppTextField(
      label: 'Rate *',
      controller: rateController,
      focusNode: _rateFocus,
      nextFocusNode: _ratePerFocus,
      enabled: _isEnabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [Dec.inputFormatter(Dec.rateRs)],
      hintText: Dec.zero(Dec.rateRs),
      onChanged: (_) => setState(() => _recalcItem()),
      onFieldSubmitted: (_) => _ratePerFocus.requestFocus(),
    );
    final ratePer = AppTextField(
      label: 'Less %',
      controller: ratePerController,
      focusNode: _ratePerFocus,
      nextFocusNode: _finalAmountFocus,
      enabled: _isEnabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [Dec.inputFormatter(2)],
      hintText: '0.00',
      onChanged: (_) => setState(() => _recalcItem()),
      onFieldSubmitted: (_) => _finalAmountFocus.requestFocus(),
    );
    AppTextField readOnlyField(String label, TextEditingController c) =>
        AppTextField(label: label, controller: c, enabled: false, readOnly: true, hintText: Dec.zero(Dec.forLabel(label)));
    final finalAmount = AppTextField(
      label: 'Final Amount',
      controller: finalAmountController,
      focusNode: _finalAmountFocus,
      enabled: _isEnabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      inputFormatters: [Dec.inputFormatter(Dec.amountRs, allowNegative: true)],
      hintText: Dec.zero(Dec.amountRs),
      onChanged: (_) => setState(_recalcRoundOf),
      onFieldSubmitted: (_) => _addEntry(),
    );

    final isEditingItem = _editingEntryIndex != null;
    Widget addButton({double? width}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton(
          width: width,
          text: isEditingItem ? 'Update' : (width != null ? 'Add' : ''),
          icon: isEditingItem ? Icons.check_rounded : Icons.add_rounded,
          // shortcutLabel: 'Enter',
          onPressed: _isEnabled ? _addEntry : null,
        ),
        if (isEditingItem) ...[
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: 'Cancel',
            onPressed: _isEnabled ? () => setState(_clearEntryInputs) : null,
          ),
        ],
      ],
    );

    // widths: base width + share of any extra space (row scrolls when narrow)
    final fields = <_EntryField>[
      _EntryField(polishType, 125, 0.09),
      _EntryField(shape, 100, 0.08),
      _EntryField(clarity, 100, 0.08),
      _EntryField(charni, 100, 0.08),
      _EntryField(color, 85, 0.07),
      _EntryField(pcs, 45, 0.04),
      _EntryField(wt, 70, 0.07),
      _EntryField(rate, 70, 0.07),
      _EntryField(ratePer, 55, 0.04),
      _EntryField(readOnlyField('Less Rate', lessRateController), 70, 0.08),
      _EntryField(readOnlyField('Less Amount', lessAmountController), 80, 0.07),
      _EntryField(readOnlyField('Amount', amountController), 80, 0.07),
      _EntryField(finalAmount, 80, 0.07),
      _EntryField(readOnlyField('Round Of', roundOfController), 70, 0.07),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final double avail = constraints.maxWidth.isFinite ? constraints.maxWidth : _entryRowWidth;

      // Wide desktop: everything on one line, as on Polish Purchase.
      if (avail >= _entryRowWidth) {
        final double extra = avail - _entryRowWidth;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final f in fields) ...[
              SizedBox(width: f.width + extra * f.share, child: f.child),
              const SizedBox(width: 8),
            ],
            addButton(),
          ],
        );
      }

      // Small desktop / tablet / mobile: fields wrap into a grid.
      final int cols = avail >= 1000
          ? 7
          : avail >= _mobileWidth
              ? 5
              : avail >= 480
                  ? 3
                  : 2;
      const double spacing = 10;
      final double cellWidth = ((avail - spacing * (cols - 1)) / cols).floorToDouble();
      final bool fullWidthButton = avail < _mobileWidth;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: spacing,
            runSpacing: spacing,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              for (final f in fields) SizedBox(width: cellWidth, child: f.child),
              if (!fullWidthButton) SizedBox(width: cellWidth, child: Align(alignment: Alignment.bottomLeft, child: addButton())),
            ],
          ),
          if (fullWidthButton) ...[
            const SizedBox(height: 12),
            addButton(width: isEditingItem ? avail - 52 : avail),
          ],
        ],
      );
    });
  }

  // ==================== ITEMS TABLE (all fields + Kapan No) ====================
  Widget _cell(String text, {bool header = false, TextAlign align = TextAlign.left}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          text,
          textAlign: align,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: header ? FontWeight.bold : FontWeight.normal,
            color: header ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      );

  String _name(String Function(dynamic) fn, dynamic code) {
    if (code == null || code.toString().isEmpty || code == 0) return '-';
    final n = fn(code);
    return n.trim().isEmpty ? code.toString() : n;
  }

  /// Items table on every screen size; when the screen is smaller than the
  /// table it scrolls sideways (with a visible scroll bar).
  Widget _buildEntriesTable({bool fill = false}) {
    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 36),
        alignment: Alignment.center,
        child: Column(children: [
          Icon(Icons.diamond_outlined, size: 36, color: AppColors.textMuted),
          const SizedBox(height: 8),
          Text('No import items added yet.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        ]),
      );
    }

    const r = TextAlign.right;
    const c = TextAlign.center;
    final headerColor = AppColors.isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final footerColor = AppColors.isDark ? const Color(0xFF0F172A) : const Color(0xFFEDF2F7);

    const columnWidths = <int, TableColumnWidth>{
      0: FixedColumnWidth(48), // Srno
      1: FlexColumnWidth(1.4), // Kapan No
      2: FlexColumnWidth(1.6), // Polish Type
      3: FlexColumnWidth(1.4), // Shape
      4: FlexColumnWidth(1.4), // Clarity
      5: FlexColumnWidth(1.4), // Charni
      6: FlexColumnWidth(1.2), // Color
      7: FixedColumnWidth(55), // Pcs
      8: FixedColumnWidth(80), // Wt
      9: FixedColumnWidth(80), // Rate
      10: FixedColumnWidth(70), // Rate %
      11: FixedColumnWidth(85), // Less Rate
      12: FixedColumnWidth(100), // Less Amount
      13: FixedColumnWidth(100), // Amount
      14: FixedColumnWidth(105), // Final Amount
      15: FixedColumnWidth(80), // Round Of
      16: FixedColumnWidth(85), // Actions
    };
    final border = TableBorder(horizontalInside: BorderSide(color: AppColors.borderLight, width: 1));
    final headerRow = TableRow(
      decoration: BoxDecoration(color: headerColor),
      children: [
        _cell('Srno', header: true, align: c),
        _cell('Kapan No', header: true),
        _cell('Polish Type', header: true),
        _cell('Shape', header: true),
        _cell('Clarity', header: true),
        _cell('Charni', header: true),
        _cell('Color', header: true),
        _cell('Pcs', header: true, align: r),
        _cell('Wt', header: true, align: r),
        _cell('Rate', header: true, align: r),
        _cell('Less %', header: true, align: r),
        _cell('Less Rate', header: true, align: r),
        _cell('Less Amount', header: true, align: r),
        _cell('Amount', header: true, align: r),
        _cell('Final Amount', header: true, align: r),
        _cell('Round Of', header: true, align: r),
        _cell('Actions', header: true, align: c),
      ],
    );
    final totalRow = TableRow(
      decoration: BoxDecoration(color: footerColor),
      children: [
        _cell('Total', header: true, align: c),
        for (int k = 0; k < 6; k++) _cell('', header: true),
        _cell('$totalPcs', header: true, align: r),
        _cell(totalWt.toStringAsFixed(Dec.weight), header: true, align: r),
        _cell(avgRate.toStringAsFixed(Dec.rateRs), header: true, align: r),
        _cell('', header: true),
        _cell(avgLessRate.toStringAsFixed(Dec.rateRs), header: true, align: r),
        _cell(totalLessAmount.toStringAsFixed(Dec.amountRs), header: true, align: r),
        _cell(totalAmount.toStringAsFixed(Dec.amountRs), header: true, align: r),
        _cell(totalFinalAmount.toStringAsFixed(Dec.amountRs), header: true, align: r),
        _cell(totalRoundOf.toStringAsFixed(Dec.amountRs), header: true, align: r),
        _cell('', header: true),
      ],
    );
    List<TableRow> dataRows() => [
        for (int i = 0; i < entries.length; i++)
          TableRow(
            decoration: BoxDecoration(
              color: _editingEntryIndex == i
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : (i.isEven ? AppColors.surface : AppColors.tableRowAlt),
            ),
            children: [
              _cell('${i + 1}', align: c),
              _cell(entries[i]['kapanNo']?.toString() ?? ''),
              _cell(_name(getPolishTypeName, entries[i]['polishTypeCode'])),
              _cell(_name(getShapeName, entries[i]['shapeCode'])),
              _cell(_name(getClarityName, entries[i]['clarityCode'])),
              _cell(_name(getCharniName, entries[i]['charniCode'])),
              _cell(_name(getColorName, entries[i]['colorCode'])),
              _cell(entries[i]['pcs']?.toString() ?? '0', align: r),
              _cell(entries[i]['wt']?.toString() ?? Dec.zero(Dec.weight), align: r),
              _cell(entries[i]['rate']?.toString() ?? Dec.zero(Dec.rateRs), align: r),
              _cell(entries[i]['ratePer']?.toString() ?? '0.00', align: r),
              _cell(entries[i]['lessRate']?.toString() ?? Dec.zero(Dec.rateRs), align: r),
              _cell(entries[i]['lessAmount']?.toString() ?? Dec.zero(Dec.amountRs), align: r),
              _cell(entries[i]['amount']?.toString() ?? Dec.zero(Dec.amountRs), align: r),
              _cell(entries[i]['finalAmount']?.toString() ?? Dec.zero(Dec.amountRs), align: r),
              _cell(entries[i]['roundOf']?.toString() ?? Dec.zero(Dec.amountRs), align: r),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      _editingEntryIndex == i ? Icons.edit : Icons.edit_outlined,
                      size: 16,
                      color: _isEnabled
                          ? (_editingEntryIndex == i ? AppColors.primary : AppColors.textSecondary)
                          : AppColors.textSecondary.withValues(alpha: 0.5),
                    ),
                    tooltip: 'Edit Item',
                    onPressed: _isEnabled ? () => _loadEntryForEdit(i) : null,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      size: 16,
                      color: _isEnabled ? AppColors.danger : AppColors.textSecondary.withValues(alpha: 0.5),
                    ),
                    tooltip: 'Delete Item',
                    onPressed: _isEnabled ? () => _removeEntry(i) : null,
                  ),
                ],
              ),
            ],
          ),
        ];

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.borderLight),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LayoutBuilder(builder: (context, constraints) {
          const double minWidth = 1520;
          final double width = constraints.maxWidth.isFinite && constraints.maxWidth > minWidth
              ? constraints.maxWidth
              : minWidth;
          final bool sideways = width > constraints.maxWidth;

          // fill: heading + total stay in place, only the item rows scroll
          final Widget table = fill && constraints.maxHeight.isFinite
              ? SizedBox(
                  width: width,
                  height: constraints.maxHeight - (sideways ? 10 : 0),
                  child: Column(
                    children: [
                      Table(border: border, columnWidths: columnWidths, children: [headerRow]),
                      Divider(height: 1, thickness: 1, color: AppColors.borderLight),
                      Expanded(
                        child: Scrollbar(
                          controller: _rowScroll,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _rowScroll,
                            child: Table(border: border, columnWidths: columnWidths, children: dataRows()),
                          ),
                        ),
                      ),
                      Divider(height: 1, thickness: 1, color: AppColors.borderLight),
                      Table(border: border, columnWidths: columnWidths, children: [totalRow]),
                    ],
                  ),
                )
              : SizedBox(
                  width: width,
                  child: Table(
                    border: border,
                    columnWidths: columnWidths,
                    children: [headerRow, ...dataRows(), totalRow],
                  ),
                );

          return Scrollbar(
            controller: _tableScroll,
            thumbVisibility: sideways,
            child: SingleChildScrollView(
              controller: _tableScroll,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(bottom: sideways ? 10 : 0),
              child: table,
            ),
          );
        }),
      ),
    );
  }

  // ==================== SEARCH VIEW ====================
  GridColumn _col(String name, double width, {Alignment align = Alignment.centerRight}) => GridColumn(
        columnName: name,
        width: width,
        label: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: align,
          child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ),
      );

  Widget _buildSearchView() {
    final fromField = AppDateField(
      label: 'From Date :',
      controller: fromDateController,
      allowEmpty: true,
      moveNextOnPick: false,
      prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
      onDateChanged: (d) => setState(() => fromDate = d),
    );
    final toField = AppDateField(
      label: 'To :',
      controller: toDateController,
      allowEmpty: true,
      moveNextOnPick: false,
      prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
      onDateChanged: (d) => setState(() => toDate = d),
    );
    final buttons = <Widget>[
      AppButton(
        text: 'Show',
        icon: Icons.filter_alt_rounded,
        onPressed: () => setState(() => _isFiltered.value = fromDate != null && toDate != null),
      ),
      AppButton(
        text: 'Cancel',
        variant: AppButtonVariant.outline,
        icon: Icons.clear_all_rounded,
        onPressed: () => setState(() {
          fromDate = null;
          toDate = null;
          fromDateController.clear();
          toDateController.clear();
          _isFiltered.value = false;
          _isSearch = false;
        }),
      ),
      AppButton(
        text: 'Refresh',
        variant: AppButtonVariant.outline,
        icon: Icons.refresh_rounded,
        onPressed: () => api.getImportList(force: true),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filter bar: full width, From / To share the free space.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.borderLight)),
          ),
          child: LayoutBuilder(builder: (context, constraints) {
            final dates = Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: fromField),
                const SizedBox(width: 12),
                Expanded(child: toField),
              ],
            );
            if (constraints.maxWidth >= _mobileWidth) {
              // one line: dates fill the width, buttons on the right
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: dates),
                  for (final b in buttons) ...[const SizedBox(width: 12), b],
                ],
              );
            }
            // mobile: dates full width, buttons below
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dates,
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: buttons),
              ],
            );
          }),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, gridConstraints) => Obx(() {
            final source = ImportDataGridSource(_searchList, managerName: _managerName);
            // Columns stretch to the full width (in proportion); on a smaller
            // screen they keep these widths and the grid scrolls sideways.
            const base = <String, double>{
              'ID': 60, 'Date': 95, 'Manager': 150, 'Kapan No': 120, 'Pcs': 70, 'Wt': 95,
              'Less Amount': 115, 'Amount': 115, 'Final Amount': 115, 'Round Of': 90,
            };
            final double baseTotal = base.values.fold(0.0, (a, b) => a + b);
            final double avail = gridConstraints.maxWidth.isFinite ? gridConstraints.maxWidth - 4 : baseTotal;
            final double scale = avail > baseTotal ? avail / baseTotal : 1.0;
            double w(String name) => (base[name]! * scale).floorToDouble();
            void open(RowColumnIndex rc) {
              final i = rc.rowIndex - 1;
              final rows = source.effectiveRows;
              if (i < 0 || i >= rows.length) return;
              final id = rows[i].getCells().first.value as int?;
              if (id != null && id > 0) _loadForEdit(id);
            }

            return AppDataGrid(
              controller: _dataGridController,
              source: source,
              allowSorting: true,
              allowFiltering: true,
              allowColumnsResizing: true,
              rowHeight: 30,
              headerRowHeight: 36,
              columnWidthMode: ColumnWidthMode.none,
              selectionMode: SelectionMode.single,
              columns: [
                _col('ID', w('ID'), align: Alignment.center),
                _col('Date', w('Date'), align: Alignment.center),
                _col('Manager', w('Manager'), align: Alignment.centerLeft),
                _col('Kapan No', w('Kapan No'), align: Alignment.centerLeft),
                _col('Pcs', w('Pcs')),
                _col('Wt', w('Wt')),
                _col('Less Amount', w('Less Amount')),
                _col('Amount', w('Amount')),
                _col('Final Amount', w('Final Amount')),
                _col('Round Of', w('Round Of')),
              ],
              tableSummaryRows: [
                GridTableSummaryRow(
                  showSummaryInRow: false,
                  position: GridTableSummaryRowPosition.bottom,
                  columns: const [
                    GridSummaryColumn(name: 'count', columnName: 'ID', summaryType: GridSummaryType.count),
                    GridSummaryColumn(name: 'Pcs', columnName: 'Pcs', summaryType: GridSummaryType.sum),
                    GridSummaryColumn(name: 'Wt', columnName: 'Wt', summaryType: GridSummaryType.sum),
                    GridSummaryColumn(name: 'Less Amount', columnName: 'Less Amount', summaryType: GridSummaryType.sum),
                    GridSummaryColumn(name: 'Amount', columnName: 'Amount', summaryType: GridSummaryType.sum),
                    GridSummaryColumn(name: 'Final Amount', columnName: 'Final Amount', summaryType: GridSummaryType.sum),
                    GridSummaryColumn(name: 'Round Of', columnName: 'Round Of', summaryType: GridSummaryType.sum),
                  ],
                ),
              ],
              onCellTap: (d) => open(d.rowColumnIndex),
              onCellDoubleTap: (d) => open(d.rowColumnIndex),
            );
          })),
        ),
      ],
    );
  }
}

/// One field of the sub-details row: base width + share of extra space.
class _EntryField {
  final Widget child;
  final double width;
  final double share;

  const _EntryField(this.child, this.width, this.share);
}
