import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';

/// The text field under a column name of a table (its look and clicks only).
class ColumnSearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const ColumnSearchField({
    super.key,
    required this.controller,
    this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  /// Keys pressed in the field are only for the field. Search screens have one
  /// letter shortcuts (E / Esc closes the list, F, R, Enter opens the row) and
  /// the grid moves its row with arrows, Enter and Tab: none of them may see it.
  static KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.tab) {
      if (event is! KeyUpEvent) {
        keys.isShiftPressed ? node.previousFocus() : node.nextFocus();
      }
      return KeyEventResult.handled;
    }
    // Close tab (Ctrl / Alt + W) and side bar (Ctrl / Alt + B) of the main window.
    if ((keys.isControlPressed || keys.isAltPressed) &&
        (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.keyB)) {
      return KeyEventResult.ignored;
    }
    // Not "handled": the browser still has to write the letter.
    return KeyEventResult.skipRemainingHandlers;
  }

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: color),
        );

    return Listener(
      // The grid's header waits for a double click (it sorts the column). Do
      // not let it hold back or take clicks made in the text field.
      onPointerUp: (event) => scheduleMicrotask(
          () => GestureBinding.instance.gestureArena.release(event.pointer)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onKey,
            // Cursor keys and Ctrl + A of a text field work through these;
            // the app's own ones are above and do not get the key any more.
            child: DefaultTextEditingShortcuts(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                maxLines: 1,
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surface,
                  hoverColor: Colors.transparent,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  border: border(AppColors.border),
                  enabledBorder: border(value.text.isEmpty ? AppColors.border : AppColors.primary),
                  focusedBorder: border(AppColors.primary),
                  suffixIconConstraints: const BoxConstraints(maxWidth: 20, maxHeight: 24),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : InkWell(
                          canRequestFocus: false,
                          onTap: onClear,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Icon(Icons.close, size: 13, color: AppColors.textSecondary),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [ColumnSearchField] for the report tables that are not an AppDataGrid. The
/// report keeps the text, so it is still there after the field was scrolled
/// out of view.
class ReportColumnSearch extends StatefulWidget {
  final double width;
  final String text;
  final ValueChanged<String> onChanged;

  const ReportColumnSearch({super.key, required this.width, required this.text, required this.onChanged});

  @override
  State<ReportColumnSearch> createState() => _ReportColumnSearchState();
}

class _ReportColumnSearchState extends State<ReportColumnSearch> {
  late final TextEditingController _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(covariant ReportColumnSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Cleared by the screen's Clear button.
    if (widget.text != _controller.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        height: 28,
        child: ColumnSearchField(
          controller: _controller,
          onChanged: widget.onChanged,
          onClear: () {
            _controller.clear();
            widget.onChanged('');
          },
        ),
      );
}

/// Whether [typed] is found in a cell that shows [shown] (upper or lower case
/// does not matter). For a number pass its [value]: 1,234.500 is found by
/// 1234.5, by 1,234.50 and by 34.
bool columnTextFound(String typed, String shown, [num? value]) {
  final q = typed.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (value == null) return shown.toLowerCase().contains(q);
  final plain = q.replaceAll(',', '');
  final text = shown.replaceAll(',', '').toLowerCase();
  if (text.startsWith(plain) || (value < 0 && text.startsWith('-$plain'))) return true;
  // 12. or 12.50 can only be the start of a number
  if (plain.contains('.') && (plain.endsWith('.') || plain.endsWith('0'))) return false;
  return value.toString().contains(plain);
}

/// Text of the filled fields for the export heading (same words as for a grid).
/// [typed]: column (or '<group>|<column>') -> text; [labelOf] gives its title.
String typedFilterText(Map<String, String> typed, String Function(String column) labelOf) {
  final columns = {
    for (final e in typed.entries)
      if (e.value.trim().isNotEmpty) labelOf(e.key.split('|').last),
  };
  return columns.isEmpty ? '' : 'Column filter: ${columns.join(', ')}';
}
