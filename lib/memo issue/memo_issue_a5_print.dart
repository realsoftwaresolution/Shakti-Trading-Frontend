import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
// ignore: implementation_imports
import 'package:pdf/src/priv.dart' show PdfDict, PdfNum, PdfName;
import 'package:pdf/widgets.dart' as pw;
import 'package:real_web_rough_entry_system/common/decimal_settings.dart';
import 'package:real_web_rough_entry_system/common/widgets.dart';
import 'package:real_web_rough_entry_system/memo%20issue/memo_issue_print_images.dart';

/// A5 landscape "approval memo" print for Memo Issue, laid out like the
/// Shakti Gems pre-printed memo. All positions below are in points, measured
/// from the sample memo (595.3 x 420.9 pt, i.e. one A5 landscape sheet).
class MemoIssueA5Print {
  // ---- Sample memo geometry (pt) ----
  static const double _w = 595.3;
  static const double _h = 420.9;

  /// Paper: A5 landscape (wide), text upright, like the ready-made memo paper.
  static final PdfPageFormat pageFormat = PdfPageFormat.a5.landscape;

  /// Number of copies. Written into the PDF (/ViewerPreferences /NumCopies),
  /// which Chrome's print window reads as the starting "Copies" value.
  static const int copies = 2;

  /// false = print only the values (party, broker, date, memo no, item rows)
  /// on the ready-made Shakti Gems A5 memo paper.
  /// true  = also print the full memo design (logo, boxes, headings ...).
  static const bool printBackground = false;

  /// Shift every printed value to line up with the ready-made paper (pt,
  /// 1 mm = 2.83 pt). Positive offsetX = right, positive offsetY = down,
  /// as seen with the memo the right way up.
  static const double offsetX = 0;
  static const double offsetY = 0;

  static const double _tblLeft = 28.7;
  static const double _tblRight = 566.4;
  static const double _tblTop = 181.9;
  static const double _tblHeadBottom = 205.1;
  static const double _tblBodyBottom = 342.4;
  static const double _tblBottom = 399.5;
  static const double _colCarats = 290.1; // Description | Carats
  static const double _colRate = 389.0; // Carats | Rate
  static const double _colRemarks = 487.9; // Rate | Remarks
  static const double _footSplit = 432.5; // Receiver | For SHAKTI GEMS

  static const double _rowHeight = 12.4;
  static const double _bodyTopPad = 4.0;

  /// Rows that fit in the body of one memo; more rows go to the next page.
  static int get rowsPerPage =>
      ((_tblBodyBottom - _tblHeadBottom - _bodyTopPad) / _rowHeight).floor();

  // ---- Sample memo colours ----
  static const PdfColor _bg = PdfColor.fromInt(0xFFE9F6FE);
  static const PdfColor _purple = PdfColor.fromInt(0xFF2F2483);
  static const PdfColor _grey = PdfColor.fromInt(0xFF575656);
  static const PdfColor _ink = PdfColor.fromInt(0xFF1E1E1E);

  /// [entries] are the Memo Issue screen rows (type, shape, charni, color,
  /// clarity, quality, wt, rateRs, rateDollar ...).
  /// [currency] is the memo's Rs / $ setting: 'RS' prints Rate Rs, '$' prints Rate $.
  Future<Uint8List> generate({
    required String partyName,
    required String brokerName,
    required DateTime memoDate,
    required String memoNo,
    required String currency,
    required List<Map<String, dynamic>> entries,
  }) async {
    final logo = pw.MemoryImage(memoLogoPng);
    final icons = pw.MemoryImage(memoContactIconsPng);
    _rupeeFont = pw.Font.ttf(ByteData.sublistView(memoRupeeFontTtf));

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      ),
    );

    final bool isDollar = currency.trim() == '\$';
    final rows = entries
        .map((e) => _PrintRow(
              description: _description(e),
              carats: Dec.text(e['wt'], Dec.weight, empty: ''),
              rate: _rate(isDollar ? e['rateDollar'] : (e['rateRs'] ?? e['rate']), isDollar),
            ))
        .toList();

    final perPage = rowsPerPage;
    final pageCount = rows.isEmpty ? 1 : (rows.length / perPage).ceil();
    final dateText = DateFormat('dd-MM-yyyy').format(memoDate);

    final memos = <pw.Widget>[];
    for (int p = 0; p < pageCount; p++) {
      final pageRows = rows.skip(p * perPage).take(perPage).toList();
      memos.add(_memo(
        logo: logo,
        icons: icons,
        partyName: partyName,
        brokerName: brokerName,
        dateText: dateText,
        memoNo: memoNo,
        isDollar: isDollar,
        rows: pageRows,
      ));
    }

    for (final memo in memos) {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.FittedBox(
            fit: pw.BoxFit.contain,
            child: pw.SizedBox(width: _w, height: _h, child: memo),
          ),
        ),
      );
    }

    // Print window presets: 2 copies, actual size (no "fit to page" shrink,
    // so the values stay lined up with the ready-made paper).
    doc.document.catalog.params['/ViewerPreferences'] = PdfDict.values({
      '/NumCopies': PdfNum(copies),
      '/PrintScaling': PdfName('/None'),
    });

    return doc.save();
  }

  late pw.Font _rupeeFont;

  /// "₹ 6.500" / "\$ 0.0700": decimal places of Company Master.
  static String _rate(dynamic v, bool isDollar) {
    final String raw = (v ?? '').toString().trim();
    if (double.tryParse(raw) == null) return raw;
    final int places = isDollar ? Dec.rateDollar : Dec.rateRs;
    return '${isDollar ? '\$' : '\u20B9'} ${Dec.text(raw, places)}';
  }

  /// POLISH/REJECTION | Shape | Charni | Color | Clarity
  /// ROUGH | Charni | Quality
  static String _description(Map<String, dynamic> e) {
    final String type = (e['type']?.toString().trim().isNotEmpty ?? false)
        ? e['type'].toString().trim()
        : 'ROUGH';

    String name(String key, String Function(dynamic) lookup) {
      final v = e[key];
      if (v == null || v.toString().trim().isEmpty) return '';
      final n = lookup(v).trim();
      return n == '-' ? '' : n;
    }

    final List<String> parts = type.toUpperCase() == 'ROUGH'
        ? [type, name('charni', getCharniName), name('quality', getQualityName)]
        // The type word (POLISH / POLISH/REJECTION) is not printed.
        : [
            name('shape', getShapeName),
            name('charni', getCharniName),
            name('color', getColorName),
            name('clarity', getClarityName),
          ];
    return parts.where((s) => s.isNotEmpty).join(' | ');
  }

  // ---------------------------------------------------------------------------

  pw.Widget _memo({
    required pw.MemoryImage logo,
    required pw.MemoryImage icons,
    required String partyName,
    required String brokerName,
    required String dateText,
    required String memoNo,
    required bool isDollar,
    required List<_PrintRow> rows,
  }) {
    const label = pw.TextStyle(fontSize: 8.82, color: _grey);
    final value = pw.TextStyle(fontSize: 9, color: _ink, fontWeight: pw.FontWeight.bold);
    const addr = pw.TextStyle(fontSize: 7.92, color: _grey);
    final addrBold = pw.TextStyle(fontSize: 7.92, color: _grey, fontWeight: pw.FontWeight.bold);
    final head = pw.TextStyle(fontSize: 8.82, color: PdfColors.white, fontWeight: pw.FontWeight.bold);
    final headSmall = pw.TextStyle(fontSize: 6.86, color: PdfColors.white, fontWeight: pw.FontWeight.bold);
    final headRate = pw.TextStyle(fontSize: 8.35, color: PdfColors.white, fontWeight: pw.FontWeight.bold);
    const foot = pw.TextStyle(fontSize: 7.84, color: _grey);
    final cell = pw.TextStyle(fontSize: 8, color: _ink, fontFallback: [_rupeeFont]);

    pw.Widget at(double left, double top, pw.Widget child) =>
        pw.Positioned(left: left, top: top, child: child);

    pw.Widget hLine(double x1, double x2, double y, {PdfColor color = _grey}) =>
        at(x1, y - 0.5, pw.Container(width: x2 - x1, height: 1, color: color));

    pw.Widget vLine(double x, double y1, double y2, {PdfColor color = _grey}) =>
        at(x - 0.5, y1, pw.Container(width: 1, height: y2 - y1, color: color));

    pw.Widget centered(double x1, double x2, double top, String text, pw.TextStyle style) =>
        at(x1, top, pw.SizedBox(width: x2 - x1, child: pw.Text(text, style: style, textAlign: pw.TextAlign.center)));

    pw.Widget oneLine(double left, double top, double width, String text, pw.TextStyle style,
            {pw.TextAlign align = pw.TextAlign.left}) =>
        at(left, top,
            pw.SizedBox(
              width: width,
              child: pw.Text(text, style: style, textAlign: align, maxLines: 1, overflow: pw.TextOverflow.clip),
            ));

    // Everything already printed on the ready-made memo paper.
    final fixed = <pw.Widget>[
      // Sheet background + outer border
      at(0, 0,
          pw.Container(
            width: _w,
            height: _h,
            decoration: pw.BoxDecoration(color: _bg, border: pw.Border.all(color: _grey, width: 1)),
          )),

      // Logo, name and tag line
      at(30.3, 18.4, pw.Image(logo, width: 316.8, height: 74.4)),

      // Address block
      at(393.9, 17.2, pw.Image(icons, width: 12.0, height: 54.0)),
      at(408.9, 21.7, pw.Text('EW - 5150/60, Bharat Diamond Bourse,', style: addr)),
      at(408.9, 34.6, pw.Text('BKC, Bandra (E), Mumbai - 400 051.', style: addr)),
      at(408.9, 47.4,
          pw.RichText(
              text: pw.TextSpan(style: addr, children: [
            const pw.TextSpan(text: '+91 22 4023 4176 / 77 '),
            pw.TextSpan(text: 'QBC : 6174 / 75', style: addrBold),
          ]))),
      at(408.9, 60.2, pw.Text('twaradiam2014@gmail.com', style: addr)),
      at(408.9, 73.0, pw.Text('GSTIN : 27AAZFS1335B1Z3', style: addrBold)),
      at(408.9, 85.9, pw.Text('State Code - 27  | State  - MAHARASHTRA', style: addr)),

      // Party box
      at(28.7, 96.9,
          pw.Container(
            width: 537.6,
            height: 66.3,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _grey, width: 1),
              borderRadius: pw.BorderRadius.circular(11),
            ),
          )),
      at(38.0, 105.8, pw.Text('M/S', style: label)),
      at(38.0, 125.8, pw.Text('Broker', style: label)),
      at(38.0, 145.7, pw.Text('Through', style: label)),
      at(409.6, 105.8, pw.Text('Date', style: label)),

      centered(0, _w, 169.4,
          'Please accept the following goods on approval for assortment or to show of Cut & Polished Diamonds', label),

      // Table: header band
      at(_tblLeft, _tblTop, pw.Container(width: _tblRight - _tblLeft, height: _tblHeadBottom - _tblTop, color: _purple)),
      vLine(_colCarats, _tblTop, _tblHeadBottom, color: PdfColors.white),
      vLine(_colRate, _tblTop, _tblHeadBottom, color: PdfColors.white),
      vLine(_colRemarks, _tblTop, _tblHeadBottom, color: PdfColors.white),
      centered(_tblLeft, _colCarats, 184.3, 'Description', head),
      centered(_tblLeft, _colCarats, 197.6, 'HSN CODE : 71023910', headSmall),
      centered(_colCarats, _colRate, 188.9, 'Carats', head),
      centered(_colRate, _colRemarks, 183.9, 'Rate Per Carat', headRate),
      centered(_colRate, _colRemarks, 194.8, isDollar ? 'U.S \$' : 'Rs.', headRate),
      centered(_colRemarks, _tblRight, 188.5, 'Remarks', head),

      // Table: body + footer grid
      at(_tblLeft, _tblTop,
          pw.Container(
            width: _tblRight - _tblLeft,
            height: _tblBottom - _tblTop,
            decoration: pw.BoxDecoration(border: pw.Border.all(color: _grey, width: 1)),
          )),
      vLine(_colCarats, _tblHeadBottom, _tblBodyBottom),
      vLine(_colRate, _tblHeadBottom, _tblBodyBottom),
      vLine(_colRemarks, _tblHeadBottom, _tblBodyBottom),
      hLine(_tblLeft, _tblRight, _tblBodyBottom),
      vLine(_footSplit, _tblBodyBottom, _tblBottom),

      // Footer: receiver side
      at(32.8, 346.1,
          pw.Row(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('I acknowledge receipt of the goods listed above ', style: foot),
              pw.Container(
                width: 2.2,
                height: 2.2,
                decoration: const pw.BoxDecoration(color: _grey, shape: pw.BoxShape.circle),
              ),
              pw.Text(' subject to the terms and conditions stated overleaf.', style: foot),
            ],
          )),
      hLine(35.3, 106.7, 387.1),
      at(33.9, 389.3, pw.Text("Receiver's Signature", style: foot)),

      // Footer: company side
      pw.Positioned(
        right: 33.0,
        top: 347.0,
        child: pw.RichText(
          text: pw.TextSpan(children: [
            const pw.TextSpan(text: 'For ', style: pw.TextStyle(fontSize: 12.5, color: _grey)),
            pw.TextSpan(
                text: 'SHAKTI GEMS',
                style: pw.TextStyle(fontSize: 12.5, color: _purple, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
      ),
      pw.Positioned(right: 32.6, top: 389.1, child: pw.Text('Partner / Authorised Signatory', style: foot)),
    ];

    // Values that change per memo.
    final values = <pw.Widget>[
      // Party and broker line up with the M/S and Broker labels.
      oneLine(80, 105.7, 320, partyName, value),
      oneLine(80, 125.7, 320, brokerName, value),
      oneLine(458, 105.5, 104, dateText, value),
      // The paper has no "Memo No" label, so it is printed with the value.
      at(409.6, 125.8, pw.Text('Memo No :', style: const pw.TextStyle(fontSize: 8.82, color: _ink))),
      oneLine(458, 125.5, 104, memoNo, value),
    ];

    // Item rows
    for (int i = 0; i < rows.length; i++) {
      final top = _tblHeadBottom + _bodyTopPad + i * _rowHeight;
      final r = rows[i];
      values
        ..add(oneLine(_tblLeft + 4, top, _colCarats - _tblLeft - 8, r.description, cell))
        // Carats and rate are centred in their columns.
        ..add(oneLine(_colCarats, top, _colRate - _colCarats, r.carats, cell, align: pw.TextAlign.center))
        ..add(oneLine(_colRate, top, _colRemarks - _colRate, r.rate, cell, align: pw.TextAlign.center));
      // Remarks stays empty.
    }

    return pw.Stack(children: [
      if (printBackground) ...fixed,
      // offsetX / offsetY nudge all values to line up with the paper.
      pw.Positioned(
        left: offsetX,
        top: offsetY,
        child: pw.SizedBox(width: _w, height: _h, child: pw.Stack(children: values)),
      ),
    ]);
  }
}

class _PrintRow {
  final String description;
  final String carats;
  final String rate;
  const _PrintRow({required this.description, required this.carats, required this.rate});
}
