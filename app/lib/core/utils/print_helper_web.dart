import 'dart:typed_data';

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
  await Printing.layoutPdf(
    name: title,
    onLayout: (format) => _buildPdfBytes(
      title: title,
      fields: fields,
      sections: sections,
      tables: tables,
      wideLandscape: wideLandscape,
      pageFormat: _effectivePageFormat(
        baseFormat: format,
        landscape: landscape,
        wideLandscape: wideLandscape,
      ),
    ),
  );
  return true;
}

Future<Uint8List> _buildPdfBytes({
  required String title,
  required List<MapEntry<String, String>> fields,
  required List<PrintSection> sections,
  required List<PrintTable> tables,
  required bool wideLandscape,
  required PdfPageFormat pageFormat,
}) async {
  await pdfDefaultTheme();
  final normalizedSections = sections.isNotEmpty
      ? sections
      : [PrintSection(title: 'Details', fields: fields)];

  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: pageFormat,
      margin: pw.EdgeInsets.all(wideLandscape ? 16 : 28),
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

  return Uint8List.fromList(await doc.save());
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
