import 'dart:io';

import 'package:beihilfelotse/data/repository.dart';
import 'package:beihilfelotse/legal/legal_texts.dart';
import 'package:beihilfelotse/main.dart';
import 'package:beihilfelotse/reminders/reminder_scheduler.dart';
import 'package:beihilfelotse/scan/scanner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lotse_core/lotse_core.dart';

const daniel = InsuranceProfile.badenWuerttemberg(
  id: 'daniel',
  name: 'Daniel',
  expectedPremiumRefund: Euro.cents(61500),
);

Invoice inv(String id, int euros, {Claim beihilfe = const Claim()}) => Invoice(
      id: id,
      personId: 'daniel',
      treatmentDate: DateTime(2026, 7, 14),
      invoiceDate: DateTime(2026, 7, 14),
      provider: 'Praxis $id',
      amount: Euro.cents(euros * 100),
      beihilfe: beihilfe,
    );

/// Liefert vorbereiteten Text statt Kamera und ML Kit.
class FakeScanner implements TextScanner {
  FakeScanner([this.pages = const []]);

  final List<List<String>> pages;
  final sources = <ScanSource>[];
  int _n = 0;

  @override
  Future<ScanResult?> scan(ScanSource source) async {
    sources.add(source);
    if (_n >= pages.length) return null;
    final lines = pages[_n++];
    return ScanResult(
      fileName: source == ScanSource.file ? 'datei$_n.pdf' : 'foto$_n.jpg',
      lines: [for (final l in lines) OcrLine(l)],
    );
  }

  @override
  Future<File> fileFor(String fileName) async => File('/gibt-es-nicht/$fileName');

  @override
  Future<void> delete(String fileName) async {}
}

Future<void> pumpApp(WidgetTester tester, Repository repo,
    {TextScanner? scanner,
    ReminderScheduler? reminders,
    bool termsAccepted = true}) async {
  if (termsAccepted) {
    await repo.saveSetting('terms_consent',
        '{"version": $termsVersion, "acceptedAt": "2026-12-01T10:00:00.000"}');
  }
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(BeihilfeLotseApp(
    repository: repo,
    scanner: scanner ?? FakeScanner(),
    reminders: reminders,
    clock: () => DateTime(2026, 12, 3),
  ));
  await tester.pumpAndSettle();
}

Future<void> addInvoice(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('add-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-invoice')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Erster Start: Zustimmung zu den Nutzungsbedingungen',
      (tester) async {
    final repo = InMemoryRepository();
    await pumpApp(tester, repo, termsAccepted: false);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(find.text('Person anlegen'), findsNothing);

    // Ohne Häkchen geht es nicht weiter.
    await tester.tap(find.byKey(const Key('terms-accept')));
    await tester.pumpAndSettle();
    expect(find.text('Person anlegen'), findsNothing);

    await tester.tap(find.byKey(const Key('terms-checkbox')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('terms-accept')));
    await tester.pumpAndSettle();
    expect(find.text('Person anlegen'), findsOneWidget);

    final saved = await repo.loadSetting('terms_consent');
    expect(saved, contains('"version":$termsVersion'));
    expect(saved, contains('2026-12-03'));
  });

  testWidgets('Ältere Zustimmung: erneut fragen', (tester) async {
    final repo = InMemoryRepository(settings: {
      'terms_consent':
          '{"version": ${termsVersion - 1}, "acceptedAt": "2025-01-01T00:00:00.000"}',
    });
    await pumpApp(tester, repo, termsAccepted: false);
    expect(find.text('Neue Nutzungsbedingungen'), findsOneWidget);
  });

  testWidgets('Einstellungen: Kontakt, Datenschutz, Nutzungsbedingungen',
      (tester) async {
    await pumpApp(tester, InMemoryRepository(profiles: [daniel]));
    await tester.tap(find.text('Einstellungen').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kontakt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Angaben gemäß § 5 DDG'), findsOneWidget);
    expect(find.textContaining('20459 Hamburg'), findsOneWidget);
    expect(find.textContaining(Anbieter.email), findsWidgets);
    expect(find.textContaining('DE306866724'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Datenschutzerklärung'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ML Kit'), findsWidgets);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nutzungsbedingungen'));
    await tester.pumpAndSettle();
    expect(find.text('7. Haftung'), findsOneWidget);
  });

  test('Nutzungsbedingungen: kein Hinweis auf eine kostenlose App', () {
    final text = [
      for (final s in termsOfUse.sections) ...s.paragraphs,
    ].join(' ').toLowerCase();
    expect(text, isNot(contains('kostenlos')));
    expect(text, isNot(contains('unentgeltlich')));
  });

  test('Rechtstexte nennen nie die Versicherung beim Namen', () {
    for (final doc in [imprint, privacyPolicy, termsOfUse]) {
      for (final s in doc.sections) {
        for (final p in s.paragraphs) {
          expect(p.toLowerCase(), isNot(contains('debeka')));
        }
      }
    }
  });

  testWidgets('Ohne Personen: Willkommen, Person anlegen', (tester) async {
    await pumpApp(tester, InMemoryRepository());
    expect(find.text('Willkommen beim Beihilfelotsen'), findsOneWidget);

    await tester.tap(find.text('Person anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('profile-name')), 'Daniel');
    await tester.enterText(find.byKey(const Key('profile-refund')), '615');
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();

    expect(find.text('Behandlungsjahr'), findsOneWidget);
  });

  testWidgets('Dienstherr wählen setzt Voreinstellungen', (tester) async {
    await pumpApp(tester, InMemoryRepository());
    await tester.tap(find.text('Person anlegen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Landesamt für Besoldung und Versorgung (LBV)'),
        findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-dienstherr')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hamburg').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Zentrum für Personaldienste'), findsOneWidget);
    final deductible = tester.widget<EditableText>(find.descendant(
        of: find.byKey(const Key('profile-deductible')),
        matching: find.byType(EditableText)));
    expect(deductible.controller.text, '0,00');
  });

  testWidgets('Dashboard rechnet wie die Excel-Liste', (tester) async {
    await pumpApp(
      tester,
      InMemoryRepository(
        profiles: [daniel],
        invoices: [
          inv('1', 20,
              beihilfe: const Claim(status: ClaimStatus.submitted)),
          for (var n = 2; n <= 12; n++) inv('$n', 20),
        ],
      ),
    );

    expect(find.text('240,00 €'), findsOneWidget);
    // Saldo: 615 € Rückerstattung - 240 € Rechnungen.
    expect(find.text('375,00 €'), findsOneWidget);
    expect(find.textContaining('Kostendämpfungspauschale'), findsWidgets);
    expect(find.textContaining('Bei der PKV noch sammeln'), findsOneWidget);
  });

  testWidgets('BRE für ein Jahr ändern', (tester) async {
    final repo = InMemoryRepository(
      profiles: [daniel],
      invoices: [for (var n = 1; n <= 12; n++) inv('$n', 20)],
    );
    await pumpApp(tester, repo);
    expect(find.text('375,00 €'), findsOneWidget);

    await tester.tap(find.byKey(const Key('edit-refund-year')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('refund-year-input')), '700');
    await tester.tap(find.byKey(const Key('refund-year-save')));
    await tester.pumpAndSettle();

    // Saldo jetzt mit 700 € BRE für 2026.
    expect(find.text('460,00 €'), findsOneWidget);
    expect(find.text('Eigener Wert für 2026.'), findsOneWidget);
    final saved = (await repo.loadProfiles()).single;
    expect(saved.premiumRefundByYear, {2026: const Euro.cents(70000)});
    expect(saved.expectedPremiumRefund, const Euro.cents(61500));
  });

  testWidgets('Rechnung erfassen', (tester) async {
    final repo = InMemoryRepository(profiles: [daniel]);
    await pumpApp(tester, repo);

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Keine Rechnungen'), findsOneWidget);

    await addInvoice(tester);
    await tester.enterText(
        find.byKey(const Key('invoice-provider')), 'Dr. Muster');
    await tester.enterText(find.byKey(const Key('invoice-amount')), '123,45');
    await tester.tap(find.byKey(const Key('invoice-save')));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Muster'), findsOneWidget);
    expect(find.text('123,45 €'), findsOneWidget);
    final saved = await repo.loadInvoices();
    expect(saved.single.amount, const Euro.cents(12345));
    expect(saved.single.personId, 'daniel');
  });

  testWidgets('Rechnung fotografieren füllt die Felder', (tester) async {
    final repo = InMemoryRepository(profiles: [daniel]);
    await pumpApp(tester, repo,
        scanner: FakeScanner([
          [
            'Dr. med. Anna Beispiel',
            'Rechnungsdatum: 22.07.2026',
            '14.07.2026  Beratung  2,3  10,72',
            'Rechnungsbetrag  21,44 €',
          ],
        ]));

    await addInvoice(tester);
    await tester.tap(find.byKey(const Key('scan-camera')));
    await tester.pumpAndSettle();

    expect(find.text('Dr. med. Anna Beispiel'), findsOneWidget);
    expect(find.text('21,44'), findsOneWidget);
    expect(find.text('14.07.2026'), findsOneWidget);
    expect(find.text('22.07.2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('invoice-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.loadInvoices()).single;
    expect(saved.amount, const Euro.cents(2144));
    expect(saved.treatmentDate, DateTime(2026, 7, 14));
    expect(saved.attachments, ['foto1.jpg']);
  });

  testWidgets('Rechnung als Datei (PDF) wählen', (tester) async {
    final repo = InMemoryRepository(profiles: [daniel]);
    final scanner = FakeScanner([
      [
        'Praxis Dr. Beispiel',
        'Rechnungsdatum: 02.11.2026',
        'Behandlungsdatum: 28.10.2026',
        'Rechnungsbetrag  87,30 €',
      ],
    ]);
    await pumpApp(tester, repo, scanner: scanner);

    await addInvoice(tester);
    await tester.tap(find.byKey(const Key('scan-file')));
    await tester.pumpAndSettle();

    expect(scanner.sources, [ScanSource.file]);
    expect(find.text('87,30'), findsOneWidget);
    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);

    await tester.tap(find.byKey(const Key('invoice-save')));
    await tester.pumpAndSettle();
    final saved = (await repo.loadInvoices()).single;
    expect(saved.amount, const Euro.cents(8730));
    expect(saved.invoiceDate, DateTime(2026, 11, 2));
    expect(saved.attachments, ['datei1.pdf']);
  });

  testWidgets('Bescheid scannen überträgt Erstattungen', (tester) async {
    const submitted = Claim(status: ClaimStatus.submitted);
    Invoice sub(String id, int cents, DateTime d) => Invoice(
          id: id,
          personId: 'daniel',
          treatmentDate: d,
          invoiceDate: d,
          provider: 'Praxis $id',
          amount: Euro.cents(cents),
          beihilfe: submitted,
        );
    final repo = InMemoryRepository(profiles: [
      daniel
    ], invoices: [
      sub('a', 2144, DateTime(2026, 7, 14)),
      sub('b', 12000, DateTime(2026, 7, 22)),
    ]);
    await pumpApp(tester, repo,
        scanner: FakeScanner([
          [
            'Landesamt für Besoldung und Versorgung',
            'Beihilfebescheid',
            'Datum: 15.09.2026',
            '1  14.07.2026  21,44  21,44  10,72',
            '2  22.07.2026  120,00  90,00  45,00',
          ],
        ]));

    await tester.tap(find.byKey(const Key('add-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-decision')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fotografieren'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Bescheid vom 15.09.2026'), findsOneWidget);
    expect(find.textContaining('Gekürzt um 15,00 €'), findsOneWidget);

    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    final byId = {for (final i in await repo.loadInvoices()) i.id: i};
    expect(byId['a']!.beihilfe.status, ClaimStatus.reimbursed);
    expect(byId['b']!.beihilfe.status, ClaimStatus.partiallyReimbursed);
    expect(byId['b']!.beihilfe.reimbursed, const Euro.cents(4500));
    expect((await repo.loadDecisions()).single.attachments, ['foto1.jpg']);
  });

  testWidgets('Erinnerungen werden geplant und angezeigt', (tester) async {
    final reminders = RecordingReminderScheduler();
    final repo =
        InMemoryRepository(profiles: [daniel], invoices: [inv('a', 500)]);
    await pumpApp(tester, repo, reminders: reminders);

    expect(reminders.calls, greaterThan(0));
    expect(reminders.current.map((r) => r.kind), [
      ReminderKind.beihilfeSubmit,
      ReminderKind.pkvYearEnd,
      ReminderKind.beihilfeDeadline,
      ReminderKind.beihilfeDeadline,
    ]);
    expect(reminders.current.first.at, DateTime(2026, 12, 15, 9));

    await tester.tap(find.text('Einstellungen').last);
    await tester.pumpAndSettle();
    expect(find.text('Nächste Erinnerungen'), findsOneWidget);
    expect(find.text('Beihilfe einreichen lohnt sich'), findsOneWidget);

    // Erinnerungen abschalten: Plan wird leer.
    await tester.tap(find.text('Daniel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-reminders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();
    expect(reminders.current, isEmpty);
    expect(find.text('Keine geplant'), findsOneWidget);
  });

  testWidgets('Ungespeicherte Änderungen, Löschen mit Rückgängig, Duplikat',
      (tester) async {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final repo = InMemoryRepository(profiles: [
      daniel
    ], invoices: [
      inv('a', 50),
      Invoice(
        id: 'heute',
        personId: 'daniel',
        treatmentDate: today,
        invoiceDate: today,
        provider: 'Praxis heute',
        amount: const Euro.cents(7700),
      ),
    ]);
    await pumpApp(tester, repo);
    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();

    // Ändern und zurück: Rückfrage.
    await tester.tap(find.text('Praxis a'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('invoice-provider')), 'Praxis neu');
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('Praxis a'), findsOneWidget);

    // Löschen und rückgängig machen.
    await tester.tap(find.text('Praxis a'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    expect((await repo.loadInvoices()).map((i) => i.id), ['heute']);
    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(await repo.loadInvoices(), hasLength(2));

    // Gleicher Betrag am gleichen Tag: Hinweis auf Duplikat.
    await addInvoice(tester);
    await tester.enterText(
        find.byKey(const Key('invoice-provider')), 'Praxis b');
    await tester.enterText(find.byKey(const Key('invoice-amount')), '77');
    await tester.tap(find.byKey(const Key('invoice-save')));
    await tester.pumpAndSettle();
    expect(find.text('Schon erfasst?'), findsOneWidget);
    await tester.tap(find.text('Trotzdem speichern'));
    await tester.pumpAndSettle();
    expect(await repo.loadInvoices(), hasLength(3));
  });
}
