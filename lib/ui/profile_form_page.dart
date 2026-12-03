import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../state/app_state.dart';
import 'format.dart';

enum _Dienstherr { badenWuerttemberg, bund, other }

class ProfileFormPage extends StatefulWidget {
  const ProfileFormPage({super.key, this.profile});

  final InsuranceProfile? profile;

  @override
  State<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends State<ProfileFormPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.name ?? '');
  late final _rate = TextEditingController(
      text: '${widget.profile?.beihilfeRatePercent ?? 50}');
  late final _deductible = TextEditingController(
      text: euroInput(
          widget.profile?.beihilfeAnnualDeductible ?? const Euro.cents(18000)));
  late final _minimum = TextEditingController(
      text: euroInput(widget.profile?.beihilfeMinimumClaim ?? Euro.zero));
  late final _pkvName =
      TextEditingController(text: widget.profile?.pkvName ?? 'Debeka');
  late final _refund = TextEditingController(
      text: euroInput(widget.profile?.expectedPremiumRefund ?? Euro.zero));
  late final _months = TextEditingController(
      text: '${widget.profile?.beihilfeDeadline.months ?? 24}');
  late _Dienstherr _dienstherr = _detect(widget.profile);
  late bool _reminders = widget.profile?.remindersEnabled ?? true;
  late int _leadDays = widget.profile?.reminderLeadDays ?? 60;
  late Map<int, Euro> _refundByYear = {...?widget.profile?.premiumRefundByYear};

  static _Dienstherr _detect(InsuranceProfile? p) {
    if (p == null) return _Dienstherr.badenWuerttemberg;
    if (p.beihilfeDeadline.from == DeadlineStart.endOfYear &&
        p.deductibleYearBasis == DeductibleYearBasis.invoiceYear) {
      return _Dienstherr.badenWuerttemberg;
    }
    if (p.beihilfeDeadline.from == DeadlineStart.invoiceDate &&
        p.beihilfeDeadline.months == 36) {
      return _Dienstherr.bund;
    }
    return _Dienstherr.other;
  }

  @override
  void dispose() {
    for (final c in [_name, _rate, _deductible, _minimum, _pkvName, _refund, _months]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _euroValidator(String? v) =>
      parseEuro(v ?? '') == null ? 'Betrag, z. B. 180,00' : null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final rate = int.parse(_rate.text.trim());
    final (ClaimDeadline deadline, DeductibleYearBasis basis) =
        switch (_dienstherr) {
      _Dienstherr.badenWuerttemberg => (
          const ClaimDeadline.calendarYears(2),
          DeductibleYearBasis.invoiceYear
        ),
      _Dienstherr.bund => (
          const ClaimDeadline.months(36),
          DeductibleYearBasis.treatmentYear
        ),
      _Dienstherr.other => (
          ClaimDeadline.months(int.parse(_months.text.trim())),
          DeductibleYearBasis.treatmentYear
        ),
    };
    final profile = InsuranceProfile(
      id: widget.profile?.id ?? AppState.newId(),
      name: _name.text.trim(),
      beihilfeRatePercent: rate,
      beihilfeAnnualDeductible: parseEuro(_deductible.text)!,
      beihilfeMinimumClaim: parseEuro(_minimum.text)!,
      beihilfeDeadline: deadline,
      deductibleYearBasis: basis,
      pkvName: _pkvName.text.trim().isEmpty ? 'PKV' : _pkvName.text.trim(),
      expectedPremiumRefund: parseEuro(_refund.text)!,
      premiumRefundByYear: _refundByYear,
      reminderLeadDays: _leadDays,
      remindersEnabled: _reminders,
    );
    final navigator = Navigator.of(context);
    await state.saveProfile(profile);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.profile != null;
    return Scaffold(
      appBar: AppBar(
          title: Text(editing ? 'Person bearbeiten' : 'Person anlegen')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('profile-name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Bitte einen Namen eingeben' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<_Dienstherr>(
              initialValue: _dienstherr,
              decoration: const InputDecoration(labelText: 'Dienstherr'),
              items: const [
                DropdownMenuItem(
                    value: _Dienstherr.badenWuerttemberg,
                    child: Text('Baden-Württemberg (LBV)')),
                DropdownMenuItem(value: _Dienstherr.bund, child: Text('Bund')),
                DropdownMenuItem(
                    value: _Dienstherr.other, child: Text('Anderer Dienstherr')),
              ],
              onChanged: (v) => setState(() => _dienstherr = v!),
            ),
            if (_dienstherr == _Dienstherr.other)
              TextFormField(
                controller: _months,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Antragsfrist in Monaten ab Rechnungsdatum'),
                validator: (v) => int.tryParse((v ?? '').trim()) == null
                    ? 'Ganze Zahl'
                    : null,
              ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                switch (_dienstherr) {
                  _Dienstherr.badenWuerttemberg =>
                    'Frist bis Ende des zweiten Kalenderjahres nach '
                        'Rechnungsstellung. Pauschale je Jahr der Rechnung.',
                  _Dienstherr.bund => 'Frist 3 Jahre nach Rechnungsdatum.',
                  _Dienstherr.other => 'Pauschale je Behandlungsjahr.',
                },
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 24),
            Text('Beihilfe', style: Theme.of(context).textTheme.titleMedium),
            TextFormField(
              controller: _rate,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'Bemessungssatz Beihilfe',
                  suffixText: '%',
                  helperText: 'Meist 50 %, mit zwei Kindern oder im '
                      'Ruhestand 70 %. Steht im Beihilfebescheid.',
                  helperMaxLines: 2),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                return n == null || n < 0 || n > 100 ? '0 bis 100' : null;
              },
            ),
            TextFormField(
              key: const Key('profile-deductible'),
              controller: _deductible,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Kostendämpfungspauschale pro Jahr',
                  suffixText: '€',
                  helperText: 'BW nach Besoldungsgruppe, z. B. A 13/A 14: '
                      '180 €. 0, wenn es keine gibt (z. B. Bund).',
                  helperMaxLines: 2),
              validator: _euroValidator,
            ),
            TextFormField(
              controller: _minimum,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Mindestbetrag für einen Antrag',
                  suffixText: '€',
                  helperText: '0, wenn es keinen gibt (BW, Bund)'),
              validator: _euroValidator,
            ),
            const SizedBox(height: 24),
            Text('Private Krankenversicherung',
                style: Theme.of(context).textTheme.titleMedium),
            TextFormField(
              controller: _pkvName,
              decoration:
                  const InputDecoration(labelText: 'Name der Versicherung',
                      hintText: 'z. B. Debeka'),
            ),
            TextFormField(
              key: const Key('profile-refund'),
              controller: _refund,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Beitragsrückerstattung (Standard)',
                  suffixText: '€',
                  helperText: 'Was die PKV zahlt, wenn du nichts einreichst. '
                      'Gilt für Jahre ohne eigenen Wert.',
                  helperMaxLines: 2),
              validator: _euroValidator,
            ),
            if (_refundByYear.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in (_refundByYear.entries.toList()
                    ..sort((a, b) => b.key.compareTo(a.key))))
                    InputChip(
                      label: Text('${e.key}: ${formatEuro(e.value)}'),
                      onDeleted: () => setState(() => _refundByYear =
                          {..._refundByYear}..remove(e.key)),
                    ),
                ],
              ),
              Text('BRE je Jahr. Ändern in der Übersicht beim '
                  'PKV-Vergleich.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            SwitchListTile(
              key: const Key('profile-reminders'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Erinnerungen'),
              subtitle: const Text(
                  'Fristen, und wann sich Einreichen lohnt. Nur auf diesem Gerät.'),
              value: _reminders,
              onChanged: (v) => setState(() => _reminders = v),
            ),
            if (_reminders)
              DropdownButtonFormField<int>(
                initialValue: const [30, 60, 90].contains(_leadDays) ? _leadDays : 60,
                decoration: const InputDecoration(
                    labelText: 'An Beihilfe-Frist erinnern'),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 Tage vorher')),
                  DropdownMenuItem(value: 60, child: Text('60 Tage vorher')),
                  DropdownMenuItem(value: 90, child: Text('90 Tage vorher')),
                ],
                onChanged: (v) => setState(() => _leadDays = v ?? 60),
              ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('profile-save'),
              onPressed: _save,
              child: const Text('Speichern'),
            ),
          ],
        ),
      ),
    );
  }
}
