import 'package:flutter/widgets.dart';

extension TextChangeListener on TextEditingController {
  /// Calls [onChange] only when the text itself changes.
  ///
  /// A plain addListener also runs when the cursor moves or the field gets
  /// focus. Rs <-> $ fields must not calculate then: entering Rate ($) after
  /// typing Rate Rs 3.556 turned it into 3.560 (0.0356 x 100).
  ///
  /// Returns the listener, for removeListener.
  VoidCallback addTextListener(VoidCallback onChange) {
    String last = text;
    void listener() {
      if (text == last) return;
      last = text;
      onChange();
    }

    addListener(listener);
    return listener;
  }
}
