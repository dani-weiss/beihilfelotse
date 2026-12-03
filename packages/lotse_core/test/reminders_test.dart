import 'package:lotse_core/lotse_core.dart';
import 'package:test/test.dart';

const bw = InsuranceProfile.badenWuerttemberg(
  id: 'daniel',
  name: 'Daniel',
  pkvName: 'Debeka',
  expectedPremiumRefund: Euro.cents(61500),
);

Invoice inv(String id, int euros, DateTime d,
        {Claim beihilfe = const Claim(), Claim pkv = const Claim()}) =>
    Invoice(
      id: id,
      personId: 'daniel',
      treatmentDate: d,
      invoiceDate: d,
      provider: 'Praxis $id',
      amount: Euro.cents(euros * 100),
      beihilfe: beihilfe,
      pkv: pkv,
    );

List<PlannedReminder> plan(List<Invoice> invoices, DateTime now,
        {InsuranceProfile profile = bw}) =>
    planReminders(profiles: [profile], invoices: invoices, now: now);

void main() {
  test('Frist Beihilfe: 60 Tage und 14 Tage vor Ablauf', () {
    final r = plan([inv('a', 100, DateTime(2026, 3, 10))],
        DateTime(2028, 9, 1, 10));
    expect(r.map((x) => x.kind), everyElement(ReminderKind.beihilfeDeadline));
    expect(r.map((x) => x.at),
        [DateTime(2028, 11, 1, 9), DateTime(2028, 12, 17, 9)]);
    expect(r.first.title, 'Beihilfe-Frist: 31.12.2028');
    expect(r.first.body, contains('1 Rechnung (100,00 €)'));
  });

  test('Frist sehr nah: gleich am nächsten Morgen', () {
    final r = plan([inv('a', 100, DateTime(2026, 3, 10))],
        DateTime(2028, 12, 20, 10));
    expect(r, hasLength(1));
    expect(r.single.kind, ReminderKind.beihilfeDeadline);
    expect(r.single.at, DateTime(2028, 12, 21, 9));
  });

  test('Abgelaufene Frist und eingereichte Rechnungen: keine Erinnerung', () {
    final r = plan([
      inv('alt', 100, DateTime(2024, 3, 10)),
      inv('weg', 900, DateTime(2028, 3, 10),
          beihilfe: const Claim(status: ClaimStatus.submitted),
          pkv: const Claim(status: ClaimStatus.submitted)),
    ], DateTime(2028, 9, 1, 10));
    expect(r, isEmpty);
  });

  test('Beihilfe lohnt sich, PKV-Entscheidung im Januar', () {
    final r = plan([inv('a', 500, DateTime(2026, 7, 1))],
        DateTime(2026, 8, 1, 8));
    expect(r.map((x) => x.kind), [
      ReminderKind.beihilfeSubmit,
      ReminderKind.pkvYearEnd,
      ReminderKind.beihilfeDeadline,
      ReminderKind.beihilfeDeadline,
    ]);
    // 1.7. + 14 Tage, dann alle 14 Tage bis nach heute.
    expect(r[0].at, DateTime(2026, 8, 12, 9));
    expect(r[0].body, contains('70,00 €'));
    expect(r[1].at, DateTime(2027, 1, 10, 9));
    expect(r[1].body, contains('615,00 €'));
  });

  test('PKV lohnt sich, wenn der Anteil die BRE übersteigt', () {
    final r = plan([inv('a', 1500, DateTime(2026, 7, 1))],
        DateTime(2026, 8, 1, 8));
    final pkv = r.where((x) => x.kind == ReminderKind.pkvSubmit).single;
    expect(pkv.at, DateTime(2026, 8, 12, 9));
    expect(pkv.title, 'Debeka einreichen (2026)');
    expect(pkv.body, contains('750,00 €'));
    expect(r.where((x) => x.kind == ReminderKind.pkvYearEnd), isEmpty);
  });

  test('Zurückgehaltene PKV-Rechnungen: keine Januar-Erinnerung', () {
    final r = plan([
      inv('a', 200, DateTime(2026, 7, 1),
          beihilfe: const Claim(status: ClaimStatus.submitted),
          pkv: const Claim(status: ClaimStatus.withheld)),
    ], DateTime(2026, 8, 1, 8));
    expect(r, isEmpty);
  });

  test('Abgeschaltet: keine Erinnerungen', () {
    const off = InsuranceProfile(
        id: 'daniel', name: 'Daniel', remindersEnabled: false);
    expect(
        plan([inv('a', 1500, DateTime(2026, 7, 1))], DateTime(2026, 8, 1),
            profile: off),
        isEmpty);
  });

  test('IDs sind stabil und eindeutig', () {
    final invoices = [
      inv('a', 500, DateTime(2026, 7, 1)),
      inv('b', 80, DateTime(2025, 2, 1)),
    ];
    final a = plan(invoices, DateTime(2026, 8, 1, 8));
    final b = plan(invoices, DateTime(2026, 8, 3, 8));
    expect(a.map((x) => x.id).toSet(), hasLength(a.length));
    expect(a.map((x) => x.id), everyElement(greaterThan(0)));
    expect(b.map((x) => x.id).toSet(), a.map((x) => x.id).toSet());
  });

  test('remindersEnabled wird gesichert', () {
    const off = InsuranceProfile(
        id: 'x', name: 'X', remindersEnabled: false, reminderLeadDays: 30);
    final back = profileFromJson(profileToJson(off));
    expect(back.remindersEnabled, isFalse);
    expect(back.reminderLeadDays, 30);
    expect(profileFromJson(profileToJson(bw)).remindersEnabled, isTrue);
  });

  test('BRE je Jahr: eigener Wert, sonst Standard', () {
    final p = bw.withPremiumRefundFor(2026, const Euro.cents(40000));
    expect(p.premiumRefundFor(2026), const Euro.cents(40000));
    expect(p.premiumRefundFor(2025), const Euro.cents(61500));
    expect(p.withPremiumRefundFor(2026, null).premiumRefundByYear, isEmpty);

    // 500 € PKV-Anteil: über der BRE 2026 (400 €), unter dem Standard.
    final invoices = [inv('a', 1000, DateTime(2026, 7, 1))];
    final s = YearSummary.of(p, 2026, invoices);
    expect(s.premiumRefund, const Euro.cents(40000));
    expect(s.pkvSubmissionPaysOff, isTrue);
    final r = recommendPkv(s, today: DateTime(2026, 8, 1));
    expect(r.reason, RecommendationReason.exceedsPremiumRefund);
    expect(r.premiumRefund, const Euro.cents(40000));
    expect(
        planReminders(profiles: [p], invoices: invoices, now: DateTime(2026, 8, 1))
            .map((x) => x.kind),
        contains(ReminderKind.pkvSubmit));
    expect(
        YearSummary.of(bw, 2026, invoices).pkvSubmissionPaysOff, isFalse);

    final back = profileFromJson(profileToJson(p));
    expect(back.premiumRefundByYear, {2026: const Euro.cents(40000)});
  });
}
