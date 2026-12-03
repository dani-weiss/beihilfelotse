import 'package:kompass_core/kompass_core.dart';
import 'package:test/test.dart';

const daniel = InsuranceProfile(
  id: 'daniel',
  name: 'Daniel',
  beihilfeRatePercent: 50,
  beihilfeAnnualDeductible: Euro.cents(18000),
  expectedPremiumRefund: Euro.cents(61500),
  pkvName: 'Debeka',
);

Invoice inv(
  String id,
  int euros, {
  DateTime? date,
  Claim beihilfe = const Claim(),
  Claim pkv = const Claim(),
}) {
  final d = date ?? DateTime(2026, 7, 1);
  return Invoice(
    id: id,
    personId: 'daniel',
    treatmentDate: d,
    invoiceDate: d,
    provider: 'Praxis $id',
    amount: Euro.cents(euros * 100),
    beihilfe: beihilfe,
    pkv: pkv,
  );
}

const submitted = Claim(status: ClaimStatus.submitted);

void main() {
  group('Euro', () {
    test('formatiert deutsch', () {
      expect(const Euro.cents(123456).toString(), '1234,56 €');
      expect(const Euro.cents(-5).toString(), '-0,05 €');
    });

    test('Prozent wird kaufmännisch gerundet', () {
      expect(const Euro.cents(333).percent(50), const Euro.cents(167));
      expect(const Euro.cents(1000).percent(70), const Euro.cents(700));
    });

    test('Fremdwährung nach Botschaftskurs', () {
      const amount =
          ForeignAmount(currency: 'UYU', amount: 917, unitsPerEuro: 45.83);
      expect(amount.toEuro(), const Euro.cents(2001));
    });
  });

  group('Fristen', () {
    test('Bund: 3 Jahre nach Rechnungsdatum', () {
      const d = ClaimDeadline.months(36);
      expect(d.deadlineFor(DateTime(2026, 5, 21)), DateTime(2029, 5, 21));
    });

    test('2 Kalenderjahre: Ende des übernächsten Jahres', () {
      const d = ClaimDeadline.calendarYears(2);
      expect(d.deadlineFor(DateTime(2026, 5, 3)), DateTime(2028, 12, 31));
    });
  });

  group('YearSummary (Szenario aus der Excel-Liste)', () {
    // 12 Rechnungen à 20 €, eine davon bei der Beihilfe eingereicht.
    final invoices = [
      inv('1', 20, beihilfe: submitted),
      for (var n = 2; n <= 12; n++) inv('$n', 20),
    ];
    final s = YearSummary.of(daniel, 2026, invoices);

    test('Summe', () => expect(s.total, const Euro.cents(24000)));

    test('Beihilfe bleibt unter der Kostendämpfungspauschale', () {
      expect(s.beihilfeExpectedTotal, Euro.zero);
      expect(s.beihilfePotentialForOpen, Euro.zero);
      expect(s.beihilfeRemainingDeductible, const Euro.cents(17000));
    });

    test('PKV lohnt sich nicht, Beitragsrückerstattung behalten', () {
      expect(s.pkvSubmissionPaysOff, isFalse);
      expect(s.pkvBestCaseTotal, const Euro.cents(61500));
    });

    test('Saldo wie Excel "Kosten gesamt": +375 €', () {
      expect(s.bestCaseBalance, const Euro.cents(37500));
    });
  });

  group('YearSummary (teures Jahr)', () {
    test('beide Kostenträger lohnen sich', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 1500), inv('b', 500)]);
      expect(s.beihilfeExpectedTotal, const Euro.cents(82000));
      expect(s.pkvSubmissionPaysOff, isTrue);
      expect(s.pkvBestCaseTotal, const Euro.cents(100000));
      expect(s.bestCaseBalance, const Euro.cents(-18000));
    });

    test('Pauschale wird von bereits eingereichten Rechnungen abgezogen', () {
      final s = YearSummary.of(daniel, 2026, [
        inv('a', 400, beihilfe: submitted),
        inv('b', 600),
      ]);
      expect(s.beihilfeExpectedForSubmitted, const Euro.cents(2000));
      expect(s.beihilfeRemainingDeductible, Euro.zero);
      expect(s.beihilfePotentialForOpen, const Euro.cents(30000));
    });

    test('andere Jahre und Personen zählen nicht', () {
      final other = Invoice(
        id: 'x',
        personId: 'schwester',
        treatmentDate: DateTime(2026, 1, 1),
        invoiceDate: DateTime(2026, 1, 1),
        provider: 'X',
        amount: const Euro.cents(99900),
      );
      final s = YearSummary.of(daniel, 2026, [
        inv('a', 10),
        inv('b', 10, date: DateTime(2025, 12, 31)),
        other,
      ]);
      expect(s.total, const Euro.cents(1000));
    });
  });

  group('Empfehlung Beihilfe', () {
    test('unter Pauschale: sammeln', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 100)]);
      final r = recommendBeihilfe(s, today: DateTime(2026, 8, 1));
      expect(r.action, RecommendedAction.wait);
      expect(r.reason, RecommendationReason.belowDeductible);
    });

    test('über Pauschale: einreichen', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 500)]);
      final r = recommendBeihilfe(s, today: DateTime(2026, 8, 1));
      expect(r.action, RecommendedAction.submit);
      expect(r.expectedGain, const Euro.cents(7000));
    });

    test('Frist naht: einreichen, auch unter Pauschale', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 100)]);
      final r = recommendBeihilfe(s, today: DateTime(2029, 6, 1));
      expect(r.action, RecommendedAction.submit);
      expect(r.reason, RecommendationReason.deadlineApproaching);
      expect(r.deadline, DateTime(2029, 7, 1));
    });

    test('unter Mindestbetrag: sammeln', () {
      const p = InsuranceProfile(
        id: 'daniel',
        name: 'Daniel',
        beihilfeMinimumClaim: Euro.cents(20000),
      );
      final s = YearSummary.of(p, 2026, [inv('a', 150)]);
      final r = recommendBeihilfe(s, today: DateTime(2026, 8, 1));
      expect(r.reason, RecommendationReason.belowMinimumClaim);
    });

    test('nichts offen', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 100, beihilfe: submitted)]);
      expect(recommendBeihilfe(s, today: DateTime(2026, 8, 1)).action,
          RecommendedAction.nothing);
    });
  });

  group('Empfehlung PKV', () {
    test('Jahr läuft, unter BRE: sammeln', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 300)]);
      final r = recommendPkv(s, today: DateTime(2026, 11, 1));
      expect(r.action, RecommendedAction.wait);
    });

    test('Jahr vorbei, unter BRE: nicht einreichen', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 300)]);
      final r = recommendPkv(s, today: DateTime(2027, 1, 15));
      expect(r.action, RecommendedAction.withhold);
    });

    test('über BRE: einreichen', () {
      final s = YearSummary.of(daniel, 2026, [inv('a', 1300)]);
      final r = recommendPkv(s, today: DateTime(2026, 11, 1));
      expect(r.action, RecommendedAction.submit);
      expect(r.reason, RecommendationReason.exceedsPremiumRefund);
    });

    test('BRE schon verloren: Rest auch einreichen', () {
      final s = YearSummary.of(daniel, 2026, [
        inv('a', 50, pkv: submitted),
        inv('b', 30),
      ]);
      final r = recommendPkv(s, today: DateTime(2026, 11, 1));
      expect(r.action, RecommendedAction.submit);
      expect(r.reason, RecommendationReason.premiumRefundAlreadyLost);
      expect(r.expectedGain, const Euro.cents(1500));
    });
  });

  group('Bescheid übertragen', () {
    test('voll, teilweise, abgelehnt', () {
      final invoices = [
        inv('a', 100, pkv: submitted),
        inv('b', 100, pkv: submitted),
        inv('c', 100, pkv: submitted),
      ];
      final decision = ReimbursementDecision(
        id: 'd1',
        payer: Payer.pkv,
        date: DateTime(2026, 9, 1),
        lines: const [
          DecisionLine(
              invoiceId: 'a',
              claimed: Euro.cents(10000),
              reimbursed: Euro.cents(5000)),
          DecisionLine(
              invoiceId: 'b',
              claimed: Euro.cents(10000),
              reimbursed: Euro.cents(3000),
              reason: 'Steigerungssatz über 2,3'),
          DecisionLine(
              invoiceId: 'c', claimed: Euro.cents(10000), reimbursed: Euro.zero),
        ],
      );
      final out = applyDecision(
          decision: decision, invoices: invoices, profile: daniel);

      expect(out.map((o) => o.invoice.pkv.status), [
        ClaimStatus.reimbursed,
        ClaimStatus.partiallyReimbursed,
        ClaimStatus.rejected,
      ]);
      expect(out[1].shortfall, const Euro.cents(2000));
      expect(out.first.invoice.pkv.decisionId, 'd1');
      expect(decision.totalReimbursed, const Euro.cents(8000));
    });
  });

  group('Baden-Württemberg', () {
    const bw = InsuranceProfile.badenWuerttemberg(
      id: 'daniel',
      name: 'Daniel',
      expectedPremiumRefund: Euro.cents(61500),
    );

    test('Frist endet mit dem zweiten Kalenderjahr nach Rechnungsstellung', () {
      expect(bw.beihilfeDeadline.deadlineFor(DateTime(2027, 1, 10)),
          DateTime(2029, 12, 31));
    });

    test('Pauschale zählt nach Jahr der Rechnungsstellung', () {
      final dez = Invoice(
        id: 'dez',
        personId: 'daniel',
        treatmentDate: DateTime(2026, 12, 20),
        invoiceDate: DateTime(2027, 1, 10),
        provider: 'Praxis',
        amount: const Euro.cents(50000),
      );
      final s2026 = YearSummary.of(bw, 2026, [dez]);
      final s2027 = YearSummary.of(bw, 2027, [dez]);

      // PKV/BRE: Behandlungsjahr 2026.
      expect(s2026.total, const Euro.cents(50000));
      expect(s2027.total, Euro.zero);

      // Beihilfe: Rechnungsjahr 2027, 250 € - 180 € Pauschale.
      expect(s2026.beihilfeExpectedTotal, Euro.zero);
      expect(s2027.beihilfeExpectedTotal, const Euro.cents(7000));
    });
  });
}
