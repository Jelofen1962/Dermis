import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'regions.dart';
import 'report.dart';

Future<Uint8List> createPdf(PhotoReport report, String manifest) async {
  final meta = jsonDecode(manifest) as Map<String, dynamic>;
  final classifiers = meta['classifiers'];
  final versions = {
    'YuNet': meta['revision'],
    'MediaPipe Selfie Multiclass': meta['segmentation']['revision'],
    'Skintelligent Acne': classifiers['acne']['revision'],
    'Skintelligent Wrinkles': classifiers['wrinkles']['revision'],
  };
  final doc = pw.Document(title: 'Dermis appearance report', author: 'Dermis');
  const ink = PdfColor.fromInt(0xff163d39);
  const teal = PdfColor.fromInt(0xff146756);
  const muted = PdfColor.fromInt(0xff445754);

  pw.Widget line(String text, {double size = 10, bool bold = false}) => pw.Text(
    text,
    style: pw.TextStyle(
      fontSize: size,
      color: bold ? ink : muted,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  pw.Widget heading(String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 15, bottom: 5),
    child: line(title, size: 14, bold: true),
  );

  pw.Widget pair(String name, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(width: 156, child: line(name, bold: true)),
        pw.Expanded(child: line(value)),
      ],
    ),
  );

  void page(String title, List<pw.Widget> contents) {
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        header: (context) => pw.Container(
          width: double.infinity,
          color: ink,
          padding: const pw.EdgeInsets.all(14),
          margin: const pw.EdgeInsets.only(bottom: 12),
          child: pw.Text(
            'DERMIS     /     $title',
            style: pw.TextStyle(fontSize: 17, color: PdfColors.white),
          ),
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            line('Private    /    ${report.date} local time', size: 9),
            line('Page ${context.pageNumber} / ${context.pagesCount}', size: 9),
          ],
        ),
        build: (context) => contents,
      ),
    );
  }

  final overall = report.overall;
  page('Appearance report', [
    line('Experimental photo consistency', bold: true, size: 13),
    pw.Text(
      report.scoreText(overall),
      style: pw.TextStyle(fontSize: 30, color: teal),
    ),
    line(report.coverage),
    if (overall != null)
      for (final item in overall.components.entries)
        pair(item.key, percent(item.value)),
    heading('Photo quality and observations'),
    line(report.guidance),
    for (final note in report.observations) line(note),
    heading('Whole-photo patterns'),
    for (final item in report.predictions.entries)
      pair(item.key, item.value.replaceAll('·', '/')),
    line(
      'Experimental classifier scores below 60% are inconclusive. These outputs do not measure clinical severity or contribute to the index.',
    ),
    heading('How the index works'),
    for (final note in methodNotes)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: line(note),
      ),
    heading('Model bundle ${meta['version']}'),
    for (final item in versions.entries)
      pair(item.key, (item.value as String).substring(0, 12)),
    line('Source revisions shown as the first 12 characters.'),
  ]);
  page('Regional measurements', [
    line(
      'Left and right follow the photo. Pixel groups are visual markers only. Regions with insufficient usable samples receive no index.',
    ),
    for (final zone in Zone.values)
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          heading('${zone.label} / ${report.scoreText(report.scores[zone])}'),
          for (final item in report.region(zone).entries)
            pair(item.key, item.value),
        ],
      ),
  ]);
  return doc.save();
}
