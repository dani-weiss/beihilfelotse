import '../model/decision.dart';
import '../model/invoice.dart';
import '../model/money.dart';
import 'text_tools.dart';

/// Eine erkannte Zeile eines Bescheids, noch keiner Rechnung zugeordnet.
class DecisionLineDraft {
  const DecisionLineDraft({
    this.date,
    required this.claimed,
    this.reimbursed,
    required this.sourceText,
  });

  /// Behandlungs- oder Rechnungsdatum laut Bescheid.
  final DateTime? date;

  /// Geltend gemachter Betrag (Rechnungsbetrag).
  final Euro claimed;

  /// Erstatteter Betrag, falls in der Zeile erkannt.
  final Euro? reimbursed;

  /// Originalzeile, damit die App sie anzeigen kann.
  final String sourceText;
}

class DecisionDraft {
  const DecisionDraft({
    this.payer,
    this.date,
    this.lines = const [],
    this.total,
  });

  final Payer? payer;
  final DateTime? date;
  final List<DecisionLineDraft> lines;

  /// Gesamte Erstattung laut Bescheid (z. B. "Auszahlungsbetrag").
  final Euro? total;
}

const _beihilfeHints = [
  'beihilfe',
  'landesamt fuer besoldung',
  'lbv',
  'beihilfestelle',
  'bemessungssatz',
];

const _pkvHints = [
  'debeka',
  'krankenversicherung',
  'leistungsabrechnung',
  'versicherungsnummer',
  'tarif',
];

const _totalKeywords = [
  'auszahlungsbetrag',
  'erstattungsbetrag',
  'gesamterstattung',
  'ueberweisungsbetrag',
  'wir ueberweisen',
  'festgesetzte beihilfe',
  'beihilfe insgesamt',
  'gesamtbetrag der erstattung',
  'erstattung gesamt',
];

const _headerKeywords = ['datum', 'bescheid vom', 'abrechnung vom'];

/// Erkennt die Positionen eines Beihilfebescheids oder einer
/// PKV-Leistungsabrechnung.
///
/// Eine Zeile mit Datum und mindestens einem Betrag gilt als Position.
/// Der erste Betrag ist der Rechnungsbetrag, bei mehreren Beträgen der
/// letzte die Erstattung.
DecisionDraft parseDecisionText(List<String> lines) {
  final clean = lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final norm = clean.map(normalize).toList();
  final all = norm.join(' ');

  final beihilfeScore = _beihilfeHints.where(all.contains).length;
  final pkvScore = _pkvHints.where(all.contains).length;
  final payer = beihilfeScore == 0 && pkvScore == 0
      ? null
      : (beihilfeScore >= pkvScore ? Payer.beihilfe : Payer.pkv);

  DateTime? date;
  for (var i = 0; i < clean.length && i < 20; i++) {
    if (containsAny(norm[i], _headerKeywords)) {
      final d = findDates(clean[i]);
      if (d.isNotEmpty) {
        date = d.first;
        break;
      }
    }
  }

  Euro? total;
  final positions = <DecisionLineDraft>[];
  for (var i = 0; i < clean.length; i++) {
    final amounts = findAmounts(clean[i]).where((a) => !a.isNegative).toList();
    if (containsAny(norm[i], _totalKeywords)) {
      if (amounts.isNotEmpty) {
        total ??= amounts.last;
      } else if (i + 1 < clean.length) {
        final next = findAmounts(clean[i + 1]);
        if (next.isNotEmpty) total ??= next.last;
      }
      continue;
    }
    if (containsAny(norm[i], const ['summe', 'gesamt', 'insgesamt'])) continue;
    final dates = findDates(clean[i]);
    if (dates.isEmpty || amounts.isEmpty) continue;
    // Zeilen im Briefkopf (z. B. "Datum 03.12.2026") haben keinen Betrag
    // und fallen oben schon heraus.
    positions.add(DecisionLineDraft(
      date: dates.first,
      claimed: amounts.first,
      reimbursed: amounts.length > 1 ? amounts.last : null,
      sourceText: clean[i],
    ));
  }

  return DecisionDraft(
    payer: payer,
    date: date,
    lines: positions,
    total: total,
  );
}

/// Vorschlag, welche Rechnung zu einer Bescheidzeile gehört.
class DecisionMatch {
  const DecisionMatch({required this.line, this.invoice});

  final DecisionLineDraft line;
  final Invoice? invoice;
}

/// Ordnet Bescheidzeilen den Rechnungen zu.
///
/// Gleicher Betrag ist Pflicht. Bei mehreren Kandidaten gewinnt die
/// Rechnung, deren Behandlungs- oder Rechnungsdatum am nächsten liegt,
/// und bevorzugt werden Rechnungen, die beim Kostenträger als eingereicht
/// markiert sind. Jede Rechnung wird höchstens einmal vergeben.
List<DecisionMatch> matchDecision(
  DecisionDraft draft,
  Iterable<Invoice> invoices, {
  required Payer payer,
}) {
  final available = invoices.toList();
  final used = <String>{};
  final result = <DecisionMatch>[];

  int distance(Invoice i, DateTime? d) {
    if (d == null) return 0;
    final a = i.treatmentDate.difference(d).inDays.abs();
    final b = i.invoiceDate.difference(d).inDays.abs();
    return a < b ? a : b;
  }

  for (final line in draft.lines) {
    final candidates = available
        .where((i) =>
            !used.contains(i.id) &&
            (i.amount - line.claimed).cents.abs() <= 1)
        .toList()
      ..sort((a, b) {
        final sa = a.claimFor(payer).status == ClaimStatus.submitted ? 0 : 1;
        final sb = b.claimFor(payer).status == ClaimStatus.submitted ? 0 : 1;
        if (sa != sb) return sa - sb;
        return distance(a, line.date) - distance(b, line.date);
      });
    final pick = candidates.isEmpty ? null : candidates.first;
    if (pick != null) used.add(pick.id);
    result.add(DecisionMatch(line: line, invoice: pick));
  }
  return result;
}

/// Baut aus bestätigten Zuordnungen einen Bescheid, der mit
/// `applyDecision` auf die Rechnungen übertragen werden kann.
ReimbursementDecision buildDecision({
  required String id,
  required Payer payer,
  required DateTime date,
  required List<DecisionMatch> matches,
}) =>
    ReimbursementDecision(
      id: id,
      payer: payer,
      date: date,
      lines: [
        for (final m in matches)
          if (m.invoice != null && m.line.reimbursed != null)
            DecisionLine(
              invoiceId: m.invoice!.id,
              claimed: m.line.claimed,
              reimbursed: m.line.reimbursed!,
            ),
      ],
    );
