import '../model/invoice.dart';
import '../model/money.dart';
import 'year_summary.dart';

enum RecommendedAction {
  /// Nichts offen.
  nothing,

  /// Jetzt einreichen.
  submit,

  /// Noch sammeln.
  wait,

  /// Nicht einreichen (Beitragsrückerstattung ist mehr wert).
  withhold,
}

enum RecommendationReason {
  noOpenInvoices,

  // Beihilfe
  deadlineApproaching,
  belowMinimumClaim,
  belowDeductible,
  beihilfeWorthIt,

  // PKV
  premiumRefundAlreadyLost,
  exceedsPremiumRefund,
  belowPremiumRefundYearOpen,
  belowPremiumRefundYearClosed,
}

class Recommendation {
  const Recommendation({
    required this.payer,
    required this.action,
    required this.reason,
    this.expectedGain = Euro.zero,
    this.deadline,
    this.premiumRefund,
  });

  final Payer payer;
  final RecommendedAction action;
  final RecommendationReason reason;

  /// Wie viel das Einreichen der offenen Rechnungen bringen würde.
  final Euro expectedGain;

  /// Frühester Fristablauf der offenen Rechnungen (nur Beihilfe).
  final DateTime? deadline;

  /// Beitragsrückerstattung des Jahres (nur PKV).
  final Euro? premiumRefund;
}

/// Empfehlung für die Beihilfe.
///
/// Bei der Beihilfe verliert man durch Einreichen nichts. Gründe zu warten
/// sind nur ein Mindestbetrag oder dass man noch unter der
/// Kostendämpfungspauschale liegt. Eine nahende Frist geht immer vor.
Recommendation recommendBeihilfe(YearSummary s, {required DateTime today}) {
  final open = s.openFor(Payer.beihilfe).toList();
  if (open.isEmpty) {
    return const Recommendation(
      payer: Payer.beihilfe,
      action: RecommendedAction.nothing,
      reason: RecommendationReason.noOpenInvoices,
    );
  }

  final deadline = open
      .map((i) => s.profile.beihilfeDeadline.deadlineFor(i.invoiceDate))
      .reduce((a, b) => a.isBefore(b) ? a : b);
  final gain = s.beihilfePotentialForOpen;

  Recommendation r(RecommendedAction a, RecommendationReason why) =>
      Recommendation(
        payer: Payer.beihilfe,
        action: a,
        reason: why,
        expectedGain: gain,
        deadline: deadline,
      );

  final remindFrom =
      deadline.subtract(Duration(days: s.profile.reminderLeadDays));
  if (!today.isBefore(remindFrom)) {
    return r(RecommendedAction.submit, RecommendationReason.deadlineApproaching);
  }

  final openAmount = Euro.sum(open.map((i) => i.amount));
  if (openAmount < s.profile.beihilfeMinimumClaim) {
    return r(RecommendedAction.wait, RecommendationReason.belowMinimumClaim);
  }
  if (!gain.isPositive) {
    return r(RecommendedAction.wait, RecommendationReason.belowDeductible);
  }
  return r(RecommendedAction.submit, RecommendationReason.beihilfeWorthIt);
}

/// Empfehlung für die PKV mit Blick auf die Beitragsrückerstattung.
///
/// Solange das Jahr läuft und die Rechnungen unter der erwarteten
/// Rückerstattung liegen, wird gesammelt. Nach Jahresende wird entschieden.
Recommendation recommendPkv(YearSummary s, {required DateTime today}) {
  final notSubmitted = s.invoices.where((i) => !i.pkv.isSubmitted);
  if (notSubmitted.isEmpty) {
    return const Recommendation(
      payer: Payer.pkv,
      action: RecommendedAction.nothing,
      reason: RecommendationReason.noOpenInvoices,
    );
  }
  final gain = s.pkvShareNotSubmitted;

  Recommendation r(RecommendedAction a, RecommendationReason why) =>
      Recommendation(
        payer: Payer.pkv,
        action: a,
        reason: why,
        expectedGain: gain,
        premiumRefund: s.premiumRefund,
      );

  if (s.premiumRefundAlreadyLost) {
    return r(RecommendedAction.submit,
        RecommendationReason.premiumRefundAlreadyLost);
  }
  if (s.pkvSubmissionPaysOff) {
    return r(RecommendedAction.submit, RecommendationReason.exceedsPremiumRefund);
  }
  if (today.year <= s.year) {
    return r(RecommendedAction.wait,
        RecommendationReason.belowPremiumRefundYearOpen);
  }
  return r(RecommendedAction.withhold,
      RecommendationReason.belowPremiumRefundYearClosed);
}
