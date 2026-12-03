import 'money.dart';

/// Wer erstattet.
enum Payer { beihilfe, pkv }

enum ClaimStatus {
  /// Noch nicht eingereicht.
  open,

  /// Bewusst nicht einreichen (z. B. wegen Beitragsrückerstattung).
  withheld,

  submitted,
  reimbursed,
  partiallyReimbursed,
  rejected,
}

/// Stand einer Rechnung bei einem Kostenträger.
class Claim {
  const Claim({
    this.status = ClaimStatus.open,
    this.submittedOn,
    this.reimbursed,
    this.decisionId,
  });

  final ClaimStatus status;
  final DateTime? submittedOn;

  /// Tatsächlich erstatteter Betrag laut Bescheid.
  final Euro? reimbursed;

  /// Verweis auf den Bescheid, aus dem [reimbursed] stammt.
  final String? decisionId;

  bool get isSubmitted =>
      status == ClaimStatus.submitted ||
      status == ClaimStatus.reimbursed ||
      status == ClaimStatus.partiallyReimbursed ||
      status == ClaimStatus.rejected;

  bool get isSettled =>
      status == ClaimStatus.reimbursed ||
      status == ClaimStatus.partiallyReimbursed ||
      status == ClaimStatus.rejected;

  Claim copyWith({
    ClaimStatus? status,
    DateTime? submittedOn,
    Euro? reimbursed,
    String? decisionId,
  }) =>
      Claim(
        status: status ?? this.status,
        submittedOn: submittedOn ?? this.submittedOn,
        reimbursed: reimbursed ?? this.reimbursed,
        decisionId: decisionId ?? this.decisionId,
      );
}

/// Eine Arztrechnung, ein Rezept o. Ä.
class Invoice {
  const Invoice({
    required this.id,
    required this.personId,
    required this.treatmentDate,
    required this.invoiceDate,
    required this.provider,
    required this.amount,
    this.foreignAmount,
    this.paidOn,
    this.note,
    this.beihilfe = const Claim(),
    this.pkv = const Claim(),
    this.attachments = const [],
  });

  final String id;
  final String personId;

  /// Behandlungsdatum. Entscheidend für die Beitragsrückerstattung
  /// ("Datum der Behandlung, nicht das Datum der Rechnung").
  final DateTime treatmentDate;

  /// Rechnungsdatum. Entscheidend für die Beihilfe-Antragsfrist (Bund).
  final DateTime invoiceDate;

  /// Arzt, Apotheke, Klinik ...
  final String provider;

  /// Rechnungsbetrag in Euro (bei Fremdwährung umgerechnet).
  final Euro amount;

  final ForeignAmount? foreignAmount;
  final DateTime? paidOn;

  /// Freitext, z. B. "Rechnung finden und scannen".
  final String? note;

  final Claim beihilfe;
  final Claim pkv;

  /// Dateinamen gespeicherter Fotos (Rechnung, Rezept ...), relativ zum
  /// Anhangsordner der App.
  final List<String> attachments;

  int get year => treatmentDate.year;

  Claim claimFor(Payer payer) => payer == Payer.beihilfe ? beihilfe : pkv;

  Invoice withClaim(Payer payer, Claim claim) => Invoice(
        id: id,
        personId: personId,
        treatmentDate: treatmentDate,
        invoiceDate: invoiceDate,
        provider: provider,
        amount: amount,
        foreignAmount: foreignAmount,
        paidOn: paidOn,
        note: note,
        beihilfe: payer == Payer.beihilfe ? claim : beihilfe,
        pkv: payer == Payer.pkv ? claim : pkv,
        attachments: attachments,
      );
}
