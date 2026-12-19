import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:real_web_rough_entry_system/app_theme.dart';

/// Shows the themed "Add More Entry?" confirm popup used by every form that
/// adds rows to an item grid.
///
/// Returns `true` for Yes (add another row) and `false` for No (move on).
///
/// Keyboard:
///  * Enter / Numpad Enter / Space - presses the highlighted button (Yes by default)
///  * Left / Right / Up / Down / Tab - moves between Yes and No
///  * Y / N - Yes / No directly
///  * Esc - No
///
/// The caller decides where focus goes after the popup closes, e.g.
/// ```dart
/// final bool more = await showAddMoreEntryDialog();
/// focusAfterDialog(more ? _typeFocus : _footerFirstFocus);
/// ```
Future<bool> showAddMoreEntryDialog({
  String title = 'Add More Entry?',
  String message = 'Do you want to add one more entry?',
}) async {
  if (Get.overlayContext == null) return true;
  final bool? result = await Get.dialog<bool>(
    _AddMoreEntryDialog(title: title, message: message),
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.35),
  );
  return result ?? false;
}

/// Puts focus on [node] once the popup's route is gone. Flutter puts focus
/// back on whatever had it before the popup, so this waits a frame (plus a
/// short delay for dropdown overlays) before moving it where we want.
/// If [node] can't take focus (e.g. disabled or not on screen), the first
/// node in [fallbacks] that can is used instead.
void focusAfterDialog(FocusNode? node, {List<FocusNode?> fallbacks = const []}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future.delayed(const Duration(milliseconds: 60), () {
      for (final FocusNode? n in [node, ...fallbacks]) {
        if (n != null && n.context != null && n.canRequestFocus) {
          n.requestFocus();
          return;
        }
      }
    });
  });
}

class _AddMoreEntryDialog extends StatefulWidget {
  final String title;
  final String message;

  const _AddMoreEntryDialog({required this.title, required this.message});

  @override
  State<_AddMoreEntryDialog> createState() => _AddMoreEntryDialogState();
}

class _AddMoreEntryDialogState extends State<_AddMoreEntryDialog> {
  final FocusNode _yesFocus = FocusNode(debugLabel: 'addMoreYes');
  final FocusNode _noFocus = FocusNode(debugLabel: 'addMoreNo');
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _yesFocus.addListener(_rebuild);
    _noFocus.addListener(_rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _yesFocus.requestFocus();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _yesFocus.removeListener(_rebuild);
    _noFocus.removeListener(_rebuild);
    _yesFocus.dispose();
    _noFocus.dispose();
    super.dispose();
  }

  void _close(bool value) {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop(value);
  }

  void _toggle() {
    if (_noFocus.hasFocus) {
      _yesFocus.requestFocus();
    } else {
      _noFocus.requestFocus();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      // Swallow key-ups too, so the Enter that added the row (whose key-up
      // lands here) never reaches the form behind the popup.
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (event is KeyRepeatEvent &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      // A held Enter must not answer the popup by itself.
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _close(!_noFocus.hasFocus);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.keyN) {
      _close(false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyY) {
      _close(true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.tab) {
      _toggle();
      return KeyEventResult.handled;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Focus(
        onKeyEvent: _onKey,
        child: Dialog(
          backgroundColor: AppColors.cardBg,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.borderLight),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360, minWidth: 300),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: Text(
                    'Real Soft',
                    style: TextStyle(
                      color: AppColors.isDark
                          ? const Color(0xFF0F172A)
                          : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                // Body
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.infoBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.question_mark_rounded,
                            color: AppColors.info, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.message,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Buttons
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: _DialogButton(
                          label: 'Yes',
                          hint: 'Enter',
                          focusNode: _yesFocus,
                          autofocus: true,
                          onPressed: () => _close(true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DialogButton(
                          label: 'No',
                          hint: 'Esc',
                          focusNode: _noFocus,
                          onPressed: () => _close(false),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String label;
  final String hint;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final bool autofocus;

  const _DialogButton({
    required this.label,
    required this.hint,
    required this.focusNode,
    required this.onPressed,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool focused = focusNode.hasFocus;
    final Color onPrimary =
        AppColors.isDark ? const Color(0xFF0F172A) : Colors.white;

    // The focused button is shown filled, so the user always sees which
    // one Enter will press.
    final Color bg = focused
        ? AppColors.primary
        : (AppColors.isDark ? AppColors.inputBg : Colors.white);
    final Color fg = focused ? onPrimary : AppColors.textPrimary;
    final Color borderColor = focused
        ? AppColors.primaryDark
        : (AppColors.isDark ? AppColors.borderLight : AppColors.border);

    return SizedBox(
      height: 38,
      child: TextButton(
        focusNode: focusNode,
        autofocus: autofocus,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: borderColor, width: focused ? 2 : 1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              '($hint)',
              style: TextStyle(
                fontSize: 11,
                color: fg.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
