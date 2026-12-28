import 'dart:convert';
import 'dart:typed_data';

/// A genuine minimal 3-page PDF with a text stream on pages 1 and 2.
/// ASCII object offsets and xref are generated deterministically.
Uint8List realStudyPdf({bool solvingQuestion = false}) {
  String stream(String content) =>
      '<< /Length ${ascii.encode(content).length} >>\nstream\n$content\nendstream';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R 4 0 R 5 0 R] /Count 3 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 800] /Resources << /Font << /F1 6 0 R >> >> /Contents 7 0 R >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 800] /Resources << /Font << /F1 6 0 R >> >> /Contents 8 0 R >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 800] /Resources << /Font << /F1 6 0 R >> >> /Contents 9 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    stream(
      solvingQuestion
          ? 'BT /F1 20 Tf 50 700 Td (Algebra exercise) Tj 0 -30 Td (solve 2x+3=x+7) Tj 0 -140 Td (solve x+1=9) Tj ET'
          : 'BT /F1 20 Tf 50 700 Td (Physics on page one) Tj 0 -30 Td (Force equals mass times acceleration.) Tj ET',
    ),
    stream(
      'BT /F1 20 Tf 50 700 Td (Chemistry on page two) Tj 0 -30 Td (Water has molar mass 18.015 grams per mole.) Tj ET',
    ),
    stream(''),
  ];
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final (i, object) in objects.indexed) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n$object\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets.skip(1)) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return Uint8List.fromList(ascii.encode(out.toString()));
}
