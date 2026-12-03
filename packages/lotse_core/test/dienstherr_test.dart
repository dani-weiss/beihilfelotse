import 'package:lotse_core/lotse_core.dart';
import 'package:test/test.dart';

void main() {
  test('Bund und alle 16 Länder', () {
    expect(Dienstherr.values, hasLength(17));
    for (final d in Dienstherr.values) {
      expect(d.beihilfestelle, isNotEmpty, reason: d.label);
      expect(d.deadline.months, inInclusiveRange(12, 36), reason: d.label);
    }
  });

  test('Pauschale nur bei Ländern, die eine haben', () {
    for (final d in Dienstherr.values) {
      if (!d.hasAnnualDeductible) {
        expect(d.deductible, Euro.zero, reason: d.label);
      }
    }
    expect(Dienstherr.badenWuerttemberg.deductible, const Euro.cents(18000));
    expect(Dienstherr.rheinlandPfalz.deductible, const Euro.cents(30000));
    expect(Dienstherr.rheinlandPfalz.yearBasis, DeductibleYearBasis.invoiceYear);
  });

  test('Fristen', () {
    final d = DateTime(2026, 3, 2);
    expect(Dienstherr.hamburg.deadline.deadlineFor(d), DateTime(2028, 3, 2));
    expect(Dienstherr.bremen.deadline.deadlineFor(d), DateTime(2027, 3, 2));
    expect(Dienstherr.badenWuerttemberg.deadline.deadlineFor(d),
        DateTime(2028, 12, 31));
  });

  test('alte Profile ohne Dienstherr werden erkannt', () {
    Json old(Map<String, Object?> deadline) => {
          'id': 'p',
          'name': 'X',
          'beihilfeRatePercent': 50,
          'beihilfeDeadline': deadline,
          'pkvName': 'Debeka',
        };
    expect(profileFromJson(old({'months': 24, 'from': 'endOfYear'})).dienstherr,
        Dienstherr.badenWuerttemberg);
    expect(profileFromJson(old({'months': 36, 'from': 'invoiceDate'})).dienstherr,
        Dienstherr.bund);
    expect(profileFromJson(old({'months': 18, 'from': 'invoiceDate'})).dienstherr,
        isNull);
  });

  test('Dienstherr wird gespeichert', () {
    const p = InsuranceProfile(id: 'p', name: 'X', dienstherr: Dienstherr.hessen);
    expect(profileFromJson(profileToJson(p)).dienstherr, Dienstherr.hessen);
  });
}
