import 'package:flutter/material.dart';
import 'package:real_web_rough_entry_system/common/components/focus_on_open.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:real_web_rough_entry_system/common/components/add_more_entry_dialog.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_date_field.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:real_web_rough_entry_system/reassortment/reassortment_api.dart';
import 'package:real_web_rough_entry_system/user/user_model.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

/// Reassortment (Transaction menu).
///
/// Header      : Manager, Date, ID
/// Top grid    : Polish Stock of the selected manager, one row per stock group.
///               Iss Pc / Iss Wt / Iss Rate (yellow) are typed in the grid.
/// Summary     : Tot Pc, Tot Wt, Rate, Amount of the issue + Pend Pc / Pend Wt
///               (issued - entered below)
/// Entry       : same fields and flow as the Polish Purchase sub-details
///               (Polish Type, Shape, Charni, Color, Clarity, Pc, Wt, Rate,
///               Amount, Diff Rate, Diff Amount) + Enter adds the row.
/// Bottom grid : the new lots, with totals.
///
/// Diff Rate = entry Rate - issue Rate, Diff Amount = Diff Rate x Wt.
class ReassortmentFormScreen extends StatefulWidget {
  final bool showHeader;

  const ReassortmentFormScreen({super.key, required this.showHeader});

  @override
  ReassortmentFormScreenState createState() => ReassortmentFormScreenState();
}

/// One row of the stock grid: the stock group + its 3 editable cells.
class _StockRow {
  _StockRow(this.data) {
    issPc.text = '0';
    issWt.text = Dec.zero(Dec.weight);
    issRate.text = _d(data['StockRate']).toStringAsFixed(Dec.rateRs);
  }

  final Map<String, dynamic> data;
  final TextEditingController issPc = TextEditingController();
  final TextEditingController issWt = TextEditingController();
  final TextEditingController issRate = TextEditingController();
  final FocusNode pcFocus = FocusNode();
  final FocusNode wtFocus = FocusNode();
  final FocusNode rateFocus = FocusNode();

  static double _d(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;

  String get key => _keyOf(data);
  int get stockPc => (_d(data['StockPc'])).round();
  double get stockWt => _d(data['StockWt']);
  double get stockRate => _d(data['StockRate']);
  int get pc => int.tryParse(issPc.text.trim()) ?? 0;
  double get wt => _d(issWt.text.trim());
  double get rate => _d(issRate.text.trim());
  double get amt => wt * rate;
  double get diffWt => wt > stockWt ? wt - stockWt : 0.0;
  bool get issued => wt > 0 || pc > 0;

  void dispose() {
    issPc.dispose();
    issWt.dispose();
    issRate.dispose();
    pcFocus.dispose();
    wtFocus.dispose();
    rateFocus.dispose();
  }
}

/// Same key as the backend stock group (0 and empty stay different).
String _keyOf(Map<String, dynamic> r) => [
      r['PolishTypeCode'],
      r['ShapeCode'],
      r['ClarityCode'],
      r['CharniCode'],
      r['ColorCode'],
    ].map((v) => v == null || v.toString().isEmpty ? '' : (num.tryParse(v.toString())?.toInt() ?? v).toString()).join('|');

class _Col {
  const _Col(this.title, this.width, {this.right = true, this.edit = false});
  final String title;
  final double width;
  final bool right;
  final bool edit;
}

class ReassortmentFormScreenState extends State<ReassortmentFormScreen> {
  ScreenRights get _rights => defaultController.screenRights(const ['frmreassortment', 'reassortment']);

  final ReassortmentApi api = ReassortmentApi.to;
  final DefaultController defaultController = Get.find<DefaultController>();

  // ==================== HEADER ====================
  final TextEditingController idController = TextEditingController();
  final TextEditingController dateController = TextEditingController();
  final TextEditingController stockFilterController = TextEditingController();
  final Rxn<int> _managerId = Rxn<int>();
  DateTime? selectedDate;

  final FocusNode _managerFocus = FocusNode();
  final FocusNode _dateFocus = FocusNode();

  // ==================== STOCK GRID ====================
  final List<_StockRow> _stock = [];
  bool _loadingStock = false;
  final ScrollController _stockHScroll = ScrollController();
  final ScrollController _stockVScroll = ScrollController();
  final ScrollController _entryVScroll = ScrollController();

  // ==================== ENTRY (same as Polish Purchase sub-details) ====================
  final RxString _polishType = ''.obs;
  final RxString _shape = ''.obs;
  final RxString _charni = ''.obs;
  final RxString _color = ''.obs;
  final RxString _clarity = ''.obs;
  final TextEditingController pcController = TextEditingController();
  final TextEditingController wtController = TextEditingController();
  final TextEditingController rateController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController diffRateController = TextEditingController();
  final TextEditingController diffAmtController = TextEditingController();
  final FocusNode _polishTypeFocus = FocusNode();
  final FocusNode _shapeFocus = FocusNode();
  final FocusNode _charniFocus = FocusNode();
  final FocusNode _colorFocus = FocusNode();
  final FocusNode _clarityFocus = FocusNode();
  final FocusNode _pcFocus = FocusNode();
  final FocusNode _wtFocus = FocusNode();
  final FocusNode _rateFocus = FocusNode();
  final FocusNode _saveFocus = FocusNode();

  List<Map<String, dynamic>> entries = [];
  int? _editingEntryIndex;

  // ==================== STATE ====================
  int _mstId = 0;
  bool _isEnabled = false;
  bool _isFromEdit = false;
  bool _isSearch = false;
  final DataGridController _searchGridController = DataGridController();

  static const double _pinnedActionsMinWidth = 1100;

  double _d(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;

  // ==================== TOTALS ====================
  Iterable<_StockRow> get _issued => _stock.where((r) => r.issued);
  int get totIssPc => _issued.fold(0, (p, r) => p + r.pc);
  double get totIssWt => _issued.fold(0.0, (p, r) => p + r.wt);
  double get totIssAmt => _issued.fold(0.0, (p, r) => p + r.amt);
  double get issRate => totIssWt == 0 ? 0.0 : totIssAmt / totIssWt;

  int get totPc => entries.fold(0, (p, e) => p + (int.tryParse(e['pc']?.toString() ?? '0') ?? 0));
  double get totWt => entries.fold(0.0, (p, e) => p + _d(e['wt']));
  double get totAmt => entries.fold(0.0, (p, e) => p + _d(e['amount']));
  double get totDiffAmt => entries.fold(0.0, (p, e) => p + _d(e['diffAmt']));
  double get avgRate => totWt == 0 ? 0.0 : totAmt / totWt;
  double get avgDiffRate => totWt == 0 ? 0.0 : totDiffAmt / totWt;
  int get pendPc => totIssPc - totPc;
  double get pendWt => totIssWt - totWt;

  // ---- manager's stock after this Reassortment ----
  // The top grid takes Iss Wt out of each stock group and the bottom grid puts
  // each new lot back into its group (same manager). Saved the same way by the API.
  double get stockWtTotal => _stock.fold(0.0, (p, r) => p + r.stockWt);
  double get balanceWt => stockWtTotal - totIssWt + totWt;

  /// Entries added back per stock group key.
  Map<String, ({int pc, double wt})> get _addedByKey {
    final m = <String, ({int pc, double wt})>{};
    for (final e in entries) {
      final k = _keyOf({
        'PolishTypeCode': e['polishTypeCode'],
        'ShapeCode': e['shapeCode'],
        'ClarityCode': e['clarityCode'],
        'CharniCode': e['charniCode'],
        'ColorCode': e['colorCode'],
      });
      final old = m[k] ?? (pc: 0, wt: 0.0);
      m[k] = (pc: old.pc + (int.tryParse(e['pc']?.toString() ?? '0') ?? 0), wt: old.wt + _d(e['wt']));
    }
    return m;
  }

  /// Lots whose group is not in the stock grid yet (a new stock group).
  double get newGroupWt {
    final keys = _stock.map((r) => r.key).toSet();
    return _addedByKey.entries.where((e) => !keys.contains(e.key)).fold(0.0, (p, e) => p + e.value.wt);
  }

  int _balPc(_StockRow r) => r.stockPc - r.pc + (_addedByKey[r.key]?.pc ?? 0);
  double _balWt(_StockRow r) => r.stockWt - r.wt + (_addedByKey[r.key]?.wt ?? 0);

  /// Bottom toolbar "+ Add" button; focused when the form opens.
  final FocusNode _toolbarAddFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Default focus on the bottom toolbar + Add button when the form opens.
    focusAddButtonOnOpen(this, _toolbarAddFocus);
    wtController.addListener(_updateEntryAmount);
    rateController.addListener(_updateEntryAmount);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (defaultController.userModelList.isEmpty) await defaultController.getUserData();
      if (defaultController.polishTypeModelList.isEmpty) defaultController.getPolishTypeData();
      if (defaultController.shapeModelList.isEmpty) defaultController.getShapeData();
      if (defaultController.clarityModelList.isEmpty) defaultController.getClarityData();
      if (defaultController.charniModelList.isEmpty) defaultController.getCharniData();
      if (defaultController.charniRptGroupList.isEmpty) defaultController.getCharniRptGroups();
      if (defaultController.colorModelList.isEmpty) defaultController.getColorData();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _toolbarAddFocus.dispose();
    for (final r in _stock) {
      r.dispose();
    }
    for (final c in [
      idController,
      dateController,
      stockFilterController,
      pcController,
      wtController,
      rateController,
      amountController,
      diffRateController,
      diffAmtController,
    ]) {
      c.dispose();
    }
    for (final f in [
      _managerFocus,
      _dateFocus,
      _polishTypeFocus,
      _shapeFocus,
      _charniFocus,
      _colorFocus,
      _clarityFocus,
      _pcFocus,
      _wtFocus,
      _rateFocus,
      _saveFocus,
    ]) {
      f.dispose();
    }
    _stockHScroll.dispose();
    _stockVScroll.dispose();
    _entryVScroll.dispose();
    super.dispose();
  }

  // ==================== MANAGER (same rule as Import / Memo Issue) ====================
  bool get _isUserTypeUser {
    final grp = defaultController.currentUserGrp.value.trim().toUpperCase();
    return grp == 'USER' || !defaultController.isAdmin;
  }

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

  String _userName(UserModel u) =>
      (u.userName != null && u.userName!.trim().isNotEmpty) ? u.userName!.trim() : (u.loginName ?? 'User #${u.counterMstId}');

  String _managerName(int? id) {
    if (id == null || id == 0) return '';
    final u = defaultController.userModelList.firstWhereOrNull((x) => x.counterMstId == id);
    return u == null ? '#$id' : _userName(u);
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
            value: p.polishTypeCode?.toString() ?? '',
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

  String _name(String Function(dynamic) f, dynamic code) {
    if (code == null || code.toString().isEmpty || code.toString() == '0') return 'MIX';
    return f(code);
  }

  // ==================== STOCK ====================
  void _clearStock() {
    for (final r in _stock) {
      r.dispose();
    }
    _stock.clear();
  }

  /// Loads the manager's Polish Stock into the top grid. [issues] = saved
  /// issue rows of the Reassortment being opened (put back into the grid).
  Future<void> _loadStock({List<Map<String, dynamic>> issues = const []}) async {
    final mgr = _managerId.value;
    if (mgr == null || mgr <= 0) {
      setState(_clearStock);
      return;
    }
    setState(() => _loadingStock = true);
    final rows = await api.getStock(
      managerId: mgr,
      excludeId: _mstId > 0 ? _mstId : null,
    );
    if (!mounted) return;
    setState(() {
      _loadingStock = false;
      _clearStock();
      for (final r in rows ?? const <Map<String, dynamic>>[]) {
        _stock.add(_StockRow(r));
      }
      for (final iss in issues) {
        final k = _keyOf(iss);
        var row = _stock.firstWhereOrNull((r) => r.key == k);
        if (row == null) {
          row = _StockRow(Map<String, dynamic>.from(iss));
          _stock.add(row);
        }
        row.issPc.text = (int.tryParse(iss['IssPc']?.toString() ?? '') ?? 0).toString();
        row.issWt.text = _d(iss['IssWt']).toStringAsFixed(Dec.weight);
        row.issRate.text = _d(iss['IssRate']).toStringAsFixed(Dec.rateRs);
      }
      _onIssueChanged(rebuild: false);
    });
  }

  void _onManagerChanged(int? id) {
    if (id == _managerId.value) return;
    _managerId.value = id;
    _loadStock();
  }

  /// Iss Pc / Wt / Rate changed: refresh totals and the
  /// Diff Rate of the entries (they depend on the issue Rate).
  void _onIssueChanged({bool rebuild = true}) {
    // Polish Type of the new lots: taken from the issued stock when it has one type
    if (_polishType.value.isEmpty) {
      final types = _issued.map((r) => r.data['PolishTypeCode']?.toString() ?? '').where((t) => t.isNotEmpty).toSet();
      if (types.length == 1) _polishType.value = types.first;
    }
    final rate = issRate;
    for (final e in entries) {
      final wt = _d(e['wt']);
      final diff = _d(e['rate']) - rate;
      e['diffRate'] = diff.toStringAsFixed(Dec.rateRs);
      e['diffAmt'] = (diff * wt).toStringAsFixed(Dec.amountRs);
    }
    _updateEntryAmount();
    if (rebuild && mounted) setState(() {});
  }

  String _rowLabel(Map<String, dynamic> r) => [
        _name(getShapeName, r['ShapeCode']),
        _name(getClarityName, r['ClarityCode']),
        _name(getCharniName, r['CharniCode']),
        _name(getColorName, r['ColorCode']),
      ].join(' / ');

  void _focusFirstStockRow() {
    final rows = _visibleStock;
    if (rows.isNotEmpty && _isEnabled) {
      rows.first.pcFocus.requestFocus();
    } else {
      _shapeFocus.requestFocus();
    }
  }

  List<_StockRow> get _visibleStock {
    final q = stockFilterController.text.trim().toLowerCase();
    if (q.isEmpty) return _stock;
    return _stock.where((r) {
      final d = r.data;
      final text = [d['PolishType'], d['Shape'], d['Charni'], d['Color'], d['Clarity']]
          .map((x) => (x ?? '').toString().toLowerCase())
          .join(' ');
      return r.issued || text.contains(q);
    }).toList();
  }

  // ==================== ENTRY ====================
  void _updateEntryAmount() {
    final wt = _d(wtController.text);
    final rate = _d(rateController.text);
    final diff = rateController.text.trim().isEmpty ? 0.0 : rate - issRate;
    amountController.text = (wt * rate).toStringAsFixed(Dec.amountRs);
    diffRateController.text = diff.toStringAsFixed(Dec.rateRs);
    diffAmtController.text = (diff * wt).toStringAsFixed(Dec.amountRs);
  }

  void _clearEntryInputs() {
    _editingEntryIndex = null;
    _charni.value = '';
    _color.value = '';
    _clarity.value = '';
    pcController.clear();
    wtController.clear();
    rateController.clear();
    amountController.text = Dec.zero(Dec.amountRs);
    diffRateController.text = Dec.zero(Dec.rateRs);
    diffAmtController.text = Dec.zero(Dec.amountRs);
    // Shape stays (as in the sample screen) - most lots keep the same shape
  }

  void _addEntry() {
    if (!_isEnabled) return;
    if (_issued.isEmpty) {
      infoDialog(messageText: 'Please enter Iss Wt in the stock grid first.');
      _focusFirstStockRow();
      return;
    }
    final double wt = _d(wtController.text.trim());
    if (wt <= 0) {
      infoDialog(messageText: 'Please enter valid Weight');
      _wtFocus.requestFocus();
      return;
    }
    final double otherWt = totWt - (_editingEntryIndex != null ? _d(entries[_editingEntryIndex!]['wt']) : 0.0);
    if (otherWt + wt > totIssWt + 0.0000005) {
      infoDialog(messageText: 'Wt is more than the pending Wt. Pending: ${(totIssWt - otherWt).toStringAsFixed(Dec.weight)}');
      _wtFocus.requestFocus();
      return;
    }
    final double rate = _d(rateController.text.trim());
    final double diff = rate - issRate;
    final int? pt = int.tryParse(_polishType.value);
    if (pt == null) {
      infoDialog(messageText: 'Please select Polish Type');
      _polishTypeFocus.requestFocus();
      return;
    }
    final entry = {
      if (_editingEntryIndex != null) ...entries[_editingEntryIndex!],
      'polishTypeCode': pt,
      'shapeCode': int.tryParse(_shape.value),
      'charniCode': int.tryParse(_charni.value),
      'colorCode': int.tryParse(_color.value),
      'clarityCode': int.tryParse(_clarity.value),
      'pc': int.tryParse(pcController.text.trim()) ?? 0,
      'wt': wt.toStringAsFixed(Dec.weight),
      'rate': rate.toStringAsFixed(Dec.rateRs),
      'amount': (wt * rate).toStringAsFixed(Dec.amountRs),
      'diffRate': diff.toStringAsFixed(Dec.rateRs),
      'diffAmt': (diff * wt).toStringAsFixed(Dec.amountRs),
    };
    final bool isNewRow = _editingEntryIndex == null;
    setState(() {
      if (!isNewRow) {
        entries[_editingEntryIndex!] = entry;
      } else {
        entries.add(entry);
      }
      _clearEntryInputs();
    });
    if (!isNewRow) {
      _shapeFocus.requestFocus();
      return;
    }
    _askAddMoreEntry();
  }

  /// After a new row is added: "Add More Entry?" - Yes goes back to the
  /// entry row for the next item, No moves on to Save.
  Future<void> _askAddMoreEntry() async {
    final bool addMore = await showAddMoreEntryDialog();
    if (!mounted) return;
    focusAfterDialog(addMore ? _shapeFocus : _saveFocus);
  }

  void _loadEntryForEdit(int index) {
    if (!_isEnabled) return;
    final e = entries[index];
    setState(() {
      _editingEntryIndex = index;
      _polishType.value = e['polishTypeCode']?.toString() ?? _polishType.value;
      _shape.value = e['shapeCode']?.toString() ?? '';
      _charni.value = e['charniCode']?.toString() ?? '';
      _color.value = e['colorCode']?.toString() ?? '';
      _clarity.value = e['clarityCode']?.toString() ?? '';
      pcController.text = e['pc']?.toString() ?? '0';
      wtController.text = e['wt']?.toString() ?? '';
      rateController.text = e['rate']?.toString() ?? '';
      _updateEntryAmount();
    });
    _shapeFocus.requestFocus();
  }

  void _removeEntry(int index) {
    if (!_isEnabled || index < 0 || index >= entries.length) return;
    Get.defaultDialog(
      title: 'Confirm Delete',
      middleText: 'Are you sure you want to delete this entry?',
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: AppColors.danger,
      onConfirm: () {
        Get.back();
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

  // ==================== ADD / SAVE / DELETE / CANCEL ====================
  void _enableFields() {
    if (!_rights.canAdd) {
      infoDialog(messageText: 'You do not have permission to add a new entry here.');
      return;
    }
    if (_isFromEdit) _handleCancel();
    setState(() {
      _isEnabled = true;
      selectedDate ??= DateTime.now();
      dateController.text = DateFormat('dd-MM-yyyy').format(selectedDate!);
      amountController.text = Dec.zero(Dec.amountRs);
      diffRateController.text = Dec.zero(Dec.rateRs);
      diffAmtController.text = Dec.zero(Dec.amountRs);
      if (_isUserTypeUser) {
        final me = defaultController.currentUserId.value;
        _managerId.value = me > 0 ? me : null;
      }
    });
    if (_managerId.value != null) _loadStock();
    Future.delayed(const Duration(milliseconds: 100), () {
      (_isManagerEnabled ? _managerFocus : _dateFocus).requestFocus();
    });
  }

  Future<void> _handleSave() async {
    if (!_rights.canSave(_isFromEdit)) {
      infoDialog(messageText: 'You do not have permission to save this entry.');
      return;
    }
    if (!_isEnabled || api.isLoading.value) return; // no double save
    if (_managerId.value == null || _managerId.value == 0) {
      infoDialog(messageText: 'Please select Manager');
      _managerFocus.requestFocus();
      return;
    }
    if (_issued.isEmpty) {
      infoDialog(messageText: 'Please enter Iss Wt for at least one stock row.');
      _focusFirstStockRow();
      return;
    }
    final noWt = _issued.toList().firstWhereOrNull((r) => r.wt <= 0);
    if (noWt != null) {
      infoDialog(messageText: 'Iss Wt is required for ${_rowLabel(noWt.data)}.');
      noWt.wtFocus.requestFocus();
      return;
    }
    final over = _issued.toList().firstWhereOrNull((r) => r.wt > r.stockWt + 0.0000005);
    if (over != null) {
      infoDialog(
          messageText:
              'Iss Wt ${over.wt.toStringAsFixed(Dec.weight)} is more than the stock ${over.stockWt.toStringAsFixed(Dec.weight)} for ${_rowLabel(over.data)}.');
      over.wtFocus.requestFocus();
      return;
    }
    if (entries.isEmpty) {
      infoDialog(messageText: 'Please add at least one entry in the bottom grid.');
      _shapeFocus.requestFocus();
      return;
    }
    if (pendWt < -0.0000005) {
      infoDialog(messageText: 'Entered Wt is more than the issued Wt.');
      return;
    }
    if (pendWt > 0.0000005) {
      infoDialog(
          messageText: 'Pend Wt ${pendWt.toStringAsFixed(Dec.weight)} is not used yet. '
              'Please enter the full issued Wt in the bottom grid before saving.');
      _shapeFocus.requestFocus();
      return;
    }

    final body = {
      'master': {
        'ReassortDate': DateFormat('yyyy-MM-dd').format(selectedDate ?? DateTime.now()),
        'ManagerId': _managerId.value,
        'CompanyCode': defaultController.companyCode.value,
        'LogID': defaultController.currentUserId.value,
        'PcID': defaultController.currentPcId.value.trim().isNotEmpty ? defaultController.currentPcId.value.trim() : 'WEB',
      },
      'issues': _issued
          .map((r) => {
                'PolishTypeCode': r.data['PolishTypeCode'],
                'ShapeCode': r.data['ShapeCode'],
                'ClarityCode': r.data['ClarityCode'],
                'CharniCode': r.data['CharniCode'],
                'ColorCode': r.data['ColorCode'],
                'StockPc': r.stockPc,
                'StockWt': r.stockWt,
                'StockRate': r.stockRate,
                'IssPc': r.pc,
                'IssWt': r.wt,
                'IssRate': r.rate,
              })
          .toList(),
      'items': entries
          .map((e) => {
                'PolishTypeCode': e['polishTypeCode'],
                'ShapeCode': e['shapeCode'],
                'ClarityCode': e['clarityCode'],
                'CharniCode': e['charniCode'],
                'ColorCode': e['colorCode'],
                'Pc': int.tryParse(e['pc']?.toString() ?? '0') ?? 0,
                'Wt': _d(e['wt']),
                'Rate': _d(e['rate']),
              })
          .toList(),
    };
    final ok = await api.save(body: body); // always a new Reassortment (saved ones can not be edited)
    if (ok) _handleCancel(force: true);
  }

  Future<void> _handleDelete() async {
    if (!_rights.canDelete) {
      infoDialog(messageText: 'You do not have permission to delete here.');
      return;
    }
    if (!_isFromEdit || _mstId <= 0 || api.isDeleteLoading.value) return;
    Get.defaultDialog(
      title: 'Confirm Delete',
      middleText: 'Are you sure you want to delete this Reassortment?',
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: AppColors.danger,
      onConfirm: () async {
        Get.back();
        final ok = await api.delete(_mstId);
        if (ok) _handleCancel(force: true);
      },
    );
  }

  void _handleCancel({bool force = false}) {
    if (!force && _editingEntryIndex != null) {
      setState(_clearEntryInputs);
      _shapeFocus.requestFocus();
      return;
    }
    setState(() {
      _isEnabled = false;
      _isFromEdit = false;
      _mstId = 0;
      idController.clear();
      dateController.clear();
      stockFilterController.clear();
      selectedDate = null;
      _polishType.value = '';
      if (!_isUserTypeUser) _managerId.value = null;
      _clearStock();
      entries.clear();
      _shape.value = '';
      _clearEntryInputs();
    });
  }

  Future<void> _loadForEdit(int id) async {
    final data = await api.getById(id);
    if (data == null || !mounted) return;
    final m = Map<String, dynamic>.from((data['master'] ?? {}) as Map);
    final issues = ((data['issues'] ?? const []) as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    final items = ((data['items'] ?? const []) as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    setState(() {
      _isSearch = false;
      _isFromEdit = true;
      _isEnabled = false;
      _mstId = id;
      idController.text = '$id';
      selectedDate = DateTime.tryParse(m['ReassortDate']?.toString() ?? '');
      dateController.text = selectedDate == null ? '' : DateFormat('dd-MM-yyyy').format(selectedDate!);
      _managerId.value = int.tryParse(m['ManagerId']?.toString() ?? '');
      _polishType.value = items.isNotEmpty ? (items.first['PolishTypeCode']?.toString() ?? '') : '';
      _clearStock();
      entries = items
          .map((d) => <String, dynamic>{
                'polishTypeCode': d['PolishTypeCode'],
                'shapeCode': d['ShapeCode'],
                'charniCode': d['CharniCode'],
                'colorCode': d['ColorCode'],
                'clarityCode': d['ClarityCode'],
                'pc': d['Pc'] ?? 0,
                'wt': _d(d['Wt']).toStringAsFixed(Dec.weight),
                'rate': _d(d['Rate']).toStringAsFixed(Dec.rateRs),
                'amount': _d(d['Amount']).toStringAsFixed(Dec.amountRs),
                'diffRate': _d(d['DiffRate']).toStringAsFixed(Dec.rateRs),
                'diffAmt': _d(d['DiffAmt']).toStringAsFixed(Dec.amountRs),
              })
          .toList();
      _clearEntryInputs();
    });
    await _loadStock(issues: issues);
  }

  // ==================== PRINT ====================
  Future<void> _print() async {
    if (_issued.isEmpty && entries.isEmpty) {
      infoDialog(messageText: 'Nothing to print. Open or enter a Reassortment first.');
      return;
    }
    final doc = pw.Document();
    String f(double v, int d) => v.toStringAsFixed(d);
    final small = pw.TextStyle(fontSize: 7);
    final bold = pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold);
    pw.Widget table(List<String> head, List<List<String>> rows, List<String> total) => pw.TableHelper.fromTextArray(
          headers: head,
          data: [...rows, total],
          headerStyle: bold,
          cellStyle: small,
          headerDecoration: const pw.BoxDecoration(color: pdf.PdfColors.grey300),
          cellAlignments: {
            for (int i = 0; i < head.length; i++)
              i: const {'Sr', 'Polish Type', 'Shape', 'Charni', 'Charni Group', 'Color', 'Purity'}.contains(head[i])
                  ? pw.Alignment.centerLeft
                  : pw.Alignment.centerRight
          },
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        );
    final issued = _issued.toList();
    doc.addPage(pw.MultiPage(
      pageFormat: pdf.PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(20),
      build: (_) => [
        pw.Text('Reassortment', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(
            'ID: ${idController.text.isEmpty ? '-' : idController.text}    Date: ${dateController.text}    '
            'Manager: ${_managerName(_managerId.value)}',
            style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 8),
        pw.Text('Issued Stock', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        table(
          ['Polish Type', 'Shape', 'Charni', 'Color', 'Purity', 'Iss Pc', 'Iss Wt', 'Iss Rate', 'Iss Amt'],
          issued
              .map((r) => [
                    getPolishTypeName(r.data['PolishTypeCode']),
                    _name(getShapeName, r.data['ShapeCode']),
                    _name(getCharniName, r.data['CharniCode']),
                    _name(getColorName, r.data['ColorCode']),
                    _name(getClarityName, r.data['ClarityCode']),
                    '${r.pc}',
                    f(r.wt, Dec.weight),
                    f(r.rate, Dec.rateRs),
                    f(r.amt, Dec.amountRs),
                  ])
              .toList(),
          ['Total', '', '', '', '', '$totIssPc', f(totIssWt, Dec.weight), f(issRate, Dec.rateRs), f(totIssAmt, Dec.amountRs)],
        ),
        pw.SizedBox(height: 10),
        pw.Text('Reassorted Lots', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        table(
          ['Sr', 'Polish Type', 'Shape', 'Charni', 'Color', 'Purity', 'Pc', 'Wt', 'Rate', 'Amount', 'Diff Rate', 'Diff Amt'],
          [
            for (int i = 0; i < entries.length; i++)
              [
                '${i + 1}',
                getPolishTypeName(entries[i]['polishTypeCode']),
                _name(getShapeName, entries[i]['shapeCode']),
                _name(getCharniName, entries[i]['charniCode']),
                _name(getColorName, entries[i]['colorCode']),
                _name(getClarityName, entries[i]['clarityCode']),
                '${entries[i]['pc'] ?? 0}',
                '${entries[i]['wt']}',
                '${entries[i]['rate']}',
                '${entries[i]['amount']}',
                '${entries[i]['diffRate']}',
                '${entries[i]['diffAmt']}',
              ],
          ],
          [
            'Total',
            '',
            '',
            '',
            '',
            '',
            '$totPc',
            f(totWt, Dec.weight),
            f(avgRate, Dec.rateRs),
            f(totAmt, Dec.amountRs),
            f(avgDiffRate, Dec.rateRs),
            f(totDiffAmt, Dec.amountRs)
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text('Pend Pc: $pendPc    Pend Wt: ${f(pendWt, Dec.weight)}', style: const pw.TextStyle(fontSize: 9)),
      ],
    ));
    final bytes = await doc.save();
    await Printing.layoutPdf(onLayout: (_) async => Uint8List.fromList(bytes), name: 'Reassortment');
  }

  // ==================== BUILD ====================
  void _openSearch() {
    setState(() => _isSearch = true);
    api.getList(force: true);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // read so the screen rebuilds when the master lists arrive
      defaultController.shapeModelList.length;
      defaultController.charniModelList.length;
      api.isLoading.value;
      return AppKeyboardShortcutHandler(
        onAdd: !_isEnabled ? _enableFields : null,
        onSave: _isEnabled ? _handleSave : null,
        onDelete: _isFromEdit ? _handleDelete : null,
        onCancel: _isSearch ? () => setState(() => _isSearch = false) : (_isEnabled ? _handleCancel : null),
        onExit: () => tabController.closeCurrentTab(),
        onSearch: _openSearch,
        onPrint: _print,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              if (widget.showHeader) Header(title: _isSearch ? 'Reassortment Search' : ':: Reassortment ::'),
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
    final cards = <Widget>[
      _buildHeaderCard(),
      const SizedBox(height: 10),
      _buildStockCard(),
      const SizedBox(height: 10),
      _buildSummaryCard(),
      const SizedBox(height: 10),
      _buildEntryCard(),
      const SizedBox(height: 10),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: _buildEntriesTable())),
    ];
    final actionBar = _buildActionBar();
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= _pinnedActionsMinWidth && box.maxHeight.isFinite) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cards),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: actionBar),
          ],
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...cards, const SizedBox(height: 16), actionBar],
        ),
      );
    });
  }

  // ---------- 1. header ----------
  Widget _buildHeaderCard() {
    final managerField = Obx(() => AppDropdown<int>(
          label: 'Manager :',
          value: _managerId.value,
          items: _managerItems,
          dropdownItems: _managerAppItems,
          focusNode: _managerFocus,
          nextFocusNode: _dateFocus,
          isEnabled: _isEnabled && _isManagerEnabled,
          hintText: 'Select Manager',
          searchHint: 'Search manager...',
          prefixIcon: const Icon(Icons.person_rounded, size: 16),
          onChanged: _onManagerChanged,
        ));
    final dateField = AppDateField(
      label: 'Date :',
      controller: dateController,
      focusNode: _dateFocus,
      enabled: _isEnabled,
      prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
      onSubmitted: _focusFirstStockRow,
      onDateChanged: (d) {
        if (d != null) setState(() => selectedDate = d);
      },
    );
    final idField = AppTextField(label: 'ID :', controller: idController, enabled: false, readOnly: true, hintText: 'Auto');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(Icons.shuffle_rounded, 'MainDetails'),
            const Divider(height: 18),
            LayoutBuilder(builder: (context, c) {
              if (c.maxWidth >= 900) {
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 4, child: managerField),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: dateField),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: idField),
                  const Spacer(flex: 3),
                ]);
              }
              return Column(children: [
                managerField,
                const SizedBox(height: 10),
                Row(children: [Expanded(child: dateField), const SizedBox(width: 10), Expanded(child: idField)]),
              ]);
            }),
          ],
        ),
      ),
    );
  }

  // ---------- 2. stock grid ----------
  static const List<_Col> _stockCols = [
    _Col('Polish Type', 95, right: false), // 0
    _Col('Shape', 90, right: false), // 1
    _Col('Charni', 100, right: false), // 2
    _Col('Color', 70, right: false), // 3
    _Col('Purity', 80, right: false), // 4
    _Col('Stock Pcs', 75), // 5
    _Col('Stock Wt', 90), // 6
    _Col('Stock Rate', 90), // 7
    _Col('Iss Pc', 70, edit: true), // 8
    _Col('Iss Wt', 90, edit: true), // 9
    _Col('Iss Rate', 95, edit: true), // 10
    _Col('Iss Amt', 110), // 11
    _Col('Diff Wt', 80), // 12
    _Col('Bal Pc', 70), // 13  stock after save: Stock - Iss + entries of the same group
    _Col('Bal Wt', 90), // 14
    // rest of the Polish Stock report columns (15 - 25)
    _Col('Pur Wt', 85),
    _Col('Import Wt', 85),
    _Col('Trf In Wt', 85),
    _Col('Trf Out Wt', 85),
    _Col('Sale Wt', 85),
    _Col('Memo Wt', 85),
    _Col('Reassort In Wt', 105),
    _Col('Reassort Out Wt', 110),
    _Col('Stock Amt', 110), // 21
    _Col('Avg Rate \$', 90), // 22
    _Col('Stock Amt \$', 110), // 23
  ];

  /// Polish Stock report weight columns (API field names), in grid order
  static const List<String> _moveKeys = ['PurWt', 'ImportWt', 'TrInWt', 'TrOutWt', 'SaleWt', 'MemoWt', 'ReasInWt', 'ReasOutWt'];

  static const Color _yellow = Color(0xFFFFF59D);
  static const Color _yellowDark = Color(0xFF6B5E00);

  Widget _cell(String text, _Col col, {bool bold = false, Color? color, Color? bg}) => Container(
        width: col.width,
        height: 30,
        alignment: col.right ? Alignment.centerRight : Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          border: Border(right: BorderSide(color: AppColors.borderLight)),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: color ?? (bold ? AppColors.textPrimary : AppColors.textSecondary),
          ),
        ),
      );

  Widget _editCell(_Col col, TextEditingController c, FocusNode f, FocusNode? next, int decimals, {bool digitsOnly = false}) {
    return Container(
      width: col.width,
      height: 30,
      decoration: BoxDecoration(
        color: AppColors.isDark ? _yellowDark : _yellow,
        border: Border(right: BorderSide(color: AppColors.borderLight)),
      ),
      child: TextField(
        controller: c,
        focusNode: f,
        enabled: _isEnabled,
        textAlign: TextAlign.right,
        style: TextStyle(fontSize: 12, color: AppColors.isDark ? Colors.white : Colors.black87),
        keyboardType: TextInputType.numberWithOptions(decimal: !digitsOnly),
        inputFormatters: [digitsOnly ? FilteringTextInputFormatter.digitsOnly : Dec.inputFormatter(decimals)],
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        ),
        onTap: () => c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length),
        onChanged: (_) => _onIssueChanged(),
        onSubmitted: (_) {
          if (next != null) {
            next.requestFocus();
          } else {
            _shapeFocus.requestFocus();
          }
        },
      ),
    );
  }

  Widget _buildStockCard() {
    final rows = _visibleStock;
    final double width = _stockCols.fold(0.0, (p, c) => p + c.width);
    final headerBg = AppColors.isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final totalBg = AppColors.isDark ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0);
    final double stockPcSum = _stock.fold(0.0, (p, r) => p + r.stockPc);
    final double stockWtSum = _stock.fold(0.0, (p, r) => p + r.stockWt);
    final double stockAmtSum = _stock.fold(0.0, (p, r) => p + _d(r.data['StockAmt'] ?? r.stockWt * r.stockRate));
    final double stockUsdSum = _stock.fold(0.0, (p, r) => p + _d(r.data['AmountDollar']));
    final double diffWtSum = _stock.fold(0.0, (p, r) => p + r.diffWt);
    final int tPc = totIssPc;
    final double tWt = totIssWt;
    final double tAmt = totIssAmt;

    Widget rowWidget(_StockRow r, int i) {
      final d = r.data;
      final c = _stockCols;
      final nextRow = i + 1 < rows.length ? rows[i + 1] : null;
      return Container(
        decoration: BoxDecoration(
          color: r.issued ? AppColors.primary.withValues(alpha: 0.08) : (i.isEven ? AppColors.surface : AppColors.tableRowAlt),
          border: Border(bottom: BorderSide(color: AppColors.borderLight)),
        ),
        child: Row(children: [
          _cell((d['PolishType'] ?? getPolishTypeName(d['PolishTypeCode'])).toString(), c[0]),
          _cell(_name(getShapeName, d['ShapeCode']), c[1]),
          _cell(_name(getCharniName, d['CharniCode']), c[2]),
          _cell(_name(getColorName, d['ColorCode']), c[3]),
          _cell(_name(getClarityName, d['ClarityCode']), c[4]),
          _cell('${r.stockPc}', c[5]),
          _cell(r.stockWt.toStringAsFixed(Dec.weight), c[6]),
          _cell(r.stockRate.toStringAsFixed(Dec.rateRs), c[7]),
          _editCell(c[8], r.issPc, r.pcFocus, r.wtFocus, 0, digitsOnly: true),
          _editCell(c[9], r.issWt, r.wtFocus, r.rateFocus, Dec.weight),
          _editCell(c[10], r.issRate, r.rateFocus, nextRow?.pcFocus, Dec.rateRs),
          _cell(r.amt.toStringAsFixed(Dec.amountRs), c[11]),
          _cell(r.diffWt.toStringAsFixed(Dec.weight), c[12], color: r.diffWt > 0 ? AppColors.danger : null, bold: r.diffWt > 0),
          _cell('${_balPc(r)}', c[13]),
          _cell(_balWt(r).toStringAsFixed(Dec.weight), c[14], bold: true, color: _balWt(r) < -0.0000005 ? AppColors.danger : null),
          for (int k = 0; k < _moveKeys.length; k++) _cell(_d(d[_moveKeys[k]]).toStringAsFixed(Dec.weight), c[15 + k]),
          _cell(_d(d['StockAmt'] ?? r.stockWt * r.stockRate).toStringAsFixed(Dec.amountRs), c[23]),
          _cell(_d(d['RateDollar']).toStringAsFixed(Dec.rateDollar), c[24]),
          _cell(_d(d['AmountDollar']).toStringAsFixed(Dec.amountDollar), c[25]),
        ]),
      );
    }

    final grid = Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.borderLight), borderRadius: BorderRadius.circular(6)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LayoutBuilder(builder: (context, constraints) {
          final double avail = constraints.maxWidth.isFinite ? constraints.maxWidth : width;
          final bool hasRows = !_loadingStock && rows.isNotEmpty;
          // vertical scroll bar on the right edge of the visible grid (the rows
          // list is inside the sideways scroll, so it is the nested scroll: depth 1)
          // the rows list (and its controller) is always built, so the scroll
          // bar always has a scroll position, even while loading / empty
          return Scrollbar(
            controller: _stockVScroll,
            thumbVisibility: true,
            trackVisibility: hasRows,
            notificationPredicate: (n) => n.depth == 1,
            child: Scrollbar(
              controller: _stockHScroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _stockHScroll,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width > avail ? width : avail,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        color: headerBg,
                        child: Row(children: [
                          for (final col in _stockCols)
                            _cell(col.title, col,
                                bold: true,
                                bg: col.edit ? (AppColors.isDark ? _yellowDark : _yellow) : null,
                                color: col.edit && !AppColors.isDark ? Colors.black87 : null),
                        ]),
                      ),
                      SizedBox(
                        height: 5 * 31, // 5 rows visible, the rest scroll
                        child: Stack(children: [
                          ListView.builder(
                            controller: _stockVScroll,
                            itemCount: hasRows ? rows.length : 0,
                            itemExtent: 31,
                            itemBuilder: (_, i) => rowWidget(rows[i], i),
                          ),
                          if (_loadingStock)
                            const Center(child: CircularProgressIndicator())
                          else if (rows.isEmpty)
                            Center(
                              child: Text(
                                _managerId.value == null ? 'Select a Manager to load the Polish Stock.' : 'No Polish Stock for this manager.',
                                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                              ),
                            ),
                        ]),
                      ),
                      Container(
                        color: totalBg,
                        child: Row(children: [
                          _cell(
                              'Total : ${_stock.length} rows', _Col('', _stockCols.take(5).fold(0.0, (p, c) => p + c.width), right: false),
                              bold: true),
                          _cell(stockPcSum.toStringAsFixed(0), _stockCols[5], bold: true),
                          _cell(stockWtSum.toStringAsFixed(Dec.weight), _stockCols[6], bold: true),
                          _cell((stockWtSum == 0 ? 0.0 : stockAmtSum / stockWtSum).toStringAsFixed(Dec.rateRs), _stockCols[7], bold: true),
                          _cell('$tPc', _stockCols[8], bold: true),
                          _cell(tWt.toStringAsFixed(Dec.weight), _stockCols[9], bold: true),
                          _cell(issRate.toStringAsFixed(Dec.rateRs), _stockCols[10], bold: true),
                          _cell(tAmt.toStringAsFixed(Dec.amountRs), _stockCols[11], bold: true),
                          _cell(diffWtSum.toStringAsFixed(Dec.weight), _stockCols[12], bold: true),
                          _cell('${stockPcSum.round() - tPc + totPc}', _stockCols[13], bold: true),
                          _cell(balanceWt.toStringAsFixed(Dec.weight), _stockCols[14], bold: true),
                          for (int k = 0; k < _moveKeys.length; k++)
                            _cell(_stock.fold(0.0, (p, r) => p + _d(r.data[_moveKeys[k]])).toStringAsFixed(Dec.weight), _stockCols[15 + k],
                                bold: true),
                          _cell(stockAmtSum.toStringAsFixed(Dec.amountRs), _stockCols[23], bold: true),
                          _cell((stockWtSum == 0 ? 0.0 : stockUsdSum / stockWtSum).toStringAsFixed(Dec.rateDollar), _stockCols[24],
                              bold: true),
                          _cell(stockUsdSum.toStringAsFixed(Dec.amountDollar), _stockCols[25], bold: true),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _sectionTitle(Icons.inventory_2_outlined, 'Polish Stock')),
              SizedBox(
                width: 240,
                child: AppTextField(
                  controller: stockFilterController,
                  hintText: 'Filter shape / charni / color...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 16),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Reload stock',
                icon: const Icon(Icons.refresh_rounded, size: 18),
                onPressed: _managerId.value == null
                    ? null
                    : () => _loadStock(issues: _issued.map((r) => {...r.data, 'IssPc': r.pc, 'IssWt': r.wt, 'IssRate': r.rate}).toList()),
              ),
            ]),
            const SizedBox(height: 8),
            grid,
          ],
        ),
      ),
    );
  }

  // ---------- 3. summary ----------
  Widget _buildSummaryCard() {
    Widget box(String label, String value, {Color? color}) => SizedBox(
          width: 140,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.inputBgDisabled,
                  border: Border.all(color: AppColors.borderLight),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(value,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color ?? AppColors.textPrimary)),
              ),
            ],
          ),
        );
    final pendColor = pendWt.abs() > 0.0000005 ? AppColors.warning : AppColors.success;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(spacing: 12, runSpacing: 10, children: [
          box('Tot Pc', '$totIssPc'),
          box('Tot Wt', totIssWt.toStringAsFixed(Dec.weight)),
          box('Rate', issRate.toStringAsFixed(Dec.rateRs)),
          box('Amount', totIssAmt.toStringAsFixed(Dec.amountRs)),
          box('Pend Pc', '$pendPc', color: pendPc != 0 ? AppColors.warning : null),
          box('Pend Wt', pendWt.toStringAsFixed(Dec.weight), color: pendColor),
          // manager's stock: before -> issued out -> lots added -> after save
          // box('Stock Wt', stockWtTotal.toStringAsFixed(Dec.weight)),
          // box('Issued (-)', totIssWt.toStringAsFixed(Dec.weight), color: totIssWt > 0 ? AppColors.danger : null),
          // box('Added (+)', totWt.toStringAsFixed(Dec.weight), color: totWt > 0 ? AppColors.success : null),
          // if (newGroupWt > 0.0000005) box('New Groups Wt', newGroupWt.toStringAsFixed(Dec.weight)),
          // box('Balance Wt', balanceWt.toStringAsFixed(Dec.weight)),
        ]),
      ),
    );
  }

  // ---------- 4. entry fieldset (Polish Purchase sub-details) ----------
  Widget _buildEntryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(Icons.list_alt_rounded, 'SubDetails'),
            const Divider(height: 18),
            Obx(() {
              final polishTypeField = AppDropdown<String>(
                label: 'Polish Type',
                focusNode: _polishTypeFocus,
                nextFocusNode: _shapeFocus,
                isEnabled: _isEnabled,
                value: _polishType.value.isEmpty ? null : _polishType.value,
                items: _polishTypeItems,
                hintText: 'Polish Type',
                onChanged: (v) => _polishType.value = v ?? '',
              );
              final shapeField = AppDropdown<String>(
                label: 'Shape',
                focusNode: _shapeFocus,
                nextFocusNode: _charniFocus,
                isEnabled: _isEnabled,
                value: _shape.value.isEmpty ? null : _shape.value,
                items: _shapeItems,
                hintText: 'Shape',
                onChanged: (v) => _shape.value = v ?? '',
              );
              final charniField = AppDropdown<String>(
                label: 'Charni',
                focusNode: _charniFocus,
                nextFocusNode: _colorFocus,
                isEnabled: _isEnabled,
                value: _charni.value.isEmpty ? null : _charni.value,
                items: _charniItems,
                hintText: 'Charni',
                onChanged: (v) => _charni.value = v ?? '',
              );
              final colorField = AppDropdown<String>(
                label: 'Color',
                focusNode: _colorFocus,
                nextFocusNode: _clarityFocus,
                isEnabled: _isEnabled,
                value: _color.value.isEmpty ? null : _color.value,
                items: _colorItems,
                hintText: 'Color',
                onChanged: (v) => _color.value = v ?? '',
              );
              final clarityField = AppDropdown<String>(
                label: 'Clarity',
                focusNode: _clarityFocus,
                nextFocusNode: _pcFocus,
                isEnabled: _isEnabled,
                value: _clarity.value.isEmpty ? null : _clarity.value,
                items: _clarityItems,
                hintText: 'Clarity',
                onChanged: (v) => _clarity.value = v ?? '',
              );
              final pcField = AppTextField(
                label: 'Pc',
                controller: pcController,
                focusNode: _pcFocus,
                nextFocusNode: _wtFocus,
                enabled: _isEnabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                hintText: '0',
                onFieldSubmitted: (_) => _wtFocus.requestFocus(),
              );
              final wtField = AppTextField(
                label: 'Wt',
                controller: wtController,
                focusNode: _wtFocus,
                nextFocusNode: _rateFocus,
                enabled: _isEnabled,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [Dec.inputFormatter(Dec.weight)],
                hintText: Dec.zero(Dec.weight),
                onFieldSubmitted: (_) => _rateFocus.requestFocus(),
              );
              final rateField = AppTextField(
                label: 'Rate',
                controller: rateController,
                focusNode: _rateFocus,
                enabled: _isEnabled,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [Dec.inputFormatter(Dec.rateRs)],
                hintText: Dec.zero(Dec.rateRs),
                onFieldSubmitted: (_) => _addEntry(),
              );
              final amountField = AppTextField(label: 'Amount', controller: amountController, enabled: false, readOnly: true);
              final diffRateField = AppTextField(label: 'Diff Rate', controller: diffRateController, enabled: false, readOnly: true);
              final diffAmtField = AppTextField(label: 'Diff Amount', controller: diffAmtController, enabled: false, readOnly: true);
              final isEditing = _editingEntryIndex != null;
              final addButton = Row(mainAxisSize: MainAxisSize.min, children: [
                AppButton(
                  text: isEditing ? 'Update' : '',
                  icon: isEditing ? Icons.check_rounded : Icons.add_rounded,
                  shortcutLabel: 'Enter',
                  onPressed: _isEnabled ? _addEntry : null,
                ),
                if (isEditing) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Cancel Edit',
                    onPressed: _isEnabled ? () => setState(_clearEntryInputs) : null,
                  ),
                ],
              ]);

              return LayoutBuilder(builder: (context, constraints) {
                const double base = 1300.0;
                final double avail = constraints.maxWidth.isFinite ? constraints.maxWidth : base;
                final double extra = avail > base ? avail - base : 0.0;
                Widget w(double width, double share, Widget child) =>
                    Padding(padding: const EdgeInsets.only(right: 8), child: SizedBox(width: width + extra * share, child: child));
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    w(110, 0.09, polishTypeField),
                    w(110, 0.09, shapeField),
                    w(115, 0.10, charniField),
                    w(95, 0.08, colorField),
                    w(100, 0.08, clarityField),
                    w(60, 0.05, pcField),
                    w(85, 0.08, wtField),
                    w(95, 0.09, rateField),
                    w(110, 0.11, amountField),
                    w(95, 0.10, diffRateField),
                    w(105, 0.12, diffAmtField),
                    addButton,
                  ]),
                );
              });
            }),
          ],
        ),
      ),
    );
  }

  // ---------- 5. entry grid ----------
  Widget _tableCell(String text, {bool header = false, TextAlign align = TextAlign.left}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          text,
          textAlign: align,
          style: TextStyle(
            fontSize: 12,
            fontWeight: header ? FontWeight.bold : FontWeight.normal,
            color: header ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      );

  Widget _buildEntriesTable() {
    const r = TextAlign.right;
    final headerBg = AppColors.isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final totalBg = AppColors.isDark ? const Color(0xFF0F172A) : const Color(0xFFEDF2F7);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(border: Border.all(color: AppColors.borderLight), borderRadius: BorderRadius.circular(8)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LayoutBuilder(builder: (context, constraints) {
              final double avail = constraints.maxWidth.isFinite ? constraints.maxWidth : 1150.0;
              // at most 320 px high; more rows scroll inside with a vertical scroll bar
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: Scrollbar(
                  controller: _entryVScroll,
                  thumbVisibility: true,
                  trackVisibility: true,
                  notificationPredicate: (n) => n.depth == 1,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: avail > 1150.0 ? avail : 1150.0,
                      child: SingleChildScrollView(
                        controller: _entryVScroll,
                        child: Table(
                          border: TableBorder(horizontalInside: BorderSide(color: AppColors.borderLight)),
                          columnWidths: const {
                            0: FixedColumnWidth(55),
                            1: FlexColumnWidth(1.5),
                            2: FlexColumnWidth(1.5),
                            3: FlexColumnWidth(1.5),
                            4: FlexColumnWidth(1.1),
                            5: FlexColumnWidth(1.2),
                            6: FixedColumnWidth(60),
                            7: FixedColumnWidth(90),
                            8: FixedColumnWidth(95),
                            9: FixedColumnWidth(110),
                            10: FixedColumnWidth(95),
                            11: FixedColumnWidth(105),
                            12: FixedColumnWidth(85),
                          },
                          children: [
                            TableRow(decoration: BoxDecoration(color: headerBg), children: [
                              _tableCell('Sr No', header: true, align: TextAlign.center),
                              _tableCell('Polish Type', header: true),
                              _tableCell('Shape', header: true),
                              _tableCell('Charni', header: true),
                              _tableCell('Color', header: true),
                              _tableCell('Purity', header: true),
                              _tableCell('Pc', header: true, align: r),
                              _tableCell('Wt', header: true, align: r),
                              _tableCell('Rate', header: true, align: r),
                              _tableCell('Amount', header: true, align: r),
                              _tableCell('Diff Rate', header: true, align: r),
                              _tableCell('Diff Amt', header: true, align: r),
                              _tableCell('Actions', header: true, align: TextAlign.center),
                            ]),
                            for (int i = 0; i < entries.length; i++)
                              TableRow(
                                decoration: BoxDecoration(
                                  color: _editingEntryIndex == i
                                      ? AppColors.primary.withValues(alpha: 0.12)
                                      : (i.isEven ? AppColors.surface : AppColors.tableRowAlt),
                                ),
                                children: [
                                  _tableCell('${i + 1}', align: TextAlign.center),
                                  _tableCell(getPolishTypeName(entries[i]['polishTypeCode'])),
                                  _tableCell(_name(getShapeName, entries[i]['shapeCode'])),
                                  _tableCell(_name(getCharniName, entries[i]['charniCode'])),
                                  _tableCell(_name(getColorName, entries[i]['colorCode'])),
                                  _tableCell(_name(getClarityName, entries[i]['clarityCode'])),
                                  _tableCell('${entries[i]['pc'] ?? 0}', align: r),
                                  _tableCell('${entries[i]['wt']}', align: r),
                                  _tableCell('${entries[i]['rate']}', align: r),
                                  _tableCell('${entries[i]['amount']}', align: r),
                                  _tableCell('${entries[i]['diffRate']}', align: r),
                                  _tableCell('${entries[i]['diffAmt']}', align: r),
                                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    IconButton(
                                      icon: Icon(_editingEntryIndex == i ? Icons.edit : Icons.edit_outlined, size: 16),
                                      color: AppColors.textSecondary,
                                      tooltip: 'Edit',
                                      onPressed: _isEnabled ? () => _loadEntryForEdit(i) : null,
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 16),
                                      color: AppColors.danger,
                                      tooltip: 'Delete',
                                      onPressed: _isEnabled ? () => _removeEntry(i) : null,
                                    ),
                                  ]),
                                ],
                              ),
                            TableRow(decoration: BoxDecoration(color: totalBg), children: [
                              _tableCell('Total', header: true, align: TextAlign.center),
                              _tableCell('${entries.length}', header: true),
                              _tableCell('', header: true),
                              _tableCell('', header: true),
                              _tableCell('', header: true),
                              _tableCell('', header: true),
                              _tableCell('$totPc', header: true, align: r),
                              _tableCell(totWt.toStringAsFixed(Dec.weight), header: true, align: r),
                              _tableCell(avgRate.toStringAsFixed(Dec.rateRs), header: true, align: r),
                              _tableCell(totAmt.toStringAsFixed(Dec.amountRs), header: true, align: r),
                              _tableCell(avgDiffRate.toStringAsFixed(Dec.rateRs), header: true, align: r),
                              _tableCell(totDiffAmt.toStringAsFixed(Dec.amountRs), header: true, align: r),
                              _tableCell('', header: true),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  // ---------- 6. action bar ----------
  Widget _buildActionBar() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Obx(() {
          // read both every time: Obx needs an observable on every build
          final saving = api.isLoading.value;
          final deleting = api.isDeleteLoading.value;
          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!_isEnabled) AppButton(text: 'Add', focusNode: _toolbarAddFocus, icon: Icons.add_circle_outline_rounded, onPressed: _enableFields),
              // no Edit: a saved Reassortment can only be viewed, printed or deleted
              if (_isEnabled) AppButton(text: 'Save', icon: Icons.save_rounded, focusNode: _saveFocus, isLoading: saving, onPressed: _handleSave),
              if (_isFromEdit)
                AppButton(
                  text: 'Delete',
                  variant: AppButtonVariant.danger,
                  icon: Icons.delete_outline_rounded,
                  isLoading: deleting,
                  onPressed: _handleDelete,
                ),
              if (_isEnabled || _isFromEdit)
                AppButton(
                  text: 'Cancel',
                  variant: AppButtonVariant.outline,
                  icon: Icons.cancel_outlined,
                  onPressed: cancelThenFocusAdd(this, _toolbarAddFocus, () => _handleCancel(force: !_isEnabled)),
                ),
              AppButton(
                text: 'Exit',
                variant: AppButtonVariant.secondary,
                icon: Icons.exit_to_app_rounded,
                onPressed: () => tabController.closeCurrentTab(),
              ),
              AppButton(text: 'Search', variant: AppButtonVariant.secondary, icon: Icons.search_rounded, onPressed: _openSearch),
              AppButton(text: 'Print', variant: AppButtonVariant.secondary, icon: Icons.print_rounded, onPressed: _print),
            ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.borderLight)),
          ),
          child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
            AppButton(
              text: 'Refresh',
              variant: AppButtonVariant.outline,
              icon: Icons.refresh_rounded,
              onPressed: () => api.getList(force: true),
            ),
            AppButton(
              text: 'Back',
              variant: AppButtonVariant.outline,
              icon: Icons.arrow_back_rounded,
              onPressed: () => setState(() => _isSearch = false),
            ),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(
              builder: (context, gc) => Obx(() {
                    final source = _ReassortSearchSource(api.list.toList(), managerName: _managerName);
                    const base = <String, double>{
                      'ID': 60,
                      'Date': 95,
                      'Manager': 150,
                      'Iss Pc': 70,
                      'Iss Wt': 95,
                      'Iss Rate': 95,
                      'Iss Amt': 115,
                      'Tot Wt': 95,
                      'Tot Amt': 115,
                      'Diff Amt': 105,
                      'Pend Wt': 90,
                    };
                    final double baseTotal = base.values.fold(0.0, (a, b) => a + b);
                    final double avail = gc.maxWidth.isFinite ? gc.maxWidth - 4 : baseTotal;
                    final double scale = avail > baseTotal ? avail / baseTotal : 1.0;
                    double w(String n) => (base[n]! * scale).floorToDouble();
                    void open(RowColumnIndex rc) {
                      final i = rc.rowIndex - 1;
                      final rows = source.effectiveRows;
                      if (i < 0 || i >= rows.length) return;
                      final id = rows[i].getCells().first.value as int?;
                      if (id != null && id > 0) _loadForEdit(id);
                    }

                    return AppDataGrid(
                      controller: _searchGridController,
                      source: source,
                      allowSorting: true,
                      allowFiltering: true,
                      allowColumnsResizing: true,
                      rowHeight: 30,
                      headerRowHeight: 36,
                      columnWidthMode: ColumnWidthMode.none,
                      selectionMode: SelectionMode.single,
                      onCellTap: (d) => open(d.rowColumnIndex),
                      columns: [
                        _col('ID', w('ID'), align: Alignment.center),
                        _col('Date', w('Date'), align: Alignment.center),
                        _col('Manager', w('Manager'), align: Alignment.centerLeft),
                        _col('Iss Pc', w('Iss Pc')),
                        _col('Iss Wt', w('Iss Wt')),
                        _col('Iss Rate', w('Iss Rate')),
                        _col('Iss Amt', w('Iss Amt')),
                        _col('Tot Wt', w('Tot Wt')),
                        _col('Tot Amt', w('Tot Amt')),
                        _col('Diff Amt', w('Diff Amt')),
                        _col('Pend Wt', w('Pend Wt')),
                      ],
                    );
                  })),
        ),
      ],
    );
  }
}

/// Search list of the Reassortment screen.
class _ReassortSearchSource extends DataGridSource {
  _ReassortSearchSource(List<Map<String, dynamic>> list, {required this.managerName}) {
    double d(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;
    _rows = list.map<DataGridRow>((m) {
      final mgr = int.tryParse(m['ManagerId']?.toString() ?? '');
      final name = (m['ManagerName'] ?? '').toString().trim();
      return DataGridRow(cells: [
        DataGridCell<int>(columnName: 'ID', value: int.tryParse(m['ReassortMstID']?.toString() ?? '') ?? 0),
        DataGridCell<String>(columnName: 'Date', value: _date(m['ReassortDate']?.toString())),
        DataGridCell<String>(columnName: 'Manager', value: name.isNotEmpty ? name : managerName(mgr)),
        DataGridCell<int>(columnName: 'Iss Pc', value: int.tryParse(m['TotIssPc']?.toString() ?? '') ?? 0),
        DataGridCell<double>(columnName: 'Iss Wt', value: d(m['TotIssWt'])),
        DataGridCell<double>(columnName: 'Iss Rate', value: d(m['IssRate'])),
        DataGridCell<double>(columnName: 'Iss Amt', value: d(m['TotIssAmt'])),
        DataGridCell<double>(columnName: 'Tot Wt', value: d(m['TotWt'])),
        DataGridCell<double>(columnName: 'Tot Amt', value: d(m['TotAmt'])),
        DataGridCell<double>(columnName: 'Diff Amt', value: d(m['TotDiffAmt'])),
        DataGridCell<double>(columnName: 'Pend Wt', value: d(m['PendWt'])),
      ]);
    }).toList();
  }

  final String Function(int? managerId) managerName;
  List<DataGridRow> _rows = [];

  static String _date(String? s) {
    if (s == null || s.trim().isEmpty) return '';
    final p = DateTime.tryParse(s);
    return p == null ? s : DateFormat('dd-MMM-yy').format(p);
  }

  @override
  List<DataGridRow> get rows => _rows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    final i = _rows.indexOf(row);
    return DataGridRowAdapter(
      color: i.isEven ? AppColors.tableRowAlt : AppColors.surface,
      cells: row.getCells().map<Widget>((c) {
        final v = c.value;
        String text;
        Alignment align = Alignment.centerRight;
        switch (c.columnName) {
          case 'ID':
          case 'Date':
            align = Alignment.center;
            text = v?.toString() ?? '';
            break;
          case 'Manager':
            align = Alignment.centerLeft;
            text = v?.toString() ?? '';
            break;
          case 'Iss Pc':
            text = v?.toString() ?? '0';
            break;
          case 'Iss Wt':
          case 'Tot Wt':
          case 'Pend Wt':
            text = (v as double).toStringAsFixed(Dec.weight);
            break;
          case 'Iss Rate':
            text = (v as double).toStringAsFixed(Dec.rateRs);
            break;
          default:
            text = (v as double).toStringAsFixed(Dec.amountRs);
        }
        return Container(
          alignment: align,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(text, style: TextStyle(fontSize: 12, color: AppColors.textPrimary), overflow: TextOverflow.ellipsis),
        );
      }).toList(),
    );
  }
}
