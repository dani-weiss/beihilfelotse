import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../scan/scanner.dart';
import '../state/app_state.dart';
import 'attachment_strip.dart';
import 'format.dart';

/// Bescheid von Beihilfe oder PKV fotografieren, Positionen den
/// Rechnungen zuordnen und die Erstattungen übernehmen.
class DecisionScanPage extends StatefulWidget {
  const DecisionScanPage({super.key});

  @override
  State<DecisionScanPage> createState() => _DecisionScanPageState();
}

class _Row {
  _Row(this.match)
      : invoiceId = match.invoice?.id,
        reimbursed = TextEditingController(
            text: match.line.reimbursed == null
                ? ''
                : euroInput(match.line.reimbursed!));

  final DecisionMatch match;
  String? invoiceId;
  final TextEditingController reimbursed;
}

class _DecisionScanPageState extends State<DecisionScanPage> {
  final List<String> _pages = [];
  final List<String> _lines = [];
  Payer _payer = Payer.beihilfe;
  DateTime? _date;
  Euro? _total;
  List<_Row> _rows = [];
  bool _scanning = false;
  bool _applied = false;

  Future<void> _confirmDiscard() async {
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bescheid verwerfen?'),
        content: const Text('Die gescannten Seiten werden nicht übernommen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Weiter bearbeiten')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Verwerfen')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final scanner = AppScope.read(context).scanner;
    for (final f in _pages) {
      await scanner.delete(f);
    }
    _applied = true;
    navigator.pop();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.reimbursed.dispose();
    }
    super.dispose();
  }

  Future<void> _scan(ScanSource source) async {
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _scanning = true);
    try {
      final result = await state.scanner.scan(source);
      if (result == null || !mounted) return;
      _pages.add(result.fileName);
      _lines.addAll(result.rows);
      final draft = parseDecisionText(_lines);
      final payer = draft.payer ?? _payer;
      _reparse(draft, payer);
      if (draft.lines.isEmpty) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Keine Positionen erkannt. Versuche ein schärferes '
                'Foto oder füge eine weitere Seite hinzu.')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyScanError(e))));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _reparse(DecisionDraft draft, Payer payer) {
    final state = AppScope.read(context);
    final mine = state.invoicesOfSelected;
    final matches = matchDecision(draft, mine, payer: payer);
    for (final r in _rows) {
      r.reimbursed.dispose();
    }
    setState(() {
      _payer = payer;
      _date = draft.date ?? _date ?? state.today;
      _total = draft.total;
      _rows = matches.map(_Row.new).toList();
    });
  }

  void _changePayer(Payer payer) {
    if (_lines.isEmpty) {
      setState(() => _payer = payer);
      return;
    }
    _reparse(parseDecisionText(_lines), payer);
  }

  Future<void> _apply() async {
    final state = AppScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final lines = <DecisionLine>[];
    for (final r in _rows) {
      final amount = parseEuro(r.reimbursed.text);
      if (r.invoiceId == null || amount == null) continue;
      lines.add(DecisionLine(
        invoiceId: r.invoiceId!,
        claimed: r.match.line.claimed,
        reimbursed: amount,
      ));
    }
    if (lines.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Keine Position mit Rechnung und Betrag.')));
      return;
    }
    final decision = ReimbursementDecision(
      id: AppState.newId(),
      payer: _payer,
      date: _date ?? state.today,
      lines: lines,
      attachments: List.unmodifiable(_pages),
    );
    final outcomes = await state.applyAndSaveDecision(decision);
    _applied = true;
    final partial = outcomes
        .where((o) => o.invoice.claimFor(_payer).status ==
            ClaimStatus.partiallyReimbursed)
        .length;
    final rejected = outcomes
        .where((o) => o.invoice.claimFor(_payer).status == ClaimStatus.rejected)
        .length;
    messenger.showSnackBar(SnackBar(
      content: Text('${outcomes.length} Rechnungen aktualisiert'
          '${partial > 0 ? ', $partial teilweise erstattet' : ''}'
          '${rejected > 0 ? ', $rejected abgelehnt' : ''}.'),
    ));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.selectedProfile!;
    // Beim Kostenträger eingereichte Rechnungen zuerst, sie sind die
    // wahrscheinlichen Kandidaten.
    bool submitted(Invoice i) =>
        i.claimFor(_payer).status == ClaimStatus.submitted;
    final invoices = [
      ...state.invoicesOfSelected.where(submitted),
      ...state.invoicesOfSelected.where((i) => !submitted(i)),
    ];
    final theme = Theme.of(context);

    return PopScope(
      canPop: _pages.isEmpty || _applied,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
      appBar: AppBar(title: const Text('Bescheid erfassen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (_pages.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Wähle, von wem der Bescheid ist, und fotografiere ihn. '
                'Mehrseitige Bescheide Seite für Seite. Die App ordnet die '
                'Positionen deinen Rechnungen zu und zeigt Kürzungen an.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          SegmentedButton<Payer>(
            segments: [
              const ButtonSegment(value: Payer.beihilfe, label: Text('Beihilfe')),
              ButtonSegment(value: Payer.pkv, label: Text(profile.pkvName)),
            ],
            selected: {_payer},
            onSelectionChanged: (s) => _changePayer(s.first),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: _scanning ? null : () => _scan(ScanSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(_pages.isEmpty ? 'Fotografieren' : 'Weitere Seite fotografieren'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scanning ? null : () => _scan(ScanSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Aus Galerie'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('decision-scan-file'),
                  onPressed: _scanning ? null : () => _scan(ScanSource.file),
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Datei / PDF'),
                ),
              ),
            ],
          ),
          if (_scanning)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          AttachmentStrip(fileNames: _pages),
          if (_pages.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Fotografiere den Bescheid. Die App liest die Positionen, '
                'ordnet sie deinen Rechnungen zu und zeigt dir, was voll, '
                'teilweise oder gar nicht erstattet wurde. Die Erkennung '
                'läuft nur auf diesem Gerät.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          if (_pages.isNotEmpty) ...[
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Bescheid vom '
                  '${_date == null ? '(Datum wählen)' : formatDate(_date!)}'),
              subtitle: _total == null
                  ? null
                  : Text('Erstattung laut Bescheid ${formatEuro(_total!)}'),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date ?? state.today,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
            Text(
              '${_rows.where((r) => r.invoiceId != null).length} von '
              '${_rows.length} Positionen zugeordnet. Bitte prüfen, vor allem '
              'die Beträge.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final r in _rows)
              _RowCard(
                key: ObjectKey(r),
                row: r,
                payer: _payer,
                profile: profile,
                invoices: invoices,
                onChanged: () => setState(() {}),
              ),
          ],
        ],
      ),
      floatingActionButton: _rows.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _apply,
              icon: const Icon(Icons.check),
              label: const Text('Übernehmen'),
            ),
    ),
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({
    super.key,
    required this.row,
    required this.payer,
    required this.profile,
    required this.invoices,
    required this.onChanged,
  });

  final _Row row;
  final Payer payer;
  final InsuranceProfile profile;
  final List<Invoice> invoices;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = row.match.line;
    final invoice = invoices.where((i) => i.id == row.invoiceId).firstOrNull;
    final rate = payer == Payer.beihilfe
        ? profile.beihilfeRatePercent
        : profile.pkvRatePercent;
    final expected = invoice?.amount.percent(rate);
    final reimbursed = parseEuro(row.reimbursed.text);
    final short = expected != null &&
        reimbursed != null &&
        reimbursed + const Euro.cents(1) < expected;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(line.sourceText,
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontFamily: 'monospace')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: row.invoiceId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Rechnung'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Keine Zuordnung')),
                for (final i in invoices)
                  DropdownMenuItem<String?>(
                    value: i.id,
                    child: Text(
                      '${formatDate(i.treatmentDate)} · ${i.provider} · '
                      '${formatEuro(i.amount)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                row.invoiceId = v;
                onChanged();
              },
            ),
            TextField(
              controller: row.reimbursed,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Erstattet',
                suffixText: '€',
                helperText: expected == null
                    ? 'Rechnungsbetrag laut Bescheid ${formatEuro(line.claimed)}'
                    : 'Erwartet ${formatEuro(expected)}',
              ),
              onChanged: (_) => onChanged(),
            ),
            if (short)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Gekürzt um ${formatEuro(expected - reimbursed)}',
                  style: TextStyle(color: Colors.orange.shade800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
