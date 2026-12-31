import 'dart:math' as math;
import 'package:real_web_rough_entry_system/common/components/focus_on_open.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/common/components/add_more_entry_dialog.dart';
import 'package:real_web_rough_entry_system/charni/charni_model.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_dropdown.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/components/app_date_field.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:real_web_rough_entry_system/sale/sale_datagrid.dart';
import 'package:real_web_rough_entry_system/sale/sale_details_model.dart';
import 'package:real_web_rough_entry_system/sale/sale_model.dart';
import 'package:real_web_rough_entry_system/responsive.dart';
import 'package:real_web_rough_entry_system/user/user_model.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/text_change_listener.dart';

class SaleFormScreen extends StatefulWidget {
  final bool showHeader;
  const SaleFormScreen({super.key, required this.showHeader});

  @override
  SaleFormScreenState createState() => SaleFormScreenState();
}

class SaleFormScreenState extends State<SaleFormScreen> {
  /// Add / Edit / Delete rights of this screen (from the user's menu rights)
  ScreenRights get _rights => defaultController.screenRights(const [
        'frmpolishsale',
        'polish sale',
        'sale',
      ]);
  static const String _defaultDollarRate = '100.00';

  // Master Header Controllers
  final TextEditingController idController = TextEditingController(text: '0');
  final TextEditingController dateController = TextEditingController();
  final TextEditingController invoiceNoController = TextEditingController();
  final TextEditingController invDateController = TextEditingController();
  final TextEditingController termsController = TextEditingController(text: '0');
  final TextEditingController dueDateController = TextEditingController();

  // Broker & Party Info Controllers
  final TextEditingController brokerMobileController = TextEditingController();
  final TextEditingController partyContactController = TextEditingController();
  final TextEditingController partyAddressController = TextEditingController();
  final TextEditingController partyLocationController = TextEditingController();
  final TextEditingController partyMobileController = TextEditingController();
  final TextEditingController dollarRateController = TextEditingController(text: _defaultDollarRate);

  // GST / Net / Round / Brokerage / Final summary (saved to PolishSaleLooseMst)
  final TextEditingController sgstPerController = TextEditingController(text: '0.000');
  final TextEditingController cgstPerController = TextEditingController(text: '0.000');
  final TextEditingController igstPerController = TextEditingController(text: '0.000');
  final TextEditingController broPerController = TextEditingController();

  // LESS1 / LESS2 / ADD / Round Amt / Remark (same as the old Polish Sale Loose screen).
  // "Fix" ticked  -> the Rs amount is typed; the first box shows Rs amount / item Amount
  //                  (as a fraction, e.g. 60 on 2000 = 0.03 - same as the desktop screen).
  // "Fix" not ticked -> the % is typed and the amounts are worked out.
  final ValueNotifier<bool> _chkLess1 = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _chkLess2 = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _chkAdd = ValueNotifier<bool>(false);
  final TextEditingController less1PerController = TextEditingController();
  final TextEditingController less2PerController = TextEditingController();
  final TextEditingController addPerController = TextEditingController();
  final TextEditingController less1AmtController = TextEditingController();
  final TextEditingController less2AmtController = TextEditingController();
  final TextEditingController addAmtController = TextEditingController();
  final TextEditingController roundRsController = TextEditingController();
  final TextEditingController remarkController = TextEditingController();

  // Quick Entry Controllers
  final TextEditingController invNoItemController = TextEditingController();
  final TextEditingController pcsController = TextEditingController(text: '0');
  final TextEditingController wtController = TextEditingController();
  final TextEditingController rateRsController = TextEditingController();
  final TextEditingController amountRsController = TextEditingController(text: Dec.zero(Dec.amountRs));
  final TextEditingController rateDollarController = TextEditingController(text: Dec.zero(Dec.rateDollar));
  final TextEditingController amountDollarController = TextEditingController(text: Dec.zero(Dec.amountDollar));
  final TextEditingController penWtController = TextEditingController();
  final TextEditingController descripController = TextEditingController();

  // Search Filter Controllers
  final TextEditingController fromDateController = TextEditingController();
  final TextEditingController toDateController = TextEditingController();

  // Focus Nodes
  final FocusNode _idFocus = FocusNode();
  final FocusNode _dateFocus = FocusNode();
  final FocusNode _invoiceNoFocus = FocusNode();
  final FocusNode _invDateFocus = FocusNode();
  final FocusNode _termsFocus = FocusNode();
  final FocusNode _dueDateFocus = FocusNode();
  final FocusNode _fromManagerFocus = FocusNode();
  final FocusNode _brokerFocus = FocusNode();
  final FocusNode _partyFocus = FocusNode();
  final FocusNode _currencyFocus = FocusNode();
  final FocusNode _dollarRateFocus = FocusNode();

  final FocusNode _saleTypeFocus = FocusNode();
  final FocusNode _typeFocus = FocusNode();
  final FocusNode _itemInvFocus = FocusNode();
  final FocusNode _qualityFocus = FocusNode();
  final FocusNode _shapeFocus = FocusNode();
  final FocusNode _colorFocus = FocusNode();
  final FocusNode _clarityFocus = FocusNode();
  final FocusNode _charniFocus = FocusNode();
  final FocusNode _pcsFocus = FocusNode();
  final FocusNode _wtFocus = FocusNode();
  final FocusNode _rateRsFocus = FocusNode();
  final FocusNode _rateDollarFocus = FocusNode();
  final FocusNode _penWtFocus = FocusNode();
  final FocusNode _searchKeyBoardFocus = FocusNode();
  // Footer focus: Enter moves down the footer, Space ticks a Fix checkbox.
  final FocusNode _less1ChkFocus = FocusNode();
  final FocusNode _less1Focus = FocusNode();
  final FocusNode _less2ChkFocus = FocusNode();
  final FocusNode _less2Focus = FocusNode();
  final FocusNode _addChkFocus = FocusNode();
  final FocusNode _addFocus = FocusNode();
  final FocusNode _roundFocus = FocusNode();
  final FocusNode _sgstFocus = FocusNode();
  final FocusNode _cgstFocus = FocusNode();
  final FocusNode _igstFocus = FocusNode();
  final FocusNode _broFocus = FocusNode();
  final FocusNode _remarkFocus = FocusNode();
  final FocusNode _saveFocus = FocusNode();
  // LESS1 / LESS2 / ADD row: [checkbox, editable box, next field].
  late final Map<TextEditingController, List<FocusNode>> _rowFocus = {
    less1PerController: [_less1ChkFocus, _less1Focus, _less2ChkFocus],
    less2PerController: [_less2ChkFocus, _less2Focus, _broFocus],
    addPerController: [_addChkFocus, _addFocus, _roundFocus],
  };

  final DataGridController _dataGridController = DataGridController();

  // State Variables
  List<Map<String, dynamic>> entries = [];
  final Rxn<int> _selectedFromManagerId = Rxn<int>();
  final RxString _selectedTypeBroker = '22'.obs;
  final RxString _selectedTypeParty = ''.obs;
  final RxString _selectedCurrency = 'RS'.obs;

  // Item Quick Entry Observables
  // Sale Type of the grid row: MANUAL (typed as before) or MEMO (Memo Sale:
  // Sale Wt of Memo Receive, loaded for the selected Party + Broker).
  final RxString _selectedSaleType = 'MANUAL'.obs;
  bool _loadingMemoSale = false;
  final RxString _selectedItemType = 'POLISH/REJECTION'.obs;
  final RxString _selectedItemInvNo = ''.obs;
  final RxString _selectedQuality = ''.obs;
  final RxString _selectedShape = ''.obs;
  final RxString _selectedColor = ''.obs;
  final RxString _selectedClarity = ''.obs;
  final RxString _selectedCharni = ''.obs;
  final RxInt selectedPolishSaleMstID = 0.obs;
  final RxString selectedItemDetId = ''.obs;
  int? _editingEntryIndex;

  DateTime? selectedDate;
  DateTime? selectedInvDate;
  String? dueDate;
  DateTime? fromDate;
  DateTime? toDate;

  bool _isEnabled = false;
  bool _isSearch = false;
  bool _isFromEdit = false;
  bool _isConvertingRate = false;
  final RxBool _isFiltered = false.obs;
  final RxBool _chkPrint = false.obs;
  final RxBool _chkPreview = true.obs;
  final _formKey = GlobalKey<FormState>();

  final DefaultController defaultController = Get.find<DefaultController>();

  RxList<PolishSaleModel> saleDataGridSource = <PolishSaleModel>[].obs;
  RxList<PolishSaleModel> filteredDataGridSource = <PolishSaleModel>[].obs;
  Worker? _listWorker;
  Worker? _userListWorker;

  // ==================== MANAGER ROLE LOGIC (Same as Branch Transfer) ====================
  bool get isCurrentUserTypeUser {
    final grp = defaultController.currentUserGrp.value.trim().toUpperCase();
    return grp == 'USER' || !defaultController.isAdmin;
  }

  bool get _isFromManagerEnabled {
    if (isCurrentUserTypeUser) {
      return false;
    }
    return true;
  }

  void _initFromManager() {
    if (isCurrentUserTypeUser) {
      final currentUserId = defaultController.currentUserId.value;
      _selectedFromManagerId.value = currentUserId > 0 ? currentUserId : null;
    } else {
      final adminBranch = defaultController.effectiveBranchCode;
      if (adminBranch > 0 && _selectedFromManagerId.value != null) {
        final inBranch = defaultController.userModelList.any(
          (u) =>
              u.counterMstId == _selectedFromManagerId.value &&
              u.branchCode == adminBranch,
        );
        if (!inBranch) {
          _selectedFromManagerId.value = null;
        }
      }
      if (_selectedFromManagerId.value == null && fromManagerUsers.isNotEmpty) {
        _selectedFromManagerId.value = fromManagerUsers.first.counterMstId;
      }
    }
  }

  List<UserModel> get fromManagerUsers {
    if (isCurrentUserTypeUser) {
      final currentUserId = defaultController.currentUserId.value;
      return defaultController.userModelList
          .where((u) => u.counterMstId == currentUserId)
          .toList();
    }

    final adminBranch = defaultController.effectiveBranchCode;
    if (adminBranch > 0) {
      return defaultController.userModelList
          .where((u) => u.branchCode == adminBranch)
          .toList();
    }
    return defaultController.userModelList;
  }

  List<DropdownMenuItem<int>> _buildFromManagerDropdownItems() {
    return fromManagerUsers.where((u) => u.counterMstId != null).map((u) {
      final name = (u.userName != null && u.userName!.trim().isNotEmpty)
          ? u.userName!.trim()
          : (u.loginName ?? 'User #${u.counterMstId}');
      return DropdownMenuItem<int>(
        value: u.counterMstId,
        child: Text(
          name,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13),
        ),
      );
    }).toList();
  }

  List<AppDropdownItem<int>> _buildFromManagerAppDropdownItems() {
    return fromManagerUsers.where((u) => u.counterMstId != null).map((u) {
      final name = (u.userName != null && u.userName!.trim().isNotEmpty)
          ? u.userName!.trim()
          : (u.loginName ?? 'User #${u.counterMstId}');
      final subtitle = (u.loginName != null &&
              u.loginName!.isNotEmpty &&
              u.userName != null &&
              u.userName!.isNotEmpty)
          ? 'Login: ${u.loginName}'
          : null;
      return AppDropdownItem<int>(
        value: u.counterMstId!,
        label: name,
        subtitle: subtitle,
      );
    }).toList();
  }

  // ==================== CALCULATION GETTERS ====================
  int get totalPacket => entries.fold(
      0, (prev, e) => prev + (int.tryParse(e['pcs']?.toString() ?? '1') ?? 1));

  double get totalWt => entries.fold(
      0.0, (prev, e) => prev + (double.tryParse(e['wt']?.toString() ?? '0') ?? 0.0));

  double get totalAmountRs => entries.fold(
      0.0,
      (prev, e) =>
          prev +
          (double.tryParse(e['amountRs']?.toString() ?? e['amount']?.toString() ?? '0') ??
              0.0));

  double get totalRateRs => totalWt == 0 ? 0.0 : totalAmountRs / totalWt;

  double get totalAmountDollar => entries.fold(
      0.0,
      (prev, e) =>
          prev + (double.tryParse(e['amountDollar']?.toString() ?? '0') ?? 0.0));

  double get totalRateDollar => totalWt == 0 ? 0.0 : totalAmountDollar / totalWt;

  // ==================== FOOTER: LESS / ADD / ROUND / GST / BROKERAGE ====================
  // Same calculation as the old desktop Polish Sale Loose screen
  // (checked against: Amount 2000, LESS1 1.50, LESS2 1.75, ADD 1.10, Round 500
  //  -> 30.000 / 34.475 / 22.000, Total 1457.525, $ 0.300 / 0.345 / 0.220 / 5.000 / 14.575):
  //   LESS1       = Amount x LESS1 %
  //   LESS2       = (Amount - LESS1) x LESS2 %
  //   ADD         = Amount x ADD %
  //   Round Amt   = typed (Rs);  Round $ = Round Rs / $ Rate
  //   Total       = Amount - LESS1 - LESS2 + ADD - Round Amt
  //   GST amt     = Total x GST %
  //   Net         = Total + SGST + CGST + IGST
  //   Brokerage   = Total x Brokerage %
  //   Tot Amount  = Total - Brokerage      (before GST)
  //   Final       = Net - Brokerage      (posted to the party ledger)
  // The $ side uses the item $ amounts the same way.

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0.0;

  double get sgstPer => _num(sgstPerController);
  double get cgstPer => _num(cgstPerController);
  double get igstPer => _num(igstPerController);
  double get broPer => _num(broPerController);
  double get _dollarRateValue => double.tryParse(dollarRateController.text.trim()) ?? 0.0;
  double _toDollar(double rs) => _dollarRateValue > 0 ? rs / _dollarRateValue : 0.0;
  double _toRs(double usd) => usd * _dollarRateValue;
  // Fix just unticked: like desktop, the typed amount is kept (and the % box
  // keeps the % shown) until the user edits the % box.
  final Set<TextEditingController> _holdAmt = {};
  // Rs/$ = $: the Fix amounts and Round Amt are typed in $ (Rs = $ x $ Rate, 0 when $ Rate is 0).
  bool get _footerInDollar => _selectedCurrency.value == '\$';
  double _fixRs(TextEditingController c) => _footerInDollar ? _toRs(_num(c)) : _num(c);
  double _fixUsd(TextEditingController c) => _footerInDollar ? _num(c) : _toDollar(_num(c));
  double _perOf(double amt, double base) => base != 0 ? amt / base * 100 : 0.0;
  // Fix ticked: desktop shows Rs amount / item Amount (not x 100), for LESS1, LESS2 and ADD.
  // In $ mode desktop shows a real percent: $ amount / item $ Amount x 100.
  // [baseRs]/[baseUsd]: what the % is taken on (item Amount, or Amount - LESS1 for LESS2).
  double _fixOf(double amtRs, double amtUsd, {double? baseRs, double? baseUsd}) {
    final double bRs = baseRs ?? totalAmountRs;
    final double bUsd = baseUsd ?? totalAmountDollar;
    return _footerInDollar
        ? (bUsd != 0 ? amtUsd / bUsd * 100 : 0.0)
        : (bRs != 0 ? amtRs / bRs : 0.0);
  }

  // LESS1 - on the item amount
  double get less1Rs => _chkLess1.value || _holdAmt.contains(less1AmtController)
      ? _fixRs(less1AmtController)
      : totalAmountRs * _num(less1PerController) / 100;
  double get less1Dollar => _chkLess1.value || _holdAmt.contains(less1AmtController)
      ? _fixUsd(less1AmtController)
      : totalAmountDollar * _num(less1PerController) / 100;
  double get less1Per =>
      _chkLess1.value ? _fixOf(less1Rs, less1Dollar) : _num(less1PerController);

  // LESS2 - on what is left after LESS1
  double get _less2BaseRs => totalAmountRs - less1Rs;
  double get _less2BaseDollar => totalAmountDollar - less1Dollar;
  double get less2Rs => _chkLess2.value || _holdAmt.contains(less2AmtController)
      ? _fixRs(less2AmtController)
      : _less2BaseRs * _num(less2PerController) / 100;
  double get less2Dollar => _chkLess2.value || _holdAmt.contains(less2AmtController)
      ? _fixUsd(less2AmtController)
      : _less2BaseDollar * _num(less2PerController) / 100;
  double get less2Per =>
      _chkLess2.value ? _fixOf(less2Rs, less2Dollar,
          baseRs: _less2BaseRs, baseUsd: _less2BaseDollar) : _num(less2PerController);

  // ADD - on the item amount
  double get addRs => _chkAdd.value || _holdAmt.contains(addAmtController)
      ? _fixRs(addAmtController)
      : totalAmountRs * _num(addPerController) / 100;
  double get addDollar => _chkAdd.value || _holdAmt.contains(addAmtController)
      ? _fixUsd(addAmtController)
      : totalAmountDollar * _num(addPerController) / 100;
  double get addPer =>
      _chkAdd.value ? _fixOf(addRs, addDollar) : _num(addPerController);

  // Round Amt is typed in Rs and taken off
  double get roundRs => _fixRs(roundRsController);
  double get roundDollar => _fixUsd(roundRsController);

  double get saleTotRs => totalAmountRs - less1Rs - less2Rs + addRs - roundRs;
  double get saleTotDollar =>
      totalAmountDollar - less1Dollar - less2Dollar + addDollar - roundDollar;

  double get sgstRs => saleTotRs * sgstPer / 100;
  double get cgstRs => saleTotRs * cgstPer / 100;
  double get igstRs => saleTotRs * igstPer / 100;
  double get sgstDollar => saleTotDollar * sgstPer / 100;
  double get cgstDollar => saleTotDollar * cgstPer / 100;
  double get igstDollar => saleTotDollar * igstPer / 100;

  double get netRs => saleTotRs + sgstRs + cgstRs + igstRs;
  double get netDollar => saleTotDollar + sgstDollar + cgstDollar + igstDollar;

  double get broRs => saleTotRs * broPer / 100;
  double get broDollar => saleTotDollar * broPer / 100;

  // Tot Amount = Total - Brokerage, before GST
  // (desktop: Total 1878, Brokerage 0.5% = 9.390 -> Tot 1868.610; Net 1966.266 -> Final 1956.876)
  double get totRs => saleTotRs - broRs;
  double get totDollar => saleTotDollar - broDollar;

  double get finalRs => netRs - broRs;
  double get finalDollar => netDollar - broDollar;

  /// "Fix" ticked / unticked: keep the same amount on screen by filling the
  /// field that becomes editable from the value shown just before.
  /// [base] is what the % is taken on (Amount, or Amount - LESS1 for LESS2).
  void _togglePer(ValueNotifier<bool> chk, bool value,
      TextEditingController perCtrl, TextEditingController amtCtrl,
      double base, double currentRs, double shownPer) {
    // currentRs / base are in $ when Rs/$ = $.
    final int amtDec = _footerInDollar ? Dec.amountDollar : Dec.amountRs;
    if (value) {
      if (!_holdAmt.remove(amtCtrl)) {
        amtCtrl.text = currentRs == 0 ? '' : currentRs.toStringAsFixed(amtDec);
      }
    } else {
      // Desktop: unticking changes nothing on screen. The % box gets the % that
      // was shown and the amount stays until the % box is edited.
      perCtrl.text = _fixPerText(shownPer);
      _holdAmt.add(amtCtrl);
    }
    chk.value = value;
  }

  void _resetSummary() {
    sgstPerController.text = '0.000';
    cgstPerController.text = '0.000';
    igstPerController.text = '0.000';
    broPerController.clear();
    _chkLess1.value = false;
    _chkLess2.value = false;
    _chkAdd.value = false;
    _holdAmt.clear();
    for (final c in [
      less1PerController, less2PerController, addPerController,
      less1AmtController, less2AmtController, addAmtController,
      roundRsController, remarkController,
    ]) {
      c.clear();
    }
  }

  double _r(double v, int d) => double.parse(v.toStringAsFixed(d));

  /// Values saved into PolishSaleLooseMst.
  Map<String, dynamic> _summaryPayload() => {
        'ChkLess1': _chkLess1.value ? 'Y' : 'N',
        'Less1Per': _r(less1Per, 4),
        'Less1Rs': _r(less1Rs, Dec.amountRs),
        'Less1Usd': _r(less1Dollar, Dec.amountDollar),
        'ChkLess2': _chkLess2.value ? 'Y' : 'N',
        'Less2Per': _r(less2Per, 4),
        'Less2Rs': _r(less2Rs, Dec.amountRs),
        'Less2Usd': _r(less2Dollar, Dec.amountDollar),
        'ChkAdd': _chkAdd.value ? 'Y' : 'N',
        'AddPer': _r(addPer, 4),
        'AddRs': _r(addRs, Dec.amountRs),
        'AddUsd': _r(addDollar, Dec.amountDollar),
        'RoundRs': _r(roundRs, Dec.amountRs),
        'RoundUsd': _r(roundDollar, Dec.amountDollar),
        'SaleTotRs': _r(saleTotRs, Dec.amountRs),
        'SaleTotUsd': _r(saleTotDollar, Dec.amountDollar),
        'SGstPer': _r(sgstPer, 3),
        'CGstPer': _r(cgstPer, 3),
        'IGstPer': _r(igstPer, 3),
        'SGstAmont': _r(sgstRs, Dec.amountRs),
        'CGstAmont': _r(cgstRs, Dec.amountRs),
        'IGstAmont': _r(igstRs, Dec.amountRs),
        'SGstUsdAmont': _r(sgstDollar, Dec.amountDollar),
        'CGstUsdAmont': _r(cgstDollar, Dec.amountDollar),
        'IGstUsdAmont': _r(igstDollar, Dec.amountDollar),
        'NetRsAmount': _r(netRs, Dec.amountRs),
        'NetUsdAmount': _r(netDollar, Dec.amountDollar),
        'BroPer': _r(broPer, 3),
        'BroRsAmount': _r(broRs, Dec.amountRs),
        'BroUSDAmount': _r(broDollar, Dec.amountDollar),
        'TotRsAmt': _r(totRs, Dec.amountRs),
        'TotUsdAmt': _r(totDollar, Dec.amountDollar),
        'FinalRsAmount': _r(finalRs, Dec.amountRs),
        'FinalUsdAmount': _r(finalDollar, Dec.amountDollar),
        'Remark': remarkController.text.trim(),
      };

  // Backwards compatibility aliases
  double get totalAmount => totalAmountRs;
  double get totalRate => totalRateRs;

  /// Bottom toolbar "+ Add" button; focused when the form opens.
  final FocusNode _toolbarAddFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Default focus on the bottom toolbar + Add button when the form opens.
    focusAddButtonOnOpen(this, _toolbarAddFocus);
    wtController.addTextListener(_updateItemAmounts);
    rateRsController.addTextListener(_updateItemRatesFromRs);
    rateDollarController.addTextListener(_updateItemRatesFromDollar);
    dollarRateController.addTextListener(_recalculateRates);
    termsController.addListener(_recalculateDueDate);
    // Editing a % box drops the amount kept from an unticked Fix.
    for (final pair in [
      [less1PerController, less1AmtController],
      [less2PerController, less2AmtController],
      [addPerController, addAmtController],
    ]) {
      String last = pair[0].text;
      pair[0].addListener(() {
        if (pair[0].text != last) {
          last = pair[0].text;
          _holdAmt.remove(pair[1]);
        }
      });
    }

    // Date / Inv Date / Due Date: Enter, Space (calendar) and typing are
    // handled by AppDateField.

    saleDataGridSource.value = List.of(defaultController.polishSaleList);

    _listWorker = ever(defaultController.polishSaleList, (list) {
      if (mounted) {
        saleDataGridSource.value = List.of(list);
        setState(() {});
      }
    });

    _userListWorker = ever(defaultController.userModelList, (_) {
      if (mounted) {
        _initFromManager();
        setState(() {});
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _loadMasterData();
      if (defaultController.polishSaleList.isEmpty) {
        defaultController.getSaleData();
      }
      if (defaultController.saleDetailsList.isEmpty) {
        defaultController.getSaleDetailsData();
      }
      if (defaultController.partyMstList.isEmpty) {
        defaultController.getPartyData();
      }
      if (defaultController.purchaseDataList.isEmpty) {
        defaultController.getPurchaseData();
      }
      if (defaultController.polishPurchaseList.isEmpty) {
        defaultController.getPolishPurchaseData();
      }
      defaultController.ensurePolishPurchaseDetailsLoaded();
      if (defaultController.roughModel.isEmpty) {
        defaultController.getRoughData();
      }
      if (defaultController.qualityModelList.isEmpty) {
        defaultController.getQualityData();
      }
      if (defaultController.shapeModelList.isEmpty) {
        defaultController.getShapeData();
      }
      if (defaultController.colorModelList.isEmpty) {
        defaultController.getColorData();
      }
      if (defaultController.clarityModelList.isEmpty) {
        defaultController.getClarityData();
      }
      if (defaultController.charniModelList.isEmpty) {
        defaultController.getCharniData();
      }
      if (defaultController.userModelList.isEmpty) {
        await defaultController.getUserData();
      }
      _initFromManager();
      _updateBrokerDetails(_selectedTypeBroker.value);
    });
  }

  void _loadMasterData() {
    if (defaultController.purchaseDataList.isEmpty) defaultController.getPurchaseData();
    if (defaultController.roughDetailsModel.isEmpty) defaultController.getPurchaseDetailsData();
    if (defaultController.polishPurchaseList.isEmpty) defaultController.getPolishPurchaseData();
    defaultController.ensurePolishPurchaseDetailsLoaded();
    if (defaultController.roughModel.isEmpty) defaultController.getRoughData();
    if (defaultController.qualityModelList.isEmpty) defaultController.getQualityData();
    if (defaultController.shapeModelList.isEmpty) defaultController.getShapeData();
    if (defaultController.colorModelList.isEmpty) defaultController.getColorData();
    if (defaultController.clarityModelList.isEmpty) defaultController.getClarityData();
    if (defaultController.charniModelList.isEmpty) defaultController.getCharniData();
  }

  @override
  void dispose() {
    _toolbarAddFocus.dispose();
    _listWorker?.dispose();
    _userListWorker?.dispose();

    termsController.removeListener(_recalculateDueDate);
    sgstPerController.dispose();
    cgstPerController.dispose();
    igstPerController.dispose();
    broPerController.dispose();
    _chkLess1.dispose();
    _chkLess2.dispose();
    _chkAdd.dispose();
    less1PerController.dispose();
    less2PerController.dispose();
    addPerController.dispose();
    less1AmtController.dispose();
    less2AmtController.dispose();
    addAmtController.dispose();
    roundRsController.dispose();
    remarkController.dispose();

    idController.dispose();
    dateController.dispose();
    invoiceNoController.dispose();
    invDateController.dispose();
    termsController.dispose();
    dueDateController.dispose();
    brokerMobileController.dispose();
    partyContactController.dispose();
    partyAddressController.dispose();
    partyLocationController.dispose();
    partyMobileController.dispose();
    dollarRateController.dispose();

    invNoItemController.dispose();
    pcsController.dispose();
    wtController.dispose();
    rateRsController.dispose();
    amountRsController.dispose();
    rateDollarController.dispose();
    amountDollarController.dispose();
    penWtController.dispose();
    descripController.dispose();

    fromDateController.dispose();
    toDateController.dispose();

    _idFocus.dispose();
    _dateFocus.dispose();
    _invoiceNoFocus.dispose();
    _invDateFocus.dispose();
    _termsFocus.dispose();
    _dueDateFocus.dispose();
    _fromManagerFocus.dispose();
    _brokerFocus.dispose();
    _partyFocus.dispose();
    _currencyFocus.dispose();
    _dollarRateFocus.dispose();

    _saleTypeFocus.dispose();
    _typeFocus.dispose();
    _itemInvFocus.dispose();
    _qualityFocus.dispose();
    _shapeFocus.dispose();
    _colorFocus.dispose();
    _clarityFocus.dispose();
    _charniFocus.dispose();
    _pcsFocus.dispose();
    _wtFocus.dispose();
    _rateRsFocus.dispose();
    _rateDollarFocus.dispose();
    _penWtFocus.dispose();
    for (final f in [
      _less1ChkFocus, _less1Focus, _less2ChkFocus, _less2Focus, _addChkFocus,
      _addFocus, _roundFocus, _sgstFocus, _cgstFocus, _igstFocus, _broFocus,
      _remarkFocus, _saveFocus,
    ]) {
      f.dispose();
    }
    _searchKeyBoardFocus.dispose();
    super.dispose();
  }

  // ==================== CALCULATION & AUTO-FILL HELPERS ====================

  /// Header $ Rate is 0: Rs <-> $ conversion isn't possible, so the side that
  /// doesn't match the Rs/$ selection is kept at 0.
  bool get _isZeroDollarRate =>
      (double.tryParse(dollarRateController.text) ?? 100.0) <= 0;
  bool get _isDollarCurrency => _selectedCurrency.value == '\$';

  /// The rate typed last: true = Rate ($), false = Rate (Rs). Only the other
  /// one is calculated, so a typed rate always stays as it was typed.
  bool _rateTypedInDollar = false;

  /// $ Rate or Rs / $ changed.
  void _recalculateRates() =>
      _rateTypedInDollar ? _updateItemRatesFromDollar() : _updateItemRatesFromRs();

  /// Amount = Wt x Rate, the same as in the added row.
  void _updateItemAmounts() {
    if (_isConvertingRate) return;
    final double wt = double.tryParse(wtController.text) ?? 0.0;
    final double rateRs = double.tryParse(rateRsController.text) ?? 0.0;
    final double rateD = double.tryParse(rateDollarController.text) ?? 0.0;
    amountRsController.text = (wt * rateRs).toStringAsFixed(Dec.amountRs);
    amountDollarController.text = (wt * rateD).toStringAsFixed(Dec.amountDollar);
  }

  void _updateItemRatesFromRs() {
    if (_isConvertingRate) return;
    // $ Rate 0 with $ selected: Rate ($) drives the row, Rs stays 0.
    if (_isZeroDollarRate && _isDollarCurrency) {
      _updateItemRatesFromDollar();
      return;
    }
    _rateTypedInDollar = false;
    _isConvertingRate = true;
    try {
      final double rateRs = double.tryParse(rateRsController.text) ?? 0.0;
      final double dollarRate = double.tryParse(dollarRateController.text) ?? 100.0;
      // $ Rate 0 with Rs selected: Rate ($) and Amount ($) stay 0.
      final double rateD = dollarRate > 0 ? rateRs / dollarRate : 0.0;
      rateDollarController.text = rateD.toStringAsFixed(Dec.rateDollar);
    } finally {
      _isConvertingRate = false;
    }
    _updateItemAmounts();
  }

  void _updateItemRatesFromDollar() {
    if (_isConvertingRate) return;
    // $ Rate 0 with Rs selected: Rate (Rs) drives the row, $ stays 0.
    if (_isZeroDollarRate && !_isDollarCurrency) {
      _updateItemRatesFromRs();
      return;
    }
    _rateTypedInDollar = true;
    _isConvertingRate = true;
    try {
      final double rateD = double.tryParse(rateDollarController.text) ?? 0.0;
      final double dollarRate = double.tryParse(dollarRateController.text) ?? 100.0;
      rateRsController.text = (rateD * dollarRate).toStringAsFixed(Dec.rateRs);
    } finally {
      _isConvertingRate = false;
    }
    _updateItemAmounts();
  }

  /// Which rate of a loaded row was typed: the one the other follows from.
  void _detectTypedRate() {
    final double rateRs = double.tryParse(rateRsController.text) ?? 0.0;
    final double rateD = double.tryParse(rateDollarController.text) ?? 0.0;
    final double dollarRate = double.tryParse(dollarRateController.text) ?? 100.0;
    if (dollarRate > 0 && Dec.roundRateDollar(rateRs / dollarRate) == rateD) {
      _rateTypedInDollar = false;
    } else if (dollarRate > 0 && Dec.roundRateRs(rateD * dollarRate) == rateRs) {
      _rateTypedInDollar = true;
    } else {
      _rateTypedInDollar = _isDollarCurrency;
    }
  }

  void _updatePartyDetails(String? partyCode) {
    if (partyCode == null || partyCode.isEmpty) {
      partyContactController.clear();
      partyAddressController.clear();
      partyLocationController.clear();
      partyMobileController.clear();
      return;
    }
    final int? code = int.tryParse(partyCode);
    final party = defaultController.partyMstList.firstWhereOrNull(
      (p) => p.partyCode == code || p.partyMstID == code,
    );
    if (party != null) {
      partyContactController.text = party.contactPerson ?? '';
      partyAddressController.text = party.address ?? '';
      partyLocationController.text = party.city ?? party.location ?? '';
      partyMobileController.text = party.mobileno ?? party.phNo ?? '';
    } else {
      partyContactController.clear();
      partyAddressController.clear();
      partyLocationController.clear();
      partyMobileController.clear();
    }
  }

  void _updateBrokerDetails(String? brokerCode) {
    if (brokerCode == null || brokerCode.isEmpty) {
      brokerMobileController.clear();
      return;
    }
    final int? code = int.tryParse(brokerCode);
    final broker = defaultController.partyMstList.firstWhereOrNull(
      (p) => p.partyCode == code || p.partyMstID == code,
    );
    if (broker != null) {
      brokerMobileController.text = broker.mobileno ?? broker.phNo ?? '';
    } else {
      brokerMobileController.clear();
    }
  }

  /// Shows the next Invoice No (CompanyMst InvoicePrefix + running no + InvoiceSuffix).
  /// The server assigns the final number on save, so if another user saves
  /// first the saved sale gets the following number.
  Future<void> _loadNextInvoiceNo() async {
    final String? next = await defaultController.getNextSaleInvoiceNo();
    if (!mounted || _isFromEdit || !_isEnabled) return;
    setState(() {
      invoiceNoController.text = next ?? '';
    });
    if (next == null) {
      infoDialog(
          messageText:
              'Could not get the next Invoice No. It will be generated when you save.');
    }
  }

  void _recalculateDueDate() {
    final invDate = selectedInvDate ?? selectedDate ?? DateTime.now();
    final terms = int.tryParse(termsController.text.trim()) ?? 0;
    final due = invDate.add(Duration(days: terms));
    dueDate = DateFormat('yyyy-MM-dd').format(due);
    dueDateController.text = DateFormat('dd-MM-yyyy').format(due);
  }

  // ==================== WORKFLOW & CRUD METHODS ====================

  void _enableFields({bool? needFocus}) {
    if (!_rights.canAdd) {
      infoDialog(messageText: 'You do not have permission to add a new entry here.');
      return;
    }
    if (_isFromEdit) {
      // A bill is open: start empty, not with its party, items and $ Rate
      _handleCancel();
      _selectedCurrency.value = 'RS';
    }
    setState(() {
      _isEnabled = true;
      _isFromEdit = false;
      selectedPolishSaleMstID.value = 0;
      idController.text = '0';
      selectedDate = DateTime.now();
      dateController.text = DateFormat('dd-MM-yyyy').format(selectedDate!);
      selectedInvDate = DateTime.now();
      invDateController.text = DateFormat('dd-MM-yyyy').format(selectedInvDate!);
      termsController.text = '0';
      _recalculateDueDate();
      _initFromManager();
      invoiceNoController.clear();
    });
    // _loadNextInvoiceNo();

    if (needFocus == null || needFocus) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _dateFocus.requestFocus();
      });
    }
  }

  void _onDueDateChanged(DateTime? picked) {
    if (picked == null) return;
    setState(() {
      dueDate = DateFormat('yyyy-MM-dd').format(picked);
      final base = selectedInvDate ?? selectedDate ?? DateTime.now();
      final diff = picked.difference(base).inDays;
      termsController.text = diff >= 0 ? diff.toString() : '0';
    });
  }

  void _goAfterDueDate() {
    if (_isFromManagerEnabled) {
      _fromManagerFocus.requestFocus();
    } else {
      _partyFocus.requestFocus();
    }
  }

  // Pen Wt (POLISH) = polish stock the selected From Manager still has for the
  // selected Shape / Color / Clarity / Charni (empty = any), after purchases,
  // transfers in / out, sales and memos - same rule as the transfer screens
  // and the server check. Items already in this list are taken off.
  // Memo Sale row being edited: Pen Wt = the whole stock. Its own Memo Receive
  // Sale Wt (_memoRowWt) can always be billed; more than that only up to the
  // stock left after the other items (_memoRowFreeWt).
  int _polishPenWtRequest = 0;
  double? _memoRowWt, _memoRowFreeWt;
  Future<void> _updatePolishPendingWeight(String clarityVal) async {
    _memoRowWt = null;
    if (_selectedItemType.value != 'POLISH/REJECTION') return;
    if (clarityVal.trim().isEmpty) {
      ++_polishPenWtRequest;
      penWtController.clear();
      return;
    }
    final int request = ++_polishPenWtRequest;
    double? memoRowWt, memoRowFreeWt;
    final double? left = await defaultController.polishStockLeft(
      managerId: _selectedFromManagerId.value,
      shapeCode: _resolveShapeCode(_selectedShape.value),
      colorCode: _resolveColorCode(_selectedColor.value),
      clarityCode: _resolveClarityCode(clarityVal),
      charniCode: _resolveCharniCode(_selectedCharni.value),
      entries: entries,
      editingIndex: _editingEntryIndex,
      excludeSaleId: _isFromEdit ? int.tryParse(idController.text.trim()) : null,
      onMemoSaleRow: (wt, freeWt) {
        memoRowWt = wt;
        memoRowFreeWt = freeWt;
      },
    );
    if (!mounted || request != _polishPenWtRequest) return;
    _memoRowWt = memoRowWt;
    _memoRowFreeWt = memoRowFreeWt;
    if (left == null) {
      penWtController.clear(); // not loaded - the server still checks on save
    } else {
      penWtController.text = _penWtText(left);
    }
  }

  /// Weight entered is more than Pen Wt? Both compared at the company's
  /// Weight decimals, so a value shown as equal is accepted.
  bool _overPenWt(double wt, double penWt) =>
      Dec.roundWeight(wt) > Dec.roundWeight(penWt);

  /// Message when the Wt entered is more than the stock it can take, null when
  /// the Wt is fine.
  String? _wtLimitMessage(double wt) {
    final double? memoWt = _memoRowWt, memoFree = _memoRowFreeWt;
    if (memoWt != null && memoFree != null) {
      if (!_overPenWt(wt, memoWt) || !_overPenWt(wt, memoFree)) return null;
      return 'Weight (${wt.toStringAsFixed(Dec.weight)}) cannot be greater than the '
          'stock left after the other items of this bill (${_penWtText(memoFree)})';
    }
    final double? limit = double.tryParse(penWtController.text.trim());
    if (limit == null || !_overPenWt(wt, limit)) return null;
    return 'Weight (${wt.toStringAsFixed(Dec.weight)}) cannot be greater than '
        'Pending Weight (${limit.toStringAsFixed(Dec.weight)})';
  }

  /// Stock left shown at the company's Weight decimals, rounded DOWN so the
  /// weight shown can always be saved (rounding up could show more than the
  /// server allows, e.g. 1.23456 -> 1.235 with 3 decimals).
  String _penWtText(double left) {
    final int d = Dec.weight;
    final double f = math.pow(10, d).toDouble();
    return ((left * f + 1e-6).floorToDouble() / f).toStringAsFixed(d);
  }

  // ==================== MEMO SALE ====================

  /// Memo Sale row = billed from a Memo Receive item (Sale Wt).
  bool _isMemoRow(Map? e) =>
      e != null && (int.tryParse(e['memoRecDetId']?.toString() ?? '') ?? 0) > 0;

  String _codeText(dynamic v) {
    final int? c = int.tryParse(v?.toString() ?? '');
    return (c == null || c == 0) ? '' : c.toString();
  }

  /// Sale Type "Memo Sale": opens a popup with the Sale Wt of Memo Receive for
  /// the selected Party + Broker (not billed in any other Polish Sale). Ticked
  /// rows go into the grid; rows already in the grid come ticked, and
  /// unticking one takes it out of the grid. Choose Memo Sale again to change
  /// the selection (also for a saved sale opened in Edit). Grid rows can be
  /// edited or deleted like any other row. Once saved they never load again
  /// in another Polish Sale.
  Future<void> _loadMemoSaleRows() async {
    if (!_isEnabled || _loadingMemoSale) return;
    if (_selectedTypeParty.value.isEmpty) {
      _selectedSaleType.value = 'MANUAL';
      infoDialog(messageText: 'Please select a Party first for Memo Sale.');
      _partyFocus.requestFocus();
      return;
    }
    _loadingMemoSale = true;
    final rows = await defaultController.getMemoSalePending(
      partyCode: _selectedTypeParty.value,
      brokerCode: _selectedTypeBroker.value,
      managerId: _selectedFromManagerId.value,
      excludeSaleId: _isFromEdit ? selectedPolishSaleMstID.value : null,
    );
    _loadingMemoSale = false;
    if (!mounted) return;
    // New rows typed after this are Manual again
    _selectedSaleType.value = 'MANUAL';
    if (rows == null) {
      infoDialog(messageText: 'Could not load Memo Sale. Please try again.');
      return;
    }

    int idOf(dynamic v) => int.tryParse(v?.toString() ?? '') ?? 0;
    final available = rows.where((r) => idOf(r['MemoRecDetID']) > 0).toList();
    if (available.isEmpty) {
      infoDialog(messageText: 'No pending Memo Sale for this Party / Broker.');
      focusAfterDialog(_saleTypeFocus);
      return;
    }
    final Set<int> availableIds = {for (final r in available) idOf(r['MemoRecDetID'])};
    final Set<int> gridIds = {
      for (final e in entries)
        if (_isMemoRow(e)) idOf(e['memoRecDetId']),
    };
    final Set<int>? picked = await _showMemoSalePicker(
        available, gridIds.intersection(availableIds));
    if (!mounted) return;
    if (picked == null) {
      _saleTypeFocus.requestFocus(); // Cancel: grid stays as it was
      return;
    }
    // Rows unticked in the popup are taken out of the grid
    final bool removesEditingRow = _editingEntryIndex != null &&
        _editingEntryIndex! < entries.length &&
        _isMemoRow(entries[_editingEntryIndex!]);
    setState(() {
      if (removesEditingRow) _clearEntryInputs();
      final Map? editing = _editingEntryIndex != null ? entries[_editingEntryIndex!] : null;
      entries.removeWhere((e) =>
          _isMemoRow(e) &&
          availableIds.contains(idOf(e['memoRecDetId'])) &&
          !picked.contains(idOf(e['memoRecDetId'])));
      if (editing != null) {
        final int at = entries.indexOf(editing as Map<String, dynamic>);
        if (at < 0) {
          _clearEntryInputs();
        } else {
          _editingEntryIndex = at;
        }
      }
    });

    final Set<int> inGrid = {
      for (final e in entries)
        if (_isMemoRow(e)) int.parse(e['memoRecDetId'].toString()),
    };
    double toD(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;
    int toI(dynamic v) => int.tryParse(v?.toString() ?? '') ?? 0;
    final List<Map<String, dynamic>> newRows = [];
    for (final r in rows) {
      final int memoRecDetId = toI(r['MemoRecDetID']);
      if (memoRecDetId <= 0 || inGrid.contains(memoRecDetId) ||
          !picked.contains(memoRecDetId)) {
        continue;
      }
      final String type = (r['Type']?.toString().trim().isNotEmpty ?? false)
          ? r['Type'].toString().trim()
          : 'ROUGH';
      final double wt = toD(r['SaleCarats']);
      final double rateRs = toD(r['RateRs']);
      final double rateD = toD(r['RateD']);
      final int pcs = math.max(0, toI(r['Pcs']) - toI(r['RecPcs']));
      final int? roughTypeCode = int.tryParse(r['RoughTypeCode']?.toString() ?? '');
      newRows.add({
        'saleType': 'MEMO',
        'memoRecDetId': memoRecDetId,
        'memoNo': r['MemoNo']?.toString() ?? '',
        'type': type,
        'invNo': r['InvNo']?.toString() ?? '',
        'roughPurMstID': int.tryParse(r['RoughPurMstID']?.toString() ?? ''),
        'quality': _codeText(r['QualityCode']),
        'qualityCode': toI(r['QualityCode']),
        'shape': _codeText(r['ShapeCode']),
        'shapeCode': toI(r['ShapeCode']),
        'color': _codeText(r['ColorCode']),
        'colorCode': toI(r['ColorCode']),
        'clarity': _codeText(r['ClarityCode']),
        'clarityCode': toI(r['ClarityCode']),
        'charni': _codeText(r['CharniCode']),
        'charniCode': toI(r['CharniCode']),
        'pcs': pcs.toString(),
        'wt': wt.toStringAsFixed(Dec.weight),
        'rateRs': rateRs.toStringAsFixed(Dec.rateRs),
        'amountRs': (wt * rateRs).toStringAsFixed(Dec.amountRs),
        'rateDollar': rateD.toStringAsFixed(Dec.rateDollar),
        'amountDollar': (wt * rateD).toStringAsFixed(Dec.amountDollar),
        'penWt': '',
        'description': '',
        if (type == 'ROUGH' && roughTypeCode != null) 'roughTypeCode': roughTypeCode,
        'rough': type == 'ROUGH' ? (roughTypeCode?.toString() ?? type) : type,
        'rate': rateRs.toStringAsFixed(Dec.rateRs),
        'amount': (wt * rateRs).toStringAsFixed(Dec.amountRs),
      });
    }

    if (newRows.isNotEmpty) {
      setState(() => entries.addAll(newRows));
    }
    _saleTypeFocus.requestFocus();
  }

  /// Memo Sale popup: one row per pending Memo Receive Sale Wt, with a tick
  /// box and Select All. Returns the ticked Memo Receive item ids, or null on
  /// Cancel.
  Future<Set<int>?> _showMemoSalePicker(
      List<Map<String, dynamic>> rows, Set<int> initiallyTicked) {
    int idOf(dynamic v) => int.tryParse(v?.toString() ?? '') ?? 0;
    double toD(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;
    String nameOr(String code, String Function(String) name) =>
        code.isEmpty ? '-' : name(code);
    String dateText(dynamic v) {
      final String d = v?.toString() ?? '';
      if (d.isEmpty) return '-';
      try {
        return formatDate(d);
      } catch (_) {
        return d;
      }
    }

    final Set<int> ticked = {...initiallyTicked};
    Widget cell(String text, {TextAlign align = TextAlign.left, bool bold = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Text(text,
              textAlign: align,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                  color: AppColors.textPrimary)),
        );

    return showDialog<Set<int>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final bool? allValue = ticked.isEmpty
              ? false
              : (ticked.length == rows.length ? true : null);
          double tickedWt = 0;
          for (final r in rows) {
            if (ticked.contains(idOf(r['MemoRecDetID']))) tickedWt += toD(r['SaleCarats']);
          }
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.playlist_add_check_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Memo Sale - select rows',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
                Text(
                  '${ticked.length} of ${rows.length} selected  |  Wt: ${tickedWt.toStringAsFixed(Dec.weight)}',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
            content: SizedBox(
              width: 980,
              height: 440,
              child: SingleChildScrollView(
                child: Table(
                  border: TableBorder.all(color: AppColors.border, width: 1),
                  columnWidths: const {
                    0: FixedColumnWidth(44), // tick
                    1: FlexColumnWidth(1.4), // Memo No
                    2: FlexColumnWidth(1.3), // Date
                    3: FlexColumnWidth(1.8), // Type
                    4: FlexColumnWidth(1.1), // Clarity
                    5: FlexColumnWidth(1.2), // Charni
                    6: FlexColumnWidth(1.1), // Color
                    7: FlexColumnWidth(1.1), // Shape
                    8: FixedColumnWidth(50), // Pcs
                    9: FlexColumnWidth(1.2), // Sale Wt
                    10: FlexColumnWidth(1.2), // Rate Rs
                    11: FlexColumnWidth(1.2), // Rate $
                  },
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                      children: [
                        Tooltip(
                          message: 'Select All',
                          child: Checkbox(
                            tristate: true,
                            value: allValue,
                            visualDensity: VisualDensity.compact,
                            onChanged: (_) => setDialog(() {
                              if (allValue == true) {
                                ticked.clear();
                              } else {
                                ticked.addAll(rows.map((r) => idOf(r['MemoRecDetID'])));
                              }
                            }),
                          ),
                        ),
                        cell('Memo No', bold: true),
                        cell('Date', bold: true),
                        cell('Type', bold: true),
                        cell('Clarity', bold: true),
                        cell('Charni', bold: true),
                        cell('Color', bold: true),
                        cell('Shape', bold: true),
                        cell('Pcs', bold: true, align: TextAlign.right),
                        cell('Sale Wt', bold: true, align: TextAlign.right),
                        cell('Rate Rs', bold: true, align: TextAlign.right),
                        cell('Rate \$', bold: true, align: TextAlign.right),
                      ],
                    ),
                    for (final r in rows)
                      TableRow(
                        decoration: BoxDecoration(
                          color: ticked.contains(idOf(r['MemoRecDetID']))
                              ? AppColors.primary.withValues(alpha: 0.08)
                              : AppColors.surface,
                        ),
                        children: [
                          Checkbox(
                            value: ticked.contains(idOf(r['MemoRecDetID'])),
                            visualDensity: VisualDensity.compact,
                            onChanged: (v) => setDialog(() {
                              final int id = idOf(r['MemoRecDetID']);
                              if (v == true) {
                                ticked.add(id);
                              } else {
                                ticked.remove(id);
                              }
                            }),
                          ),
                          cell(r['MemoNo']?.toString().isNotEmpty == true
                              ? r['MemoNo'].toString()
                              : '-'),
                          cell(dateText(r['MemoRecDate'])),
                          cell(r['Type']?.toString() ?? '-'),
                          cell(nameOr(_codeText(r['ClarityCode']), (c) => getClarityName(c))),
                          cell(nameOr(_codeText(r['CharniCode']), (c) => getCharniName(c))),
                          cell(nameOr(_codeText(r['ColorCode']), (c) => getColorName(c))),
                          cell(nameOr(_codeText(r['ShapeCode']), (c) => getShapeName(c))),
                          cell(math.max(0, idOf(r['Pcs']) - idOf(r['RecPcs'])).toString(),
                              align: TextAlign.right),
                          cell(toD(r['SaleCarats']).toStringAsFixed(Dec.weight),
                              align: TextAlign.right),
                          cell(toD(r['RateRs']).toStringAsFixed(Dec.rateRs),
                              align: TextAlign.right),
                          cell(toD(r['RateD']).toStringAsFixed(Dec.rateDollar),
                              align: TextAlign.right),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                autofocus: true,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('OK'),
                onPressed: () => Navigator.of(ctx).pop(Set<int>.from(ticked)),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Party / Broker changed: Memo Sale rows of the old Party / Broker are taken
  /// out of the grid (load Memo Sale again for the new one).
  void _dropMemoRowsOnPartyChange() {
    if (!entries.any(_isMemoRow)) return;
    setState(() {
      _clearEntryInputs();
      entries.removeWhere(_isMemoRow);
    });
    infoDialog(
      messageText:
          'Party / Broker changed, so the Memo Sale rows were removed. Select Sale Type "Memo Sale" to load them for the new Party / Broker.',
    );
  }

  void _addOrUpdateEntry() {
    if (_selectedItemType.value.isEmpty) {
      infoDialog(messageText: 'Please select a Type (ROUGH or POLISH/REJECTION)');
      _typeFocus.requestFocus();
      return;
    }
    final bool isRough = _selectedItemType.value == 'ROUGH';
    final bool isPolish = _selectedItemType.value == 'POLISH/REJECTION';

    if (isPolish && _selectedClarity.value.trim().isEmpty) {
      infoDialog(messageText: 'Please select Clarity for POLISH/REJECTION');
      _clarityFocus.requestFocus();
      return;
    }

    // ROUGH must come from a purchase invoice - without it the item is not
    // linked to stock and nothing stops selling more than was bought.
    // (An old saved row that never had an invoice may be edited as it is.)
    if (isRough) {
      final String inv = _selectedItemInvNo.value.trim().isNotEmpty
          ? _selectedItemInvNo.value.trim()
          : invNoItemController.text.trim();
      final Map? editing = (_editingEntryIndex != null &&
              _editingEntryIndex! >= 0 &&
              _editingEntryIndex! < entries.length)
          ? entries[_editingEntryIndex!]
          : null;
      final bool oldRowWithoutInvoice = inv.isEmpty &&
          editing != null &&
          (editing['id']?.toString() ?? '').isNotEmpty &&
          (editing['invNo']?.toString().trim() ?? '').isEmpty;
      if (!oldRowWithoutInvoice) {
        if (inv.isEmpty) {
          infoDialog(messageText: 'Please select Invoice for ROUGH item');
          _itemInvFocus.requestFocus();
          return;
        }
        if (defaultController.purchaseDataList
                .firstWhereOrNull((p) => p.invoiceNo?.trim() == inv) ==
            null) {
          infoDialog(messageText: 'Invoice $inv not found in purchases');
          _itemInvFocus.requestFocus();
          return;
        }
      }
    }

    final double wt = double.tryParse(wtController.text) ?? 0.0;
    if (wt <= 0) {
      infoDialog(messageText: 'Please enter valid Weight');
      _wtFocus.requestFocus();
      return;
    }

    final String? wtLimitMessage = _wtLimitMessage(wt);
    if (wtLimitMessage != null) {
      infoDialog(messageText: wtLimitMessage);
      _wtFocus.requestFocus();
      return;
    }

    // $ Rate 0: only the selected currency's rate is used, the other side is 0.
    final bool zeroDollarRate = _isZeroDollarRate;
    final bool dollarOnly = zeroDollarRate && _isDollarCurrency;
    final bool rsOnly = zeroDollarRate && !_isDollarCurrency;
    final double rateRs =
        dollarOnly ? 0.0 : (double.tryParse(rateRsController.text) ?? 0.0);
    final double rateD =
        rsOnly ? 0.0 : (double.tryParse(rateDollarController.text) ?? 0.0);
    if (dollarOnly ? rateD <= 0 : rateRs <= 0) {
      infoDialog(
        messageText: dollarOnly
            ? 'Please enter valid Rate (\$)'
            : 'Please enter valid Rate (Rs)',
      );
      (dollarOnly ? _rateDollarFocus : _rateRsFocus).requestFocus();
      return;
    }

    // Memo Sale row being edited: keeps its Memo Receive link
    final Map? editingRow = (_editingEntryIndex != null &&
            _editingEntryIndex! >= 0 &&
            _editingEntryIndex! < entries.length)
        ? entries[_editingEntryIndex!]
        : null;
    final bool isMemoRow = _isMemoRow(editingRow);

    final double amtRs = wt * rateRs;
    final double amtD = wt * rateD;

    final String selectedInv = _selectedItemInvNo.value.trim().isNotEmpty
        ? _selectedItemInvNo.value.trim()
        : invNoItemController.text.trim();

    final matchingPurchase = defaultController.purchaseDataList.firstWhereOrNull(
      (p) => p.invoiceNo?.trim() == selectedInv,
    );

    // Rough Type of the item being edited (old-style sales stored it directly)
    final dynamic editingRoughTypeCode = (_editingEntryIndex != null &&
            _editingEntryIndex! >= 0 &&
            _editingEntryIndex! < entries.length)
        ? entries[_editingEntryIndex!]['roughTypeCode']
        : null;

    final entryData = {
      if (selectedItemDetId.value.isNotEmpty) 'id': selectedItemDetId.value,
      'saleType': isMemoRow ? 'MEMO' : 'MANUAL',
      if (isMemoRow) 'memoRecDetId': editingRow!['memoRecDetId'],
      if (isMemoRow && editingRow!['memoNo'] != null) 'memoNo': editingRow!['memoNo'],
      if (isRough && editingRoughTypeCode != null) 'roughTypeCode': editingRoughTypeCode,
      'type': _selectedItemType.value,
      'invNo': isRough ? selectedInv : '',
      'roughPurMstID': isRough ? matchingPurchase?.roughPurMstID : null,
      'quality': isRough ? _selectedQuality.value.trim() : '',
      'qualityCode': isRough ? _resolveQualityCode(_selectedQuality.value) : null,
      'shape': isPolish ? _selectedShape.value.trim() : '',
      'shapeCode': isPolish ? _resolveShapeCode(_selectedShape.value) : null,
      'color': isPolish ? _selectedColor.value.trim() : '',
      'colorCode': isPolish ? _resolveColorCode(_selectedColor.value) : null,
      'clarity': isPolish ? _selectedClarity.value.trim() : '',
      'clarityCode': isPolish ? _resolveClarityCode(_selectedClarity.value) : null,
      'charni': _selectedCharni.value.trim(),
      'charniCode': _resolveCharniCode(_selectedCharni.value),
      'pcs': pcsController.text.trim().isEmpty ? '1' : pcsController.text.trim(),
      'wt': wt.toStringAsFixed(Dec.weight),
      'rateRs': rateRs.toStringAsFixed(Dec.rateRs),
      'amountRs': amtRs.toStringAsFixed(Dec.amountRs),
      'rateDollar': rateD.toStringAsFixed(Dec.rateDollar),
      'amountDollar': amtD.toStringAsFixed(Dec.amountDollar),
      'penWt': penWtController.text.trim(),
      'description': descripController.text.trim(),
      // Backwards-compatible aliases:
      'rough': _selectedItemType.value,
      'rate': rateRs.toStringAsFixed(Dec.rateRs),
      'amount': amtRs.toStringAsFixed(Dec.amountRs),
    };

    final bool isNewRow = !(_editingEntryIndex != null &&
        _editingEntryIndex! >= 0 &&
        _editingEntryIndex! < entries.length);

    setState(() {
      if (!isNewRow) {
        entries[_editingEntryIndex!] = entryData;
      } else {
        entries.add(entryData);
      }

      _clearEntryInputs();
    });

    if (!isNewRow) {
      focusAfterDialog(_saleTypeFocus);
      return;
    }
    _askAddMoreEntry();
  }

  /// After a new row is added: "Add More Entry?" - Yes goes back to Type for
  /// the next row, No moves on to the footer (LESS1), or Save.
  Future<void> _askAddMoreEntry() async {
    final bool addMore = await showAddMoreEntryDialog();
    if (!mounted) return;
    if (addMore) {
      focusAfterDialog(_saleTypeFocus);
    } else {
      focusAfterDialog(_less1ChkFocus,
          fallbacks: [_less1Focus, _less2Focus, _broFocus, _saveFocus]);
    }
  }

  void _clearEntryInputs() {
    _editingEntryIndex = null;
    selectedItemDetId.value = '';
    _selectedSaleType.value = 'MANUAL';
    _selectedItemType.value = 'POLISH/REJECTION';
    invNoItemController.clear();
    _selectedItemInvNo.value = '';
    _selectedQuality.value = '';
    _selectedShape.value = '';
    _selectedColor.value = '';
    _selectedClarity.value = '';
    _selectedCharni.value = '';
    pcsController.text = '0';
    wtController.clear();
    rateRsController.clear();
    amountRsController.text = Dec.zero(Dec.amountRs);
    rateDollarController.text = Dec.zero(Dec.rateDollar);
    amountDollarController.text = Dec.zero(Dec.amountDollar);
    _rateTypedInDollar = false;
    ++_polishPenWtRequest; // a Pen Wt still loading is for the old row
    _memoRowWt = null;
    penWtController.clear();
    descripController.clear();
  }

  void _deleteEntry(int index) {
    if (!_isEnabled) return;
    if (index < 0 || index >= entries.length) return;
    if (_isFromEdit && entries.length == 1) {
      infoDialog(messageText: 'Cannot delete the only remaining sale item.');
      return;
    }
    // Only removed from the list here. When editing, the item is deleted in the
    // database when the sale is saved (together with the rest of the sale), so
    // Cancel keeps it.
    setState(() {
      if (_editingEntryIndex == index) {
        _clearEntryInputs();
      } else if (_editingEntryIndex != null && _editingEntryIndex! > index) {
        _editingEntryIndex = _editingEntryIndex! - 1;
      }
      entries.removeAt(index);
    });
  }


  // Pen Wt = stock the selected From Manager still has in this invoice
  // (+ rough type of the selected quality / charni) - same as the server check.
  int _penWtRequest = 0;
  Future<void> _refreshRoughPenWt() async {
    if (_selectedItemType.value == 'POLISH/REJECTION') {
      return _updatePolishPendingWeight(_selectedClarity.value);
    }
    if (_selectedItemType.value != 'ROUGH') return;
    final String inv = _selectedItemInvNo.value.trim().isNotEmpty
        ? _selectedItemInvNo.value.trim()
        : invNoItemController.text.trim();
    if (inv.isEmpty) {
      penWtController.clear();
      return;
    }
    final int request = ++_penWtRequest;
    final double? left = await defaultController.roughStockLeft(
      managerId: _selectedFromManagerId.value,
      invoiceNo: inv,
      qualityCode: _resolveQualityCode(_selectedQuality.value),
      charniCode: _resolveCharniCode(_selectedCharni.value),
      entries: entries,
      editingIndex: _editingEntryIndex,
      excludeSaleId: _isFromEdit ? int.tryParse(idController.text.trim()) : null,
    );
    if (!mounted || request != _penWtRequest) return;
    if (left == null) {
      penWtController.clear(); // not loaded - the server still checks on save
    } else {
      penWtController.text = _penWtText(left);
    }
  }

  void _editEntry(int index) {
    if (!_isEnabled) return;
    if (index < 0 || index >= entries.length) return;
    final entry = entries[index];
    setState(() {
      _editingEntryIndex = index;
      _selectedSaleType.value = _isMemoRow(entry) ? 'MEMO' : 'MANUAL';
      if (_isFromEdit) {
        selectedItemDetId.value = entry['id']?.toString() ?? '';
      }
      _selectedItemType.value = entry['type']?.toString() ?? 'ROUGH';
      final inv = entry['invNo']?.toString() ?? '';
      invNoItemController.text = inv;
      _selectedItemInvNo.value = inv;
      _selectedQuality.value = entry['quality']?.toString() ?? entry['qualityCode']?.toString() ?? '';
      _selectedShape.value = entry['shape']?.toString() ?? entry['shapeCode']?.toString() ?? '';
      _selectedColor.value = entry['color']?.toString() ?? entry['colorCode']?.toString() ?? '';
      // Clarity / Charni dropdowns are matched by name; Memo Sale rows and
      // reopened sales keep the code, so turn a code into its name here.
      _selectedClarity.value = _clarityDropdownValue(
          entry['clarity']?.toString() ?? entry['clarityCode']?.toString() ?? '');
      _selectedCharni.value = _charniDropdownValue(
          entry['charni']?.toString() ?? entry['charniCode']?.toString() ?? '');
      // Load the row's own Wt / Rs / $ values as they are. The Rs <-> $
      // listeners are paused, otherwise filling Rate ($) recalculates Rate Rs
      // (and with header $ Rate 0, Rate ($) becomes 0).
      _isConvertingRate = true;
      try {
        pcsController.text = entry['pcs']?.toString() ?? '1';
        wtController.text = entry['wt']?.toString() ?? '';
        rateRsController.text = entry['rateRs']?.toString() ?? entry['rate']?.toString() ?? '';
        amountRsController.text = entry['amountRs']?.toString() ?? entry['amount']?.toString() ?? '';
        rateDollarController.text = entry['rateDollar']?.toString() ?? '';
        amountDollarController.text = entry['amountDollar']?.toString() ?? '';
        _detectTypedRate();
      } finally {
        _isConvertingRate = false;
      }
      penWtController.text = entry['penWt']?.toString() ?? '';
      descripController.text = entry['description']?.toString() ?? '';
    });
    _refreshRoughPenWt();
    _typeFocus.requestFocus();
  }

  Future<void> _handleSave() async {
    if (!_rights.canSave(_isFromEdit)) {
      infoDialog(messageText: 'You do not have permission to save this entry.');
      return;
    }
    if (!_isEnabled) return;

    if (_selectedTypeParty.value.isEmpty) {
      infoDialog(messageText: 'Please select a Party.');
      _partyFocus.requestFocus();
      return;
    }

    if (entries.isEmpty) {
      infoDialog(messageText: 'Please add at least one item.');
      _saleTypeFocus.requestFocus();
      return;
    }

    final double dollarRate = double.tryParse(dollarRateController.text.trim()) ?? 100.0;
    final int? fromUserId = _selectedFromManagerId.value;
    final int dueDays = int.tryParse(termsController.text.trim()) ?? 0;

    bool ok = false;
    int savedId = 0;
    String savedInvoiceNo = invoiceNoController.text.trim();

    if (_isFromEdit) {
      savedId = selectedPolishSaleMstID.value;
      ok = await defaultController.updatePolishSaleData(
        id: savedId,
        invoiceNo: savedInvoiceNo,
        partyCode: _selectedTypeParty.value,
        invoiceDate: selectedDate ?? DateTime.now(),
        invDate: selectedInvDate ?? selectedDate,
        brokerCode: _selectedTypeBroker.value,
        dueDays: dueDays,
        dueDate: dueDate,
        rdType: _selectedCurrency.value,
        dollarRate: dollarRate,
        fromUserId: fromUserId,
        entries: entries,
        totalAmt: totalAmountRs,
        totalAmtDollar: totalAmountDollar,
        totalWt: totalWt,
        totalRate: totalRateRs,
        totalRateDollar: totalRateDollar,
        totalPcs: totalPacket,
        summary: _summaryPayload(),
      );
    } else {
      final saved = await defaultController.addPolishSaleData(
        partyCode: _selectedTypeParty.value,
        invoiceDate: selectedDate ?? DateTime.now(),
        invDate: selectedInvDate ?? selectedDate,
        brokerCode: _selectedTypeBroker.value,
        dueDays: dueDays,
        dueDate: dueDate,
        rdType: _selectedCurrency.value,
        dollarRate: dollarRate,
        fromUserId: fromUserId,
        entries: entries,
        totalAmt: totalAmountRs,
        totalAmtDollar: totalAmountDollar,
        totalWt: totalWt,
        totalRate: totalRateRs,
        totalRateDollar: totalRateDollar,
        totalPcs: totalPacket,
        summary: _summaryPayload(),
        invoiceNumber:savedInvoiceNo,
      );
      ok = saved != null;
      if (saved != null) {
        savedId = saved['id'] as int? ?? 0;
        savedInvoiceNo = saved['invoiceNo']?.toString() ?? savedInvoiceNo;
        invoiceNoController.text = savedInvoiceNo;
      }
    }

    if (ok == true) {
      // Same as the old Sale screen: print the invoice after saving
      // (controlled by the Preview / Print checkboxes in the action bar).
      // Auto print after save turned off for now (use the Print button).
      // if (_chkPreview.value || _chkPrint.value) {
      //   await _printSale(id: savedId, invoiceNo: savedInvoiceNo);
      // }
      if (_isFiltered.value) {
        _applyDateFilter();
      } else {
        saleDataGridSource.value = List<PolishSaleModel>.from(defaultController.polishSaleList);
      }
      _handleCancel();
      _focusAddAfterSuccessPopup();
    }
  }

  /// After a save the "Success" popup is open. Once it is closed (Enter / OK),
  /// put focus on the bottom toolbar + Add button, so Enter starts the next sale.
  Future<void> _focusAddAfterSuccessPopup() async {
    // The popup is opened without being awaited: give it a moment to show...
    for (int i = 0; i < 10 && Get.isDialogOpen != true; i++) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    // ...then wait until the user closes it.
    while (mounted && Get.isDialogOpen == true) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    focusAfterDialog(_toolbarAddFocus);
  }

  Future<void> _handleDelete() async {
    if (!_rights.canDelete) {
      infoDialog(messageText: 'You do not have permission to delete here.');
      return;
    }
    if (!_isEnabled || !_isFromEdit) return;

    Get.defaultDialog(
      title: 'Confirm Delete',
      middleText: 'Are you sure you want to delete this Polish Sale?',
      textConfirm: 'Delete',
      textCancel: 'Cancel',
      confirmTextColor: Colors.white,
      buttonColor: AppColors.danger,
      onConfirm: () async {
        Get.back();
        await _deleteSelected();
      },
    );
  }

  Future<void> _deleteSelected() async {
    final bool ok = await defaultController.deletePolishSaleData(
      id: selectedPolishSaleMstID.value,
      entries: entries,
    );
    if (ok == true) {
      if (_isFiltered.value) {
        _applyDateFilter();
      } else {
        saleDataGridSource.value = List<PolishSaleModel>.from(defaultController.polishSaleList);
      }
      _handleCancel();
    }
  }

  void _handleCancel() {
    idController.text = '0';
    dateController.clear();
    invoiceNoController.clear();
    invDateController.clear();
    termsController.text = '0';
    dueDateController.clear();

    _selectedTypeParty.value = '';
    _selectedTypeBroker.value = '22';
    partyContactController.clear();
    partyAddressController.clear();
    partyLocationController.clear();
    partyMobileController.clear();
    brokerMobileController.clear();

    _clearEntryInputs();
    selectedPolishSaleMstID.value = 0;
    entries.clear();
    dollarRateController.text = _defaultDollarRate; // not the rate of the bill that was open
    _resetSummary();
    selectedDate = null;
    selectedInvDate = null;
    dueDate = null;

    setState(() {
      _isFromEdit = false;
      _isEnabled = false;
    });
  }

  Future<void> _handlePrint() async {
    if (!_isFromEdit || selectedDate == null || _selectedTypeParty.value.isEmpty) return;
    await _printSale(
      id: selectedPolishSaleMstID.value,
      invoiceNo: invoiceNoController.text.trim(),
      forcePreview: true,
    );
  }

  Future<void> _printSale({
    required int id,
    required String invoiceNo,
    bool forcePreview = false,
  }) async {
    if (selectedDate == null || _selectedTypeParty.value.isEmpty) return;
    await defaultController.printPolishSaleInvoice(
      id: id,
      invoiceNo: invoiceNo,
      invoiceDate: selectedDate!,
      partyCode: _selectedTypeParty.value,
      brokerCode: _selectedTypeBroker.value,
      dueDateText: dueDateController.text,
      dueDays: termsController.text.trim(),
      entries: entries,
      totalAmt: totalAmountRs,
      totalWt: totalWt,
      totalRate: totalRateRs,
      preview: forcePreview || _chkPreview.value,
      share: _chkPrint.value,
    );
  }

  void _selectSaleById(int id) {
    selectedPolishSaleMstID.value = id;
    idController.text = id.toString();

    final PolishSaleModel? partyEntry = defaultController.polishSaleList.firstWhereOrNull(
      (entry) => entry.polishSaleMstID == id,
    );
    if (partyEntry == null) return;

    final List<SaleDetailsModel> roughEntries = defaultController.saleDetailsList
        .where((entry) => entry.polishSaleMstID == id)
        .toList();

    // Date = PolishDate, Inv Date = InvoiceDate (older rows: both the same)
    final String savedDate = (partyEntry.polishDate != null && partyEntry.polishDate!.isNotEmpty)
        ? partyEntry.polishDate!
        : partyEntry.invoiceDate!;
    selectedDate = dateFormat(savedDate);
    dateController.text = formatDate(savedDate);
    selectedInvDate = dateFormat(partyEntry.invoiceDate!);
    invDateController.text = formatDate(partyEntry.invoiceDate!);
    invoiceNoController.text = partyEntry.invoiceNo ?? '';
    termsController.text = (partyEntry.dueDay ?? 0).toString();
    if (partyEntry.dueDate != null && partyEntry.dueDate!.isNotEmpty) {
      dueDate = partyEntry.dueDate;
      dueDateController.text = formatDate(partyEntry.dueDate!);
    } else {
      _recalculateDueDate();
    }

    _selectedTypeParty.value = partyEntry.partyCode?.toString() ?? '';
    _selectedTypeBroker.value = (partyEntry.brokerCode ?? 22).toString();
    _updatePartyDetails(_selectedTypeParty.value);
    _updateBrokerDetails(_selectedTypeBroker.value);

    _selectedCurrency.value = partyEntry.rdType ?? 'RS';
    dollarRateController.text = (double.tryParse('${partyEntry.dollarRate ?? ''}') ?? 100.0).toStringAsFixed(Dec.exchangeRate);
    if (partyEntry.logID != null && partyEntry.logID! > 0) {
      _selectedFromManagerId.value = partyEntry.logID;
    }

    _clearEntryInputs();
    entries.clear();
    for (var roughEntry in roughEntries) {
      final double carats = (roughEntry.carats ?? 0.0).toDouble();
      final double rateRs = (roughEntry.rateRs ?? 0.0).toDouble();
      final double rateD = (roughEntry.rateD ?? 0.0).toDouble();
      final double amtRs = carats * rateRs;
      final double amtD = carats * rateD;

      entries.add({
        'id': roughEntry.polishSaleDetID?.toString() ?? '',
        'saleType': (roughEntry.memoRecDetID ?? 0) > 0 ? 'MEMO' : 'MANUAL',
        if ((roughEntry.memoRecDetID ?? 0) > 0) 'memoRecDetId': roughEntry.memoRecDetID,
        'type': (roughEntry.type != null && roughEntry.type!.isNotEmpty)
            ? roughEntry.type!
            : 'ROUGH',
        'invNo': roughEntry.invNo ?? '',
        'roughPurMstID': roughEntry.roughPurMstID,
        'quality': roughEntry.qualityCode?.toString() ?? '',
        'qualityCode': roughEntry.qualityCode,
        'shape': roughEntry.shapeCode?.toString() ?? '',
        'shapeCode': roughEntry.shapeCode,
        'color': roughEntry.colorCode?.toString() ?? '',
        'colorCode': roughEntry.colorCode,
        'clarity': roughEntry.clarityCode?.toString() ?? '',
        'clarityCode': roughEntry.clarityCode,
        'charni': roughEntry.charniCode?.toString() ?? '',
        'charniCode': roughEntry.charniCode,
        'pcs': (roughEntry.pcs ?? 1).toString(),
        'wt': carats.toStringAsFixed(Dec.weight),
        'rateRs': rateRs.toStringAsFixed(Dec.rateRs),
        'amountRs': amtRs.toStringAsFixed(Dec.amountRs),
        'rateDollar': rateD.toStringAsFixed(Dec.rateDollar),
        'amountDollar': amtD.toStringAsFixed(Dec.amountDollar),
        'penWt': (roughEntry.penCarats ?? 0.0).toString(),
        'description': roughEntry.description?.toString() ?? '',
        'rough': roughEntry.roughTypeCode?.toString() ?? '1',
        'roughTypeCode': roughEntry.roughTypeCode,
        'rate': rateRs.toStringAsFixed(Dec.rateRs),
        'amount': amtRs.toStringAsFixed(Dec.amountRs),
      });
    }

    // Footer values saved with the sale (LESS / ADD / Round / GST / Brokerage / Remark)
    double? toD(dynamic v) => v == null ? null : double.tryParse(v.toString());
    String perText(dynamic v) {
      final double d = toD(v) ?? 0;
      return d == 0 ? '' : d.toString();
    }
    String amtText(dynamic v) {
      final double d = toD(v) ?? 0;
      return d == 0 ? '' : d.toStringAsFixed(Dec.amountRs);
    }
    // Fix amounts / Round Amt are shown in $ when Rs/$ = $.
    String fixText(dynamic rsV, dynamic usdV) {
      if (!_footerInDollar) return amtText(rsV);
      final double d = toD(usdV) ?? 0;
      return d == 0 ? '' : d.toStringAsFixed(Dec.amountDollar);
    }
    _chkLess1.value = partyEntry.chkLess1?.trim().toUpperCase() == 'Y';
    _chkLess2.value = partyEntry.chkLess2?.trim().toUpperCase() == 'Y';
    _chkAdd.value = partyEntry.chkAdd?.trim().toUpperCase() == 'Y';
    less1PerController.text = perText(partyEntry.less1Per);
    less2PerController.text = perText(partyEntry.less2Per);
    addPerController.text = perText(partyEntry.addPer);
    less1AmtController.text = fixText(partyEntry.less1Rs, partyEntry.less1Usd);
    less2AmtController.text = fixText(partyEntry.less2Rs, partyEntry.less2Usd);
    addAmtController.text = fixText(partyEntry.addRs, partyEntry.addUsd);
    roundRsController.text = fixText(partyEntry.roundRs, partyEntry.roundUsd);
    // Unticked row saved with a kept Fix amount (amount isn't what the % gives): keep it.
    _holdAmt.clear();
    void keepIfFixed(bool chk, TextEditingController perCtrl,
        TextEditingController amtCtrl, double base) {
      final double fromPer = base * _num(perCtrl) / 100;
      if (!chk && amtCtrl.text.trim().isNotEmpty && (_num(amtCtrl) - fromPer).abs() > 0.002) {
        _holdAmt.add(amtCtrl);
      }
    }
    final double footerTotal = _footerInDollar ? totalAmountDollar : totalAmountRs;
    keepIfFixed(_chkLess1.value, less1PerController, less1AmtController, footerTotal);
    keepIfFixed(_chkLess2.value, less2PerController, less2AmtController,
        footerTotal - (_footerInDollar ? less1Dollar : less1Rs));
    keepIfFixed(_chkAdd.value, addPerController, addAmtController, footerTotal);
    remarkController.text = partyEntry.remark ?? '';
    sgstPerController.text = (toD(partyEntry.sGstPer) ?? 0).toStringAsFixed(3);
    cgstPerController.text = (toD(partyEntry.cGstPer) ?? 0).toStringAsFixed(3);
    igstPerController.text = (toD(partyEntry.iGstPer) ?? 0).toStringAsFixed(3);
    final double? savedBro = toD(partyEntry.broPer);
    broPerController.text = (savedBro != null && savedBro != 0) ? savedBro.toStringAsFixed(3) : '';

    setState(() {
      _isFromEdit = true;
      _isEnabled = false;
      _isSearch = false;
    });
  }

  // ==================== SEARCH DATE FILTERING ====================

  void _applyDateFilter() {
    if (fromDate != null && toDate != null) {
      _isFiltered.value = true;
      filteredDataGridSource.value = defaultController.polishSaleList.where((sale) {
        if (sale.invoiceDate == null) return false;
        final invoiceDate = DateTime.parse(sale.invoiceDate!);
        return invoiceDate.isAfter(fromDate!) &&
            invoiceDate.isBefore(toDate!.add(const Duration(days: 1)));
      }).toList();
      saleDataGridSource.value = List.of(filteredDataGridSource);
      _searchKeyBoardFocus.requestFocus();
    } else {
      infoDialog(messageText: 'Please select both From Date and To Date');
    }
  }

  void _removeDateFilter() {
    saleDataGridSource.value = List.of(defaultController.polishSaleList);
    toDateController.clear();
    fromDateController.clear();
    fromDate = null;
    toDate = null;
    _isFiltered.value = false;
  }

  // ==================== DROPDOWNS ====================

  List<DropdownMenuItem<String>> get dropdownItemsSaleType => const [
        DropdownMenuItem<String>(
          value: 'MANUAL',
          child: Text('Manual', style: TextStyle(fontSize: 13)),
        ),
        DropdownMenuItem<String>(
          value: 'MEMO',
          child: Text('Memo Sale', style: TextStyle(fontSize: 13)),
        ),
      ];

  List<DropdownMenuItem<String>> get dropdownItemsType => const [
    DropdownMenuItem<String>(
      value: 'POLISH/REJECTION',
      child: Text('POLISH/REJECTION', style: TextStyle(fontSize: 13)),
    ),
        DropdownMenuItem<String>(
          value: 'ROUGH',
          child: Text('ROUGH', style: TextStyle(fontSize: 13)),
        )
      ];

  List<DropdownMenuItem<String>> get dropdownItemsCurrency => const [
        DropdownMenuItem<String>(
          value: 'RS',
          child: Text('RS', style: TextStyle(fontSize: 13)),
        ),
        DropdownMenuItem<String>(
          value: '\$',
          child: Text('\$', style: TextStyle(fontSize: 13)),
        ),
      ];

  List<DropdownMenuItem<String>> get dropdownItemsInvoice {
    final seen = <String>{};
    final int currentCompany = defaultController.companyCode.value;
    final items = <DropdownMenuItem<String>>[];

    for (var p in defaultController.purchaseDataList) {
      if (currentCompany != 0 &&
          p.companyCode != null &&
          p.companyCode != 0 &&
          p.companyCode != currentCompany) {
        continue;
      }
      final inv = p.invoiceNo?.trim();
      if (inv == null || inv.isEmpty) continue;
      if (seen.add(inv)) {
        final double tWt =
            double.tryParse(p.tWeight?.toString() ?? '0') ?? 0.0;
        final wtStr = tWt > 0 ? ' (Wt: ${tWt.toStringAsFixed(Dec.weight)})' : '';
        items.add(DropdownMenuItem<String>(
          value: inv,
          child: Text(
            '$inv$wtStr',
            style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
          ),
        ));
      }
    }

    if (_selectedItemInvNo.value.trim().isNotEmpty &&
        seen.add(_selectedItemInvNo.value.trim())) {
      items.add(DropdownMenuItem<String>(
        value: _selectedItemInvNo.value.trim(),
        child: Text(
          _selectedItemInvNo.value.trim(),
          style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
      ));
    }

    return items;
  }

  List<AppDropdownItem<String>> get appDropdownItemsInvoice {
    final seen = <String>{};
    final int currentCompany = defaultController.companyCode.value;
    final items = <AppDropdownItem<String>>[];

    for (var p in defaultController.purchaseDataList) {
      if (currentCompany != 0 &&
          p.companyCode != null &&
          p.companyCode != 0 &&
          p.companyCode != currentCompany) {
        continue;
      }
      final inv = p.invoiceNo?.trim();
      if (inv == null || inv.isEmpty) continue;
      if (seen.add(inv)) {
        final double tWt =
            double.tryParse(p.tWeight?.toString() ?? '0') ?? 0.0;
        items.add(AppDropdownItem<String>(
          value: inv,
          label: inv,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Wt: ${tWt.toStringAsFixed(Dec.weight)} Ct',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ));
      }
    }

    if (_selectedItemInvNo.value.trim().isNotEmpty &&
        seen.add(_selectedItemInvNo.value.trim())) {
      items.add(AppDropdownItem<String>(
        value: _selectedItemInvNo.value.trim(),
        label: _selectedItemInvNo.value.trim(),
      ));
    }

    return items;
  }

  List<DropdownMenuItem<String>> get dropdownItemsParty {
    final seen = <int>{};
    return defaultController.partyMstList
        .where((p) =>
            (p.typeCode == 2 ||
                p.partyType?.toUpperCase() == 'PARTY' ||
                p.partyCode.toString() == _selectedTypeParty.value) &&
            p.companyCode == defaultController.companyCode.value &&
            p.partyCode != null &&
            seen.add(p.partyCode!))
        .map((p) => DropdownMenuItem<String>(
              value: p.partyCode.toString(),
              child: Text(p.partyName ?? '',
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsBroker {
    final seen = <int>{};
    return defaultController.partyMstList
        .where((p) =>
            (p.typeCode == 5 ||
                p.partyType?.toUpperCase() == 'BROKER' ||
                p.partyCode.toString() == _selectedTypeBroker.value) &&
            p.companyCode == defaultController.companyCode.value &&
            p.partyCode != null &&
            seen.add(p.partyCode!))
        .map((p) => DropdownMenuItem<String>(
              value: p.partyCode.toString(),
              child: Text(p.partyName ?? '',
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsClarity {
    final seen = <String>{};
    return defaultController.clarityModelList
        .where((c) =>
            c.clarityName != null &&
            c.clarityName!.trim().isNotEmpty &&
            seen.add(c.clarityName!.trim()))
        .map((c) => DropdownMenuItem<String>(
              value: c.clarityName!.trim(),
              child: Text(c.clarityName!.trim(),
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsCharni {
    final seen = <String>{};
    return defaultController.charniModelList
        .where((c) =>
            c.charniName != null &&
            c.charniName!.trim().isNotEmpty &&
            seen.add(c.charniName!.trim()))
        .map((c) => DropdownMenuItem<String>(
              value: c.charniName!.trim(),
              child: Text(c.charniName!.trim(),
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsQuality {
    final seen = <String>{};
    return defaultController.qualityModelList
        .where((q) {
          final val = (q.qualityCode ?? q.qualityMstID)?.toString() ?? q.qualityName?.trim() ?? '';
          return val.isNotEmpty && seen.add(val);
        })
        .map((q) {
          final val = (q.qualityCode ?? q.qualityMstID)?.toString() ?? q.qualityName?.trim() ?? '';
          return DropdownMenuItem<String>(
            value: val,
            child: Text(q.qualityName?.trim() ?? val,
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          );
        })
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsShape {
    final seen = <String>{};
    return defaultController.shapeModelList
        .where((s) {
          final val = (s.shapeCode ?? s.shapeMstId)?.toString() ?? s.shapeName?.trim() ?? '';
          return val.isNotEmpty && seen.add(val);
        })
        .map((s) {
          final val = (s.shapeCode ?? s.shapeMstId)?.toString() ?? s.shapeName?.trim() ?? '';
          return DropdownMenuItem<String>(
            value: val,
            child: Text(s.shapeName?.trim() ?? val,
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          );
        })
        .toList();
  }

  List<DropdownMenuItem<String>> get dropdownItemsColor {
    final seen = <String>{};
    return defaultController.colorModelList
        .where((c) {
          final val = (c.colorCode ?? c.colorMstID)?.toString() ?? c.colorName?.trim() ?? '';
          return val.isNotEmpty && seen.add(val);
        })
        .map((c) {
          final val = (c.colorCode ?? c.colorMstID)?.toString() ?? c.colorName?.trim() ?? '';
          return DropdownMenuItem<String>(
            value: val,
            child: Text(c.colorName?.trim() ?? val,
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          );
        })
        .toList();
  }

  String? _findMatchingDropdownValue(List<DropdownMenuItem<String>> items, String? val) {
    if (val == null || val.trim().isEmpty) return null;
    final clean = val.trim();
    for (var item in items) {
      if (item.value == clean) return item.value;
    }
    for (var item in items) {
      if (item.value != null && item.value!.toLowerCase() == clean.toLowerCase()) {
        return item.value;
      }
    }
    for (var item in items) {
      if (item.child is Text &&
          (item.child as Text).data?.trim().toLowerCase() == clean.toLowerCase()) {
        return item.value;
      }
    }
    return null;
  }

  int? _resolveQualityCode(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) return null;
    final str = val.toString().trim();
    final item = defaultController.qualityModelList.firstWhereOrNull(
      (q) => q.qualityCode?.toString() == str ||
             q.qualityMstID?.toString() == str ||
             q.qualityName?.trim().toLowerCase() == str.toLowerCase(),
    );
    return item?.qualityCode ?? item?.qualityMstID ?? int.tryParse(str);
  }

  int? _resolveShapeCode(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) return null;
    final str = val.toString().trim();
    final item = defaultController.shapeModelList.firstWhereOrNull(
      (s) => s.shapeCode?.toString() == str ||
             s.shapeMstId?.toString() == str ||
             s.shapeName?.trim().toLowerCase() == str.toLowerCase(),
    );
    return item?.shapeCode ?? item?.shapeMstId ?? int.tryParse(str);
  }

  int? _resolveColorCode(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) return null;
    final str = val.toString().trim();
    final item = defaultController.colorModelList.firstWhereOrNull(
      (c) => c.colorCode?.toString() == str ||
             c.colorMstID?.toString() == str ||
             c.colorName?.trim().toLowerCase() == str.toLowerCase(),
    );
    return item?.colorCode ?? item?.colorMstID ?? int.tryParse(str);
  }

  /// Clarity dropdown value (the name) for a saved name or code.
  String _clarityDropdownValue(String val) {
    final str = val.trim();
    if (str.isEmpty) return '';
    final list = defaultController.clarityModelList;
    final item = list.firstWhereOrNull(
            (c) => c.clarityName?.trim().toLowerCase() == str.toLowerCase()) ??
        list.firstWhereOrNull((c) => c.clarityMstID?.toString() == str);
    final name = item?.clarityName?.trim() ?? '';
    return name.isNotEmpty ? name : str;
  }

  /// Charni dropdown value (the name) for a saved name or code.
  String _charniDropdownValue(String val) {
    final str = val.trim();
    if (str.isEmpty) return '';
    final item = defaultController.charniModelList.byName(str) ??
        defaultController.charniModelList.byCode(str);
    final name = item?.charniName?.trim() ?? '';
    return name.isNotEmpty ? name : str;
  }

  int? _resolveClarityCode(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) return null;
    final str = val.toString().trim();
    final item = defaultController.clarityModelList.firstWhereOrNull(
      (c) => c.clarityMstID?.toString() == str ||
             c.clarityName?.trim().toLowerCase() == str.toLowerCase(),
    );
    return item?.clarityMstID ?? int.tryParse(str);
  }

  int? _resolveCharniCode(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) return null;
    final str = val.toString().trim();
    final item = defaultController.charniModelList.byCode(str) ??
        defaultController.charniModelList.byName(str);
    return item?.charniCode ?? item?.charniMstID ?? int.tryParse(str);
  }

  // ==================== MAIN BUILD METHOD ====================

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return AppKeyboardShortcutHandler(
        onAdd: !_isEnabled ? () => _enableFields() : null,
        onEdit: (_isFromEdit && !_isEnabled)
            ? () {
                setState(() => _isEnabled = true);
                Future.delayed(const Duration(milliseconds: 100), () {
                  _saleTypeFocus.requestFocus();
                });
              }
            : null,
        onSave: _isEnabled ? _handleSave : null,
        onDelete: (_isEnabled && _isFromEdit) ? _handleDelete : null,
        onCancel: (_isEnabled || _isFromEdit) ? _handleCancel : null,
        onExit: () {
          if (_isSearch) {
            setState(() => _isSearch = false);
          } else {
            tabController.closeCurrentTab();
          }
        },
        onSearch: () {
          setState(() {
            _isSearch = !_isSearch;
          });
          if (_isSearch) {
            defaultController.getSaleData(force: true);
            defaultController.getSaleDetailsData(force: true);
          }
        },
        onPrint: _isFromEdit ? _handlePrint : null,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              if (widget.showHeader)
                Header(title: _isSearch ? 'Sale Search' : 'Sale Entry'),
              Expanded(
                child: _isSearch ? _buildSearchView() : _buildFormView(),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ==================== SEARCH / DIRECTORY VIEW ====================

  Widget _buildSearchView() {
    return KeyboardListener(
      focusNode: _searchKeyBoardFocus,
      autofocus: true,
      onKeyEvent: (KeyEvent event) {
        if (event is KeyDownEvent) {
          final int currentIndex = _dataGridController.selectedIndex;
          final int totalRows = saleDataGridSource.length;

          if (event.logicalKey == LogicalKeyboardKey.enter &&
              _dataGridController.selectedRow != null) {
            final int id = _dataGridController.selectedRow!.getCells()[0].value;
            _selectSaleById(id);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
              currentIndex < totalRows - 1) {
            _dataGridController.selectedIndex = currentIndex + 1;
            _dataGridController
                .scrollToRow(double.parse(_dataGridController.selectedIndex.toString()));
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp && currentIndex > 0) {
            _dataGridController.selectedIndex = currentIndex - 1;
            _dataGridController
                .scrollToRow(double.parse(_dataGridController.selectedIndex.toString()));
          } else if (event.logicalKey == LogicalKeyboardKey.escape ||
              event.logicalKey == LogicalKeyboardKey.keyE) {
            setState(() => _isSearch = false);
          } else if (event.logicalKey == LogicalKeyboardKey.keyR && _isFiltered.value) {
            _removeDateFilter();
          } else if (event.logicalKey == LogicalKeyboardKey.keyF) {
            _applyDateFilter();
          }
        }
      },
      child: Column(
        children: [
          // Filter Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 700;
                final dateFields = [
                  AppDateField(
                    label: 'From Date',
                    controller: fromDateController,
                    allowEmpty: true,
                    moveNextOnPick: false,
                    prefixIcon: Icon(Icons.calendar_today_rounded,
                        size: 16, color: AppColors.textSecondary),
                    onDateChanged: (d) {
                      setState(() {
                        fromDate = d;
                        if (d != null && toDateController.text.isNotEmpty) _applyDateFilter();
                      });
                    },
                  ),
                  AppDateField(
                    label: 'To Date',
                    controller: toDateController,
                    allowEmpty: true,
                    moveNextOnPick: false,
                    prefixIcon: Icon(Icons.calendar_today_rounded,
                        size: 16, color: AppColors.textSecondary),
                    onDateChanged: (d) {
                      setState(() {
                        toDate = d;
                        if (d != null && fromDateController.text.isNotEmpty) _applyDateFilter();
                      });
                    },
                  ),
                ];

                final actionButtons = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppButton(
                      text: 'Filter',
                      shortcutLabel: 'F',
                      icon: Icons.filter_alt_rounded,
                      onPressed: _applyDateFilter,
                    ),
                    Obx(() => AppButton(
                          text: 'Reset',
                          shortcutLabel: 'R',
                          icon: Icons.refresh_rounded,
                          variant: AppButtonVariant.secondary,
                          onPressed: _isFiltered.value ? _removeDateFilter : null,
                        )),
                    AppButton(
                      text: 'Close Search',
                      shortcutLabel: 'Esc',
                      icon: Icons.close_rounded,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => setState(() => _isSearch = false),
                    ),
                  ],
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: dateFields[0]),
                          const SizedBox(width: 10),
                          Expanded(child: dateFields[1]),
                        ],
                      ),
                      const SizedBox(height: 10),
                      actionButtons,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: dateFields[0]),
                    const SizedBox(width: 12),
                    Expanded(child: dateFields[1]),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: actionButtons,
                    ),
                  ],
                );
              },
            ),
          ),
          Obx(() => defaultController.isLoading.value
              ? LinearProgressIndicator(color: AppColors.primary, minHeight: 2)
              : const SizedBox.shrink()),
          // Table of Sales
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: AppColors.border),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Obx(
                    () {
                      final searchSource = SaleDataGridSource(saleDataGridSource);
                      return AppDataGrid(
                        controller: _dataGridController,
                        source: searchSource,
                        columns: _buildSearchGridColumns(),
                        tableSummaryRows: [
                          GridTableSummaryRow(
                            title: 'Total ${saleDataGridSource.length}',
                            showSummaryInRow: false,
                            titleColumnSpan: 1,
                            columns: const <GridSummaryColumn>[
                              GridSummaryColumn(
                                  name: 'Tot Wt',
                                  columnName: 'Tot Wt',
                                  summaryType: GridSummaryType.sum),
                              GridSummaryColumn(
                                  name: 'Tot Amt Rs',
                                  columnName: 'Tot Amt Rs',
                                  summaryType: GridSummaryType.sum),
                              GridSummaryColumn(
                                  name: 'Net Amt Rs',
                                  columnName: 'Net Amt Rs',
                                  summaryType: GridSummaryType.sum),
                            ],
                            position: GridTableSummaryRowPosition.bottom,
                          )
                        ],
                        rowHeight: 30,
                        headerRowHeight: 36,
                        allowSorting: true,
                        allowMultiColumnSorting: true,
                        showSortNumbers: true,
                        allowFiltering: true,
                        allowColumnsResizing: true,
                        selectionMode: SelectionMode.single,
                        columnWidthMode: ColumnWidthMode.auto,
                        frozenColumnsCount: 1,
                        onCellDoubleTap: (details) {
                          if (details.rowColumnIndex.rowIndex <= 0) return;
                          final int dataRowIndex = details.rowColumnIndex.rowIndex - 1;
                          final rows = searchSource.effectiveRows;
                          if (dataRowIndex >= 0 && dataRowIndex < rows.length) {
                            final row = rows[dataRowIndex];
                            final idCell = row
                                .getCells()
                                .firstWhereOrNull((c) => c.columnName == 'ID');
                            final dynamic idVal = idCell?.value ?? row.getCells()[0].value;
                            if (idVal != null) {
                              final int id = idVal is int ? idVal : int.tryParse(idVal.toString()) ?? 0;
                              if (id > 0) _selectSaleById(id);
                            }
                          }
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== MAIN FORM VIEW ====================

  // Desktop (this much width or more): the action buttons stay pinned at the
  // bottom and only the form above them scrolls. Mobile / tablet unchanged.
  static const double _pinnedActionsMinWidth = 1100;

  Widget _buildFormView() {
    final double pad = Responsive.isMobile(context) ? 10 : 14;
    final List<Widget> cards = [
      // Card 1: Sale Header & Parties (From Manager, Broker, Party, etc.)
      _buildHeaderCard(),
      const SizedBox(height: 12),

      // Card 2: Item Quick Entry Bar
      _buildQuickEntryCard(),
      const SizedBox(height: 12),

      // Card 3: Sale Items Table
      _buildEntriesTableCard(),
      const SizedBox(height: 12),

      // Card 4: Summary Stat Boxes
      _buildSummaryBoxesCard(),
      const SizedBox(height: 12),

      // Card 5: GST / Net / Round / Brokerage / Final
      _buildGstSummaryCard(),
    ];
    final Widget actionBar = _buildBottomActionBar();

    return Form(
      key: _formKey,
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= _pinnedActionsMinWidth && box.maxHeight.isFinite) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(pad, pad, pad, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: cards,
                  ),
                ),
              ),
              // Bottom Action Bar - always visible
              Container(
                padding: EdgeInsets.symmetric(horizontal: pad, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                child: actionBar,
              ),
            ],
          );
        }
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...cards,
              const SizedBox(height: 16),

              // Bottom Action Bar
              actionBar,
            ],
          ),
        );
      }),
    );
  }

  // ==================== SUB-COMPONENTS ====================

  Widget _buildHeaderCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.badge_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  'SALE INFORMATION',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                      letterSpacing: 0.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                // Row 1 Fields
                final idField = AppTextField(
                  label: 'ID :',
                  controller: idController,
                  focusNode: _idFocus,
                  enabled: false,
                  prefixIcon: const Icon(Icons.tag_rounded, size: 16),
                );

                final dateField = AppDateField(
                  label: 'Date :',
                  controller: dateController,
                  focusNode: _dateFocus,
                  nextFocusNode: _invoiceNoFocus,
                  enabled: _isEnabled && !_isFromEdit,
                  prefixIcon: const Icon(Icons.calendar_today_rounded, size: 16),
                  onDateChanged: (d) {
                    if (d != null) setState(() => selectedDate = d);
                  },
                );

                final invoiceNoField = AppTextField(
                  label: 'Invoice No :',
                  controller: invoiceNoController,
                  focusNode: _invoiceNoFocus,
                  nextFocusNode: _invDateFocus,
                  onFieldSubmitted: (_) => _invDateFocus.requestFocus(),
                  enabled: _isEnabled,
                  // Auto-generated from Company master (Invoice Prefix + No + Suffix)
                  readOnly: false,
                  hintText: 'Enter Here',
                  prefixIcon: const Icon(Icons.receipt_long_rounded, size: 16),
                );

                final invDateField = AppDateField(
                  label: 'Inv Date :',
                  controller: invDateController,
                  focusNode: _invDateFocus,
                  nextFocusNode: _termsFocus,
                  // Inv Date can be changed on edit too
                  enabled: _isEnabled,
                  prefixIcon: const Icon(Icons.calendar_month_rounded, size: 16),
                  onDateChanged: (d) {
                    if (d == null) return;
                    setState(() {
                      selectedInvDate = d;
                      _recalculateDueDate();
                    });
                  },
                );

                final termsField = AppTextField(
                  label: 'Terms :',
                  controller: termsController,
                  focusNode: _termsFocus,
                  nextFocusNode: _isFromManagerEnabled ? _fromManagerFocus : _partyFocus,
                  onFieldSubmitted: (_) {
                    if (_isFromManagerEnabled) {
                      _fromManagerFocus.requestFocus();
                    } else {
                      _partyFocus.requestFocus();
                    }
                  },
                  enabled: _isEnabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  prefixIcon: const Icon(Icons.timelapse_rounded, size: 16),
                );

                final dueDateField = AppDateField(
                  label: 'Due Date :',
                  controller: dueDateController,
                  focusNode: _dueDateFocus,
                  onSubmitted: _goAfterDueDate,
                  enabled: _isEnabled,
                  prefixIcon: const Icon(Icons.event_available_rounded, size: 16),
                  onDateChanged: _onDueDateChanged,
                );

                // Row 2 Fields: From Manager, Broker, Broker Mo. No, Currency, Dollar Rate
                final fromManagerField = Obx(
                  () => AppDropdown<int>(
                    label: 'From Manager :',
                    value: _selectedFromManagerId.value,
                    items: _buildFromManagerDropdownItems(),
                    dropdownItems: _buildFromManagerAppDropdownItems(),
                    focusNode: _fromManagerFocus,
                    nextFocusNode: _partyFocus,
                    isEnabled: _isEnabled && _isFromManagerEnabled && !_isFromEdit,
                    hintText: 'Select From Manager',
                    searchHint: 'Search manager...',
                    prefixIcon: const Icon(Icons.person_rounded, size: 16),
                    onChanged: (val) {
                      _selectedFromManagerId.value = val;
                      _refreshRoughPenWt();
                    },
                  ),
                );

                final brokerField = Obx(
                  () => AppDropdown<String>(
                    label: 'Broker :',
                    value: _selectedTypeBroker.value.isEmpty
                        ? null
                        : _selectedTypeBroker.value,
                    items: dropdownItemsBroker,
                    focusNode: _brokerFocus,
                    nextFocusNode: _currencyFocus,
                    hintText: 'Select Broker',
                    isEnabled: _isEnabled,
                    prefixIcon: const Icon(Icons.person_outline_rounded, size: 16),
                    onChanged: (value) {
                      if (value != null) {
                        final bool changed = value != _selectedTypeBroker.value;
                        _selectedTypeBroker.value = value;
                        _updateBrokerDetails(value);
                        if (changed) _dropMemoRowsOnPartyChange();
                      }
                    },
                  ),
                );

                final brokerMobileField = AppTextField(
                  label: 'Mo. No :',
                  controller: brokerMobileController,
                  enabled: false,
                  prefixIcon: const Icon(Icons.phone_rounded, size: 16),
                );

                final currencyField = Obx(
                  () => AppDropdown<String>(
                    label: 'Rs / \$ :',
                    value: _selectedCurrency.value,
                    items: dropdownItemsCurrency,
                    focusNode: _currencyFocus,
                    nextFocusNode: _dollarRateFocus,
                    isEnabled: _isEnabled,
                    prefixIcon: const Icon(Icons.currency_exchange_rounded, size: 16),
                    onChanged: (val) {
                      if (val != null) {
                        _selectedCurrency.value = val;
                        _recalculateRates();
                        setState(() {});
                      }
                    },
                  ),
                );

                final dollarRateField = AppTextField(
                  label: '\$ Rate :',
                  controller: dollarRateController,
                  focusNode: _dollarRateFocus,
                  nextFocusNode: _saleTypeFocus,
                  onFieldSubmitted: (_) => _saleTypeFocus.requestFocus(),
                  enabled: _isEnabled,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    Dec.inputFormatter(Dec.exchangeRate),
                  ],
                  prefixIcon: const Icon(Icons.attach_money_rounded, size: 16),
                );

                // Row 3 Fields: Party (instead of Company), Contact, Address, Location, Party Mo. No
                final partyField = Obx(
                  () => AppDropdown<String>(
                    label: 'Party :',
                    value: _selectedTypeParty.value.isEmpty
                        ? null
                        : _selectedTypeParty.value,
                    items: dropdownItemsParty,
                    focusNode: _partyFocus,
                    nextFocusNode: _brokerFocus,
                    hintText: 'Select Party',
                    isEnabled: _isEnabled,
                    prefixIcon: const Icon(Icons.business_rounded, size: 16),
                    onChanged: (value) {
                      if (value != null) {
                        final bool changed = value != _selectedTypeParty.value;
                        _selectedTypeParty.value = value;
                        _updatePartyDetails(value);
                        if (changed) _dropMemoRowsOnPartyChange();
                      }
                    },
                  ),
                );

                final contactField = AppTextField(
                  label: 'Contact :',
                  controller: partyContactController,
                  enabled: false,
                  prefixIcon: const Icon(Icons.person_pin_rounded, size: 16),
                );

                final addressField = AppTextField(
                  label: 'Add. :',
                  controller: partyAddressController,
                  enabled: false,
                  prefixIcon: const Icon(Icons.location_on_outlined, size: 16),
                );

                final locationField = AppTextField(
                  label: 'Location :',
                  controller: partyLocationController,
                  enabled: false,
                  prefixIcon: const Icon(Icons.map_rounded, size: 16),
                );

                final partyMobileField = AppTextField(
                  label: 'Mo. No :',
                  controller: partyMobileController,
                  enabled: false,
                  prefixIcon: const Icon(Icons.phone_iphone_rounded, size: 16),
                );

                if (constraints.maxWidth >= 1000) {
                  return Column(
                    children: [
                      // Row 1: ID, Date, Invoice No, Inv Date, Terms, Due Date, From Manager
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: idField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: dateField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: invoiceNoField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: invDateField),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: termsField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: dueDateField),
                          const SizedBox(width: 8),
                          Expanded(flex: 4, child: fromManagerField),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Row 2: Party, Broker, Broker Mo. No, Contact, Address, Location, Party Mo. No, Currency, Dollar Rate
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 4, child: partyField),
                          const SizedBox(width: 8),
                          Expanded(flex: 4, child: brokerField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: brokerMobileField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: contactField),
                          const SizedBox(width: 8),
                          Expanded(flex: 4, child: addressField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: locationField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: partyMobileField),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: currencyField),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: dollarRateField),
                        ],
                      ),
                    ],
                  );
                } else if (constraints.maxWidth >= 650) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: idField),
                          const SizedBox(width: 10),
                          Expanded(child: dateField),
                          const SizedBox(width: 10),
                          Expanded(child: invoiceNoField),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: invDateField),
                          const SizedBox(width: 10),
                          Expanded(child: termsField),
                          const SizedBox(width: 10),
                          Expanded(child: dueDateField),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: fromManagerField),
                          const SizedBox(width: 10),
                          Expanded(child: partyField),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(flex: 2, child: brokerField),
                          const SizedBox(width: 10),
                          Expanded(flex: 1, child: brokerMobileField),
                          const SizedBox(width: 10),
                          Expanded(flex: 1, child: currencyField),
                          const SizedBox(width: 10),
                          Expanded(flex: 1, child: dollarRateField),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: contactField),
                          const SizedBox(width: 10),
                          Expanded(child: addressField),
                          const SizedBox(width: 10),
                          Expanded(child: locationField),
                          const SizedBox(width: 10),
                          Expanded(child: partyMobileField),
                        ],
                      ),
                    ],
                  );
                } else {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      idField,
                      const SizedBox(height: 10),
                      dateField,
                      const SizedBox(height: 10),
                      invoiceNoField,
                      const SizedBox(height: 10),
                      invDateField,
                      const SizedBox(height: 10),
                      termsField,
                      const SizedBox(height: 10),
                      dueDateField,
                      const SizedBox(height: 10),
                      fromManagerField,
                      const SizedBox(height: 10),
                      partyField,
                      const SizedBox(height: 10),
                      brokerField,
                      const SizedBox(height: 10),
                      brokerMobileField,
                      const SizedBox(height: 10),
                      contactField,
                      const SizedBox(height: 10),
                      addressField,
                      const SizedBox(height: 10),
                      locationField,
                      const SizedBox(height: 10),
                      partyMobileField,
                      const SizedBox(height: 10),
                      currencyField,
                      const SizedBox(height: 10),
                      dollarRateField,
                    ],
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickEntryCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    children: [
                      Icon(Icons.diamond_outlined, size: 16, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'ITEM QUICK ENTRY (Press Enter to Add Row)',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                              letterSpacing: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_editingEntryIndex != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit_note_rounded,
                            size: 14, color: AppColors.warning),
                        const SizedBox(width: 4),
                        Text(
                          'Editing Item #${_editingEntryIndex! + 1}',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.warning),
                        ),
                      ],
                    ),
                  )
                else
                  const SizedBox.shrink(),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                // 0. Sale Type: Manual (as before) / Memo Sale (loads the
                //    Memo Receive Sale Wt of the Party + Broker into the grid).
                //    Fixed while a row is being edited.
                final saleTypeDropdown = Obx(
                  () => AppDropdown<String>(
                    label: 'Sale Type :',
                    value: _selectedSaleType.value,
                    items: dropdownItemsSaleType,
                    focusNode: _saleTypeFocus,
                    nextFocusNode: _typeFocus,
                    hintText: 'Sale Type',
                    isEnabled: _isEnabled && _editingEntryIndex == null,
                    onChanged: (value) {
                      if (value == null) return;
                      _selectedSaleType.value = value;
                      if (value == 'MEMO') _loadMemoSaleRows();
                    },
                  ),
                );

                // 1. Type dropdown with POLISH/REJECTION and ROUGH
                final typeDropdown = Obx(
                  () {
                    final isRough = _selectedItemType.value == 'ROUGH';
                    return AppDropdown<String>(
                      label: 'Type :',
                      value: _selectedItemType.value,
                      items: dropdownItemsType,
                      focusNode: _typeFocus,
                      nextFocusNode: isRough ? _itemInvFocus : _clarityFocus,
                      hintText: 'Select Type',
                      isEnabled: _isEnabled,
                      onChanged: (value) {
                        if (value != null) {
                          _selectedItemType.value = value;
                          if (value == 'POLISH/REJECTION') {
                            invNoItemController.clear();
                            _selectedItemInvNo.value = '';
                            penWtController.clear();
                            _selectedQuality.value = '';
                            defaultController.ensurePolishPurchaseDetailsLoaded();
                            if (_selectedClarity.value.isNotEmpty) {
                              _updatePolishPendingWeight(_selectedClarity.value);
                            }
                          } else if (value == 'ROUGH') {
                            _selectedShape.value = '';
                            _selectedColor.value = '';
                            _selectedClarity.value = '';
                            penWtController.clear();
                          }
                          // AppDropdown moves focus to the nextFocusNode it was
                          // built with, i.e. the one for the OLD type. When the
                          // type changes, that field becomes disabled and focus
                          // gets stuck there. After the rebuild, send focus to
                          // the field that is enabled for the NEW type.
                          final FocusNode target =
                              value == 'ROUGH' ? _itemInvFocus : _clarityFocus;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && target.canRequestFocus) {
                              target.requestFocus();
                            }
                          });
                        }
                      },
                    );
                  },
                );

                // 2. Invoice - Enabled when ROUGH, Disabled when POLISH/REJECTION
                final invoiceField = Obx(
                  () {
                    final isRough = _selectedItemType.value == 'ROUGH';
                    final items = dropdownItemsInvoice;
                    final selectedVal = _findMatchingDropdownValue(
                        items, _selectedItemInvNo.value);
                    return AppDropdown<String>(
                      label: 'Invoice :',
                      value: selectedVal,
                      items: items,
                      dropdownItems: appDropdownItemsInvoice,
                      focusNode: _itemInvFocus,
                      nextFocusNode: _charniFocus,
                      hintText: 'Select Invoice',
                      searchHint: 'Search invoice...',
                      isEnabled: _isEnabled && isRough,
                      onChanged: (val) {
                        if (val != null && val.isNotEmpty) {
                          _selectedItemInvNo.value = val;
                          invNoItemController.text = val;
                          // Pen Wt = stock left for the manager (not the invoice total)
                          _refreshRoughPenWt();
                        } else {
                          _selectedItemInvNo.value = '';
                          invNoItemController.clear();
                          penWtController.clear();
                        }
                      },
                    );
                  },
                );

                // 3. Clarity - Enabled when POLISH/REJECTION, Disabled when ROUGH
                final clarityDropdown = Obx(
                  () {
                    final isPolish = _selectedItemType.value == 'POLISH/REJECTION';
                    return AppDropdown<String>(
                      label: 'Clarity :',
                      value: _findMatchingDropdownValue(
                          dropdownItemsClarity, _selectedClarity.value),
                      items: dropdownItemsClarity,
                      focusNode: _clarityFocus,
                      nextFocusNode: _charniFocus,
                      hintText: 'Clarity',
                      isEnabled: _isEnabled && isPolish,
                      onChanged: (val) {
                        if (val != null && val.isNotEmpty) {
                          _selectedClarity.value = val;
                          _updatePolishPendingWeight(val);
                        } else {
                          _selectedClarity.value = '';
                          penWtController.clear();
                        }
                      },
                    );
                  },
                );

                // 4. Charni (+/-) - Enabled for both
                final charniDropdown = Obx(
                  () {
                    final isRough = _selectedItemType.value == 'ROUGH';
                    return AppDropdown<String>(
                      label: 'Charni (+/-) :',
                      value: _findMatchingDropdownValue(
                          dropdownItemsCharni, _selectedCharni.value),
                      items: dropdownItemsCharni,
                      focusNode: _charniFocus,
                      nextFocusNode: isRough ? _qualityFocus : _colorFocus,
                      hintText: 'Charni',
                      isEnabled: _isEnabled,
                      onChanged: (val) {
                        if (val != null) {
                          _selectedCharni.value = val;
                          _refreshRoughPenWt();
                        }
                      },
                    );
                  },
                );

                // 5. Quality - Enabled when ROUGH, Disabled when POLISH/REJECTION
                final qualityDropdown = Obx(
                  () {
                    final isRough = _selectedItemType.value == 'ROUGH';
                    return AppDropdown<String>(
                      label: 'Quality :',
                      value: _findMatchingDropdownValue(
                          dropdownItemsQuality, _selectedQuality.value),
                      items: dropdownItemsQuality,
                      focusNode: _qualityFocus,
                      nextFocusNode: _pcsFocus,
                      hintText: 'Quality',
                      isEnabled: _isEnabled && isRough,
                      onChanged: (val) {
                        if (val != null) {
                          _selectedQuality.value = val;
                          _refreshRoughPenWt();
                        }
                      },
                    );
                  },
                );

                // 6. Color - Enabled when POLISH/REJECTION, Disabled when ROUGH
                final colorDropdown = Obx(
                  () {
                    final isPolish = _selectedItemType.value == 'POLISH/REJECTION';
                    return AppDropdown<String>(
                      label: 'Color :',
                      value: _findMatchingDropdownValue(
                          dropdownItemsColor, _selectedColor.value),
                      items: dropdownItemsColor,
                      focusNode: _colorFocus,
                      nextFocusNode: _shapeFocus,
                      hintText: 'Color',
                      isEnabled: _isEnabled && isPolish,
                      onChanged: (val) {
                        if (val != null) {
                          _selectedColor.value = val;
                          _refreshRoughPenWt();
                        }
                      },
                    );
                  },
                );

                // 7. Shape - Enabled when POLISH/REJECTION, Disabled when ROUGH
                final shapeDropdown = Obx(
                  () {
                    final isPolish = _selectedItemType.value == 'POLISH/REJECTION';
                    return AppDropdown<String>(
                      label: 'Shape :',
                      value: _findMatchingDropdownValue(
                          dropdownItemsShape, _selectedShape.value),
                      items: dropdownItemsShape,
                      focusNode: _shapeFocus,
                      nextFocusNode: _pcsFocus,
                      hintText: 'Shape',
                      isEnabled: _isEnabled && isPolish,
                      onChanged: (val) {
                        if (val != null) {
                          _selectedShape.value = val;
                          _refreshRoughPenWt();
                        }
                      },
                    );
                  },
                );

                // 8. Pcs
                final pcsField = AppTextField(
                  label: 'Pcs :',
                  controller: pcsController,
                  focusNode: _pcsFocus,
                  nextFocusNode: _wtFocus,
                  onFieldSubmitted: (_) => _wtFocus.requestFocus(),
                  enabled: _isEnabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                );

                // 9. Wt
                final wtField = AppTextField(
                  label: 'Wt :',
                  controller: wtController,
                  focusNode: _wtFocus,
                  nextFocusNode: _rateRsFocus,
                  onFieldSubmitted: (_) {
                    final double wt =
                        double.tryParse(wtController.text.trim()) ?? 0.0;
                    final String? wtLimitMessage = _wtLimitMessage(wt);
                    if (wtLimitMessage != null) {
                      infoDialog(messageText: wtLimitMessage);
                      _wtFocus.requestFocus();
                      return;
                    }
                    _rateRsFocus.requestFocus();
                  },
                  enabled: _isEnabled,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    Dec.inputFormatter(Dec.weight),
                  ],
                );

                // 10. Rate (Rs)
                final rateRsField = AppTextField(
                  label: 'Rate (Rs) :',
                  controller: rateRsController,
                  focusNode: _rateRsFocus,
                  nextFocusNode: _rateDollarFocus,
                  onFieldSubmitted: (_) => _rateDollarFocus.requestFocus(),
                  enabled: _isEnabled,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    Dec.inputFormatter(Dec.rateRs),
                  ],
                );

                // 11. Amount (Rs)
                final amountRsField = AppTextField(
                  label: 'Amount (Rs) :',
                  controller: amountRsController,
                  enabled: false,
                );

                // 12. Rate ($)
                final rateDollarField = AppTextField(
                  label: 'Rate (\$) :',
                  controller: rateDollarController,
                  focusNode: _rateDollarFocus,
                  nextFocusNode: _penWtFocus,
                  onFieldSubmitted: (_) => _penWtFocus.requestFocus(),
                  enabled: _isEnabled,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    Dec.inputFormatter(Dec.rateDollar),
                  ],
                );

                // 13. Amount ($)
                final amountDollarField = AppTextField(
                  label: 'Amount (\$) :',
                  controller: amountDollarController,
                  enabled: false,
                );

                // 14. Pen Wt
                final penWtField = AppTextField(
                  label: 'Pen Wt :',
                  controller: penWtController,
                  focusNode: _penWtFocus,
                  enabled: _isEnabled,
                  readOnly: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    Dec.inputFormatter(Dec.weight),
                  ],
                  onFieldSubmitted: (_) => _addOrUpdateEntry(),
                );

                final bool isEditingItem = _editingEntryIndex != null;
                final actionButtons = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppButton(
                      text: isEditingItem ? 'Update' : 'Add',
                      shortcutLabel: 'Enter',
                      icon: isEditingItem
                          ? Icons.check_rounded
                          : Icons.add_rounded,
                      onPressed: _isEnabled ? _addOrUpdateEntry : null,
                    ),
                    if (isEditingItem) ...[
                      const SizedBox(width: 6),
                      AppButton(
                        text: 'Cancel',
                        icon: Icons.close_rounded,
                        variant: AppButtonVariant.secondary,
                        onPressed: () {
                          setState(() {
                            _clearEntryInputs();
                          });
                          _saleTypeFocus.requestFocus();
                        },
                      ),
                    ],
                  ],
                );

                const double minRowWidth = 1540.0;
                final bool canExpand = constraints.maxWidth >= minRowWidth;

                if (canExpand) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 11, child: saleTypeDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 13, child: typeDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: invoiceField),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: clarityDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: charniDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: qualityDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 8, child: colorDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: shapeDropdown),
                      const SizedBox(width: 6),
                      Expanded(flex: 6, child: pcsField),
                      const SizedBox(width: 6),
                      Expanded(flex: 8, child: wtField),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: rateRsField),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: amountRsField),
                      const SizedBox(width: 6),
                      Expanded(flex: 9, child: rateDollarField),
                      const SizedBox(width: 6),
                      Expanded(flex: 10, child: amountDollarField),
                      const SizedBox(width: 6),
                      Expanded(flex: 8, child: penWtField),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: actionButtons,
                      ),
                    ],
                  );
                } else {
                  // Narrow screens: equal-width cells that wrap onto as many
                  // lines as needed, so every field stays visible.
                  const double gap = 6;
                  final double width = constraints.maxWidth;
                  final int columns = (width / 150).floor().clamp(2, 8).toInt();
                  final double cell = (width - gap * (columns - 1)) / columns;
                  final fields = <Widget>[
                    saleTypeDropdown,
                    typeDropdown,
                    invoiceField,
                    clarityDropdown,
                    charniDropdown,
                    qualityDropdown,
                    colorDropdown,
                    shapeDropdown,
                    pcsField,
                    wtField,
                    rateRsField,
                    amountRsField,
                    rateDollarField,
                    amountDollarField,
                    penWtField,
                  ];
                  return Wrap(
                    spacing: gap,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      for (final f in fields) SizedBox(width: cell, child: f),
                      SizedBox(
                        width: cell,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: actionButtons,
                          ),
                        ),
                      ),
                    ],
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntriesTableCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final titleWidget = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.format_list_bulleted_rounded,
                        size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(
                      'SALE ITEMS LIST (${entries.length})',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary),
                    ),
                  ],
                );

                final summaryPills = Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: constraints.maxWidth < 600 ? WrapAlignment.start : WrapAlignment.end,
                  children: [
                    _buildSummaryPill('Packets: ', '$totalPacket', AppColors.textSecondary),
                    _buildSummaryPill(
                        'Total Wt: ', '${totalWt.toStringAsFixed(Dec.weight)} Cts', AppColors.primary),
                    _buildSummaryPill('Avg Rate (Rs): ',
                        '₹ ${totalRateRs.toStringAsFixed(Dec.rateRs)}', AppColors.textPrimary),
                    _buildSummaryPill('Total Amt (Rs): ',
                        '₹ ${totalAmountRs.toStringAsFixed(Dec.amountRs)}', AppColors.success),
                    _buildSummaryPill('Avg Rate (\$): ',
                        '\$ ${totalRateDollar.toStringAsFixed(Dec.rateDollar)}', AppColors.textPrimary),
                    _buildSummaryPill('Total Amt (\$): ',
                        '\$ ${totalAmountDollar.toStringAsFixed(Dec.amountDollar)}', AppColors.warning),
                  ],
                );

                if (constraints.maxWidth < 600) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleWidget,
                      const SizedBox(height: 8),
                      summaryPills,
                    ],
                  );
                }

                // Flexible gives the pills a bounded width so they wrap to
                // more lines on narrow screens instead of overflowing.
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: titleWidget,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: summaryPills,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),

            // Entries Table matching the grid columns in the reference image
            if (entries.isEmpty)
              Container(
                height: 120,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.diamond_outlined, size: 28, color: AppColors.textMuted),
                    const SizedBox(height: 6),
                    Text('No sale items added yet',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    Text('Select a Type, Invoice/Specs, Weight, Rate, and press Enter to add',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth < 1250 ? 1250 : constraints.maxWidth,
                      ),
                      child: Table(
                        border: TableBorder.all(color: AppColors.border, width: 1),
                        columnWidths: const {
                          0: FixedColumnWidth(45), // Srno
                          1: FlexColumnWidth(1.5), // Sale Type
                          2: FlexColumnWidth(1.8), // Type
                          3: FlexColumnWidth(1.6), // InvNo
                          4: FlexColumnWidth(1.6), // Clarity
                          5: FlexColumnWidth(1.8), // Charni
                          6: FlexColumnWidth(1.6), // Quality
                          7: FlexColumnWidth(1.4), // Color
                          8: FlexColumnWidth(1.6), // Shape
                          9: FixedColumnWidth(50), // Pc
                          10: FlexColumnWidth(1.6), // Wt
                          11: FlexColumnWidth(1.8), // Rate Rs
                          12: FlexColumnWidth(2.0), // Amount Rs
                          13: FlexColumnWidth(1.8), // Rate Dollar
                          14: FlexColumnWidth(2.0), // Amount Dollar
                          15: FixedColumnWidth(80), // Actions
                        },
                        children: [
                          // Table Header
                          TableRow(
                            decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                            children: [
                              _buildTableHeaderCell('Srno', align: TextAlign.center),
                              _buildTableHeaderCell('Sale Type'),
                              _buildTableHeaderCell('Type'),
                              _buildTableHeaderCell('InvNo'),
                              _buildTableHeaderCell('Clarity'),
                              _buildTableHeaderCell('Charni'),
                              _buildTableHeaderCell('Quality'),
                              _buildTableHeaderCell('Color'),
                              _buildTableHeaderCell('Shape'),
                              _buildTableHeaderCell('Pc', align: TextAlign.right),
                              _buildTableHeaderCell('Wt', align: TextAlign.right),
                              _buildTableHeaderCell('Rate Rs', align: TextAlign.right),
                              _buildTableHeaderCell('Amount Rs', align: TextAlign.right),
                              _buildTableHeaderCell('Rate Dollar', align: TextAlign.right),
                              _buildTableHeaderCell('Amount Dollar', align: TextAlign.right),
                              _buildTableHeaderCell('Actions', align: TextAlign.center),
                            ],
                          ),
                          // Data Rows
                          for (int i = 0; i < entries.length; i++)
                            TableRow(
                              decoration: BoxDecoration(
                                color: _editingEntryIndex == i
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : (i % 2 == 0 ? AppColors.surface : AppColors.tableRowAlt),
                              ),
                              children: [
                                _buildTableCell('${i + 1}', align: TextAlign.center),
                                _isMemoRow(entries[i])
                                    ? _buildTableCell('Memo Sale', isBold: true, color: AppColors.primary)
                                    : _buildTableCell('Manual'),
                                _buildTableCell(entries[i]['type']?.toString() ?? 'ROUGH'),
                                _buildTableCell((entries[i]['invNo']?.toString().isNotEmpty ?? false) ? entries[i]['invNo'].toString() : '-'),
                                _buildTableCell((entries[i]['clarity'] != null && entries[i]['clarity'].toString().isNotEmpty) ? getClarityName(entries[i]['clarity']) : '-'),
                                _buildTableCell((entries[i]['charni'] != null && entries[i]['charni'].toString().isNotEmpty) ? getCharniName(entries[i]['charni']) : '-'),
                                _buildTableCell((entries[i]['quality'] != null && entries[i]['quality'].toString().isNotEmpty) ? getQualityName(entries[i]['quality']) : '-'),
                                _buildTableCell((entries[i]['color'] != null && entries[i]['color'].toString().isNotEmpty) ? getColorName(entries[i]['color']) : '-'),
                                _buildTableCell((entries[i]['shape'] != null && entries[i]['shape'].toString().isNotEmpty) ? getShapeName(entries[i]['shape']) : '-'),
                                _buildTableCell(entries[i]['pcs']?.toString() ?? '1',
                                    align: TextAlign.right),
                                _buildTableCell(entries[i]['wt']?.toString() ?? Dec.zero(Dec.weight),
                                    align: TextAlign.right),
                                _buildTableCell('₹ ${entries[i]['rateRs'] ?? entries[i]['rate'] ?? Dec.zero(Dec.rateRs)}',
                                    align: TextAlign.right),
                                _buildTableCell('₹ ${entries[i]['amountRs'] ?? entries[i]['amount'] ?? Dec.zero(Dec.amountRs)}',
                                    align: TextAlign.right, isBold: true),
                                _buildTableCell('\$ ${entries[i]['rateDollar'] ?? Dec.zero(Dec.rateDollar)}',
                                    align: TextAlign.right),
                                _buildTableCell('\$ ${entries[i]['amountDollar'] ?? Dec.zero(Dec.amountDollar)}',
                                    align: TextAlign.right, isBold: true),
                                TableCell(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        InkWell(
                                          onTap: _isEnabled ? () => _editEntry(i) : null,
                                          borderRadius: BorderRadius.circular(4),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Icon(
                                              _editingEntryIndex == i
                                                  ? Icons.edit_rounded
                                                  : Icons.edit_outlined,
                                              size: 15,
                                              color: !_isEnabled
                                                  ? AppColors.textSecondary.withValues(alpha: 0.4)
                                                  : (_editingEntryIndex == i
                                                      ? AppColors.warning
                                                      : AppColors.primary),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: _isEnabled ? () => _deleteEntry(i) : null,
                                          borderRadius: BorderRadius.circular(4),
                                          child: Padding(
                                            padding: const EdgeInsets.all(4),
                                            child: Icon(Icons.delete_outline_rounded,
                                                size: 15,
                                                color: !_isEnabled
                                                    ? AppColors.textSecondary.withValues(alpha: 0.4)
                                                    : AppColors.danger),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          // Totals Row
                          TableRow(
                            decoration: const BoxDecoration(color: Color(0xFFE2E8F0)),
                            children: [
                              _buildTableCell('', align: TextAlign.center),
                              _buildTableCell(''),
                              _buildTableCell('TOTAL', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('', isBold: true),
                              _buildTableCell('$totalPacket',
                                  align: TextAlign.right, isBold: true),
                              _buildTableCell(totalWt.toStringAsFixed(Dec.weight),
                                  align: TextAlign.right, isBold: true),
                              _buildTableCell('₹ ${totalRateRs.toStringAsFixed(Dec.rateRs)}',
                                  align: TextAlign.right, isBold: true),
                              _buildTableCell('₹ ${totalAmountRs.toStringAsFixed(Dec.amountRs)}',
                                  align: TextAlign.right,
                                  isBold: true,
                                  color: AppColors.primary),
                              _buildTableCell('\$ ${totalRateDollar.toStringAsFixed(Dec.rateDollar)}',
                                  align: TextAlign.right, isBold: true),
                              _buildTableCell('\$ ${totalAmountDollar.toStringAsFixed(Dec.amountDollar)}',
                                  align: TextAlign.right,
                                  isBold: true,
                                  color: AppColors.primary),
                              _buildTableCell(''),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBoxesCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final packetBox = _buildStatField('Packet', '$totalPacket');
            final wtBox = _buildStatField('Wt', totalWt.toStringAsFixed(Dec.weight));
            final rateRsBox = _buildStatField('Rate (Rs)', totalRateRs.toStringAsFixed(Dec.rateRs));
            final amtRsBox = _buildStatField('Amount (Rs)', totalAmountRs.toStringAsFixed(Dec.amountRs));
            final rateDBox = _buildStatField('Rate (\$)', totalRateDollar.toStringAsFixed(Dec.rateDollar));
            final amtDBox = _buildStatField('Amount (\$)', totalAmountDollar.toStringAsFixed(Dec.amountDollar));

            if (constraints.maxWidth >= 800) {
              return Row(
                children: [
                  Expanded(child: packetBox),
                  const SizedBox(width: 8),
                  Expanded(child: wtBox),
                  const SizedBox(width: 8),
                  Expanded(child: rateRsBox),
                  const SizedBox(width: 8),
                  Expanded(child: amtRsBox),
                  const SizedBox(width: 8),
                  Expanded(child: rateDBox),
                  const SizedBox(width: 8),
                  Expanded(child: amtDBox),
                ],
              );
            } else {
              return Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  packetBox,
                  wtBox,
                  rateRsBox,
                  amtRsBox,
                  rateDBox,
                  amtDBox,
                ],
              );
            }
          },
        ),
      ),
    );
  }

  // ==================== FOOTER CARD (same layout as the old Polish Sale Loose screen) ====================

  Widget _buildGstSummaryCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _chkLess1,
            _chkLess2,
            _chkAdd,
            less1PerController,
            less2PerController,
            addPerController,
            less1AmtController,
            less2AmtController,
            addAmtController,
            roundRsController,
            sgstPerController,
            cgstPerController,
            igstPerController,
            broPerController,
            dollarRateController,
          ]),
          builder: (context, _) {
            String rs(double v) => v.toStringAsFixed(Dec.amountRs);
            String usd(double v) => v.toStringAsFixed(Dec.amountDollar);

            // ---- LESS1 / LESS2 / ADD / Round Amt / Total ----
            final lessAdd = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _summaryRow('', [
                  _summaryHeader('%'),
                  _summaryHeader('Rs Amount'),
                  _summaryHeader('\$ Amount'),
                ]),
                _lessAddRow('LESS1 :', _chkLess1, less1PerController, less1AmtController,
                    less1Per, less1Rs, less1Dollar, totalAmountRs, totalAmountDollar),
                _lessAddRow('LESS2 :', _chkLess2, less2PerController, less2AmtController,
                    less2Per, less2Rs, less2Dollar, _less2BaseRs, _less2BaseDollar),
                _lessAddRow('ADD :', _chkAdd, addPerController, addAmtController,
                    addPer, addRs, addDollar, totalAmountRs, totalAmountDollar),
                // Round Amt is typed in Rs, or in $ when Rs/$ = $
                _summaryRow('Round Amt :', [
                  const SizedBox.shrink(),
                  _footerInDollar
                      ? _summaryValue(rs(roundRs))
                      : _summaryInput(roundRsController, decimals: Dec.amountRs, hint: Dec.zero(Dec.amountRs),
                          focusNode: _roundFocus, next: _sgstFocus),
                  _footerInDollar
                      ? _summaryInput(roundRsController, decimals: Dec.amountDollar, hint: Dec.zero(Dec.amountDollar),
                          focusNode: _roundFocus, next: _sgstFocus)
                      : _summaryValue(usd(roundDollar)),
                ]),
                _summaryRow('Total :', [
                  const SizedBox.shrink(),
                  _summaryValue(rs(saleTotRs), bold: true),
                  _summaryValue(usd(saleTotDollar), bold: true),
                ]),
              ],
            );

            // ---- SGST / CGST / IGST / Net ----
            final gst = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _summaryRow('', [
                  _summaryHeader('%'),
                  _summaryHeader('Rs Amount'),
                  _summaryHeader('\$ Amount'),
                ]),
                _summaryRow('SGST :', [
                  _summaryInput(sgstPerController, focusNode: _sgstFocus, next: _cgstFocus),
                  _summaryValue(rs(sgstRs)),
                  _summaryValue(usd(sgstDollar)),
                ]),
                _summaryRow('CGST :', [
                  _summaryInput(cgstPerController, focusNode: _cgstFocus, next: _igstFocus),
                  _summaryValue(rs(cgstRs)),
                  _summaryValue(usd(cgstDollar)),
                ]),
                _summaryRow('IGST :', [
                  _summaryInput(igstPerController, focusNode: _igstFocus, next: _broFocus),
                  _summaryValue(rs(igstRs)),
                  _summaryValue(usd(igstDollar)),
                ]),
                _summaryRow('Net Rs Amount :', [
                  const SizedBox.shrink(),
                  _summaryValue(rs(netRs), bold: true),
                  _summaryValue(usd(netDollar), bold: true),
                ]),
              ],
            );

            // ---- Brokerage / Tot / Final ----
            final bro = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _summaryRow('', [
                  _summaryHeader('%'),
                  _summaryHeader('Rs Amount'),
                  _summaryHeader('\$ Amount'),
                ]),
                _summaryRow('Brokerage(%) :', [
                  _summaryInput(broPerController, hint: '0.000', focusNode: _broFocus, next: _saveFocus),
                  _summaryValue(rs(broRs)),
                  _summaryValue(usd(broDollar)),
                ]),
                _summaryRow('Tot Rs Amount :', [
                  _summaryValue(rs(totRs)),
                  _summaryLabel('Tot \$ Amount :'),
                  _summaryValue(usd(totDollar)),
                ]),
                _summaryRow('Final Rs Amount :', [
                  _summaryValue(rs(finalRs), bold: true),
                  _summaryLabel('Final \$ Amount :'),
                  _summaryValue(usd(finalDollar), bold: true),
                ]),
              ],
            );

            final remark = _summaryRow('Remark :', [
              AppTextField(
                controller: remarkController,
                focusNode: _remarkFocus,
                // Enter on Remark stays here; the user clicks Save.
                onFieldSubmitted: (_) => _remarkFocus.requestFocus(),
                enabled: _isEnabled,
                hintText: 'Remark',
                contentPadding: _summaryFieldPadding,
                inputFormatters: [LengthLimitingTextInputFormatter(500)],
                style: const TextStyle(fontSize: 12),
              ),
            ]);

            return LayoutBuilder(builder: (context, constraints) {
              final Widget columns;
              if (constraints.maxWidth >= 1150) {
                columns = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: lessAdd),
                    const SizedBox(width: 18),
                    Expanded(child: gst),
                    const SizedBox(width: 18),
                    Expanded(child: bro),
                  ],
                );
              } else if (constraints.maxWidth >= 760) {
                columns = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: lessAdd),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [gst, const SizedBox(height: 8), bro],
                      ),
                    ),
                  ],
                );
              } else {
                columns = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [lessAdd, const SizedBox(height: 8), gst, const SizedBox(height: 8), bro],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [columns, const SizedBox(height: 6), remark],
              );
            });
          },
        ),
      ),
    );
  }

  /// One LESS1 / LESS2 / ADD row: [Fix] label | % | Rs Amount | $ Amount.
  /// Fix not ticked: % typed, amounts worked out.
  /// Fix ticked: Rs amount typed; first box = Rs amount / item Amount (2 decimals, as desktop).
  Widget _lessAddRow(
    String label,
    ValueNotifier<bool> chk,
    TextEditingController perCtrl,
    TextEditingController amtCtrl,
    double per,
    double amtRs,
    double amtDollar,
    double perBase,
    double perBaseDollar,
  ) {
    final bool fixed = chk.value;
    // Rs/$ = $: Fix makes the $ Amount box editable instead of Rs Amount.
    final bool inUsd = _footerInDollar;
    final int amtDec = inUsd ? Dec.amountDollar : Dec.amountRs;
    final List<FocusNode> focus = _rowFocus[perCtrl]!;
    final Widget amtInput = _summaryInput(amtCtrl, decimals: amtDec, hint: Dec.zero(amtDec),
        focusNode: focus[1], next: focus[2]);
    return _summaryRow(
      label,
      [
        fixed
            ? _summaryValue(per == 0 ? '' : _fixPerText(per))
            : _summaryInput(perCtrl, decimals: 4, focusNode: focus[1], next: focus[2]),
        fixed && !inUsd
            ? amtInput
            : _summaryValue(amtRs.toStringAsFixed(Dec.amountRs)),
        fixed && inUsd
            ? amtInput
            : _summaryValue(amtDollar.toStringAsFixed(Dec.amountDollar)),
      ],
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Space ticks / unticks (Flutter default), Enter moves to the row's box.
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  (event.logicalKey == LogicalKeyboardKey.enter ||
                      event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
                focus[1].requestFocus();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: AnimatedBuilder(
              animation: focus[0],
              builder: (context, child) => Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: focus[0].hasFocus ? AppColors.primary : Colors.transparent,
                    width: 1.5,
                  ),
                  color: focus[0].hasFocus
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                ),
                child: child,
              ),
              child: Checkbox(
                value: fixed,
                focusNode: focus[0],
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: _isEnabled
                    ? (v) => _togglePer(chk, v ?? false, perCtrl, amtCtrl,
                        inUsd ? perBaseDollar : perBase, inUsd ? amtDollar : amtRs, per)
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Text(fixed ? 'Fix' : 'Per', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  /// Fix % box, 2 decimals as desktop: $ mode rounds (12/1180 -> 1.02),
  /// Rs mode cuts off the extra decimals (23/2925 = 0.0079 -> 0.00).
  String _fixPerText(double per) {
    if (_footerInDollar) return per.toStringAsFixed(2);
    final double cut = (per * 100 + 1e-9).truncateToDouble() / 100;
    return cut.toStringAsFixed(2);
  }

  Widget _summaryRow(String label, List<Widget> cells, {Widget? leading}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: leading == null
                  ? _summaryLabel(label)
                  : Row(
                      children: [
                        leading,
                        Expanded(child: _summaryLabel(label)),
                      ],
                    ),
            ),
          ),
          for (int i = 0; i < cells.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: cells[i]),
          ],
        ],
      ),
    );
  }

  Widget _summaryLabel(String text) {
    return Text(
      text,
      textAlign: TextAlign.right,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
    );
  }

  Widget _summaryHeader(String text) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
    );
  }

  // Compact fields - same size/look as the Rough Purchase calculation fields
  static const EdgeInsets _summaryFieldPadding =
      EdgeInsets.symmetric(horizontal: 6, vertical: 4);

  /// Read-only value (grey disabled field, as in Rough Purchase).
  Widget _summaryValue(String value, {bool bold = false}) {
    return AppTextField(
      controller: TextEditingController(text: value),
      enabled: false,
      textAlign: TextAlign.right,
      contentPadding: _summaryFieldPadding,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: TextStyle(
        fontSize: 12,
        fontWeight: bold ? FontWeight.bold : FontWeight.w500,
        color: bold ? AppColors.primary : AppColors.textPrimary,
      ),
    );
  }

  /// Editable number field (compact).
  Widget _summaryInput(TextEditingController controller,
      {int decimals = 3, String? hint, FocusNode? focusNode, FocusNode? next}) {
    return AppTextField(
      controller: controller,
      focusNode: focusNode,
      nextFocusNode: next,
      enabled: _isEnabled,
      hintText: hint ?? '0.00',
      textAlign: TextAlign.right,
      contentPadding: _summaryFieldPadding,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('^\\d*\\.?\\d{0,$decimals}')),
      ],
    );
  }

  Widget _buildStatField(String label, String value) {
    return Container(
      constraints: const BoxConstraints(minWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryPill(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600)),
          Text(value,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  TableCell _buildTableHeaderCell(String text, {TextAlign align = TextAlign.left}) {
    return TableCell(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Text(
          text,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          textAlign: align,
        ),
      ),
    );
  }

  TableCell _buildTableCell(String text,
      {TextAlign align = TextAlign.left, bool isBold = false, Color? color}) {
    return TableCell(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: color ?? AppColors.textPrimary,
          ),
          textAlign: align,
        ),
      ),
    );
  }

  Widget _buildBottomActionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppButton(
            text: 'Add',
            focusNode: _toolbarAddFocus,
            icon: Icons.add_rounded,
            onPressed: !_isEnabled ? () => _enableFields() : null,
          ),
          AppButton(
            text: 'Edit',
            icon: Icons.edit_note_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: (_isFromEdit && !_isEnabled)
                ? () {
                    setState(() => _isEnabled = true);
                    Future.delayed(const Duration(milliseconds: 100), () {
                      _saleTypeFocus.requestFocus();
                    });
                  }
                : null,
          ),
          Obx(() => AppButton(
                text: 'Save',
                icon: Icons.save_rounded,
                focusNode: _saveFocus,
                isLoading: defaultController.isLoading.value,
                onPressed: _isEnabled ? _handleSave : null,
              )),
          Obx(() => AppButton(
                text: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: AppButtonVariant.danger,
                isLoading: defaultController.isDeleteLoading.value,
                onPressed: (_isFromEdit && _isEnabled) ? _handleDelete : null,
              )),
          AppButton(
            text: 'Cancel',
            icon: Icons.cancel_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: cancelThenFocusAdd(this, _toolbarAddFocus, (_isEnabled || _isFromEdit) ? _handleCancel : null),
          ),
          AppButton(
            text: 'Exit',
            icon: Icons.exit_to_app_rounded,
            variant: AppButtonVariant.secondary,
            onPressed: () => tabController.closeCurrentTab(),
          ),
          AppButton(
            text: 'Search',
            icon: Icons.search_rounded,
            variant: AppButtonVariant.outline,
            onPressed: () {
              setState(() => _isSearch = true);
              defaultController.getSaleData(force: true);
              defaultController.getSaleDetailsData(force: true);
            },
          ),
          AppButton(
            text: 'Print',
            icon: Icons.print_rounded,
            variant: AppButtonVariant.outline,
            onPressed: _isFromEdit ? _handlePrint : null,
          ),
          // Checkboxes matching reference screenshot
          Obx(
            () => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: _chkPrint.value,
                  onChanged: (val) => _chkPrint.value = val ?? false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                const Text('Print', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
          Obx(
            () => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: _chkPreview.value,
                  onChanged: (val) => _chkPreview.value = val ?? true,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                const Text('Preview', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== DATAGRID COLUMNS DEFINITIONS ====================

  List<GridColumn> _buildSearchGridColumns() {
    return <GridColumn>[
      GridColumn(
        columnName: 'ID',
        visible: false,
        label: _buildGridHeader('ID'),
      ),
      GridColumn(
        columnName: 'Invoice No',
        label: _buildGridHeader('Invoice No'),
      ),
      GridColumn(
        columnName: 'Invoice Date',
        label: _buildGridHeader('Invoice Date'),
      ),
      GridColumn(
        columnName: 'Party',
        label: _buildGridHeader('Party'),
      ),
      GridColumn(
        columnName: 'Broker',
        label: _buildGridHeader('Broker'),
      ),
      GridColumn(
        columnName: 'Tot Wt',
        label: _buildGridHeader('Tot Wt'),
      ),
      GridColumn(
        columnName: 'Tot Amt Rs',
        label: _buildGridHeader('Tot Amt Rs'),
      ),
      GridColumn(
        columnName: 'Net Amt Rs',
        label: _buildGridHeader('Net Amt Rs'),
      ),
    ];
  }

  Widget _buildGridHeader(String title) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      alignment: Alignment.center,
      child: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 11,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
