import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:kompass_core/kompass_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'repository.dart';

/// Verschlüsselte SQLite-Datenbank (SQLCipher).
///
/// Der Schlüssel wird beim ersten Start zufällig erzeugt und nur im
/// Schlüsselbund (iOS Keychain / Android Keystore) abgelegt. Die Datensätze
/// werden als JSON im Format von `kompass_core` gespeichert; so bleiben
/// Speicher und Backup identisch.
class SqlCipherRepository implements Repository {
  SqlCipherRepository._(this._db);

  static const _keyName = 'beihilfe_kompass_db_key';
  static const _dbName = 'beihilfe_kompass.db';

  final Database _db;

  static Future<SqlCipherRepository> open({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) async {
    var key = await storage.read(key: _keyName);
    if (key == null) {
      final rnd = Random.secure();
      key = base64UrlEncode(List<int>.generate(32, (_) => rnd.nextInt(256)));
      await storage.write(key: _keyName, value: key);
    }
    final path = p.join(await getDatabasesPath(), _dbName);
    final db = await openDatabase(
      path,
      password: key,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE profiles (
            id TEXT PRIMARY KEY,
            json TEXT NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE invoices (
            id TEXT PRIMARY KEY,
            person_id TEXT NOT NULL,
            treatment_date TEXT NOT NULL,
            json TEXT NOT NULL
          )''');
        await db.execute(
            'CREATE INDEX invoices_person ON invoices(person_id, treatment_date)');
      },
    );
    return SqlCipherRepository._(db);
  }

  Map<String, Object?> _decode(Object? text) =>
      jsonDecode(text as String) as Map<String, Object?>;

  @override
  Future<List<InsuranceProfile>> loadProfiles() async {
    final rows = await _db.query('profiles', columns: ['json']);
    return [for (final r in rows) profileFromJson(_decode(r['json']))];
  }

  @override
  Future<void> saveProfile(InsuranceProfile profile) => _db.insert(
        'profiles',
        {'id': profile.id, 'json': jsonEncode(profileToJson(profile))},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<void> deleteProfile(String id) => _db.transaction((txn) async {
        await txn.delete('invoices', where: 'person_id = ?', whereArgs: [id]);
        await txn.delete('profiles', where: 'id = ?', whereArgs: [id]);
      });

  @override
  Future<List<Invoice>> loadInvoices() async {
    final rows = await _db.query('invoices',
        columns: ['json'], orderBy: 'treatment_date DESC');
    return [for (final r in rows) invoiceFromJson(_decode(r['json']))];
  }

  Map<String, Object?> _invoiceRow(Invoice invoice) {
    final json = invoiceToJson(invoice);
    return {
      'id': invoice.id,
      'person_id': invoice.personId,
      'treatment_date': json['treatmentDate'],
      'json': jsonEncode(json),
    };
  }

  @override
  Future<void> saveInvoice(Invoice invoice) => _db.insert(
        'invoices',
        _invoiceRow(invoice),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<void> deleteInvoice(String id) =>
      _db.delete('invoices', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> replaceAll(Backup backup) => _db.transaction((txn) async {
        await txn.delete('invoices');
        await txn.delete('profiles');
        for (final prof in backup.profiles) {
          await txn.insert(
              'profiles', {'id': prof.id, 'json': jsonEncode(profileToJson(prof))});
        }
        for (final i in backup.invoices) {
          await txn.insert('invoices', _invoiceRow(i));
        }
      });
}
