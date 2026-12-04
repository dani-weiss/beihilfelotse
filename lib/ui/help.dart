import 'package:flutter/material.dart';

/// Kurze Erklärungen der Fachbegriffe. Werden über das (i)-Symbol neben
/// Überschriften und in den Einstellungen unter „Erklärungen“ gezeigt.
enum HelpTopic {
  balance(
    'Ergebnis des Jahres',
    'Was am Ende des Jahres für dich herauskommt, wenn du so einreichst, '
        'wie die App es empfiehlt: erwartete Beihilfe plus PKV-Erstattung '
        'oder Beitragsrückerstattung, minus alle Rechnungen. '
        'Versicherungsbeiträge sind nicht eingerechnet. Ein Plus entsteht, '
        'wenn du nicht bei der PKV einreichst und die Beitragsrückerstattung '
        'höher ist als der PKV-Anteil deiner Rechnungen.',
  ),
  deductible(
    'Kostendämpfungspauschale',
    'Ein jährlicher Betrag, den die Beihilfe von deinem Anspruch abzieht. '
        'Es gibt sie nur in einigen Ländern, z. B. Baden-Württemberg, '
        'Rheinland-Pfalz, Saarland und Schleswig-Holstein, und ihre Höhe '
        'hängt von der Besoldungsgruppe ab. Solange dein Beihilfe-Anteil '
        'darunter liegt, zahlt die Beihilfe nichts. Deshalb lohnt sich das '
        'Einreichen erst darüber. In Baden-Württemberg und Rheinland-Pfalz '
        'zählt das Jahr, in dem die Rechnung gestellt wurde.',
  ),
  premiumRefund(
    'Beitragsrückerstattung (BRE)',
    'Die PKV zahlt dir Beiträge zurück, wenn du in einem Kalenderjahr keine '
        'Rechnungen bei ihr einreichst. Liegt der PKV-Anteil deiner Rechnungen '
        'darunter, ist es oft besser, die Rechnungen selbst zu zahlen. '
        'Maßgeblich ist das Behandlungsdatum. Die Höhe kannst du pro Jahr '
        'eintragen, weil sie sich ändert. Die Beihilfe-Einreichung ist davon '
        'nicht betroffen.',
  ),
  deadline(
    'Antragsfrist der Beihilfe',
    'Nach Ablauf der Frist verfällt der Anspruch. Sie ist je nach '
        'Dienstherr ein bis drei Jahre lang, z. B. beim Bund drei Jahre nach '
        'dem Rechnungsdatum, in Baden-Württemberg bis zum Ende des zweiten '
        'Kalenderjahres nach dem Jahr der Rechnung. Die App erinnert dich '
        'rechtzeitig.',
  ),
  outstanding(
    'Ausstehend',
    'Eingereichte Rechnungen, für die noch kein Bescheid eingetragen ist. '
        'Kommt ein Bescheid, fotografiere ihn über „Hinzufügen“ und „Bescheid“. Die '
        'App ordnet die Positionen den Rechnungen zu und erkennt Kürzungen.',
  ),
  year(
    'Welches Jahr?',
    'Die Übersicht rechnet nach Behandlungsjahr, weil die '
        'Beitragsrückerstattung der PKV daran hängt. Die '
        'Kostendämpfungspauschale zählt je nach Dienstherr nach Rechnungsjahr '
        '(z. B. Baden-Württemberg, Rheinland-Pfalz) oder Behandlungsjahr.',
  );

  const HelpTopic(this.title, this.text);
  final String title;
  final String text;
}

Future<void> showHelp(BuildContext context, HelpTopic topic) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(topic.title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Text(topic.text),
            ],
          ),
        ),
      ),
    );

/// Kleines (i)-Symbol, das eine Erklärung öffnet.
class HelpButton extends StatelessWidget {
  const HelpButton(this.topic, {super.key});
  final HelpTopic topic;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Was ist ${topic.title}?',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.info_outline, size: 20),
        onPressed: () => showHelp(context, topic),
      );
}

/// Alle Erklärungen auf einer Seite.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Erklärungen')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final t in HelpTopic.values) ...[
              Text(t.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(t.text),
              const SizedBox(height: 20),
            ],
          ],
        ),
      );
}
