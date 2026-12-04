import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'dashboard_page.dart';
import 'decision_scan_page.dart';
import 'invoice_form_page.dart';
import 'invoice_list_page.dart';
import 'profile_form_page.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    if (!state.loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (state.profiles.isEmpty) {
      return const _Welcome();
    }

    final pages = [
      const DashboardPage(),
      const InvoiceListPage(),
      const SettingsPage(),
    ];
    final titles = ['Übersicht', 'Rechnungen', 'Einstellungen'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          if (_tab < 2) const _AddMenu(),
          if (_tab < 2) const _PersonSwitcher(),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Übersicht'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Rechnungen'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Einstellungen'),
        ],
      ),
    );
  }
}

enum _AddChoice { invoice, decision }

/// Einziger Einstieg zum Erfassen: Rechnung oder Bescheid.
class _AddMenu extends StatelessWidget {
  const _AddMenu();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return PopupMenuButton<_AddChoice>(
      key: const Key('add-menu'),
      tooltip: 'Hinzufügen',
      onSelected: (choice) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => switch (choice) {
            _AddChoice.invoice => const InvoiceFormPage(),
            _AddChoice.decision => const DecisionScanPage(),
          },
        ),
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(
          key: Key('add-invoice'),
          value: _AddChoice.invoice,
          child: ListTile(
            leading: Icon(Icons.receipt_long_outlined),
            title: Text('Rechnung'),
            subtitle: Text('Arztrechnung fotografieren oder eingeben'),
          ),
        ),
        PopupMenuItem(
          key: Key('add-decision'),
          value: _AddChoice.decision,
          child: ListTile(
            leading: Icon(Icons.document_scanner_outlined),
            title: Text('Bescheid'),
            subtitle: Text('Bescheid von Beihilfe oder PKV zuordnen'),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Icon(Icons.document_scanner_outlined, color: color),
          const SizedBox(width: 6),
          Text('Hinzufügen',
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: color)),
        ]),
      ),
    );
  }
}

class _PersonSwitcher extends StatelessWidget {
  const _PersonSwitcher();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final current = state.selectedProfile!;
    if (state.profiles.length < 2) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: 'Person wechseln',
      initialValue: current.id,
      onSelected: state.selectPerson,
      itemBuilder: (_) => [
        for (final p in state.profiles)
          PopupMenuItem(value: p.id, child: Text(p.name)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          const Icon(Icons.person_outline),
          const SizedBox(width: 4),
          Text(current.name),
        ]),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.sailing, size: 64, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text('Willkommen beim Beihilfelotsen',
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              const Text(
                'Behalte den Überblick über Arztrechnungen: was bei Beihilfe '
                'und PKV eingereicht ist, was erstattet wurde und wann sich '
                'das Einreichen lohnt.\n\n'
                'Lege dazu zuerst eine Person an. Du brauchst nur deinen '
                'Dienstherrn und die ungefähre Beitragsrückerstattung deiner '
                'PKV, alles andere ist vorausgefüllt.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline,
                      size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Alle Daten bleiben verschlüsselt auf diesem Gerät.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const ProfileFormPage())),
                icon: const Icon(Icons.person_add),
                label: const Text('Person anlegen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
