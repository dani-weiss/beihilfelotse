import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../scan/scanner.dart';
import '../state/app_state.dart';
import 'attachment_strip.dart';
import 'format.dart';

class InvoiceFormPage extends StatefulWidget {
  const InvoiceFormPage({super.key, this.invoice});

  final Invoice? invoice;

  @override
  State<InvoiceFormPage> createState() => _InvoiceFormPageState();
}

class _InvoiceFormPageState extends State<InvoiceFormPage> {
  final _form = GlobalKey<FormState>();
  late final Invoice? _orig = widget.invoice;

  late final _provider = TextEditingController(text: _orig?.provider ?? '');
  late final _amount = TextEditingController(
      text: widget.invoice == null || widget.invoice!.foreignAmount != null
          ? ''
          : euroInput(widget.invoice!.amount));
  late final _note = TextEditingController(text: _orig?.note ?? '');

  late bool _foreign = _orig?.foreignAmount != null;
  late final _currency =
      TextEditingController(text: _orig?.foreignAmount?.currency ?? 'UYU');
  late final _foreignAmount = TextEditingController(
      text: _orig?.foreignAmount?.amount.toString().replaceAll('.', ',') ?? '');
  late final _rate = TextEditingController(
      text: _orig?.foreignAmount?.unitsPerEuro.toString().replaceAll('.', ',') ??
          '');

  late DateTime _treatment = _orig?.treatmentDate ?? _today();
  late DateTime _invoiceDate = _orig?.invoiceDate ?? _treatment;
  late DateTime? _paidOn = _orig?.paidOn;
  late Claim _beihilfe = _orig?.beihilfe ?? const Claim();
  late Claim _pkv = _orig?.pkv ?? const Claim();
  late final List<String> _attachments = [...?_orig?.attachments];
  bool _scanning = false;

  /// Stand beim Öffnen, um ungespeicherte Änderungen zu erkennen.
  late final String _initial = _signature();
  bool _saved = false;

  String _signature() => [
        _provider.text,
        _amount.text,
        _note.text,
        _foreign,
        _currency.text,
        _foreignAmount.text,
        _rate.text,
        _treatment,
        _invoiceDate,
        _paidOn,
        _beihilfe.status,
        _beihilfe.reimbursed,
        _pkv.status,
        _pkv.reimbursed,
        _attachments.join(','),
      ].join('|');

  bool get _dirty => !_saved && _signature() != _initial;

  bool _wasDirty = false;

  @override
  void initState() {
    super.initState();
    _initial; // Ausgangsstand festhalten, bevor etwas geändert wird.
    // Bei Texteingaben neu bauen, sobald sich "ungespeichert" ändert,
    // damit die Zurück-Geste rechtzeitig nachfragt.
    for (final c in [_provider, _amount, _note, _currency, _foreignAmount, _rate]) {
      c.addListener(() {
        if (_dirty != _wasDirty && mounted) setState(() {});
      });
    }
  }

  /// Fragt vor dem Verlassen, ob Änderungen verworfen werden sollen.
  Future<void> _confirmDiscard() async {
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Änderungen verwerfen?'),
        content: const Text('Die Rechnung ist noch nicht gespeichert.'),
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
    // Neu angehängte Fotos wieder entfernen, sie gehören zu nichts.
    final scanner = AppScope.read(context).scanner;
    for (final f in _attachments) {
      if (!(_orig?.attachments.contains(f) ?? false)) await scanner.delete(f);
    }
    _saved = true;
    navigator.pop();
  }

  /// Hinweise bei unplausiblen Daten (blockieren nicht).
  List<Widget> _dateWarnings() {
    final warnings = [
      if (_invoiceDate.isBefore(_treatment))
        'Das Rechnungsdatum liegt vor dem Behandlungsdatum.',
      if (_treatment.isAfter(_today()))
        'Das Behandlungsdatum liegt in der Zukunft.',
    ];
    final color = Theme.of(context).colorScheme.error;
    return [
      for (final w in warnings)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [
            Icon(Icons.warning_amber, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text(w, style: TextStyle(color: color))),
          ]),
        ),
    ];
  }

  /// Gibt es schon eine Rechnung mit gleichem Betrag und Behandlungstag?
  Invoice? _possibleDuplicate(AppState state, Euro amount, String personId) {
    for (final i in state.allInvoices) {
      if (i.id == _orig?.id || i.personId != personId) continue;
      if (i.amount == amount &&
          i.treatmentDate.year == _treatment.year &&
          i.treatmentDate.month == _treatment.month &&
          i.treatmentDate.day == _treatment.day) {
        return i;
      }
    }
    return null;
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    for (final c in [_provider, _amount, _note, _currency, _foreignAmount, _rate]) {
      c.dispose();
    }
    super.dispose();
  }

  Euro? get _computedEuro {
    if (!_foreign) return parseEuro(_amount.text);
    final a = parseDecimal(_foreignAmount.text);
    final r = parseDecimal(_rate.text);
    if (a == null || r == null || r <= 0) return null;
    return Euro.fromDouble(a / r);
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );

  Future<void> _scan(ScanSource source) async {
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _scanning = true);
    try {
      final result = await state.scanner.scan(source);
      if (result == null || !mounted) return;
      final draft = parseInvoiceText(result.rows);
      setState(() {
        _attachments.add(result.fileName);
        if (draft.provider != null) _provider.text = draft.provider!;
        if (draft.treatmentDate != null) _treatment = draft.treatmentDate!;
        if (draft.invoiceDate != null) {
          _invoiceDate = draft.invoiceDate!;
        } else if (draft.treatmentDate != null) {
          _invoiceDate = draft.treatmentDate!;
        }
        if (draft.amount != null) {
          if (draft.isForeign) {
            _foreign = true;
            _currency.text = draft.currency!;
            _foreignAmount.text = euroInput(draft.amount!);
          } else {
            _foreign = false;
            _amount.text = euroInput(draft.amount!);
          }
        }
      });
      messenger.showSnackBar(SnackBar(
        content: Text(draft.isEmpty
            ? 'Nichts erkannt. Das Foto ist trotzdem angehängt.'
            : 'Erkannte Werte eingetragen. Bitte prüfen.'),
      ));
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(friendlyScanError(e))));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final person = state.selectedProfile!;
    final messenger = ScaffoldMessenger.of(context);
    final duplicate = _possibleDuplicate(
        state, _computedEuro!, _orig?.personId ?? person.id);
    if (duplicate != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Schon erfasst?'),
          content: Text('Es gibt bereits eine Rechnung über '
              '${formatEuro(duplicate.amount)} vom '
              '${formatDate(duplicate.treatmentDate)} '
              '(${duplicate.provider}).'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Trotzdem speichern')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final note = _note.text.trim();
    final invoice = Invoice(
      id: _orig?.id ?? AppState.newId(),
      personId: _orig?.personId ?? person.id,
      treatmentDate: _treatment,
      invoiceDate: _invoiceDate,
      provider: _provider.text.trim(),
      amount: _computedEuro!,
      foreignAmount: _foreign
          ? ForeignAmount(
              currency: _currency.text.trim().toUpperCase(),
              amount: parseDecimal(_foreignAmount.text)!,
              unitsPerEuro: parseDecimal(_rate.text)!,
            )
          : null,
      paidOn: _paidOn,
      note: note.isEmpty ? null : note,
      beihilfe: _beihilfe,
      pkv: _pkv,
      attachments: List.unmodifiable(_attachments),
    );
    final navigator = Navigator.of(context);
    await state.saveInvoice(invoice);
    _saved = true;
    messenger.showSnackBar(SnackBar(
        content: Text(_orig == null
            ? 'Rechnung gespeichert'
            : 'Änderungen gespeichert')));
    navigator.pop();
  }

  Future<void> _delete() async {
    final state = AppScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final orig = _orig!;
    await state.deleteInvoice(orig.id);
    _saved = true;
    navigator.pop();
    // Rückgängig statt Rückfrage. Die Fotos werden erst gelöscht, wenn
    // die Meldung ohne „Rückgängig“ verschwindet.
    final controller = messenger.showSnackBar(SnackBar(
      content: Text('Rechnung von ${orig.provider} gelöscht'),
      action: SnackBarAction(
        label: 'Rückgängig',
        onPressed: () => state.saveInvoice(orig),
      ),
    ));
    final reason = await controller.closed;
    if (reason == SnackBarClosedReason.action) return;
    for (final f in orig.attachments) {
      await state.scanner.delete(f);
    }
  }

  Widget _dateTile(String label, DateTime? value, ValueChanged<DateTime> onPick,
      {VoidCallback? clear}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value == null ? '–' : formatDate(value)),
      trailing: value != null && clear != null
          ? IconButton(icon: const Icon(Icons.clear), onPressed: clear)
          : const Icon(Icons.calendar_today),
      onTap: () async {
        final d = await _pick(value ?? _today());
        if (d != null && mounted) setState(() => onPick(d));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.selectedProfile!;
    final euro = _computedEuro;

    _wasDirty = _dirty;
    return PopScope(
      canPop: !_wasDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(_orig == null ? 'Neue Rechnung' : 'Rechnung'),
        actions: [
          if (_orig != null)
            IconButton(
                tooltip: 'Löschen',
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilledButton.tonalIcon(
              key: const Key('scan-camera'),
              onPressed: _scanning ? null : () => _scan(ScanSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Fotografieren'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _scanning ? null : () => _scan(ScanSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Aus Galerie'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('scan-file'),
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
            AttachmentStrip(
              fileNames: _attachments,
              onRemove: (f) => setState(() => _attachments.remove(f)),
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('invoice-provider'),
              controller: _provider,
              decoration: const InputDecoration(
                  labelText: 'Arzt, Praxis oder Apotheke'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Bitte eintragen, wer die Rechnung gestellt hat'
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rechnung in Fremdwährung'),
              value: _foreign,
              onChanged: (v) => setState(() => _foreign = v),
            ),
            if (!_foreign)
              TextFormField(
                key: const Key('invoice-amount'),
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Betrag', suffixText: '€'),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final e = parseEuro(v ?? '');
                  return e == null || !e.isPositive
                      ? 'Betrag eingeben, z. B. 84,50'
                      : null;
                },
              )
            else ...[
              Row(children: [
                SizedBox(
                  width: 90,
                  child: TextFormField(
                    controller: _currency,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Währung'),
                    validator: (v) => RegExp(r'^[A-Za-z]{3}$')
                            .hasMatch((v ?? '').trim())
                        ? null
                        : '3 Buchstaben',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _foreignAmount,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Betrag'),
                    onChanged: (_) => setState(() {}),
                    validator: (v) =>
                        parseDecimal(v ?? '') == null ? 'Betrag eingeben' : null,
                  ),
                ),
              ]),
              TextFormField(
                controller: _rate,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Kurs: Fremdwährung pro 1 €',
                    helperText: 'z. B. Botschaftskurs, 1 € = 43,5 UYU'),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final r = parseDecimal(v ?? '');
                  return r == null || r <= 0 ? 'Kurs eingeben' : null;
                },
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(euro == null ? '= … €' : '= ${formatEuro(euro)}'),
              ),
            ],
            _dateTile('Behandlungsdatum', _treatment, (d) {
              final sameAsInvoice = _invoiceDate == _treatment;
              _treatment = d;
              if (sameAsInvoice) _invoiceDate = d;
            }),
            _dateTile('Rechnungsdatum', _invoiceDate, (d) => _invoiceDate = d),
            ..._dateWarnings(),
            _dateTile('Bezahlt am', _paidOn, (d) => _paidOn = d,
                clear: () => setState(() => _paidOn = null)),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                  labelText: 'Notiz', hintText: 'z. B. Rechnung noch scannen'),
              maxLines: 2,
            ),
            const SizedBox(height: 24),
            _ClaimEditor(
              title: payerLabel(Payer.beihilfe, profile),
              claim: _beihilfe,
              expected: euro?.percent(profile.beihilfeRatePercent),
              onChanged: (c) => setState(() => _beihilfe = c),
            ),
            const SizedBox(height: 16),
            _ClaimEditor(
              title: payerLabel(Payer.pkv, profile),
              claim: _pkv,
              expected: euro?.percent(profile.pkvRatePercent),
              onChanged: (c) => setState(() => _pkv = c),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('invoice-save'),
              onPressed: _save,
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

/// Status und erstatteter Betrag für einen Kostenträger.
class _ClaimEditor extends StatefulWidget {
  const _ClaimEditor({
    required this.title,
    required this.claim,
    required this.expected,
    required this.onChanged,
  });

  final String title;
  final Claim claim;
  final Euro? expected;
  final ValueChanged<Claim> onChanged;

  @override
  State<_ClaimEditor> createState() => _ClaimEditorState();
}

class _ClaimEditorState extends State<_ClaimEditor> {
  late final _reimbursed = TextEditingController(
      text: widget.claim.reimbursed == null
          ? ''
          : euroInput(widget.claim.reimbursed!));

  @override
  void dispose() {
    _reimbursed.dispose();
    super.dispose();
  }

  void _setStatus(ClaimStatus s) {
    final c = widget.claim;
    var reimbursed = c.reimbursed;
    if (s == ClaimStatus.reimbursed && reimbursed == null) {
      reimbursed = widget.expected;
      if (reimbursed != null) _reimbursed.text = euroInput(reimbursed);
    }
    if (s == ClaimStatus.rejected) {
      reimbursed = Euro.zero;
      _reimbursed.text = euroInput(Euro.zero);
    }
    final needsSubmitDate = s != ClaimStatus.open && s != ClaimStatus.withheld;
    widget.onChanged(Claim(
      status: s,
      submittedOn: needsSubmitDate ? (c.submittedOn ?? DateTime.now()) : null,
      reimbursed: s == ClaimStatus.open || s == ClaimStatus.withheld ||
              s == ClaimStatus.submitted
          ? null
          : reimbursed,
      decisionId: c.decisionId,
    ));
  }

  void _setReimbursed(String text) {
    final c = widget.claim;
    final e = parseEuro(text);
    var status = c.status;
    final expected = widget.expected;
    if (e != null && expected != null) {
      status = !e.isPositive
          ? ClaimStatus.rejected
          : (e + const Euro.cents(1) >= expected
              ? ClaimStatus.reimbursed
              : ClaimStatus.partiallyReimbursed);
    }
    widget.onChanged(Claim(
      status: status,
      submittedOn: c.submittedOn,
      reimbursed: e,
      decisionId: c.decisionId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.claim;
    final settled = c.isSettled;
    final expected = widget.expected;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            if (expected != null)
              Text('Anteil laut Satz: ${formatEuro(expected)}',
                  style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in ClaimStatus.values)
                  ChoiceChip(
                    label: Text(statusLabel(s)),
                    selected: c.status == s,
                    onSelected: (_) => _setStatus(s),
                  ),
              ],
            ),
            if (c.submittedOn != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Eingereicht am ${formatDate(c.submittedOn!)}'),
              ),
            if (settled)
              TextField(
                controller: _reimbursed,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Erstattet', suffixText: '€'),
                onChanged: _setReimbursed,
              ),
          ],
        ),
      ),
    );
  }
}
