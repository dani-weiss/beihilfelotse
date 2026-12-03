import 'dienstherr.dart';
import 'decision.dart';
import 'invoice.dart';
import 'money.dart';
import 'profile.dart';

/// JSON-Format für Speicherung und Backup.
///
/// Bewusst handgeschrieben (ohne Codegenerierung) und versioniert, damit
/// alte Backups lesbar bleiben.
const int jsonSchemaVersion = 1;

typedef Json = Map<String, Object?>;

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _parseDate(Object? v) {
  final parts = (v as String).split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

DateTime? _parseDateOpt(Object? v) => v == null ? null : _parseDate(v);

Euro _euro(Object? v) => Euro.cents((v as num).toInt());
Euro? _euroOpt(Object? v) => v == null ? null : _euro(v);

List<String> _strings(Object? v) =>
    v == null ? const [] : (v as List<Object?>).cast<String>().toList();

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

// ------------------------------------------------------------------ Profile

Json profileToJson(InsuranceProfile p) => {
      'id': p.id,
      'name': p.name,
      'beihilfeRatePercent': p.beihilfeRatePercent,
      'pkvRatePercent': p.pkvRatePercent,
      'beihilfeAnnualDeductible': p.beihilfeAnnualDeductible.cents,
      'beihilfeMinimumClaim': p.beihilfeMinimumClaim.cents,
      'beihilfeDeadline': {
        'months': p.beihilfeDeadline.months,
        'from': p.beihilfeDeadline.from.name,
      },
      'deductibleYearBasis': p.deductibleYearBasis.name,
      if (p.dienstherr != null) 'dienstherr': p.dienstherr!.name,
      'expectedPremiumRefund': p.expectedPremiumRefund.cents,
      'premiumRefundByYear': {
        for (final e in p.premiumRefundByYear.entries) '${e.key}': e.value.cents,
      },
      'reminderLeadDays': p.reminderLeadDays,
      'remindersEnabled': p.remindersEnabled,
    };

InsuranceProfile profileFromJson(Json j) {
  final deadline = j['beihilfeDeadline'] as Map<String, Object?>?;
  final from = _enum(DeadlineStart.values, deadline?['from'],
      DeadlineStart.invoiceDate);
  final months = (deadline?['months'] as num?)?.toInt() ?? 36;
  return InsuranceProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    beihilfeRatePercent: (j['beihilfeRatePercent'] as num).toInt(),
    pkvRatePercent: (j['pkvRatePercent'] as num?)?.toInt(),
    beihilfeAnnualDeductible: _euro(j['beihilfeAnnualDeductible'] ?? 0),
    beihilfeMinimumClaim: _euro(j['beihilfeMinimumClaim'] ?? 0),
    beihilfeDeadline: from == DeadlineStart.endOfYear
        ? ClaimDeadline.calendarYears(months ~/ 12)
        : ClaimDeadline.months(months),
    deductibleYearBasis: _enum(DeductibleYearBasis.values,
        j['deductibleYearBasis'], DeductibleYearBasis.treatmentYear),
    dienstherr: _dienstherr(j, from, months),
    expectedPremiumRefund: _euro(j['expectedPremiumRefund'] ?? 0),
    premiumRefundByYear: {
      for (final e in ((j['premiumRefundByYear'] as Map?) ?? const {}).entries)
        int.parse(e.key as String): _euro(e.value as Object),
    },
    reminderLeadDays: (j['reminderLeadDays'] as num?)?.toInt() ?? 60,
    remindersEnabled: (j['remindersEnabled'] as bool?) ?? true,
  );
}

/// Ältere Profile haben kein Feld `dienstherr`; damals gab es nur BW, Bund
/// und „anderer“, erkennbar an der Frist.
Dienstherr? _dienstherr(Json j, DeadlineStart from, int months) {
  final name = j['dienstherr'];
  if (name is String) {
    for (final d in Dienstherr.values) {
      if (d.name == name) return d;
    }
    return null;
  }
  if (from == DeadlineStart.endOfYear) return Dienstherr.badenWuerttemberg;
  if (months == 36) return Dienstherr.bund;
  return null;
}

// -------------------------------------------------------------------- Claim

Json claimToJson(Claim c) => {
      'status': c.status.name,
      if (c.submittedOn != null) 'submittedOn': _date(c.submittedOn!),
      if (c.reimbursed != null) 'reimbursed': c.reimbursed!.cents,
      if (c.decisionId != null) 'decisionId': c.decisionId,
    };

Claim claimFromJson(Object? raw) {
  if (raw == null) return const Claim();
  final j = raw as Map<String, Object?>;
  return Claim(
    status: _enum(ClaimStatus.values, j['status'], ClaimStatus.open),
    submittedOn: _parseDateOpt(j['submittedOn']),
    reimbursed: _euroOpt(j['reimbursed']),
    decisionId: j['decisionId'] as String?,
  );
}

// ------------------------------------------------------------------ Invoice

Json invoiceToJson(Invoice i) => {
      'id': i.id,
      'personId': i.personId,
      'treatmentDate': _date(i.treatmentDate),
      'invoiceDate': _date(i.invoiceDate),
      'provider': i.provider,
      'amount': i.amount.cents,
      if (i.foreignAmount != null)
        'foreignAmount': {
          'currency': i.foreignAmount!.currency,
          'amount': i.foreignAmount!.amount,
          'unitsPerEuro': i.foreignAmount!.unitsPerEuro,
        },
      if (i.paidOn != null) 'paidOn': _date(i.paidOn!),
      if (i.note != null) 'note': i.note,
      'beihilfe': claimToJson(i.beihilfe),
      'pkv': claimToJson(i.pkv),
      if (i.attachments.isNotEmpty) 'attachments': i.attachments,
    };

Invoice invoiceFromJson(Json j) {
  final f = j['foreignAmount'] as Map<String, Object?>?;
  return Invoice(
    id: j['id'] as String,
    personId: j['personId'] as String,
    treatmentDate: _parseDate(j['treatmentDate']),
    invoiceDate: _parseDate(j['invoiceDate']),
    provider: j['provider'] as String,
    amount: _euro(j['amount']),
    foreignAmount: f == null
        ? null
        : ForeignAmount(
            currency: f['currency'] as String,
            amount: (f['amount'] as num).toDouble(),
            unitsPerEuro: (f['unitsPerEuro'] as num).toDouble(),
          ),
    paidOn: _parseDateOpt(j['paidOn']),
    note: j['note'] as String?,
    beihilfe: claimFromJson(j['beihilfe']),
    pkv: claimFromJson(j['pkv']),
    attachments: _strings(j['attachments']),
  );
}

// ----------------------------------------------------------------- Decision

Json decisionToJson(ReimbursementDecision d) => {
      'id': d.id,
      'payer': d.payer.name,
      'date': _date(d.date),
      'lines': [
        for (final l in d.lines)
          {
            'invoiceId': l.invoiceId,
            'claimed': l.claimed.cents,
            'reimbursed': l.reimbursed.cents,
            if (l.reason != null) 'reason': l.reason,
          },
      ],
      if (d.attachments.isNotEmpty) 'attachments': d.attachments,
    };

ReimbursementDecision decisionFromJson(Json j) => ReimbursementDecision(
      id: j['id'] as String,
      payer: _enum(Payer.values, j['payer'], Payer.beihilfe),
      date: _parseDate(j['date']),
      lines: [
        for (final raw in (j['lines'] as List<Object?>))
          () {
            final l = raw as Map<String, Object?>;
            return DecisionLine(
              invoiceId: l['invoiceId'] as String,
              claimed: _euro(l['claimed']),
              reimbursed: _euro(l['reimbursed']),
              reason: l['reason'] as String?,
            );
          }(),
      ],
      attachments: _strings(j['attachments']),
    );

// ------------------------------------------------------------------- Backup

/// Komplettes Backup aller Daten.
class Backup {
  const Backup({
    required this.profiles,
    required this.invoices,
    this.decisions = const [],
  });

  final List<InsuranceProfile> profiles;
  final List<Invoice> invoices;
  final List<ReimbursementDecision> decisions;

  Json toJson({DateTime? exportedAt}) => {
        'app': 'beihilfelotse',
        'schemaVersion': jsonSchemaVersion,
        if (exportedAt != null) 'exportedAt': exportedAt.toIso8601String(),
        'profiles': profiles.map(profileToJson).toList(),
        'invoices': invoices.map(invoiceToJson).toList(),
        'decisions': decisions.map(decisionToJson).toList(),
      };

  factory Backup.fromJson(Json j) {
    if (j['app'] != 'beihilfelotse') {
      throw const FormatException('Keine Beihilfelotse-Sicherung');
    }
    final version = (j['schemaVersion'] as num?)?.toInt() ?? 0;
    if (version > jsonSchemaVersion) {
      throw FormatException(
          'Sicherung stammt aus einer neueren App-Version ($version)');
    }
    List<Json> list(String key) => ((j[key] as List<Object?>?) ?? const [])
        .cast<Map<String, Object?>>()
        .toList();
    return Backup(
      profiles: list('profiles').map(profileFromJson).toList(),
      invoices: list('invoices').map(invoiceFromJson).toList(),
      decisions: list('decisions').map(decisionFromJson).toList(),
    );
  }
}
