import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart' show FilePicker, FileType;
import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart' show Backup;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../legal/legal_texts.dart';
import '../state/app_state.dart';
import 'format.dart';
import 'help.dart';
import 'legal_page.dart';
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
          subtitle: const Text('JSON-Datei mit allen Personen und Rechnungen '
              '(ohne Fotos)'),
          onTap: () => _export(context),
        ),
        ListTile(
          leading: const Icon(Icons.settings_backup_restore),
          title: const Text('Sicherung wiederherstellen'),
          subtitle: const Text('Ersetzt alle Daten auf diesem Gerät'),
          onTap: () => _restore(context),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text('Erklärungen'),
          subtitle: const Text('Pauschale, Beitragsrückerstattung, Fristen'),
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HelpPage())),
        ),
        const ListTile(
          leading: Icon(Icons.lock_outline),
          title: Text('Datenschutz'),
          subtitle: Text('Alle Daten liegen verschlüsselt nur auf diesem '
              'Gerät. Es gibt keine Cloud und keine Synchronisierung.'),
        ),
        const Divider(),
        for (final doc in [imprint, privacyPolicy, termsOfUse])
          ListTile(
            dense: true,
            title: Text(doc.title),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => LegalPage.open(context, doc),
          ),
        const SizedBox(height: 16),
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
            'Alle Rechnungen dieser Person werden ebenfalls gelöscht. '
            'Das lässt sich nicht rückgängig machen.'),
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
            'Speichere sie nur an einem sicheren Ort. Fotos und PDFs sind '
            'nicht enthalten.'),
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

  Future<void> _restore(BuildContext context) async {
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return;
    final Backup backup;
    try {
      final text = await picked.xFile.readAsString();
      backup = Backup.fromJson(jsonDecode(text) as Map<String, Object?>);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Diese Datei ist keine Beihilfelotse-Sicherung.')));
      return;
    }
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sicherung wiederherstellen?'),
        content: Text('${backup.profiles.length} Personen und '
            '${backup.invoices.length} Rechnungen aus der Datei ersetzen alle '
            'Daten auf diesem Gerät. Das lässt sich nicht rückgängig machen. '
            'Exportiere vorher eine Sicherung, wenn du unsicher bist.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ersetzen')),
        ],
      ),
    );
    if (ok != true) return;
    await state.restoreBackup(backup);
    messenger.showSnackBar(
        const SnackBar(content: Text('Sicherung wiederhergestellt')));
  }
}
