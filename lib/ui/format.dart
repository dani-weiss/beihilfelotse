import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lotse_core/lotse_core.dart';

final _date = DateFormat('dd.MM.yyyy');

String formatDate(DateTime d) => _date.format(d);

String formatEuro(Euro e) => e.toString();

/// Liest "12,50", "12.50" oder "1.234,56" als Euro.
Euro? parseEuro(String input) {
  var s = input.trim().replaceAll('€', '').replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(s);
  return v == null ? null : Euro.fromDouble(v);
}

/// Euro als Eingabetext, z. B. "12,50".
String euroInput(Euro e) =>
    (e.cents / 100).toStringAsFixed(2).replaceAll('.', ',');

double? parseDecimal(String input) =>
    double.tryParse(input.trim().replaceAll(',', '.'));

String payerLabel(Payer payer) =>
    payer == Payer.beihilfe ? 'Beihilfe' : 'PKV';

/// „der Beihilfe“ / „der PKV“, für Sätze wie „bei der PKV einreichen“.
String payerDative(Payer payer) => 'der ${payerLabel(payer)}';

String statusLabel(ClaimStatus s) => switch (s) {
      ClaimStatus.open => 'offen',
      ClaimStatus.withheld => 'zurückgehalten',
      ClaimStatus.submitted => 'eingereicht',
      ClaimStatus.reimbursed => 'erstattet',
      ClaimStatus.partiallyReimbursed => 'teilweise erstattet',
      ClaimStatus.rejected => 'abgelehnt',
    };

Color statusColor(ClaimStatus s, ColorScheme c) => switch (s) {
      ClaimStatus.open => c.outline,
      ClaimStatus.withheld => c.tertiary,
      ClaimStatus.submitted => c.primary,
      ClaimStatus.reimbursed => Colors.green.shade700,
      ClaimStatus.partiallyReimbursed => Colors.orange.shade800,
      ClaimStatus.rejected => c.error,
    };

/// Text für eine Empfehlung, z. B. auf dem Dashboard.
String recommendationText(Recommendation r, InsuranceProfile profile) {
  final who = payerDative(r.payer);
  final gain = formatEuro(r.expectedGain);
  final due = r.deadline == null ? '' : ' Frist: ${formatDate(r.deadline!)}.';
  return switch (r.reason) {
    RecommendationReason.noOpenInvoices => 'Bei $who ist nichts offen.',
    RecommendationReason.deadlineApproaching =>
      'Jetzt bei $who einreichen, die Frist läuft bald ab.$due',
    RecommendationReason.belowMinimumClaim =>
      'Bei $who noch sammeln, der Mindestbetrag ist nicht erreicht.$due',
    RecommendationReason.belowDeductible =>
      'Bei $who noch sammeln: Die offenen Rechnungen liegen unter der '
          'Kostendämpfungspauschale.$due',
    RecommendationReason.beihilfeWorthIt =>
      'Einreichen bei $who lohnt sich: etwa $gain.$due',
    RecommendationReason.premiumRefundAlreadyLost =>
      'Die Beitragsrückerstattung ist für dieses Jahr schon weg. '
          'Rest bei $who einreichen: etwa $gain.',
    RecommendationReason.exceedsPremiumRefund =>
      'Einreichen bei $who lohnt sich: $gain sind mehr als die '
          'Beitragsrückerstattung von ${formatEuro(r.premiumRefund ?? profile.expectedPremiumRefund)}.',
    RecommendationReason.belowPremiumRefundYearOpen =>
      'Bei $who noch sammeln: $gain liegen unter der '
          'Beitragsrückerstattung von ${formatEuro(r.premiumRefund ?? profile.expectedPremiumRefund)}.',
    RecommendationReason.belowPremiumRefundYearClosed =>
      'Nicht bei $who einreichen: Die Beitragsrückerstattung '
          '(${formatEuro(r.premiumRefund ?? profile.expectedPremiumRefund)}) ist mehr wert als $gain.',
  };
}

IconData recommendationIcon(RecommendedAction a) => switch (a) {
      RecommendedAction.submit => Icons.send,
      RecommendedAction.wait => Icons.hourglass_bottom,
      RecommendedAction.withhold => Icons.savings,
      RecommendedAction.nothing => Icons.check_circle_outline,
    };

/// Verständliche Fehlermeldung statt technischer Ausnahme.
String friendlyScanError(Object e) {
  final text = e.toString().toLowerCase();
  if (text.contains('camera_access_denied')) {
    return 'Kein Zugriff auf die Kamera. Bitte in den Einstellungen des '
        'Telefons erlauben.';
  }
  if (text.contains('photo_access_denied')) {
    return 'Kein Zugriff auf die Fotos. Bitte in den Einstellungen des '
        'Telefons erlauben.';
  }
  if (text.contains('password') || text.contains('pdf')) {
    return 'Das PDF ließ sich nicht lesen (evtl. passwortgeschützt). '
        'Ein Foto der Rechnung geht immer.';
  }
  return 'Das Dokument konnte nicht gelesen werden. Bitte noch einmal '
      'versuchen oder die Werte von Hand eintragen.';
}
