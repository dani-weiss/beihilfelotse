import 'dart:io';
import 'dart:math';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lotse_core/lotse_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum ScanSource { camera, gallery }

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

/// Umsetzung mit image_picker und Google ML Kit (On-Device-Modell für
/// lateinische Schrift).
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
    final picked = await _picker.pickImage(
      source: source == ScanSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2400,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final rnd = Random.secure();
    final id = List.generate(8, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    final ext = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final target = File(p.join((await _dir()).path, '$id$ext'));
    await File(picked.path).copy(target.path);

    final recognizer =
        _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    final recognized =
        await recognizer.processImage(InputImage.fromFilePath(target.path));
    final lines = <OcrLine>[
      for (final block in recognized.blocks)
        for (final line in block.lines)
          OcrLine(
            line.text,
            top: line.boundingBox.top,
            left: line.boundingBox.left,
            height: line.boundingBox.height,
          ),
    ];
    return ScanResult(fileName: p.basename(target.path), lines: lines);
  }
}
