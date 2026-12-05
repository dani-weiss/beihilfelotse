import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:lotse_core/lotse_core.dart';

import '../data/repository.dart';
import '../legal/legal_texts.dart' show termsVersion;
import '../reminders/reminder_scheduler.dart';
import '../scan/scanner.dart';

/// Zentraler App-Zustand. Hält alle Personen und Rechnungen im Speicher
/// (es sind wenige hundert Datensätze) und schreibt Änderungen sofort in
/// das [Repository].
class AppState extends ChangeNotifier {
  AppState(
    this._repo, {
    required this.scanner,
    ReminderScheduler? reminders,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _reminders = reminders {
    addListener(_scheduleReminderSync);
  }

  final ReminderScheduler? _reminders;
  bool _syncQueued = false;

  /// Die geplanten Erinnerungen nach aktuellem Datenstand, früheste zuerst.
  List<PlannedReminder> get plannedReminders => planReminders(
        profiles: _profiles,
        invoices: _invoices,
        now: _clock(),
      );

  /// Plant nach jeder Änderung alle Erinnerungen neu (einmal pro Durchlauf
  /// der Ereignisschleife, auch wenn mehrere Änderungen zusammenkommen).
  void _scheduleReminderSync() {
    if (!_loaded || _syncQueued) return;
    _syncQueued = true;
    scheduleMicrotask(() {
      _syncQueued = false;
      final r = _reminders;
      if (r != null) {
        r.replaceAll(plannedReminders).catchError((Object e) {
          debugPrint('Erinnerungen konnten nicht geplant werden: $e');
        });
      }
    });
  }

  final Repository _repo;

  /// Kamera und Texterkennung (in Tests ersetzt).
  final TextScanner scanner;
  final DateTime Function() _clock;

  List<InsuranceProfile> _profiles = [];
  List<Invoice> _invoices = [];
  List<ReimbursementDecision> _decisions = [];
  String? _selectedPersonId;
  late int _selectedYear = _clock().year;
  bool _loaded = false;

  bool get loaded => _loaded;
  DateTime get today => _clock();
  List<InsuranceProfile> get profiles => List.unmodifiable(_profiles);
  int get selectedYear => _selectedYear;

  InsuranceProfile? get selectedProfile {
    if (_profiles.isEmpty) return null;
    return _profiles.firstWhere(
      (p) => p.id == _selectedPersonId,
      orElse: () => _profiles.first,
    );
  }

  /// Rechnungen der gewählten Person, neueste zuerst.
  List<Invoice> get invoicesOfSelected {
    final id = selectedProfile?.id;
    return _invoices.where((i) => i.personId == id).toList()
      ..sort((a, b) => b.treatmentDate.compareTo(a.treatmentDate));
  }

  List<Invoice> get allInvoices => List.unmodifiable(_invoices);

  /// Jahre, für die es Rechnungen gibt, plus das aktuelle Jahr.
  List<int> get availableYears {
    final years = {_clock().year, for (final i in invoicesOfSelected) i.year};
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  YearSummary? get summary {
    final profile = selectedProfile;
    if (profile == null) return null;
    return YearSummary.of(profile, _selectedYear, _invoices);
  }

  Future<void> load() async {
    _profiles = await _repo.loadProfiles();
    _invoices = await _repo.loadInvoices();
    _decisions = await _repo.loadDecisions();
    _termsConsent = TermsConsent.tryParse(await _repo.loadSetting(_termsKey));
    _loaded = true;
    notifyListeners();
  }

  void selectPerson(String id) {
    _selectedPersonId = id;
    notifyListeners();
  }

  void selectYear(int year) {
    _selectedYear = year;
    notifyListeners();
  }

  Invoice? invoiceById(String id) {
    for (final i in _invoices) {
      if (i.id == id) return i;
    }
    return null;
  }

  static const _termsKey = 'terms_consent';
  TermsConsent? _termsConsent;

  /// Zustimmung zu den Nutzungsbedingungen, falls erteilt.
  TermsConsent? get termsConsent => _termsConsent;

  /// Ob der aktuellen Version der Nutzungsbedingungen zugestimmt wurde.
  bool get termsAccepted => (_termsConsent?.version ?? 0) >= termsVersion;

  Future<void> acceptTerms() async {
    final consent =
        TermsConsent(version: termsVersion, acceptedAt: _clock());
    await _repo.saveSetting(_termsKey, consent.encode());
    _termsConsent = consent;
    notifyListeners();
  }

  Future<void> saveProfile(InsuranceProfile profile) async {
    await _repo.saveProfile(profile);
    _profiles = [
      for (final p in _profiles)
        if (p.id != profile.id) p,
      profile,
    ];
    _selectedPersonId ??= profile.id;
    notifyListeners();
  }

  Future<void> deleteProfile(String id) async {
    await _repo.deleteProfile(id);
    _profiles = _profiles.where((p) => p.id != id).toList();
    _invoices = _invoices.where((i) => i.personId != id).toList();
    if (_selectedPersonId == id) _selectedPersonId = null;
    notifyListeners();
  }

  Future<void> saveInvoice(Invoice invoice) async {
    await _repo.saveInvoice(invoice);
    _invoices = [
      for (final i in _invoices)
        if (i.id != invoice.id) i,
      invoice,
    ];
    notifyListeners();
  }

  Future<void> deleteInvoice(String id) async {
    await _repo.deleteInvoice(id);
    _invoices = _invoices.where((i) => i.id != id).toList();
    notifyListeners();
  }

  Future<void> updateClaim(String invoiceId, Payer payer, Claim claim) async {
    final invoice = invoiceById(invoiceId);
    if (invoice == null) return;
    await saveInvoice(invoice.withClaim(payer, claim));
  }

  /// Markiert alle offenen Rechnungen des gewählten Jahres als eingereicht.
  Future<void> submitAllOpen(Payer payer) async {
    final s = summary;
    if (s == null) return;
    final now = _clock();
    for (final i in s.openFor(payer).toList()) {
      await _repo.saveInvoice(i.withClaim(
        payer,
        Claim(status: ClaimStatus.submitted, submittedOn: now),
      ));
    }
    _invoices = await _repo.loadInvoices();
    notifyListeners();
  }

  List<ReimbursementDecision> get decisions => List.unmodifiable(_decisions);

  /// Speichert einen Bescheid und überträgt die Erstattungen auf die
  /// Rechnungen. Gibt die Ergebnisse je Rechnung zurück.
  Future<List<DecisionOutcome>> applyAndSaveDecision(
      ReimbursementDecision decision) async {
    final profile = selectedProfile;
    if (profile == null) return const [];
    final outcomes = applyDecision(
      decision: decision,
      invoices: _invoices,
      profile: profile,
    );
    await _repo.saveDecision(decision);
    for (final o in outcomes) {
      await _repo.saveInvoice(o.invoice);
    }
    _decisions = [..._decisions.where((d) => d.id != decision.id), decision];
    _invoices = await _repo.loadInvoices();
    notifyListeners();
    return outcomes;
  }

  Backup exportBackup() => Backup(
        profiles: _profiles,
        invoices: _invoices,
        decisions: _decisions,
      );

  Future<void> restoreBackup(Backup backup) async {
    await _repo.replaceAll(backup);
    _selectedPersonId = null;
    await load();
  }

  static String newId() {
    final rnd = Random.secure();
    return List.generate(16, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }
}

/// Zustimmung zu einer Version der Nutzungsbedingungen, lokal gespeichert.
class TermsConsent {
  const TermsConsent({required this.version, required this.acceptedAt});

  final int version;
  final DateTime acceptedAt;

  String encode() => jsonEncode(
      {'version': version, 'acceptedAt': acceptedAt.toIso8601String()});

  static TermsConsent? tryParse(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, Object?>;
      return TermsConsent(
        version: json['version'] as int,
        acceptedAt: DateTime.parse(json['acceptedAt'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Stellt den [AppState] im Widget-Baum bereit.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Ohne Abhängigkeit (für Callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
