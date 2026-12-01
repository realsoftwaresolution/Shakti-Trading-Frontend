import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:real_web_rough_entry_system/controllers/default_controller.dart';

/// Decimal places for Rate ₹, Rate $, Amount ₹, Amount $, Exchange Rate and Weight.
///
/// The values come from the selected company (Company Master:
/// RateRsDecimals, RateDollarDecimals, AmountRsDecimals, AmountDollarDecimals,
/// ExchangeRateDecimals, WeightDecimals - default 7, allowed 0 to 7). Every form uses them for:
///   * how many decimals can be typed       -> Dec.inputFormatter(Dec.rateRs)
///   * how many decimals are shown / saved  -> value.toStringAsFixed(Dec.rateRs)
///   * rounding inside calculations         -> Dec.round(value, Dec.rateRs)
///
/// When the company is changed or its settings are saved in Company Master,
/// DefaultController updates the values and all forms follow automatically.
class Dec {
  Dec._();

  /// Default when nothing is set (also the database default).
  static const int defaultDecimals = 7;

  /// Most decimals the database columns can store.
  static const int maxDecimals = 7;

  static DefaultController? get _c =>
      Get.isRegistered<DefaultController>() ? DefaultController.to : null;

  static int get rateRs => _c?.rateRsDecimals.value ?? defaultDecimals;
  static int get rateDollar => _c?.rateDollarDecimals.value ?? defaultDecimals;
  static int get amountRs => _c?.amountRsDecimals.value ?? defaultDecimals;
  static int get amountDollar => _c?.amountDollarDecimals.value ?? defaultDecimals;
  static int get exchangeRate => _c?.exchangeRateDecimals.value ?? defaultDecimals;
  /// Wt / Weight / Carats
  static int get weight => _c?.weightDecimals.value ?? defaultDecimals;

  /// Keeps a setting inside 0 - 7; anything empty / invalid becomes 7.
  static int clamp(dynamic value) {
    final int? n = value is int ? value : int.tryParse(value?.toString() ?? '');
    if (n == null) return defaultDecimals;
    if (n < 0) return 0;
    if (n > maxDecimals) return maxDecimals;
    return n;
  }

  /// Rounds [value] to [decimals] places (same rounding as the text shown).
  static double round(num value, int decimals) {
    final double v = value.toDouble();
    if (v.isNaN || v.isInfinite) return 0.0;
    return double.parse(v.toStringAsFixed(decimals));
  }

  static double roundRateRs(num v) => round(v, rateRs);
  static double roundRateDollar(num v) => round(v, rateDollar);
  static double roundAmountRs(num v) => round(v, amountRs);
  static double roundAmountDollar(num v) => round(v, amountDollar);
  static double roundExchangeRate(num v) => round(v, exchangeRate);
  static double roundWeight(num v) => round(v, weight);

  /// Thousands-separated number format with [decimals] places, e.g. 3 -> '#,##0.000'.
  static NumberFormat numberFormat(int decimals) =>
      NumberFormat(decimals > 0 ? '#,##0.${'0' * decimals}' : '#,##0');

  /// Decimal places for a grid column / field label such as 'Tot Wt',
  /// 'Exchange', 'Rate (\$)', 'Tot Amt Rs' or 'Final Amt D'.
  static int forLabel(String label) {
    final String l = label.toLowerCase();
    if (RegExp(r'wt|weight|carat|\bcts?\b').hasMatch(l)) return weight;
    if (RegExp(r'exchange|ex\.? ?rate|\$ ?rate|dollar ?rate').hasMatch(l)) return exchangeRate;
    final bool dollar = RegExp(r'\$|dollar|usd|(^|\s)d$').hasMatch(l);
    if (l.contains('rate')) return dollar ? rateDollar : rateRs;
    return dollar ? amountDollar : amountRs;
  }

  /// Zero written with [decimals] places, e.g. 3 -> "0.000", 0 -> "0".
  static String zero(int decimals) => 0.0.toStringAsFixed(decimals);

  /// Text field filter: digits and at most [decimals] digits after the point
  /// (no point at all when [decimals] is 0).
  /// Pass [allowNegative] for fields that may be below zero (e.g. round off).
  static TextInputFormatter inputFormatter(int decimals, {bool allowNegative = false}) =>
      _DecimalPlacesFormatter(decimals, allowNegative: allowNegative);
}

class _DecimalPlacesFormatter extends TextInputFormatter {
  _DecimalPlacesFormatter(this.decimals, {this.allowNegative = false});

  final int decimals;
  final bool allowNegative;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String text = newValue.text;
    if (text.isEmpty) return newValue;
    final String sign = allowNegative ? '-?' : '';
    final RegExp pattern = decimals <= 0
        ? RegExp('^$sign\\d*\$')
        : RegExp('^$sign\\d*\\.?\\d{0,$decimals}\$');
    return pattern.hasMatch(text) ? newValue : oldValue;
  }
}
