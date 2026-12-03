import 'package:flutter_test/flutter_test.dart';
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/utils/currency_formatter.dart';

// With no company loaded, every setting is the default 7.
void main() {
  test('report cells use the decimal settings by column', () {
    expect(Dec.formatCell('Iss Wt', 1.2345678), '1.2345678');
    expect(Dec.formatCell('Inv Amt Rs', 1234.5), '1,234.5000000');
    expect(Dec.formatCell('Due Days', 30), '30');
    expect(Dec.formatCell('Id', 12), '12');
    expect(Dec.formatCell('Party', 'ABC'), 'ABC');
  });
  test('currency formatter uses Amount Rs decimals', () {
    expect(CurrencyFormatter.formatInr(1234.5), '₹ 1,234.5000000');
    expect(CurrencyFormatter.formatInrCompact(250000), '₹ 2.50 L');
    expect(CurrencyFormatter.formatInrCompact(12.5), '₹ 12.5000000');
  });
  test('payment grid columns', () {
    expect(Dec.formatCell('Jama AmtRs', 100.5), '100.5000000');
    expect(Dec.formatCell('Cr Rs', 2), '2.0000000');
    expect(Dec.formatCell('Late Days', 4.5), '4.5');
    expect(Dec.formatCell('Rate Type', 'RS'), 'RS');
    expect(Dec.formatSummary('Closing Rs', '1234.5'), '1,234.5000000');
    expect(Dec.formatSummary('Id', '7'), '7');
    expect(Dec.formatSummary(null, 'Total'), 'Total');
  });
}
