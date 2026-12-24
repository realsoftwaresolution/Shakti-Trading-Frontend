import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Puts keyboard focus on [node] (the bottom toolbar "+ Add" button) once the
/// form has been built, so the user can press Enter to start a new entry.
///
/// Call it from `initState()`. It runs once, when the form opens. It does
/// nothing if the form was closed, if a dialog is on top, if the button is
/// not on screen (e.g. hidden or disabled) or if the user already put focus
/// in a field during the short delay.
void focusAddButtonOnOpen(State state, FocusNode node) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // Small delay so the tab / layout settles (same as the other focus calls).
    Future.delayed(const Duration(milliseconds: 150), () {
      if (!state.mounted) return;
      if (node.context == null || !node.canRequestFocus) return;
      final route = _routeOf(node);
      if (route != null && !route.isCurrent) return;

      // Respect a click / typing that already happened in this form.
      final current = FocusManager.instance.primaryFocus;
      final formContext = state.context;
      if (current != null &&
          current.context != null &&
          current != node &&
          _isInside(current.context!, formContext) &&
          current.context!.findAncestorWidgetOfExactType<EditableText>() != null) {
        return;
      }
      node.requestFocus();
    });
  });
}

/// The page [node]'s button is on.
///
/// Looked up from the button, not from the form: `ModalRoute.of` rebuilds the
/// widget it is asked from every time a popup opens or closes. Asked from the
/// form, closing the column filter popup rebuilt the whole search list and
/// the filter just picked was lost.
ModalRoute<dynamic>? _routeOf(FocusNode node) => ModalRoute.of(node.context!);

bool _isInside(BuildContext child, BuildContext parent) {
  if (child == parent) return true;
  bool found = false;
  child.visitAncestorElements((e) {
    if (e == parent) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

/// Wraps the toolbar Cancel button's action: runs [cancel], then puts focus
/// on the toolbar "+ Add" button ([node]), so Enter starts a new entry.
/// Returns null when [cancel] is null, so a disabled Cancel stays disabled.
VoidCallback? cancelThenFocusAdd(
    State state, FocusNode node, VoidCallback? cancel) {
  if (cancel == null) return null;
  return () {
    cancel();
    focusAddButtonAfterCancel(state, node);
  };
}

/// Focuses [node] after a Cancel. If Cancel opened a popup (e.g. a confirm),
/// waits until it is closed first. Skipped when the + Add button can't take
/// focus (e.g. the user chose not to cancel and the form is still in edit).
Future<void> focusAddButtonAfterCancel(State state, FocusNode node) async {
  // Let Cancel's own setState / popup happen first.
  await Future.delayed(const Duration(milliseconds: 50));
  while (state.mounted && Get.isDialogOpen == true) {
    await Future.delayed(const Duration(milliseconds: 100));
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future.delayed(const Duration(milliseconds: 60), () {
      if (!state.mounted) return;
      if (node.context == null || !node.canRequestFocus) return;
      final route = _routeOf(node);
      if (route != null && !route.isCurrent) return;
      node.requestFocus();
    });
  });
  WidgetsBinding.instance.scheduleFrame();
}
