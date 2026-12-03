import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../state/app_state.dart';
import 'format.dart';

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
  late final _refund = TextEditingController(
      text: euroInput(widget.profile?.expectedPremiumRefund ?? Euro.zero));
  late final _months = TextEditingController(
      text: '${widget.profile?.beihilfeDeadline.months ?? 24}');
  /// `null` heißt „anderer Dienstherr“ mit eigener Frist.
  late Dienstherr? _dienstherr = widget.profile == null
      ? Dienstherr.badenWuerttemberg
      : widget.profile!.dienstherr;
  late bool _reminders = widget.profile?.remindersEnabled ?? true;
  late int _leadDays = widget.profile?.reminderLeadDays ?? 60;
  late Map<int, Euro> _refundByYear = {...?widget.profile?.premiumRefundByYear};

  void _selectDienstherr(Dienstherr? d) {
    setState(() {
      _dienstherr = d;
      if (d != null) {
        _deductible.text = euroInput(d.deductible);
        _minimum.text = euroInput(d.minimumClaim);
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _rate, _deductible, _minimum, _refund, _months]) {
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
    final d = _dienstherr;
    final deadline =
        d?.deadline ?? ClaimDeadline.months(int.parse(_months.text.trim()));
    final basis = d?.yearBasis ?? DeductibleYearBasis.treatmentYear;
    final profile = InsuranceProfile(
      id: widget.profile?.id ?? AppState.newId(),
      name: _name.text.trim(),
      beihilfeRatePercent: rate,
      beihilfeAnnualDeductible: parseEuro(_deductible.text)!,
      beihilfeMinimumClaim: parseEuro(_minimum.text)!,
      beihilfeDeadline: deadline,
      deductibleYearBasis: basis,
      dienstherr: d,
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
            DropdownButtonFormField<Dienstherr?>(
              key: const Key('profile-dienstherr'),
              initialValue: _dienstherr,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Dienstherr'),
              items: [
                for (final d in Dienstherr.values)
                  DropdownMenuItem(value: d, child: Text(d.label)),
                const DropdownMenuItem(
                    value: null, child: Text('Anderer Dienstherr')),
              ],
              onChanged: _selectDienstherr,
            ),
            if (_dienstherr == null)
              TextFormField(
                controller: _months,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Antragsfrist in Monaten ab Rechnungsdatum'),
                validator: (v) => int.tryParse((v ?? '').trim()) == null
                    ? 'Ganze Zahl'
                    : null,
              ),
            if (_dienstherr case final d?) _DienstherrInfo(d),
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
                  helperText: 'Steht im Beihilfebescheid. 0, wenn es '
                      'keine gibt.',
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
                  helperText: '0, wenn es keinen gibt'),
              validator: _euroValidator,
            ),
            const SizedBox(height: 24),
            Text('Private Krankenversicherung',
                style: Theme.of(context).textTheme.titleMedium),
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

/// Was für den gewählten Dienstherrn gilt.
class _DienstherrInfo extends StatelessWidget {
  const _DienstherrInfo(this.d);
  final Dienstherr d;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Beihilfestelle: ${d.beihilfestelle}', style: small),
          Text('Antragsfrist: ${d.deadlineText}.', style: small),
          Text(d.deductibleText, style: small),
          if (!d.checked || d.hasAnnualDeductible)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                d.checked
                    ? 'Die Pauschale hängt von der Besoldungsgruppe ab. '
                        'Bitte mit dem Bescheid abgleichen.'
                    : 'Nicht amtlich geprüft. Bitte Frist und Pauschale mit '
                        'dem Bescheid oder der Beihilfestelle abgleichen.',
                style: small?.copyWith(color: theme.colorScheme.tertiary),
              ),
            ),
        ],
      ),
    );
  }
}
