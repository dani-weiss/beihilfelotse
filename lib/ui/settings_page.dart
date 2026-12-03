import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../state/app_state.dart';
import 'format.dart';
import 'profile_form_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ListView(
      children: [
        const ListTile(
            title: Text('Personen',
                style: TextStyle(fontWeight: FontWeight.bold))),
        for (final prof in state.profiles)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(prof.name),
            subtitle: Text('Beihilfe ${prof.beihilfeRatePercent} %, '
                'Pauschale ${formatEuro(prof.beihilfeAnnualDeductible)}, '
                'BRE ${formatEuro(prof.expectedPremiumRefund)}'),
            trailing: IconButton(
              tooltip: 'Löschen',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, prof.id, prof.name),
            ),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ProfileFormPage(profile: prof))),
          ),
        ListTile(
          leading: const Icon(Icons.person_add_alt),
          title: const Text('Person hinzufügen'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const ProfileFormPage())),
        ),
        const Divider(),
        const ListTile(
            title: Text('Nächste Erinnerungen',
                style: TextStyle(fontWeight: FontWeight.bold))),
        ..._reminderTiles(state),
        const Divider(),
        const ListTile(
            title: Text('Daten',
                style: TextStyle(fontWeight: FontWeight.bold))),
        ListTile(
          leading: const Icon(Icons.ios_share),
          title: const Text('Sicherung exportieren'),
          subtitle: const Text('JSON-Datei mit allen Personen und Rechnungen'),
          onTap: () => _export(context),
        ),
        const ListTile(
          leading: Icon(Icons.lock_outline),
          title: Text('Datenschutz'),
          subtitle: Text('Alle Daten liegen verschlüsselt nur auf diesem '
              'Gerät. Es gibt keine Cloud und keine Synchronisierung.'),
        ),
      ],
    );
  }

  List<Widget> _reminderTiles(AppState state) {
    final planned = state.plannedReminders;
    if (planned.isEmpty) {
      return const [
        ListTile(
          leading: Icon(Icons.notifications_none),
          title: Text('Keine geplant'),
          subtitle: Text('Erinnerungen erscheinen, sobald Fristen anstehen '
              'oder sich das Einreichen lohnt.'),
        ),
      ];
    }
    final names = {for (final p in state.profiles) p.id: p.name};
    return [
      for (final r in planned.take(5))
        ListTile(
          leading: const Icon(Icons.notifications_active_outlined),
          title: Text(r.title),
          subtitle: Text('${formatDate(r.at)}'
              '${state.profiles.length > 1 ? ' · ${names[r.personId]}' : ''}'
              '\n${r.body}'),
          isThreeLine: true,
        ),
      if (planned.length > 5)
        ListTile(
          dense: true,
          title: Text('und ${planned.length - 5} weitere'),
        ),
    ];
  }

  Future<void> _confirmDelete(
      BuildContext context, String id, String name) async {
    final state = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name löschen?'),
        content: const Text(
            'Alle Rechnungen dieser Person werden ebenfalls gelöscht.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ok == true) await state.deleteProfile(id);
  }

  Future<void> _export(BuildContext context) async {
    final state = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sicherung exportieren?'),
        content: const Text(
            'Die Datei ist nicht verschlüsselt und enthält Gesundheitsdaten. '
            'Speichere sie nur an einem sicheren Ort.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Exportieren')),
        ],
      ),
    );
    if (ok != true) return;

    final now = DateTime.now();
    final json = const JsonEncoder.withIndent('  ')
        .convert(state.exportBackup().toJson(exportedAt: now));
    final dir = await getTemporaryDirectory();
    final stamp = now.toIso8601String().substring(0, 10);
    final file = File(p.join(dir.path, 'beihilfelotse-$stamp.json'));
    await file.writeAsString(json);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'Beihilfelotse Sicherung $stamp',
    ));
  }
}
