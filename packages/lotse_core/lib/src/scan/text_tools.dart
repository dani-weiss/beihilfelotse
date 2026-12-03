import '../model/money.dart';

/// Eine Textzeile aus der Texterkennung, mit Position auf dem Bild.
/// Ohne Position (z. B. in Tests) reicht der Text.
class OcrLine {
  const OcrLine(this.text, {this.top = 0, this.left = 0, this.height = 0});

  final String text;
  final double top;
  final double left;
  final double height;

  double get centerY => top + height / 2;
}

/// Setzt Tabellenzeilen wieder zusammen.
///
/// Die Texterkennung liefert Spalten einer Tabelle oft als getrennte
/// Zeilen. Zeilen, deren vertikale Mitte nah beieinander liegt, werden
/// von links nach rechts zu einer Zeile verbunden.
List<String> reconstructRows(List<OcrLine> lines) {
  final withPos = lines.where((l) => l.height > 0).toList();
  if (withPos.length != lines.length || lines.isEmpty) {
    return lines.map((l) => l.text).toList();
  }
  final sorted = [...lines]..sort((a, b) => a.centerY.compareTo(b.centerY));
  final rows = <List<OcrLine>>[];
  for (final line in sorted) {
    if (rows.isNotEmpty) {
      final row = rows.last;
      final ref = row.first;
      final tolerance = (ref.height < line.height ? ref.height : line.height) / 2;
      if ((line.centerY - ref.centerY).abs() <= tolerance) {
        row.add(line);
        continue;
      }
    }
    rows.add([line]);
  }
  return [
    for (final row in rows)
      (row..sort((a, b) => a.left.compareTo(b.left)))
          .map((l) => l.text.trim())
          .join('  '),
  ];
}

final _amountRe = RegExp(
  r'(?<![\d.,])(-?\d{1,3}(?:\.\d{3})+|-?\d+),(\d{2})(?!\d)',
);

/// Alle Beträge in deutscher Schreibweise ("1.234,56", "12,50") in der
/// Reihenfolge ihres Vorkommens.
List<Euro> findAmounts(String text) => [
      for (final m in _amountRe.allMatches(text))
        Euro.cents(
          int.parse(m.group(1)!.replaceAll('.', '')) * 100 +
              (m.group(1)!.startsWith('-') ? -1 : 1) * int.parse(m.group(2)!),
        ),
    ];

final _dateRe = RegExp(r'(?<!\d)(\d{1,2})\.\s?(\d{1,2})\.\s?(\d{4}|\d{2})(?!\d)');

/// Alle plausiblen Datumsangaben (TT.MM.JJJJ oder TT.MM.JJ).
List<DateTime> findDates(String text) {
  final result = <DateTime>[];
  for (final m in _dateRe.allMatches(text)) {
    final d = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    var y = int.parse(m.group(3)!);
    if (y < 100) y += 2000;
    if (d < 1 || d > 31 || mo < 1 || mo > 12 || y < 1990 || y > 2100) continue;
    final date = DateTime(y, mo, d);
    if (date.month != mo) continue; // z. B. 31.02.
    result.add(date);
  }
  return result;
}

/// Kleinbuchstaben, Umlaute vereinheitlicht, für Stichwortsuche.
String normalize(String s) => s
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss');

bool containsAny(String normalized, List<String> keywords) =>
    keywords.any(normalized.contains);
