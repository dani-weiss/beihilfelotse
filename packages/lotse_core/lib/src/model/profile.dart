import 'dienstherr.dart';
import 'money.dart';

/// Wie lange man Zeit hat, eine Rechnung bei der Beihilfe einzureichen.
/// Die Frist unterscheidet sich je Dienstherr (Bund: 3 Jahre nach
/// Rechnungsdatum, § 54 BBhV; viele Länder 1–2 Jahre).
class ClaimDeadline {
  const ClaimDeadline.months(this.months, {this.from = DeadlineStart.invoiceDate});

  /// Fristen "2 Kalenderjahre": Ende des übernächsten Kalenderjahres.
  const ClaimDeadline.calendarYears(int years)
      : months = years * 12,
        from = DeadlineStart.endOfYear;

  final int months;
  final DeadlineStart from;

  DateTime deadlineFor(DateTime invoiceDate) {
    switch (from) {
      case DeadlineStart.invoiceDate:
        return DateTime(invoiceDate.year, invoiceDate.month + months, invoiceDate.day);
      case DeadlineStart.endOfYear:
        return DateTime(invoiceDate.year + months ~/ 12, 12, 31);
    }
  }
}

enum DeadlineStart { invoiceDate, endOfYear }

/// Welchem Kalenderjahr eine Rechnung für die Kostendämpfungspauschale
/// zugerechnet wird.
enum DeductibleYearBasis {
  /// Jahr der Behandlung.
  treatmentYear,

  /// Jahr, in dem die Rechnung gestellt wurde (Baden-Württemberg:
  /// "für jedes Kalenderjahr, in dem beihilfefähige Aufwendungen in Rechnung
  /// gestellt sind").
  invoiceYear,
}

/// Einstellungen einer Person (Daniel, Schwester, Kind, ...).
/// Alle Werte sind bewusst konfigurierbar, weil sie je Dienstherr, Tarif
/// und Lebenssituation verschieden sind.
class InsuranceProfile {
  const InsuranceProfile({
    required this.id,
    required this.name,
    this.beihilfeRatePercent = 50,
    int? pkvRatePercent,
    this.beihilfeAnnualDeductible = Euro.zero,
    this.beihilfeMinimumClaim = Euro.zero,
    this.beihilfeDeadline = const ClaimDeadline.months(36),
    this.deductibleYearBasis = DeductibleYearBasis.treatmentYear,
    this.dienstherr,
    this.expectedPremiumRefund = Euro.zero,
    this.premiumRefundByYear = const {},
    this.reminderLeadDays = 60,
    this.remindersEnabled = true,
  }) : pkvRatePercent = pkvRatePercent ?? 100 - beihilfeRatePercent;

  final String id;
  final String name;

  /// Voreinstellung für Beamte des Landes Baden-Württemberg (LBV):
  /// Antragsfrist bis Ende des zweiten Kalenderjahres nach Rechnungsstellung,
  /// Kostendämpfungspauschale je Jahr der Rechnungsstellung.
  /// [deductible] hängt von der Besoldungsgruppe ab (z. B. 180 € für
  /// A 13–A 14, R 1, W 1, H 1–H 2, aktive Beamte).
  const InsuranceProfile.badenWuerttemberg({
    required String id,
    required String name,
    int beihilfeRatePercent = 50,
    Euro deductible = const Euro.cents(18000),
    Euro expectedPremiumRefund = Euro.zero,
    Map<int, Euro> premiumRefundByYear = const {},
  }) : this(
          id: id,
          name: name,
          beihilfeRatePercent: beihilfeRatePercent,
          beihilfeAnnualDeductible: deductible,
          beihilfeDeadline: const ClaimDeadline.calendarYears(2),
          deductibleYearBasis: DeductibleYearBasis.invoiceYear,
          dienstherr: Dienstherr.badenWuerttemberg,
          expectedPremiumRefund: expectedPremiumRefund,
          premiumRefundByYear: premiumRefundByYear,
        );

  /// Bemessungssatz der Beihilfe, z. B. 50 oder 70.
  final int beihilfeRatePercent;

  /// Anteil, den der Beihilfetarif der PKV übernimmt (meist Rest auf 100 %).
  final int pkvRatePercent;

  /// Kostendämpfungspauschale / Selbstbehalt der Beihilfe pro Kalenderjahr.
  /// Wird vom Beihilfeanspruch abgezogen (nicht vom Rechnungsbetrag).
  final Euro beihilfeAnnualDeductible;

  /// Mindestbetrag der Aufwendungen, ab dem ein Antrag gestellt werden kann
  /// bzw. sollte (bei manchen Beihilfestellen vorgeschrieben).
  final Euro beihilfeMinimumClaim;

  final ClaimDeadline beihilfeDeadline;

  final DeductibleYearBasis deductibleYearBasis;

  /// Dienstherr, aus dessen Voreinstellung das Profil stammt; `null` bei
  /// einem anderen Dienstherrn mit eigenen Werten.
  final Dienstherr? dienstherr;

  /// Erwartete Beitragsrückerstattung der PKV, wenn im Jahr keine Leistungen
  /// in Anspruch genommen werden.
  final Euro expectedPremiumRefund;

  /// Beitragsrückerstattung je Kalenderjahr, wenn sie von
  /// [expectedPremiumRefund] abweicht (die BRE ändert sich von Jahr zu Jahr).
  final Map<int, Euro> premiumRefundByYear;

  /// Beitragsrückerstattung, mit der für [year] gerechnet wird.
  Euro premiumRefundFor(int year) =>
      premiumRefundByYear[year] ?? expectedPremiumRefund;

  /// Wie viele Tage vor Fristablauf erinnert werden soll.
  final int reminderLeadDays;

  /// Ob die App für diese Person Erinnerungen plant.
  final bool remindersEnabled;

  /// Kopie mit eigener BRE für [year]; `null` nimmt wieder den Standardwert.
  InsuranceProfile withPremiumRefundFor(int year, Euro? value) =>
      InsuranceProfile(
        id: id,
        name: name,
        beihilfeRatePercent: beihilfeRatePercent,
        pkvRatePercent: pkvRatePercent,
        beihilfeAnnualDeductible: beihilfeAnnualDeductible,
        beihilfeMinimumClaim: beihilfeMinimumClaim,
        beihilfeDeadline: beihilfeDeadline,
        deductibleYearBasis: deductibleYearBasis,
        dienstherr: dienstherr,
        expectedPremiumRefund: expectedPremiumRefund,
        premiumRefundByYear: {
          for (final e in premiumRefundByYear.entries)
            if (e.key != year) e.key: e.value,
          if (value != null) year: value,
        },
        reminderLeadDays: reminderLeadDays,
        remindersEnabled: remindersEnabled,
      );
}
