import 'package:lotse_core/lotse_core.dart';
import 'package:test/test.dart';

void main() {
  group('Hilfsfunktionen', () {
    test('Beträge', () {
      expect(findAmounts('Summe 1.234,56 € und 12,50 EUR, Faktor 2,3'),
          [const Euro.cents(123456), const Euro.cents(1250)]);
      expect(findAmounts('Datum 21.05.2026'), isEmpty);
      expect(findAmounts('Gutschrift -5,00'), [const Euro.cents(-500)]);
    });

    test('Daten', () {
      expect(findDates('vom 21.05.2026 bis 3.6.26'),
          [DateTime(2026, 5, 21), DateTime(2026, 6, 3)]);
      expect(findDates('31.02.2026 und 12,50'), isEmpty);
    });

    test('Tabellenzeilen zusammensetzen', () {
      final rows = reconstructRows(const [
        OcrLine('80,00', top: 101, left: 300, height: 10),
        OcrLine('14.07.2026', top: 100, left: 10, height: 12),
        OcrLine('Dr. Muster', top: 99, left: 120, height: 11),
        OcrLine('40,00', top: 102, left: 400, height: 10),
        OcrLine('Summe', top: 140, left: 10, height: 12),
      ]);
      expect(rows, ['14.07.2026  Dr. Muster  80,00  40,00', 'Summe']);
    });
  });

  group('Rechnung erkennen', () {
    test('deutsche Arztrechnung (GOÄ)', () {
      final d = parseInvoiceText('''
Dr. med. Anna Beispiel
Fachärztin für Allgemeinmedizin
Hauptstr. 1, 70173 Stuttgart
Herrn Daniel Muster, geb. 01.02.1985
Rechnungsdatum: 22.07.2026
Rechnung Nr. 2026-0815
Datum       GOÄ  Leistung                   Faktor  Betrag
14.07.2026  1    Beratung                   2,3     10,72
14.07.2026  5    Untersuchung               2,3     10,72
Zwischensumme                                       21,44
Rechnungsbetrag                                     21,44 €
Zahlbar bis 05.08.2026
'''
          .split('\n'));
      expect(d.provider, 'Dr. med. Anna Beispiel');
      expect(d.invoiceDate, DateTime(2026, 7, 22));
      expect(d.treatmentDate, DateTime(2026, 7, 14));
      expect(d.amount, const Euro.cents(2144));
      expect(d.currency, 'EUR');
      expect(d.isForeign, isFalse);
    });

    test('Betrag in der Zeile nach dem Stichwort', () {
      final d = parseInvoiceText(['Apotheke am Markt', '03.03.2026', 'Gesamtbetrag', '7,95 €']);
      expect(d.provider, 'Apotheke am Markt');
      expect(d.amount, const Euro.cents(795));
      expect(d.treatmentDate, DateTime(2026, 3, 3));
    });

    test('Rechnung aus Uruguay in Pesos', () {
      final d = parseInvoiceText([
        'Clínica Médica Central',
        'Fecha: 21/05/2026 21.05.2026',
        'Consulta médica',
        'TOTAL \$U 917,00',
      ]);
      expect(d.amount, const Euro.cents(91700));
      expect(d.currency, 'UYU');
      expect(d.isForeign, isTrue);
      expect(d.invoiceDate, DateTime(2026, 5, 21));
    });

    test('ohne Stichwort: größter Betrag', () {
      final d = parseInvoiceText(['Praxis Lindner', '12,00', '48,10', '3,50']);
      expect(d.amount, const Euro.cents(4810));
    });
  });

  group('Bescheid erkennen', () {
    const beihilfe = '''
Landesamt für Besoldung und Versorgung Baden-Württemberg
Beihilfebescheid
Datum: 15.09.2026
Bemessungssatz 50 %
Beleg  Datum       Rechnungsbetrag  beihilfefähig  Beihilfe
1      14.07.2026  21,44            21,44          10,72
2      22.07.2026  120,00           90,00          45,00
3      01.08.2026  59,90            0,00           0,00
Summe                                              55,72
Abzug Kostendämpfungspauschale                     -55,72
Auszahlungsbetrag                                  0,00
''';

    test('Positionen, Kostenträger, Datum, Summe', () {
      final d = parseDecisionText(beihilfe.split('\n'));
      expect(d.payer, Payer.beihilfe);
      expect(d.date, DateTime(2026, 9, 15));
      expect(d.lines, hasLength(3));
      expect(d.lines[1].date, DateTime(2026, 7, 22));
      expect(d.lines[1].claimed, const Euro.cents(12000));
      expect(d.lines[1].reimbursed, const Euro.cents(4500));
      expect(d.lines[2].reimbursed, Euro.zero);
      expect(d.total, Euro.zero);
    });

    test('Debeka-Leistungsabrechnung', () {
      final d = parseDecisionText('''
Debeka Krankenversicherungsverein a. G.
Leistungsabrechnung vom 20.09.2026
Tarif B50 (Beihilfetarif)
Behandlung  14.07.2026  Dr. Beispiel  21,44  10,72
Erstattungsbetrag 10,72 €
'''
          .split('\n'));
      expect(d.payer, Payer.pkv);
      expect(d.date, DateTime(2026, 9, 20));
      expect(d.lines.single.claimed, const Euro.cents(2144));
      expect(d.lines.single.reimbursed, const Euro.cents(1072));
      expect(d.total, const Euro.cents(1072));
    });

    test('Zuordnung zu Rechnungen und Übertragung', () {
      Invoice inv(String id, int cents, DateTime date,
              {ClaimStatus status = ClaimStatus.submitted}) =>
          Invoice(
            id: id,
            personId: 'p',
            treatmentDate: date,
            invoiceDate: date,
            provider: id,
            amount: Euro.cents(cents),
            beihilfe: Claim(status: status),
          );
      final invoices = [
        inv('a', 2144, DateTime(2026, 7, 14)),
        inv('b', 12000, DateTime(2026, 7, 22)),
        // Gleicher Betrag, aber offen und weiter weg: verliert.
        inv('b2', 12000, DateTime(2026, 1, 5), status: ClaimStatus.open),
        inv('c', 5990, DateTime(2026, 8, 1)),
      ];
      final draft = parseDecisionText(beihilfe.split('\n'));
      final matches = matchDecision(draft, invoices, payer: Payer.beihilfe);
      expect(matches.map((m) => m.invoice?.id), ['a', 'b', 'c']);

      final decision = buildDecision(
        id: 'd1',
        payer: Payer.beihilfe,
        date: draft.date!,
        matches: matches,
      );
      const profile = InsuranceProfile(id: 'p', name: 'P');
      final outcomes = applyDecision(
          decision: decision, invoices: invoices, profile: profile);
      expect(outcomes.map((o) => o.invoice.beihilfe.status), [
        ClaimStatus.reimbursed,
        ClaimStatus.partiallyReimbursed,
        ClaimStatus.rejected,
      ]);
    });

    test('Zeile ohne passende Rechnung bleibt offen', () {
      final draft = parseDecisionText(['Beihilfe', '01.01.2026  99,99  50,00']);
      final m = matchDecision(draft, const [], payer: Payer.beihilfe);
      expect(m.single.invoice, isNull);
    });
  });
}
