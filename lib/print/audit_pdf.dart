/// The audit trail as a printed record: every entry, with who did it, when, and its fingerprint,
/// and a line saying whether the trail checked out when it was printed.
library;

import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/audit.dart';
import '../domain/model.dart';

Future<Uint8List> auditPdf(Group g, {required String printedBy, required DateTime printedAt, required ByteData regular, required ByteData medium, int? colour}) {
  final font = pw.Font.ttf(regular), bold = pw.Font.ttf(medium);
  final accent = PdfColor.fromInt(colour ?? 0xFF1C6B52);
  final muted = PdfColor.fromInt(0xFF4A4E48), line = PdfColor.fromInt(0xFFDCDAD1);
  final broken = firstBreak(g.audit);
  final when = DateFormat('d MMM yyyy, HH:mm');
  final doc = pw.Document(
    title: '${g.name} audit trail',
    author: 'Imara',
    theme: pw.ThemeData.withFont(base: font, bold: bold),
  );
  final small = pw.TextStyle(fontSize: 8, color: muted);
  String name(String id) => g.members
      .firstWhere(
        (m) => m.id == id,
        orElse: () => Member(id: id, name: 'Unknown'),
      )
      .name;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 40, 36, 40),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  g.name,
                  style: pw.TextStyle(font: bold, fontSize: 18, color: accent),
                ),
                pw.SizedBox(height: 2),
                pw.Text('Audit trail', style: const pw.TextStyle(fontSize: 12)),
                pw.SizedBox(height: 10),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(color: PdfColor.fromInt(broken == null ? 0xFFD4ECDF : 0xFFFFDAD6), borderRadius: pw.BorderRadius.circular(6)),
                  child: pw.Text(
                    broken == null
                        ? 'All ${g.audit.length} entries match their fingerprints. None has been changed or removed since it was written.'
                        : 'Entry ${broken + 1} does not match its fingerprint. It, or an entry before it, was changed after it was written.',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text('Printed ${when.format(printedAt)} by $printedBy', style: small),
                pw.SizedBox(height: 12),
              ],
            )
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text('${g.name} · audit trail', style: small),
            ),
      footer: (ctx) => pw.Row(
        children: [
          pw.Expanded(child: pw.Text('Entries can\u2019t be changed or removed. A correction is a new entry.', style: small)),
          pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: small),
        ],
      ),
      build: (ctx) => [
        pw.TableHelper.fromTextArray(
          border: pw.TableBorder(
            horizontalInside: pw.BorderSide(color: line, width: .5),
            bottom: pw.BorderSide(color: line, width: .5),
          ),
          headerStyle: pw.TextStyle(font: bold, fontSize: 8, color: muted),
          headerDecoration: const pw.BoxDecoration(),
          cellStyle: const pw.TextStyle(fontSize: 8.5),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          columnWidths: const {0: pw.FixedColumnWidth(26), 1: pw.FixedColumnWidth(70), 2: pw.FixedColumnWidth(78), 3: pw.FlexColumnWidth(), 4: pw.FixedColumnWidth(48)},
          cellAlignments: const {0: pw.Alignment.topRight, 1: pw.Alignment.topLeft, 2: pw.Alignment.topLeft, 3: pw.Alignment.topLeft, 4: pw.Alignment.topLeft},
          headers: ['No.', 'When', 'By', 'What', 'Fingerprint'],
          data: [
            for (final e in g.audit) ['${e.seq}', when.format(e.at), name(e.by), e.detail.isEmpty ? e.what : '${e.what}\n${e.detail}', e.short],
          ],
        ),
      ],
    ),
  );
  return doc.save();
}
