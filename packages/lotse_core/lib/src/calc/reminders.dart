import '../model/invoice.dart';
import '../model/money.dart';
import '../model/profile.dart';
import 'recommendation.dart';
import 'year_summary.dart';

enum ReminderKind {
  /// Die Antragsfrist der Beihilfe läuft bald ab.
  beihilfeDeadline,

  /// Einreichen bei der Beihilfe lohnt sich (Pauschale überschritten).
  beihilfeSubmit,

  /// Einreichen bei der PKV lohnt sich (mehr als die BRE) oder die BRE ist
  /// ohnehin verloren.
  pkvSubmit,

  /// Das Jahr ist vorbei: bei der PKV einreichen oder die BRE mitnehmen.
  pkvYearEnd,
}

/// Eine geplante lokale Benachrichtigung.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.kind,
    required this.personId,
    required this.at,
    required this.title,
    required this.body,
  });

  /// Stabile Kennung, damit dieselbe Erinnerung beim Neuplanen ersetzt
  /// statt doppelt angelegt wird.
  final int id;
  final ReminderKind kind;
  final String personId;

  /// Ortszeit, zu der die Erinnerung erscheinen soll.
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => 'PlannedReminder($kind, $personId, $at, $title)';
}

/// Plant alle Erinnerungen aus dem aktuellen Datenstand.
///
/// Die App ruft das nach jeder Änderung auf und ersetzt alle geplanten
/// Benachrichtigungen. Deshalb hängen die Termine nur von den Daten ab,
/// nicht davon, wann die App zuletzt geöffnet wurde:
///
/// * **Frist Beihilfe:** [InsuranceProfile.reminderLeadDays] vor Ablauf und
///   noch einmal 14 Tage vorher, für alle offenen Rechnungen mit derselben
///   Frist zusammen.
/// * **Beihilfe lohnt sich:** [nudgeDays] nach dem Rechnungsdatum der
///   neuesten offenen Rechnung, danach alle [nudgeDays] Tage erneut.
/// * **PKV lohnt sich:** genauso, sobald die offenen Rechnungen eines Jahres
///   die Beitragsrückerstattung übersteigen.
/// * **Jahresende PKV:** am 10. Januar für das Vorjahr, wenn noch Rechnungen
///   offen sind und die BRE noch nicht verloren ist.
///
/// Alle Erinnerungen kommen um [hour] Uhr. Es werden höchstens [limit]
/// zurückgegeben, die frühesten zuerst (iOS hält nur 64 vor).
List<PlannedReminder> planReminders({
  required Iterable<InsuranceProfile> profiles,
  required Iterable<Invoice> invoices,
  required DateTime now,
  int hour = 9,
  int nudgeDays = 14,
  int limit = 40,
}) {
  final all = invoices.toList();
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(DateTime day) => DateTime(day.year, day.month, day.day, hour);
  final earliest = now.isBefore(at(today)) ? at(today) : at(_addDays(today, 1));

  final result = <PlannedReminder>[];
  void add(ReminderKind kind, InsuranceProfile p, String key, DateTime when,
      String title, String body) {
    if (when.isBefore(earliest)) return;
    result.add(PlannedReminder(
      id: _stableId('${kind.name}|${p.id}|$key'),
      kind: kind,
      personId: p.id,
      at: when,
      title: title,
      body: body,
    ));
  }

  /// Nächster Termin im Abstand von [nudgeDays] ab [anchor].
  DateTime nextNudge(DateTime anchor) {
    var d = at(_addDays(anchor, nudgeDays));
    while (d.isBefore(earliest)) {
      d = at(_addDays(d, nudgeDays));
    }
    return d;
  }

  for (final p in profiles) {
    if (!p.remindersEnabled) continue;
    final own = all.where((i) => i.personId == p.id).toList();
    final who = p.name;

    // ---------------------------------------------------- Frist Beihilfe
    final openBeihilfe =
        own.where((i) => i.beihilfe.status == ClaimStatus.open).toList();
    final byDeadline = <DateTime, List<Invoice>>{};
    for (final i in openBeihilfe) {
      final d = p.beihilfeDeadline.deadlineFor(i.invoiceDate);
      byDeadline.putIfAbsent(d, () => []).add(i);
    }
    for (final MapEntry(key: deadline, value: list) in byDeadline.entries) {
      if (deadline.isBefore(today)) continue;
      final sum = Euro.sum(list.map((i) => i.amount));
      final title = 'Beihilfe-Frist: ${_date(deadline)}';
      final body = '${_count(list.length)} ($sum) von $who müssen bis '
          '${_date(deadline)} bei der Beihilfe eingereicht sein, sonst '
          'verfällt der Anspruch.';
      final key = _date(deadline);
      final first = at(_addDays(deadline, -p.reminderLeadDays));
      final last = at(_addDays(deadline, -14));
      if (!first.isBefore(earliest)) {
        add(ReminderKind.beihilfeDeadline, p, '$key|1', first, title, body);
      } else if (last.isBefore(earliest)) {
        // Frist schon sehr nah: so bald wie möglich erinnern.
        add(ReminderKind.beihilfeDeadline, p, '$key|1', earliest, title, body);
      }
      if (last.isAfter(first)) {
        add(ReminderKind.beihilfeDeadline, p, '$key|2', last, title, body);
      }
    }

    // ------------------------------------------ Beihilfe lohnt sich
    final beihilfeYears = {
      for (final i in openBeihilfe)
        p.deductibleYearBasis == DeductibleYearBasis.invoiceYear
            ? i.invoiceDate.year
            : i.year,
    };
    var beihilfeGain = Euro.zero;
    DateTime? beihilfeAnchor;
    for (final y in beihilfeYears) {
      final s = YearSummary.of(p, y, own);
      final r = recommendBeihilfe(s, today: today);
      if (r.action != RecommendedAction.submit ||
          r.reason != RecommendationReason.beihilfeWorthIt) {
        continue;
      }
      beihilfeGain += r.expectedGain;
      for (final i in s.openFor(Payer.beihilfe)) {
        if (beihilfeAnchor == null || i.invoiceDate.isAfter(beihilfeAnchor)) {
          beihilfeAnchor = i.invoiceDate;
        }
      }
    }
    if (beihilfeAnchor != null && beihilfeGain.isPositive) {
      add(
        ReminderKind.beihilfeSubmit,
        p,
        'beihilfe',
        nextNudge(beihilfeAnchor),
        'Beihilfe einreichen lohnt sich',
        '$who: Für die offenen Rechnungen sind etwa $beihilfeGain '
            'Beihilfe zu erwarten.',
      );
    }

    // ------------------------------------------------------------- PKV
    final pkvYears = {
      for (final i in own)
        if (i.pkv.status == ClaimStatus.open) i.year,
    };
    for (final y in pkvYears) {
      final s = YearSummary.of(p, y, own);
      final r = recommendPkv(s, today: today);
      final open = s.invoices.where((i) => i.pkv.status == ClaimStatus.open);
      if (r.action == RecommendedAction.submit) {
        final anchor =
            open.map((i) => i.invoiceDate).reduce((a, b) => a.isAfter(b) ? a : b);
        final why = r.reason == RecommendationReason.premiumRefundAlreadyLost
            ? 'Die Beitragsrückerstattung für $y ist schon verloren'
            : 'Die offenen Rechnungen übersteigen die Beitragsrückerstattung';
        add(
          ReminderKind.pkvSubmit,
          p,
          '$y',
          nextNudge(anchor),
          '${p.pkvName} einreichen ($y)',
          '$who: $why. Einreichen bringt etwa ${r.expectedGain}.',
        );
      } else if (r.action == RecommendedAction.wait &&
          p.expectedPremiumRefund.isPositive) {
        add(
          ReminderKind.pkvYearEnd,
          p,
          '$y',
          at(DateTime(y + 1, 1, 10)),
          '${p.pkvName}: Jahr $y abschließen',
          '$who: Offene Rechnungen von $y (${p.pkvName}-Anteil '
              '${s.pkvShareNotSubmitted}) liegen unter der '
              'Beitragsrückerstattung von ${p.expectedPremiumRefund}. '
              'Zurückhalten oder doch einreichen?',
        );
      }
    }
  }

  result.sort((a, b) => a.at.compareTo(b.at));
  return result.length > limit ? result.sublist(0, limit) : result;
}

DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String _count(int n) => n == 1 ? '1 Rechnung' : '$n Rechnungen';

/// FNV-1a, auf 31 Bit gekürzt (Android erwartet positive 32-Bit-IDs).
int _stableId(String key) {
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}
