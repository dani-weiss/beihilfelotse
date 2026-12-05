import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../legal/legal_texts.dart';
import '../state/app_state.dart';

/// Zeigt einen Rechtstext (Kontakt, Datenschutzerklärung,
/// Nutzungsbedingungen).
class LegalPage extends StatelessWidget {
  const LegalPage(this.document, {super.key});

  final LegalDocument document;

  static Future<void> open(BuildContext context, LegalDocument document) =>
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => LegalPage(document)));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            for (final s in document.sections) ...[
              if (s.heading != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 6),
                  child: Text(s.heading!, style: theme.textTheme.titleMedium),
                ),
              for (final para in s.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(para, style: theme.textTheme.bodyMedium),
                ),
            ],
            const SizedBox(height: 8),
            Text('Stand: ${document.stand}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Beim ersten Start (und nach einer neuen Version der
/// Nutzungsbedingungen): Zustimmung per Häkchen.
class ConsentPage extends StatefulWidget {
  const ConsentPage({super.key});

  @override
  State<ConsentPage> createState() => _ConsentPageState();
}

class _ConsentPageState extends State<ConsentPage> {
  bool _checked = false;
  bool _saving = false;
  late final _termsTap = TapGestureRecognizer()
    ..onTap = () => LegalPage.open(context, termsOfUse);
  late final _privacyTap = TapGestureRecognizer()
    ..onTap = () => LegalPage.open(context, privacyPolicy);

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    setState(() => _saving = true);
    await AppScope.read(context).acceptTerms();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final link = TextStyle(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
    );
    final updated = state.termsConsent != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.sailing, size: 64, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                    updated
                        ? 'Neue Nutzungsbedingungen'
                        : 'Willkommen beim Beihilfelotsen',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(
                  updated
                      ? 'Die Nutzungsbedingungen haben sich geändert. Bitte '
                          'lies sie und stimme zu, um weiterzumachen. Deine '
                          'Daten bleiben erhalten.'
                      : 'Die App hilft dir, den Überblick über Arztrechnungen, '
                          'Beihilfe und PKV zu behalten. Alle Daten bleiben '
                          'verschlüsselt auf diesem Gerät.\n\n'
                          'Die Berechnungen und Fristen sind eine Hilfe, aber '
                          'ohne Gewähr. Verbindlich sind die Bescheide von '
                          'Beihilfe und PKV.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                CheckboxListTile(
                  key: const Key('terms-checkbox'),
                  value: _checked,
                  onChanged: (v) => setState(() => _checked = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text.rich(TextSpan(children: [
                    const TextSpan(text: 'Ich stimme den '),
                    TextSpan(
                        text: 'Nutzungsbedingungen',
                        style: link,
                        recognizer: _termsTap),
                    const TextSpan(text: ' zu. Die '),
                    TextSpan(
                        text: 'Datenschutzerklärung',
                        style: link,
                        recognizer: _privacyTap),
                    const TextSpan(text: ' habe ich zur Kenntnis genommen.'),
                  ])),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('terms-accept'),
                  onPressed: _checked && !_saving ? _accept : null,
                  child: const Text('Weiter'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
