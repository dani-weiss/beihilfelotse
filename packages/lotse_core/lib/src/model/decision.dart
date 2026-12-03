import 'invoice.dart';
import 'money.dart';

/// Ein Bescheid von Beihilfe oder PKV (Leistungsabrechnung).
class ReimbursementDecision {
  const ReimbursementDecision({
    required this.id,
    required this.payer,
    required this.date,
    required this.lines,
    this.attachments = const [],
  });

  final String id;
  final Payer payer;
  final DateTime date;
  final List<DecisionLine> lines;

  /// Dateinamen der fotografierten Bescheidseiten.
  final List<String> attachments;

  Euro get totalReimbursed => Euro.sum(lines.map((l) => l.reimbursed));
}

/// Eine Zeile im Bescheid, einer Rechnung zugeordnet.
class DecisionLine {
  const DecisionLine({
    required this.invoiceId,
    required this.claimed,
    required this.reimbursed,
    this.reason,
  });

  final String invoiceId;

  /// Geltend gemachter Betrag (Rechnungsbetrag laut Bescheid).
  final Euro claimed;

  /// Tatsächlich erstatteter Betrag.
  final Euro reimbursed;

  /// Begründung für Kürzungen, falls im Bescheid angegeben.
  final String? reason;
}
