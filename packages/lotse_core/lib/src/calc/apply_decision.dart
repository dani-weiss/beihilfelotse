import '../model/decision.dart';
import '../model/invoice.dart';
import '../model/money.dart';
import '../model/profile.dart';

/// Ergebnis für eine Rechnung, nachdem ein Bescheid erfasst wurde.
class DecisionOutcome {
  const DecisionOutcome({
    required this.invoice,
    required this.expected,
    required this.reimbursed,
  });

  /// Rechnung mit aktualisiertem Status.
  final Invoice invoice;

  /// Was nach Bemessungssatz zu erwarten war.
  final Euro expected;
  final Euro reimbursed;

  /// Differenz zum erwarteten Betrag (positiv = gekürzt).
  Euro get shortfall => (expected - reimbursed).clampMin(Euro.zero);
}

/// Überträgt einen Bescheid auf die Rechnungen und erkennt, was voll,
/// teilweise oder gar nicht erstattet wurde.
///
/// Kürzungen bei der Beihilfe können auch von der
/// Kostendämpfungspauschale kommen; die App sollte das beim Anzeigen
/// unterscheiden (siehe [DecisionOutcome.shortfall]).
List<DecisionOutcome> applyDecision({
  required ReimbursementDecision decision,
  required Iterable<Invoice> invoices,
  required InsuranceProfile profile,
  Euro tolerance = const Euro.cents(1),
}) {
  final byId = {for (final i in invoices) i.id: i};
  final rate = decision.payer == Payer.beihilfe
      ? profile.beihilfeRatePercent
      : profile.pkvRatePercent;

  final outcomes = <DecisionOutcome>[];
  for (final line in decision.lines) {
    final invoice = byId[line.invoiceId];
    if (invoice == null) continue;

    final expected = invoice.amount.percent(rate);
    final ClaimStatus status;
    if (!line.reimbursed.isPositive) {
      status = ClaimStatus.rejected;
    } else if (line.reimbursed + tolerance >= expected) {
      status = ClaimStatus.reimbursed;
    } else {
      status = ClaimStatus.partiallyReimbursed;
    }

    final old = invoice.claimFor(decision.payer);
    final updated = invoice.withClaim(
      decision.payer,
      old.copyWith(
        status: status,
        submittedOn: old.submittedOn,
        reimbursed: line.reimbursed,
        decisionId: decision.id,
      ),
    );
    outcomes.add(DecisionOutcome(
      invoice: updated,
      expected: expected,
      reimbursed: line.reimbursed,
    ));
  }
  return outcomes;
}
