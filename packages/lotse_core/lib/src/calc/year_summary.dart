import '../model/invoice.dart';
import '../model/money.dart';
import '../model/profile.dart';

/// Kennzahlen einer Person für ein Behandlungsjahr.
///
/// Übernimmt die Logik der bisherigen Excel-Liste und macht sie
/// unabhängig von festen 50/50-Sätzen.
class YearSummary {
  YearSummary._({
    required this.profile,
    required this.year,
    required this.invoices,
    required this.beihilfeInvoices,
  });

  factory YearSummary.of(
    InsuranceProfile profile,
    int year,
    Iterable<Invoice> allInvoices,
  ) {
    final own = allInvoices.where((i) => i.personId == profile.id);
    final byTreatment =
        own.where((i) => i.year == year).toList(growable: false);
    final byDeductibleYear = switch (profile.deductibleYearBasis) {
      DeductibleYearBasis.treatmentYear => byTreatment,
      DeductibleYearBasis.invoiceYear => own
          .where((i) => i.invoiceDate.year == year)
          .toList(growable: false),
    };
    return YearSummary._(
      profile: profile,
      year: year,
      invoices: byTreatment,
      beihilfeInvoices: byDeductibleYear,
    );
  }

  final InsuranceProfile profile;
  final int year;
  /// Rechnungen mit Behandlung in [year] (maßgeblich für PKV und BRE).
  final List<Invoice> invoices;

  /// Rechnungen, die für die Kostendämpfungspauschale in [year] zählen.
  /// Je nach Dienstherr nach Behandlungs- oder Rechnungsjahr.
  final List<Invoice> beihilfeInvoices;

  /// Summe aller Rechnungen des Jahres.
  Euro get total => Euro.sum(invoices.map((i) => i.amount));

  Iterable<Invoice> _where(Payer payer, bool Function(Claim c) test) =>
      (payer == Payer.beihilfe ? beihilfeInvoices : invoices)
          .where((i) => test(i.claimFor(payer)));

  Iterable<Invoice> openFor(Payer payer) =>
      _where(payer, (c) => c.status == ClaimStatus.open);

  Iterable<Invoice> submittedFor(Payer payer) =>
      _where(payer, (c) => c.isSubmitted);

  int _rate(Payer payer) => payer == Payer.beihilfe
      ? profile.beihilfeRatePercent
      : profile.pkvRatePercent;

  /// Anteil des Kostenträgers an einer Menge Rechnungen, ohne Abzüge.
  Euro grossShare(Payer payer, Iterable<Invoice> of) =>
      Euro.sum(of.map((i) => i.amount.percent(_rate(payer))));

  // ---------------------------------------------------------------- Beihilfe

  /// Beihilfe, die für bereits eingereichte Rechnungen zu erwarten ist.
  /// Die Kostendämpfungspauschale wird von den ersten Anträgen abgezogen.
  Euro get beihilfeExpectedForSubmitted {
    final gross = grossShare(Payer.beihilfe, submittedFor(Payer.beihilfe));
    return (gross - profile.beihilfeAnnualDeductible).clampMin(Euro.zero);
  }

  /// Wie viel von der Kostendämpfungspauschale noch nicht "verbraucht" ist.
  Euro get beihilfeRemainingDeductible {
    final gross = grossShare(Payer.beihilfe, submittedFor(Payer.beihilfe));
    return (profile.beihilfeAnnualDeductible - gross).clampMin(Euro.zero);
  }

  /// Zusätzliche Beihilfe, wenn alle offenen Rechnungen eingereicht würden.
  /// Entspricht "Möglicher weiterer Erstattungsbetrag Beihilfe" in Excel.
  Euro get beihilfePotentialForOpen {
    final gross = grossShare(Payer.beihilfe, openFor(Payer.beihilfe));
    return (gross - beihilfeRemainingDeductible).clampMin(Euro.zero);
  }

  /// Beihilfe für das ganze Jahr, wenn alles eingereicht wird.
  Euro get beihilfeExpectedTotal =>
      beihilfeExpectedForSubmitted + beihilfePotentialForOpen;

  // --------------------------------------------------------------------- PKV

  /// Wurde in diesem Jahr schon etwas bei der PKV eingereicht?
  /// Dann ist die Beitragsrückerstattung in der Regel verloren.
  /// Beitragsrückerstattung, die für dieses Jahr erwartet wird.
  Euro get premiumRefund => profile.premiumRefundFor(year);

  bool get premiumRefundAlreadyLost => submittedFor(Payer.pkv).isNotEmpty;

  /// PKV-Anteil der Rechnungen, die noch nicht bei der PKV eingereicht wurden
  /// (offen oder bewusst zurückgehalten).
  Euro get pkvShareNotSubmitted => grossShare(
        Payer.pkv,
        _where(Payer.pkv, (c) => !c.isSubmitted),
      );

  /// Lohnt es sich, bei der PKV einzureichen, statt die
  /// Beitragsrückerstattung mitzunehmen?
  bool get pkvSubmissionPaysOff =>
      premiumRefundAlreadyLost ||
      pkvShareNotSubmitted > premiumRefund;

  /// Was die PKV im besten Fall für das Jahr bringt: entweder Erstattung
  /// aller Rechnungen oder die Beitragsrückerstattung.
  Euro get pkvBestCaseTotal => pkvSubmissionPaysOff
      ? grossShare(Payer.pkv, invoices)
      : premiumRefund;

  // ------------------------------------------------------------------- Saldo

  /// Bereits tatsächlich erstattet (laut erfassten Bescheiden).
  Euro reimbursedSoFar(Payer payer) => Euro.sum(invoices
      .map((i) => i.claimFor(payer).reimbursed)
      .whereType<Euro>());

  /// Eingereicht, aber noch kein Bescheid: so viel Geld steht noch aus.
  /// Entspricht "Ausstehende Erstattungen" in Excel.
  Euro get outstanding {
    Euro pending(Payer payer) => grossShare(
          payer,
          _where(payer, (c) => c.status == ClaimStatus.submitted),
        );
    // Bei der Beihilfe kann die Pauschale noch abgezogen werden; das ist
    // eine obere Schätzung.
    return pending(Payer.beihilfe) + pending(Payer.pkv);
  }

  /// Ergebnis des Jahres bei der besten Strategie, ohne Versicherungsbeiträge.
  /// Positiv: man bekommt Geld heraus. Negativ: man zahlt drauf.
  /// Entspricht "Kosten gesamt" in Excel.
  Euro get bestCaseBalance => beihilfeExpectedTotal + pkvBestCaseTotal - total;
}
