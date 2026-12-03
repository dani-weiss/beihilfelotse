import 'package:beihilfe_kompass/data/repository.dart';
import 'package:beihilfe_kompass/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kompass_core/kompass_core.dart';

const daniel = InsuranceProfile.badenWuerttemberg(
  id: 'daniel',
  name: 'Daniel',
  expectedPremiumRefund: Euro.cents(61500),
  pkvName: 'Debeka',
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

Future<void> pumpApp(WidgetTester tester, Repository repo) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(BeihilfeKompassApp(
    repository: repo,
    clock: () => DateTime(2026, 12, 3),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Ohne Personen: Willkommen, Person anlegen', (tester) async {
    await pumpApp(tester, InMemoryRepository());
    expect(find.text('Willkommen beim Beihilfe-Kompass'), findsOneWidget);

    await tester.tap(find.text('Person anlegen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('profile-name')), 'Daniel');
    await tester.enterText(find.byKey(const Key('profile-refund')), '615');
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();

    expect(find.text('Behandlungsjahr'), findsOneWidget);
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
    expect(find.textContaining('Bei Debeka noch sammeln'), findsOneWidget);
  });

  testWidgets('Rechnung erfassen', (tester) async {
    final repo = InMemoryRepository(profiles: [daniel]);
    await pumpApp(tester, repo);

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Keine Rechnungen'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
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
}
