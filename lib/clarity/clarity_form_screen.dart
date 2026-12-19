import 'package:flutter/cupertino.dart';
import 'package:real_web_rough_entry_system/common/components/focus_on_open.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';
import 'package:real_web_rough_entry_system/clarity/clarity_datagrid.dart';
import 'package:real_web_rough_entry_system/clarity/clarity_model.dart';
import 'package:real_web_rough_entry_system/common/components/app_button.dart';
import 'package:real_web_rough_entry_system/common/components/app_data_grid.dart';
import 'package:real_web_rough_entry_system/common/components/app_shortcuts.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';
import 'package:real_web_rough_entry_system/header.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

class ClarityFormScreen extends StatefulWidget {
  final bool showHeader;

  const ClarityFormScreen({super.key, this.showHeader = false});

  @override
  ClarityFormScreenState createState() => ClarityFormScreenState();
}

class ClarityFormScreenState extends State<ClarityFormScreen> {
  /// Add / Edit / Delete rights of this screen (from the user's menu rights)
  ScreenRights get _rights => defaultController.screenRights(const [
        'frmclarityform',
        'clarity',
      ]);
  final DefaultController defaultController = Get.find<DefaultController>();
  final DataGridController _dataGridController = DataGridController();

  // Controllers
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _aliasNameController = TextEditingController();
  final TextEditingController _sortIdController = TextEditingController();

  // Focus nodes
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _aliasNameFocus = FocusNode();
  final FocusNode _sortIdFocus = FocusNode();

  // State
  final RxInt _selectedClarityMstID = 0.obs;
  final RxBool _isActive = true.obs;
  final RxBool _isPurchase = true.obs;
  bool _isEnabled = false;
  bool _isFromEdit = false;

  /// Bottom toolbar "+ Add" button; focused when the form opens.
  final FocusNode _toolbarAddFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Default focus on the bottom toolbar + Add button when the form opens.
    focusAddButtonOnOpen(this, _toolbarAddFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      defaultController.getClarityData(companyCodeParam: defaultController.companyCode.value);
    });
  }

  @override
  void dispose() {
    _toolbarAddFocus.dispose();
    _codeController.dispose();
    _nameController.dispose();
    _aliasNameController.dispose();
    _sortIdController.dispose();
    _nameFocus.dispose();
    _aliasNameFocus.dispose();
    _sortIdFocus.dispose();
    super.dispose();
  }

  Future<void> _enableFields({bool needFocus = true}) async {
    if (!_rights.canAdd) {
      infoDialog(messageText: 'You do not have permission to add a new entry here.');
      return;
    }
    setState(() {
      _isEnabled = true;
      _isFromEdit = false;
      _selectedClarityMstID.value = 0;
      _codeController.text = '';
      _nameController.clear();
      _aliasNameController.clear();
      _sortIdController.clear();
      _isActive.value = true;
      _isPurchase.value = true;
    });

    try {
      final next = await defaultController.getNextClaritySort();
      if (next != null && mounted) {
        final dynamic nextSort =
            next['nextSortID'] ?? next['SortID'] ?? next['sortId'];
        if (nextSort != null) {
          _sortIdController.text = nextSort.toString();
        }
      }
    } catch (_) {}

    if (needFocus && mounted) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _nameFocus.requestFocus();
      });
    }
  }

  void _clearFormFields() {
    setState(() {
      _isEnabled = false;
      _isFromEdit = false;
      _selectedClarityMstID.value = 0;
      _codeController.clear();
      _nameController.clear();
      _aliasNameController.clear();
      _sortIdController.clear();
      _isActive.value = true;
      _isPurchase.value = true;
    });
  }

  Future<void> _handleSave() async {
    if (!_rights.canSave(_isFromEdit)) {
      infoDialog(messageText: 'You do not have permission to save this entry.');
      return;
    }
    if (!_isEnabled) return;

    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      infoDialog(messageText: 'Please enter Clarity Name');
      _nameFocus.requestFocus();
      return;
    }

    final String alias = _aliasNameController.text.trim();
    final int? sortId = int.tryParse(_sortIdController.text.trim());

    if (_isFromEdit) {
      final dynamic targetId = _selectedClarityMstID.value;

      if (targetId == 0 || targetId == null) {
        errorDialog(messageText: 'Unable to identify Clarity record to update');
        return;
      }

      await defaultController.updateClarityData(
        id: targetId,
        name: name,
        aliasName: alias.isNotEmpty ? alias : null,
        sortId: sortId,
        active: _isActive.value,
        purchase: _isPurchase.value,
        companyCodeParam: defaultController.companyCode.value,
      );
    } else {
      await defaultController.addClarityData(
        name: name,
        aliasName: alias.isNotEmpty ? alias : null,
        sortId: sortId,
        active: _isActive.value,
        purchase: _isPurchase.value,
        companyCodeParam: defaultController.companyCode.value,
      );
    }
    await defaultController.getClarityData(companyCodeParam: defaultController.companyCode.value);
    _clearFormFields();
    // Success popup closed -> focus the toolbar + Add button.
    focusAddButtonAfterCancel(this, _toolbarAddFocus);
  }

  Future<void> _handleDelete() async {
    if (!_rights.canDelete) {
      infoDialog(messageText: 'You do not have permission to delete here.');
      return;
    }
    if (!_isFromEdit) return;

    final dynamic targetId = _selectedClarityMstID.value;
    if (targetId == 0 || targetId == null) return;

    await defaultController.deleteClarityData(
      id: targetId,
      companyCodeParam: defaultController.companyCode.value,
    );
    await defaultController.getClarityData(companyCodeParam: defaultController.companyCode.value);
    _clearFormFields();
    // Success popup closed -> focus the toolbar + Add button.
    focusAddButtonAfterCancel(this, _toolbarAddFocus);
  }

  void _loadFromRow(DataGridRow row) {
    final dynamic cellVal = row.getCells()[0].value;
    final item = defaultController.clarityModelList.firstWhere(
      (entry) => entry.clarityMstID == cellVal,
      orElse: () => ClarityModel(),
    );

    final int code = item.clarityMstID ?? (cellVal is int ? cellVal : 0);
    if (code != 0) {
      _selectedClarityMstID.value = code;
      _codeController.text = code.toString();
      _nameController.text = item.clarityName ?? '';
      _aliasNameController.text = item.clarityAlias ?? '';
      _sortIdController.text =
          item.sortID != null ? item.sortID.toString() : '';
      _isActive.value = item.active ?? true;
      _isPurchase.value = item.purchase ?? true;

      setState(() {
        _isFromEdit = true;
        _isEnabled = true;
      });

      _nameFocus.requestFocus();
    }
  }

  void _exitScreen() {
    tabController.closeCurrentTab();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDark = AppColors.isDark;

      return AppKeyboardShortcutHandler(
        onAdd: !_isEnabled ? () => _enableFields() : null,
        onSave: _isEnabled ? _handleSave : null,
        onDelete: (_isEnabled && _isFromEdit) ? _handleDelete : null,
        onCancel: (_isEnabled || _isFromEdit) ? _clearFormFields : null,
        onExit: _exitScreen,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              if (widget.showHeader) const Header(title: 'Clarity Master'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildFormCard(isDark),
                          const SizedBox(height: 12),
                          _buildActionBar(isDark),
                          const SizedBox(height: 14),
                          _buildDirectoryCard(isDark),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildFormCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.visibility_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Clarity Details',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (_isFromEdit)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.warning),
                  ),
                  child: Text(
                    'EDIT MODE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.warning,
                    ),
                  ),
                ),
            ],
          ),
          Divider(height: 24, color: AppColors.borderLight),

          LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 650;

              // Widgets
              final codeWidget = SizedBox(
                width: isWide ? 90 : null,
                child: AppTextField(
                  label: 'Code',
                  controller: _codeController,
                  enabled: false,
                  hintText: 'Auto',
                ),
              );

              final nameWidget = AppTextField(
                label: 'Clarity Name *',
                controller: _nameController,
                focusNode: _nameFocus,
                enabled: _isEnabled,
                hintText: 'e.g. FL, IF, VVS',
                onFieldSubmitted: (_) => _aliasNameFocus.requestFocus(),
              );

              final aliasNameWidget = AppTextField(
                label: 'Alias Name',
                controller: _aliasNameController,
                focusNode: _aliasNameFocus,
                enabled: _isEnabled,
                hintText: 'e.g. VVS-MOD',
                onFieldSubmitted: (_) => _sortIdFocus.requestFocus(),
              );

              final sortIdWidget = SizedBox(
                width: isWide ? 120 : null,
                child: AppTextField(
                  label: 'Sort ID',
                  controller: _sortIdController,
                  focusNode: _sortIdFocus,
                  enabled: _isEnabled,
                  hintText: 'e.g. 1',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onFieldSubmitted: (_) => _handleSave(),
                ),
              );

              final activeWidget = Obx(
                () => InkWell(
                  onTap: _isEnabled
                      ? () => _isActive.value = !_isActive.value
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _isActive.value,
                        onChanged: _isEnabled
                            ? (val) => _isActive.value = val ?? true
                            : null,
                        activeColor: AppColors.primary,
                      ),
                      Text(
                        'Active',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _isEnabled
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final purchaseWidget = Obx(
                () => InkWell(
                  onTap: _isEnabled
                      ? () => _isPurchase.value = !_isPurchase.value
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _isPurchase.value,
                        onChanged: _isEnabled
                            ? (val) => _isPurchase.value = val ?? true
                            : null,
                        activeColor: AppColors.primary,
                      ),
                      Text(
                        'Purchase',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _isEnabled
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );

              if (isWide) {
                return Column(
                  children: [
                    // Row 1: Code, Name, Alias Name
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        codeWidget,
                        const SizedBox(width: 14),
                        Expanded(flex: 3, child: nameWidget),
                        const SizedBox(width: 14),
                        Expanded(flex: 2, child: aliasNameWidget),
                        const SizedBox(width: 14),
                        sortIdWidget,
                        const SizedBox(width: 14),
                        activeWidget,
                        const SizedBox(width: 14),
                        purchaseWidget,
                      ],
                    ),
                  ],
                );
              } else {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    codeWidget,
                    const SizedBox(height: 12),
                    nameWidget,
                    const SizedBox(height: 12),
                    aliasNameWidget,
                    const SizedBox(height: 12),
                    sortIdWidget,
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: activeWidget),
                        const SizedBox(width: 10),
                        Expanded(child: purchaseWidget),
                      ],
                    ),
                  ],
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          if (!_isEnabled)
            AppButton(
              text: 'Add',
              focusNode: _toolbarAddFocus,
              icon: Icons.add_rounded,
              variant: AppButtonVariant.primary,
              onPressed: () => _enableFields(),
            ),
          const SizedBox(width: 8),
          if (_isEnabled) ...[
            AppButton(
              text: _isFromEdit ? 'Update' : 'Save',
              icon: Icons.save_rounded,
              variant: AppButtonVariant.primary,
              onPressed: _handleSave,
            ),
            const SizedBox(width: 8),
            if (_isFromEdit) ...[
              AppButton(
                text: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: AppButtonVariant.danger,
                onPressed: _handleDelete,
              ),
              const SizedBox(width: 8),
            ],
            AppButton(
              text: 'Cancel',
              icon: Icons.clear_rounded,
              variant: AppButtonVariant.secondary,
              onPressed: cancelThenFocusAdd(this, _toolbarAddFocus, _clearFormFields),
            ),
            const SizedBox(width: 8),
          ],
          AppButton(
            text: 'Exit',
            icon: Icons.close_rounded,
            variant: AppButtonVariant.danger,
            onPressed: _exitScreen,
          ),
          const Spacer(),
          Obx(() {
            final isLoading = defaultController.isLoading.value ||
                defaultController.isDeleteLoading.value;
            if (isLoading) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CupertinoActivityIndicator(radius: 8),
                  const SizedBox(width: 8),
                  Text(
                    'Processing...',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
    );
  }

  Widget _buildDirectoryCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.list_alt_rounded,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  'Existing Clarity Records',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Obx(
                  () => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Total: ${defaultController.clarityModelList.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.borderLight),
          SizedBox(
            height: 380,
            child: Obx(
              () => AppDataGrid(
                controller: _dataGridController,
                source:
                    ClarityDataGridSource(defaultController.clarityModelList),
                columnWidthMode: ColumnWidthMode.fill,
                rowHeight: 30,
                headerRowHeight: 34,
                allowSorting: true,
                allowMultiColumnSorting: true,
                showSortNumbers: true,
                allowFiltering: true,
                allowColumnsResizing: true,
                selectionMode: SelectionMode.single,
                // Clicking the row that is already selected does not fire
                // onSelectionChanged, so load that row again here.
                onCellTap: (details) {
                  final int dataRowIndex = details.rowColumnIndex.rowIndex - 1;
                  final selected = _dataGridController.selectedRow;
                  if (dataRowIndex >= 0 &&
                      selected != null &&
                      _dataGridController.selectedIndex == dataRowIndex) {
                    _loadFromRow(selected);
                  }
                },
                onSelectionChanged: (addedRows, _) {
                  if (addedRows.isNotEmpty) {
                    _loadFromRow(addedRows.first);
                  }
                },
                columns: <GridColumn>[
                  GridColumn(
                    columnName: 'Code',
                    width: 90,
                    label: _gridHeader('Code', alignment: Alignment.center),
                  ),
                  GridColumn(
                    columnName: 'Name',
                    label: _gridHeader('Clarity Name',
                        alignment: Alignment.centerLeft),
                  ),
                  GridColumn(
                    columnName: 'Alias Name',
                    width: 140,
                    label: _gridHeader('Alias Name',
                        alignment: Alignment.centerLeft),
                  ),
                  GridColumn(
                    columnName: 'Sort ID',
                    width: 100,
                    label: _gridHeader('Sort ID', alignment: Alignment.center),
                  ),
                  GridColumn(
                    columnName: 'Active',
                    width: 90,
                    label: _gridHeader('Active', alignment: Alignment.center),
                  ),
                  GridColumn(
                    columnName: 'Purchase',
                    width: 90,
                    label: _gridHeader('Purchase', alignment: Alignment.center),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gridHeader(String text, {Alignment alignment = Alignment.center}) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
