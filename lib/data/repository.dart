import 'package:lotse_core/lotse_core.dart';

/// Speicher für alle App-Daten. Auf dem Gerät verschlüsselt
/// ([SqlCipherRepository]), in Tests im Arbeitsspeicher.
abstract class Repository {
  Future<List<InsuranceProfile>> loadProfiles();
  Future<void> saveProfile(InsuranceProfile profile);
  Future<void> deleteProfile(String id);

  Future<List<Invoice>> loadInvoices();
  Future<void> saveInvoice(Invoice invoice);
  Future<void> deleteInvoice(String id);

  Future<List<ReimbursementDecision>> loadDecisions();
  Future<void> saveDecision(ReimbursementDecision decision);

  /// Ersetzt alle Daten (Wiederherstellung aus einer Sicherung).
  Future<void> replaceAll(Backup backup);
}

class InMemoryRepository implements Repository {
  InMemoryRepository({
    List<InsuranceProfile> profiles = const [],
    List<Invoice> invoices = const [],
  })  : _profiles = {for (final p in profiles) p.id: p},
        _invoices = {for (final i in invoices) i.id: i};

  final Map<String, InsuranceProfile> _profiles;
  final Map<String, Invoice> _invoices;
  final Map<String, ReimbursementDecision> _decisions = {};

  @override
  Future<List<ReimbursementDecision>> loadDecisions() async =>
      _decisions.values.toList();

  @override
  Future<void> saveDecision(ReimbursementDecision decision) async =>
      _decisions[decision.id] = decision;

  @override
  Future<List<InsuranceProfile>> loadProfiles() async =>
      _profiles.values.toList();

  @override
  Future<void> saveProfile(InsuranceProfile profile) async =>
      _profiles[profile.id] = profile;

  @override
  Future<void> deleteProfile(String id) async {
    _profiles.remove(id);
    _invoices.removeWhere((_, i) => i.personId == id);
  }

  @override
  Future<List<Invoice>> loadInvoices() async => _invoices.values.toList();

  @override
  Future<void> saveInvoice(Invoice invoice) async =>
      _invoices[invoice.id] = invoice;

  @override
  Future<void> deleteInvoice(String id) async => _invoices.remove(id);

  @override
  Future<void> replaceAll(Backup backup) async {
    _profiles
      ..clear()
      ..addEntries(backup.profiles.map((p) => MapEntry(p.id, p)));
    _invoices
      ..clear()
      ..addEntries(backup.invoices.map((i) => MapEntry(i.id, i)));
    _decisions
      ..clear()
      ..addEntries(backup.decisions.map((d) => MapEntry(d.id, d)));
  }
}
