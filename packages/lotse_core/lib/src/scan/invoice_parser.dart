import '../model/money.dart';
import 'text_tools.dart';

/// Was aus einem Rechnungsfoto erkannt wurde. Alle Felder sind Vorschläge,
/// die der Nutzer vor dem Speichern prüft.
class InvoiceDraft {
  const InvoiceDraft({
    this.provider,
    this.invoiceDate,
    this.treatmentDate,
    this.amount,
    this.currency,
  });

  final String? provider;
  final DateTime? invoiceDate;
  final DateTime? treatmentDate;

  /// Rechnungsbetrag in der Währung der Rechnung (Zahlenwert in Cent).
  final Euro? amount;

  /// ISO-Code, falls eine andere Währung als Euro erkannt wurde.
  final String? currency;

  bool get isForeign => currency != null && currency != 'EUR';

  bool get isEmpty =>
      provider == null &&
      invoiceDate == null &&
      treatmentDate == null &&
      amount == null;
}

const _totalKeywords = [
  'rechnungsbetrag',
  'gesamtbetrag',
  'zu zahlender betrag',
  'zu zahlen',
  'zahlbetrag',
  'endbetrag',
  'rechnungssumme',
  'gesamtsumme',
  'summe',
  'gesamt',
  'total',
];

const _invoiceDateKeywords = [
  'rechnungsdatum',
  'rechnung vom',
  'datum der rechnung',
  'fecha',
];

const _treatmentKeywords = [
  'behandlungsdatum',
  'behandlung vom',
  'behandlung am',
  'behandlungszeitraum',
  'leistungsdatum',
  'leistungszeitraum',
  'abgabedatum',
];

const _providerHints = [
  'dr.',
  'dr ',
  'praxis',
  'apotheke',
  'klinik',
  'krankenhaus',
  'mvz',
  'zahnarzt',
  'labor',
  'facharzt',
  'physiotherap',
  'heilpraktiker',
  'radiolog',
  'medizin',
];

/// Zeilen, deren Datum kein Behandlungs- oder Rechnungsdatum ist.
const _ignoreDateKeywords = ['geb.', 'geboren', 'geburtsdatum', 'faellig', 'zahlbar bis'];

const _currencyCodes = ['EUR', 'UYU', 'USD', 'ARS', 'CHF', 'GBP', 'BRL', 'CLP'];

/// Erkennt die wichtigsten Felder einer Arztrechnung aus erkanntem Text.
///
/// Bewusst einfache Heuristiken: Schlüsselwörter für Betrag und Daten,
/// sonst der größte Betrag und das früheste Datum.
InvoiceDraft parseInvoiceText(List<String> lines) {
  final clean = lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final norm = clean.map(normalize).toList();

  // Betrag: Zeile mit Stichwort, sonst die Zeile danach, sonst größter Betrag.
  Euro? amount;
  outer:
  for (final kw in _totalKeywords) {
    for (var i = 0; i < clean.length; i++) {
      if (!norm[i].contains(kw)) continue;
      if (containsAny(norm[i], const ['zwischensumme', 'subtotal'])) continue;
      for (final j in [i, i + 1]) {
        if (j >= clean.length) continue;
        final found = findAmounts(clean[j]);
        if (found.isNotEmpty) {
          amount = found.last;
          break outer;
        }
      }
    }
  }
  if (amount == null) {
    final all = clean.expand(findAmounts).where((a) => a.isPositive).toList();
    if (all.isNotEmpty) amount = all.reduce(Euro.max);
  }

  DateTime? dateNear(List<String> keywords) {
    for (var i = 0; i < clean.length; i++) {
      if (!containsAny(norm[i], keywords)) continue;
      for (final j in [i, i + 1]) {
        if (j >= clean.length) continue;
        final found = findDates(clean[j]);
        if (found.isNotEmpty) return found.first;
      }
    }
    return null;
  }

  final usableDates = <DateTime>[
    for (var i = 0; i < clean.length; i++)
      if (!containsAny(norm[i], _ignoreDateKeywords)) ...findDates(clean[i]),
  ];
  usableDates.sort();

  final invoiceDate =
      dateNear(_invoiceDateKeywords) ?? (usableDates.isEmpty ? null : usableDates.last);
  final treatmentDate =
      dateNear(_treatmentKeywords) ?? (usableDates.isEmpty ? null : usableDates.first);

  // Leistungserbringer: erste Zeile mit typischem Hinweis, sonst erste
  // Zeile, die überwiegend aus Buchstaben besteht.
  String? provider;
  for (var i = 0; i < clean.length && i < 15; i++) {
    if (containsAny('${norm[i]} ', _providerHints) &&
        !norm[i].contains('rechnung')) {
      provider = clean[i];
      break;
    }
  }
  provider ??= clean.cast<String?>().firstWhere(
        (l) {
          final letters = RegExp(r'[A-Za-zÄÖÜäöüß]').allMatches(l!).length;
          return letters >= 4 && letters >= l.length * 0.6;
        },
        orElse: () => null,
      );

  String? currency;
  final joined = clean.join(' ');
  for (final code in _currencyCodes) {
    if (RegExp('\\b$code\\b').hasMatch(joined)) {
      currency = code;
      break;
    }
  }
  if (currency == null && joined.contains('€')) currency = 'EUR';
  if (currency == null && RegExp(r'\$\s?U|pesos', caseSensitive: false).hasMatch(joined)) {
    currency = 'UYU';
  }

  return InvoiceDraft(
    provider: provider,
    invoiceDate: invoiceDate,
    treatmentDate: treatmentDate,
    amount: amount,
    currency: currency,
  );
}
