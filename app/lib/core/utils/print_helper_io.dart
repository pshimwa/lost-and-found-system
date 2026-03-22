import 'dart:io';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'print_helper_models.dart';

Future<bool> printDetails({
  required String title,
  List<MapEntry<String, String>> fields = const [],
  List<PrintSection> sections = const [],
  List<PrintTable> tables = const [],
  bool landscape = false,
  bool wideLandscape = false,
}) async {
  try {
    await Printing.layoutPdf(
      name: title,
      onLayout: (format) => _buildPdfBytes(
        title: title,
        fields: fields,
        sections: sections,
        tables: tables,
        landscape: landscape,
        wideLandscape: wideLandscape,
        pageFormat: _effectivePageFormat(
          baseFormat: format,
          landscape: landscape,
          wideLandscape: wideLandscape,
        ),
      ),
    );
    return true;
  } on MissingPluginException {
    final bytes = await _buildPdfBytes(
      title: title,
      fields: fields,
      sections: sections,
      tables: tables,
      landscape: landscape,
      wideLandscape: wideLandscape,
      pageFormat: _effectivePageFormat(
        baseFormat: PdfPageFormat.a4,
        landscape: landscape,
        wideLandscape: wideLandscape,
      ),
    );
    return _openPdfFallback(title: title, bytes: bytes);
  } on UnsupportedError {
    final bytes = await _buildPdfBytes(
      title: title,
      fields: fields,
      sections: sections,
      tables: tables,
      landscape: landscape,
      wideLandscape: wideLandscape,
      pageFormat: _effectivePageFormat(
        baseFormat: PdfPageFormat.a4,
        landscape: landscape,
        wideLandscape: wideLandscape,
      ),
    );
    return _openPdfFallback(title: title, bytes: bytes);
  }
}

Future<Uint8List> _buildPdfBytes({
  required String title,
  required List<MapEntry<String, String>> fields,
  required List<PrintSection> sections,
  required List<PrintTable> tables,
  required bool landscape,
  required bool wideLandscape,
  required PdfPageFormat pageFormat,
}) async {
  final doc = pw.Document();
  final theme = await _loadPlatformTheme();
  final normalizedSections = sections.isNotEmpty
      ? sections
      : [PrintSection(title: 'Details', fields: fields)];

  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      margin: pw.EdgeInsets.all(wideLandscape ? 16 : 28),
      theme: theme,
      build: (context) => [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 18),
        ...normalizedSections.expand((section) => [
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                color: PdfColors.blue50,
                child: pw.Text(
                  section.title,
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.blueGrey100, width: 0.8),
                columnWidths: const {
                  0: pw.FlexColumnWidth(1.8),
                  1: pw.FlexColumnWidth(3.2),
                },
                children: section.fields.map((field) {
                  return pw.TableRow(
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        color: PdfColors.blue50,
                        child: pw.Text(
                          field.key,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(10),
                        child: pw.Text(
                          field.value.isEmpty ? '-' : field.value,
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
              pw.SizedBox(height: 14),
            ]),
        ...tables.expand((table) => [
              if ((table.title ?? '').trim().isNotEmpty)
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  color: PdfColors.blue50,
                  child: pw.Text(
                    table.title!.trim(),
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              pw.TableHelper.fromTextArray(
                headers: table.columns,
                data: table.rows,
                border: pw.TableBorder.all(color: PdfColors.blueGrey100, width: 0.8),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue50),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: table.headerFontSize ?? (wideLandscape ? 7.5 : 9),
                ),
                cellStyle: pw.TextStyle(fontSize: table.cellFontSize ?? (wideLandscape ? 7.0 : 8.5)),
                cellPadding: pw.EdgeInsets.all(wideLandscape ? 4 : 6),
                headerPadding: pw.EdgeInsets.all(wideLandscape ? 5 : 7),
                columnWidths: table.columnFlexes == null
                    ? null
                    : {
                        for (var i = 0; i < table.columnFlexes!.length; i++)
                          i: pw.FlexColumnWidth(table.columnFlexes![i]),
                      },
              ),
              pw.SizedBox(height: 14),
            ]),
      ],
    ),
  );

  return doc.save();
}

PdfPageFormat _effectivePageFormat({
  required PdfPageFormat baseFormat,
  required bool landscape,
  required bool wideLandscape,
}) {
  if (wideLandscape || landscape) {
    return baseFormat.landscape;
  }
  return baseFormat;
}

Future<pw.ThemeData?> _loadPlatformTheme() async {
  final fontPairs = <List<String>>[
    if (Platform.isWindows) [r'C:\Windows\Fonts\arial.ttf', r'C:\Windows\Fonts\arialbd.ttf'],
    if (Platform.isMacOS) ['/System/Library/Fonts/Supplemental/Arial.ttf', '/System/Library/Fonts/Supplemental/Arial Bold.ttf'],
    if (Platform.isLinux) ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'],
  ];

  for (final pair in fontPairs) {
    final regular = File(pair[0]);
    final bold = File(pair[1]);
    if (await regular.exists() && await bold.exists()) {
      final regularBytes = await regular.readAsBytes();
      final boldBytes = await bold.readAsBytes();
      final baseFont = pw.Font.ttf(ByteData.view(regularBytes.buffer));
      final boldFont = pw.Font.ttf(ByteData.view(boldBytes.buffer));
      return pw.ThemeData.withFont(base: baseFont, bold: boldFont);
    }
  }

  await pdfDefaultTheme();
  return null;
}

Future<bool> _openPdfFallback({
  required String title,
  required Uint8List bytes,
}) async {
  try {
    final sanitized = title.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    final file = File('${Directory.systemTemp.path}\\$sanitized.pdf');
    await file.writeAsBytes(bytes, flush: true);

    if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', file.path]);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.run('open', [file.path]);
      return true;
    }
    if (Platform.isLinux) {
      await Process.run('xdg-open', [file.path]);
      return true;
    }
  } catch (_) {
    return false;
  }

  return false;
}
