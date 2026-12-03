import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:lotse_core/lotse_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

/// Woher das Dokument kommt: Kamera, Fotogalerie oder eine Datei auf dem
/// Gerät (Bild oder PDF, z. B. aus Downloads, Dateien-App oder Mail-Anhang).
enum ScanSource { camera, gallery, file }

/// Dateitypen, die über [ScanSource.file] gewählt werden können.
const scanFileExtensions = ['pdf', 'jpg', 'jpeg', 'png', 'heic', 'heif', 'webp'];

/// Ob ein Anhang ein PDF ist (für die Vorschau).
bool isPdfAttachment(String fileName) =>
    p.extension(fileName).toLowerCase() == '.pdf';

/// Ergebnis eines Scans: das gespeicherte Foto und die erkannten Zeilen.
class ScanResult {
  const ScanResult({required this.fileName, required this.lines});

  /// Dateiname im Anhangsordner.
  final String fileName;

  /// Erkannte Zeilen mit Position (für [reconstructRows]).
  final List<OcrLine> lines;

  List<String> get rows => reconstructRows(lines);
}

/// Fotografiert ein Dokument und erkennt den Text. Alles läuft auf dem
/// Gerät, es werden keine Daten verschickt.
abstract class TextScanner {
  /// `null`, wenn der Nutzer abbricht.
  Future<ScanResult?> scan(ScanSource source);

  /// Datei zu einem gespeicherten Anhang.
  Future<File> fileFor(String fileName);

  Future<void> delete(String fileName);
}

/// Umsetzung mit image_picker/file_picker und Texterkennung auf dem Gerät:
/// Google ML Kit (lateinische Schrift) auf Android, Apples Vision auf iOS.
///
/// Fotos liegen im privaten Dokumentenordner der App. Auf iOS schützt sie
/// die Datenverschlüsselung des Systems, auf Android die App-Sandbox.
class MlKitTextScanner implements TextScanner {
  MlKitTextScanner({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  TextRecognizer? _recognizer;

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'anhaenge'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<File> fileFor(String fileName) async =>
      File(p.join((await _dir()).path, fileName));

  @override
  Future<void> delete(String fileName) async {
    final f = await fileFor(fileName);
    if (f.existsSync()) await f.delete();
  }

  @override
  Future<ScanResult?> scan(ScanSource source) async {
    final String? sourcePath;
    final String ext;
    if (source == ScanSource.file) {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: scanFileExtensions,
      );
      if (picked == null) return null;
      final target = await _newFile(_extOf(picked.name, '.pdf'));
      await picked.xFile.saveTo(target.path);
      sourcePath = target.path;
      ext = p.extension(target.path).toLowerCase();
    } else {
      final picked = await _picker.pickImage(
        source:
            source == ScanSource.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 85,
      );
      if (picked == null) return null;
      final target = await _newFile(_extOf(picked.path, '.jpg'));
      await File(picked.path).copy(target.path);
      sourcePath = target.path;
      ext = p.extension(target.path).toLowerCase();
    }

    final lines = ext == '.pdf'
        ? await _readPdf(sourcePath)
        : await _recognize(sourcePath);
    return ScanResult(fileName: p.basename(sourcePath), lines: lines);
  }

  static String _extOf(String name, String fallback) {
    final e = p.extension(name).toLowerCase();
    return e.isEmpty ? fallback : e;
  }

  Future<File> _newFile(String ext) async {
    final rnd = Random.secure();
    final id = List.generate(
        8, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    return File(p.join((await _dir()).path, '$id$ext'));
  }

  static const _vision = MethodChannel('de.beihilfelotse/vision');

  Future<List<OcrLine>> _recognize(String path, {double offsetTop = 0}) async {
    // iOS: Apples Vision-Framework (siehe AppDelegate.swift). Das ML-Kit-
    // Plugin stürzt dort mit Swift Package Manager ab, weil seine
    // Modelldateien nicht im App-Bundle landen.
    if (Platform.isIOS) {
      final found = await _vision.invokeListMethod<Map<Object?, Object?>>(
            'recognize',
            {'path': path},
          ) ??
          const [];
      return [
        for (final l in found)
          OcrLine(
            l['text']! as String,
            top: offsetTop + (l['top']! as num).toDouble(),
            left: (l['left']! as num).toDouble(),
            height: (l['height']! as num).toDouble(),
          ),
      ];
    }
    final recognizer =
        _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    final recognized =
        await recognizer.processImage(InputImage.fromFilePath(path));
    return [
      for (final block in recognized.blocks)
        for (final line in block.lines)
          OcrLine(
            line.text,
            top: offsetTop + line.boundingBox.top,
            left: line.boundingBox.left,
            height: line.boundingBox.height,
          ),
    ];
  }

  /// Liest ein PDF. Hat eine Seite eine Textebene (z. B. eine per Mail
  /// verschickte Rechnung), wird diese direkt genutzt. Gescannte Seiten
  /// ohne Text werden gerendert und wie ein Foto erkannt.
  Future<List<OcrLine>> _readPdf(String path) async {
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openFile(path);
    final lines = <OcrLine>[];
    var offset = 0.0;
    try {
      for (final page in doc.pages.take(_maxPdfPages)) {
        final fromText = await _pdfTextLines(page, offset);
        if (fromText.isNotEmpty) {
          lines.addAll(fromText);
          offset += page.height + 100;
          continue;
        }
        // Gescannte Seite: mit 200 dpi rendern und erkennen.
        const scale = 200 / 72;
        final rendered = await page.render(
          fullWidth: page.width * scale,
          fullHeight: page.height * scale,
          backgroundColor: 0xffffffff,
        );
        if (rendered == null) continue;
        final image = rendered.createImageNF(pixelSizeThreshold: 2400);
        rendered.dispose();
        final tmp = File(p.join(
            (await getTemporaryDirectory()).path, 'pdfseite_${page.pageNumber}.png'));
        await tmp.writeAsBytes(img.encodePng(image));
        try {
          lines.addAll(await _recognize(tmp.path, offsetTop: offset));
        } finally {
          if (tmp.existsSync()) await tmp.delete();
        }
        offset += image.height + 100;
      }
    } finally {
      await doc.dispose();
    }
    return lines;
  }

  static const _maxPdfPages = 10;

  /// Zeilen der Textebene mit Position, damit [reconstructRows] Tabellen
  /// wie beim Foto zusammensetzen kann.
  Future<List<OcrLine>> _pdfTextLines(PdfPage page, double offset) async {
    final text = await page.loadStructuredText(ensureLoaded: true);
    final full = text.fullText;
    if (full.trim().isEmpty) return const [];
    final rects = text.charRects;
    final result = <OcrLine>[];
    var start = 0;
    for (final raw in full.split('\n')) {
      final end = start + raw.length;
      final lineText = raw.trim();
      if (lineText.isNotEmpty) {
        if (rects.length >= end) {
          var top = double.negativeInfinity;
          var bottom = double.infinity;
          var left = double.infinity;
          for (var i = start; i < end; i++) {
            final r = rects[i];
            if (r.top > top) top = r.top;
            if (r.bottom < bottom) bottom = r.bottom;
            if (r.left < left) left = r.left;
          }
          // PDF-Koordinaten wachsen nach oben, OCR-Koordinaten nach unten.
          result.add(OcrLine(
            lineText,
            top: offset + page.height - top,
            left: left,
            height: (top - bottom).clamp(1, double.infinity).toDouble(),
          ));
        } else {
          result.add(OcrLine(lineText));
        }
      }
      start = end + 1;
    }
    // Ohne vollständige Positionen bleibt die Reihenfolge der Textebene.
    if (result.any((l) => l.height == 0)) {
      return [for (final l in result) OcrLine(l.text)];
    }
    return result;
  }
}
