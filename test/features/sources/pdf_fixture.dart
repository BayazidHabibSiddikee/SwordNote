import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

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

/// Original raster-only examination page: two separated printed questions.
/// Text is pixels in an image XObject, never a hidden PDF text layer.
Uint8List realRasterStudyPdf({bool rotated = false}) {
  final image = img.Image(width: 1200, height: 1600);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  img.drawString(
    image,
    'Solve 2x+3=x+7',
    font: img.arial48,
    x: 100,
    y: 200,
    color: img.ColorRgb8(0, 0, 0),
  );
  img.drawString(
    image,
    'Solve x+1=9',
    font: img.arial48,
    x: 100,
    y: 1100,
    color: img.ColorRgb8(0, 0, 0),
  );
  final compressed = ZLibCodec().encode(
    image.getBytes(order: img.ChannelOrder.rgb),
  );
  final hex =
      compressed.map((b) => b.toRadixString(16).padLeft(2, '0')).join() + '>';
  String stream(String data, [String extra = '']) =>
      '<< /Length ${data.length} $extra >>\nstream\n$data\nendstream';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 600 800] ${rotated ? '/Rotate 90' : ''} /Resources << /XObject << /Scan 4 0 R >> >> /Contents 5 0 R >>',
    stream(
      hex,
      '/Type /XObject /Subtype /Image /Width 1200 /Height 1600 /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter [/ASCIIHexDecode /FlateDecode]',
    ),
    stream('q 600 0 0 800 0 0 cm /Scan Do Q'),
  ];
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (i, object) in objects.indexed) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n$object\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return Uint8List.fromList(ascii.encode(out.toString()));
}

/// Wraps a raster fixture in a genuine image-only PDF page for integration
/// coverage of PDFium cropping and local OCR together.
Uint8List rasterImagePdf(Uint8List png) {
  final decoded = img.decodePng(png);
  if (decoded == null || decoded.width < 1 || decoded.height < 1) {
    throw const FormatException('Expected a nonempty PNG image.');
  }
  final rgb = decoded.convert(numChannels: 3);
  final compressed = ZLibCodec().encode(
    rgb.getBytes(order: img.ChannelOrder.rgb),
  );
  final hex =
      compressed.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join() +
      '>';
  final bottom = 1200 - 100 - rgb.height;
  final imageStream =
      '<< /Length ${hex.length} /Type /XObject /Subtype /Image '
      '/Width ${rgb.width} /Height ${rgb.height} /ColorSpace /DeviceRGB '
      '/BitsPerComponent 8 /Filter [/ASCIIHexDecode /FlateDecode] >>\n'
      'stream\n$hex\nendstream';
  final contents =
      'q ${rgb.width} 0 0 ${rgb.height} 0 $bottom '
      'cm /Scan Do Q';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 900 1200] '
        '/Resources << /XObject << /Scan 4 0 R >> >> /Contents 5 0 R >>',
    imageStream,
    '<< /Length ${contents.length} >>\nstream\n$contents\nendstream',
  ];
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (index, object) in objects.indexed) {
    offsets.add(out.length);
    out.write('${index + 1} 0 obj\n$object\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  return Uint8List.fromList(ascii.encode(out.toString()));
}
