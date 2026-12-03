import 'dart:convert';

import 'package:lotse_core/lotse_core.dart';
import 'package:test/test.dart';

void main() {
  test('Backup übersteht JSON-Rundreise', () {
    const profile = InsuranceProfile.badenWuerttemberg(
      id: 'p1',
      name: 'Daniel',
      expectedPremiumRefund: Euro.cents(61500),
      pkvName: 'Debeka',
    );
    final invoice = Invoice(
      id: 'i1',
      personId: 'p1',
      treatmentDate: DateTime(2026, 5, 21),
      invoiceDate: DateTime(2026, 5, 22),
      provider: 'Dr. Muster',
      amount: const Euro.cents(2001),
      foreignAmount:
          const ForeignAmount(currency: 'UYU', amount: 917, unitsPerEuro: 45.83),
      paidOn: DateTime(2026, 5, 23),
      note: 'scannen',
      attachments: const ['a1.jpg', 'a2.jpg'],
      beihilfe: Claim(
        status: ClaimStatus.partiallyReimbursed,
        submittedOn: DateTime(2026, 6, 1),
        reimbursed: const Euro.cents(800),
        decisionId: 'd1',
      ),
    );
    final decision = ReimbursementDecision(
      id: 'd1',
      payer: Payer.beihilfe,
      date: DateTime(2026, 7, 1),
      lines: const [
        DecisionLine(
            invoiceId: 'i1',
            claimed: Euro.cents(2001),
            reimbursed: Euro.cents(800),
            reason: 'Pauschale'),
      ],
    );

    final text = jsonEncode(Backup(
      profiles: [profile],
      invoices: [invoice],
      decisions: [decision],
    ).toJson(exportedAt: DateTime(2026, 12, 3)));
    final back =
        Backup.fromJson(jsonDecode(text) as Map<String, Object?>);

    final p = back.profiles.single;
    expect(p.name, 'Daniel');
    expect(p.pkvName, 'Debeka');
    expect(p.beihilfeAnnualDeductible, const Euro.cents(18000));
    expect(p.deductibleYearBasis, DeductibleYearBasis.invoiceYear);
    expect(p.beihilfeDeadline.deadlineFor(DateTime(2026, 5, 22)),
        DateTime(2028, 12, 31));
    expect(p.pkvRatePercent, 50);

    final i = back.invoices.single;
    expect(i.treatmentDate, DateTime(2026, 5, 21));
    expect(i.amount, const Euro.cents(2001));
    expect(i.foreignAmount!.currency, 'UYU');
    expect(i.note, 'scannen');
    expect(i.attachments, ['a1.jpg', 'a2.jpg']);
    expect(i.beihilfe.status, ClaimStatus.partiallyReimbursed);
    expect(i.beihilfe.reimbursed, const Euro.cents(800));
    expect(i.pkv.status, ClaimStatus.open);

    expect(back.decisions.single.lines.single.reason, 'Pauschale');
  });

  test('fremde Dateien werden abgelehnt', () {
    expect(() => Backup.fromJson({'app': 'x'}), throwsFormatException);
  });
}
