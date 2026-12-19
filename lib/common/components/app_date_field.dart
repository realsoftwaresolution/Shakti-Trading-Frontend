import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:real_web_rough_entry_system/common/components/app_text_field.dart';

/// Date field that accepts BOTH typing and the calendar picker.
///
/// Typing (format dd-MM-yyyy):
///   * Only digits are accepted; "-" is inserted automatically
///     (type 16122026 -> 16-12-2026). "/", "." and "-" typed by the user are
///     treated as separators, so 1/2/2026 -> 01-02-2026.
///   * Short forms are completed on Enter / Tab / leaving the field:
///       16        -> 16-<current month>-<current year>
///       16-12     -> 16-12-<current year>
///       16-12-26  -> 16-12-2026
///   * An invalid date (31-02-2026, 45-13-2026 ...) is not accepted:
///     on Enter the field stays focused and shows a message; when leaving the
///     field the last valid date is restored.
///
/// Calendar: click the calendar icon on the right, or press Space / Alt+Down
/// while the field has focus.
///
/// The shown text stays in [controller] (dd-MM-yyyy), exactly like the old
/// read-only date fields, and every accepted date is reported through
/// [onDateChanged].
class AppDateField extends StatefulWidget {
  final String? label;
  final TextEditingController controller;
  final FocusNode? focusNode;

  /// Focus moves here after Enter (and after picking from the calendar when
  /// [moveNextOnPick] is true). Ignored if [onSubmitted] is given.
  final FocusNode? nextFocusNode;

  /// Called after Enter with a valid date, instead of moving to [nextFocusNode].
  final VoidCallback? onSubmitted;

  /// Called with the accepted date (null only when [allowEmpty] and cleared).
  final ValueChanged<DateTime?>? onDateChanged;

  final bool enabled;
  final bool allowEmpty;
  final bool moveNextOnPick;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final Widget? prefixIcon;
  final String? hintText;
  final double? width;

  /// Separator shown between day, month and year ("-" -> dd-MM-yyyy,
  /// "/" -> dd/MM/yyyy). Typing accepts "-", "/" and "." either way.
  final String separator;

  const AppDateField({
    super.key,
    required this.controller,
    this.label,
    this.focusNode,
    this.nextFocusNode,
    this.onSubmitted,
    this.onDateChanged,
    this.enabled = true,
    this.allowEmpty = false,
    this.moveNextOnPick = true,
    this.firstDate,
    this.lastDate,
    this.prefixIcon,
    this.hintText,
    this.width,
    this.separator = '-',
  });

  static final DateFormat displayFormat = DateFormat('dd-MM-yyyy');

  DateFormat get _format => DateFormat('dd${separator}MM${separator}yyyy');

  /// Parses dd-MM-yyyy (and the short forms above). Returns null if invalid.
  static DateTime? parse(String text, {DateTime? now}) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final parts = t.split(RegExp(r'[-/.]')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty || parts.length > 3) return null;
    if (parts.any((p) => int.tryParse(p) == null)) return null;

    // Also accept yyyy-MM-dd (some saved values come back in that form).
    if (parts.length == 3 && parts[0].length == 4) {
      final y = int.parse(parts[0]), m = int.parse(parts[1]), d = int.parse(parts[2]);
      final iso = DateTime(y, m, d);
      if (m < 1 || m > 12 || iso.month != m || iso.day != d) return null;
      return iso;
    }

    final today = now ?? DateTime.now();
    final day = int.parse(parts[0]);
    final month = parts.length > 1 ? int.parse(parts[1]) : today.month;
    int year;
    if (parts.length > 2) {
      final y = parts[2];
      if (y.length == 2) {
        year = 2000 + int.parse(y);
      } else if (y.length == 4) {
        year = int.parse(y);
      } else {
        return null;
      }
    } else {
      year = today.year;
    }

    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    // Rejects 31-02, 31-04 etc. (DateTime would roll them over).
    if (date.year != year || date.month != month || date.day != day) return null;
    return date;
  }

  @override
  State<AppDateField> createState() => _AppDateFieldState();
}

class _AppDateFieldState extends State<AppDateField> {
  FocusNode? _ownFocusNode;
  FocusNode get _focusNode => widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  /// Last text that was a valid date (restored if the user leaves an invalid one).
  String _lastValidText = '';
  bool _pickerOpen = false;

  DateTime get _first => widget.firstDate ?? DateTime(2000);
  DateTime get _last => widget.lastDate ?? DateTime(2101);

  @override
  void initState() {
    super.initState();
    _lastValidText = widget.controller.text;
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant AppDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldNode = oldWidget.focusNode ?? _ownFocusNode;
    if (oldNode != _focusNode) {
      oldNode?.removeListener(_onFocusChange);
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      // Text may have been set by the screen (new entry / edit load).
      _lastValidText = widget.controller.text;
      // Select everything so a new date can simply be typed over the old one.
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    } else if (!_pickerOpen && widget.enabled) {
      // Empty on leave: leave it alone (the screen may have just cleared the form).
      if (widget.controller.text.trim().isEmpty && !widget.allowEmpty) return;
      if (!_commit(showError: false)) {
        widget.controller.text = _lastValidText;
        _showMessage('Invalid date. Previous date restored.');
      }
    }
  }

  bool _inRange(DateTime d) => !d.isBefore(_first) && !d.isAfter(_last);

  /// Validates the typed text. On success formats it, reports it and returns true.
  bool _commit({required bool showError}) {
    final text = widget.controller.text.trim();
    if (text.isEmpty) {
      if (widget.allowEmpty) {
        if (_lastValidText.isNotEmpty) widget.onDateChanged?.call(null);
        _lastValidText = '';
        return true;
      }
      if (showError) _showMessage('Please enter a date (dd-mm-yyyy).');
      return false;
    }

    final date = AppDateField.parse(text);
    if (date == null) {
      if (showError) _showMessage('Invalid date "$text". Use dd-mm-yyyy.');
      return false;
    }
    if (!_inRange(date)) {
      if (showError) {
        _showMessage('Date must be between ${widget._format.format(_first)} '
            'and ${widget._format.format(_last)}.');
      }
      return false;
    }

    final formatted = widget._format.format(date);
    if (widget.controller.text != formatted) {
      widget.controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    // Only report real changes (e.g. tabbing through Inv Date must not
    // recalculate a Due Date that was loaded for edit).
    final changed = formatted != _lastValidText;
    _lastValidText = formatted;
    if (changed) widget.onDateChanged?.call(date);
    return true;
  }

  void _goNext() {
    if (widget.onSubmitted != null) {
      widget.onSubmitted!();
    } else if (widget.nextFocusNode != null) {
      widget.nextFocusNode!.requestFocus();
    } else {
      FocusScope.of(context).nextFocus();
    }
  }

  void _handleEnter() {
    if (_commit(showError: true)) {
      _goNext();
    } else {
      _focusNode.requestFocus();
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
  }

  Future<void> _openPicker() async {
    if (!widget.enabled || _pickerOpen) return;
    DateTime initial = AppDateField.parse(widget.controller.text) ??
        AppDateField.parse(_lastValidText) ??
        DateTime.now();
    if (initial.isBefore(_first)) initial = _first;
    if (initial.isAfter(_last)) initial = _last;

    _pickerOpen = true;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _first,
      lastDate: _last,
    );
    _pickerOpen = false;
    if (!mounted) return;

    if (picked != null) {
      final formatted = widget._format.format(picked);
      widget.controller.text = formatted;
      _lastValidText = formatted;
      widget.onDateChanged?.call(picked);
      Future.delayed(const Duration(milliseconds: 50), () {
        if (!mounted) return;
        if (widget.moveNextOnPick) {
          _goNext();
        } else {
          _focusNode.requestFocus();
        }
      });
    } else {
      Future.delayed(const Duration(milliseconds: 50), () {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  void _showMessage(String msg) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        width: 360,
        duration: const Duration(seconds: 2),
      ));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !widget.enabled) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      _handleEnter();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space ||
        (key == LogicalKeyboardKey.arrowDown && HardwareKeyboard.instance.isAltPressed)) {
      _openPicker();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: AppTextField(
        label: widget.label,
        controller: widget.controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
        width: widget.width,
        hintText: widget.hintText ?? 'dd${widget.separator}mm${widget.separator}yyyy',
        keyboardType: TextInputType.datetime,
        inputFormatters: [DateTextInputFormatter(separator: widget.separator)],
        prefixIcon: widget.prefixIcon ?? const Icon(Icons.calendar_today_rounded, size: 16),
        onFieldSubmitted: (_) => _handleEnter(),
        suffixIcon: widget.enabled
            ? ExcludeFocus(
                child: IconButton(
                  tooltip: 'Open calendar (Space)',
                  icon: const Icon(Icons.event_rounded, size: 16),
                  padding: EdgeInsets.zero,
                  splashRadius: 16,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: _openPicker,
                ),
              )
            : null,
      ),
    );
  }
}

/// Keeps input as dd-MM-yyyy: digits only, "-" inserted automatically,
/// "/", "." or "-" typed by the user close the current part early
/// (1/2/2026 -> 01-02-2026).
class DateTextInputFormatter extends TextInputFormatter {
  static const List<int> _maxLen = [2, 2, 4];

  /// Separator written between the parts ("-" or "/").
  final String separator;

  DateTextInputFormatter({this.separator = '-'});

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text;
    final cursor = newValue.selection.baseOffset < 0
        ? raw.length
        : newValue.selection.baseOffset.clamp(0, raw.length);

    final segments = <String>[''];
    int digitsBeforeCursor = 0;
    bool trailingSeparator = false;

    for (int i = 0; i < raw.length; i++) {
      final code = raw.codeUnitAt(i);
      final ch = raw[i];
      if (code >= 48 && code <= 57) {
        int idx = segments.length - 1;
        if (segments[idx].length >= _maxLen[idx]) {
          if (idx >= 2) continue; // year already has 4 digits
          segments.add('');
          idx++;
        }
        segments[idx] += ch;
        trailingSeparator = false;
        if (i < cursor) digitsBeforeCursor++;
      } else if (ch == '-' || ch == '/' || ch == '.') {
        final idx = segments.length - 1;
        if (segments[idx].isNotEmpty && idx < 2) {
          segments.add('');
          trailingSeparator = true;
        }
      }
    }

    // A one-digit day/month that was closed by a separator gets a leading 0.
    int digitsSoFar = 0;
    for (int i = 0; i < segments.length - 1 && i < 2; i++) {
      if (segments[i].length == 1) {
        if (digitsBeforeCursor > digitsSoFar) digitsBeforeCursor++;
        segments[i] = '0${segments[i]}';
      }
      digitsSoFar += segments[i].length;
    }

    String text = segments.where((s) => s.isNotEmpty).join(separator);
    if (trailingSeparator && text.isNotEmpty) text += separator;

    int offset;
    if (cursor >= raw.length) {
      offset = text.length;
    } else {
      offset = 0;
      int seen = 0;
      while (offset < text.length && seen < digitsBeforeCursor) {
        if (text[offset] != separator) seen++;
        offset++;
      }
    }

    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
