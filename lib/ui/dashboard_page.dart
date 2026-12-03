import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../state/app_state.dart';
import 'format.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.selectedProfile!;
    final s = state.summary!;
    final today = state.today;
    final recs = [
      recommendBeihilfe(s, today: today),
      recommendPkv(s, today: today),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Row(
          children: [
            Text('Behandlungsjahr',
                style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            DropdownButton<int>(
              value: state.selectedYear,
              items: [
                for (final y in state.availableYears)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (y) => state.selectYear(y!),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _KpiGrid(summary: s, profile: profile),
        const SizedBox(height: 16),
        for (final r in recs) _RecommendationCard(rec: r, profile: profile),
        const SizedBox(height: 16),
        _SectionTitle('Kosten pro Monat'),
        SizedBox(height: 200, child: _MonthlyChart(summary: s)),
        const SizedBox(height: 24),
        _SectionTitle('Beihilfe'),
        _DeductibleBar(summary: s, profile: profile),
        const SizedBox(height: 24),
        _SectionTitle('${profile.pkvName}: Einreichen oder Rückerstattung?'),
        _PkvComparison(summary: s, profile: profile),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary, required this.profile});
  final YearSummary summary;
  final InsuranceProfile profile;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final balance = s.bestCaseBalance;
    final tiles = [
      ('Rechnungen', formatEuro(s.total), '${s.invoices.length} Stück'),
      ('Beihilfe erwartet', formatEuro(s.beihilfeExpectedTotal),
          'nach Pauschale'),
      (profile.pkvName, formatEuro(s.pkvBestCaseTotal),
          s.pkvSubmissionPaysOff ? 'Erstattung' : 'Beitragsrückerstattung'),
      ('Ausstehend', formatEuro(s.outstanding), 'eingereicht, ohne Bescheid'),
      ('Saldo', formatEuro(balance),
          balance.isNegative ? 'du zahlst drauf' : 'du bekommst heraus'),
    ];
    return LayoutBuilder(builder: (context, c) {
      final width = (c.maxWidth - 8) / 2;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, value, hint) in tiles)
            SizedBox(
              width: width,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Text(value,
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(hint, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.rec, required this.profile});
  final Recommendation rec;
  final InsuranceProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlight = rec.action == RecommendedAction.submit;
    return Card(
      color: highlight ? scheme.primaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(recommendationIcon(rec.action)),
                const SizedBox(width: 12),
                Expanded(child: Text(recommendationText(rec, profile))),
              ],
            ),
            if (highlight)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _confirmSubmitAll(context),
                  child: const Text('Alle offenen als eingereicht markieren'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSubmitAll(BuildContext context) async {
    final state = AppScope.read(context);
    final who = payerLabel(rec.payer, profile);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bei $who eingereicht?'),
        content: Text('Alle offenen Rechnungen aus ${state.selectedYear} '
            'werden mit heutigem Datum als eingereicht markiert.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Markieren')),
        ],
      ),
    );
    if (ok == true) await state.submitAllOpen(rec.payer);
  }
}

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.summary});
  final YearSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final perMonth = List<int>.filled(12, 0);
    for (final i in summary.invoices) {
      perMonth[i.treatmentDate.month - 1] += i.amount.cents;
    }
    final maxEuro =
        perMonth.fold<int>(0, (a, b) => a > b ? a : b) / 100;
    const months = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

    return BarChart(
      BarChartData(
        maxY: maxEuro == 0 ? 10 : maxEuro * 1.15,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, _) => BarTooltipItem(
              formatEuro(Euro.fromDouble(rod.toY)),
              TextStyle(color: scheme.onInverseSurface),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 44),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) =>
                  Text(months[value.toInt() % 12]),
            ),
          ),
        ),
        barGroups: [
          for (var m = 0; m < 12; m++)
            BarChartGroupData(x: m, barRods: [
              BarChartRodData(
                toY: perMonth[m] / 100,
                color: scheme.primary,
                width: 14,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ]),
        ],
      ),
    );
  }
}

/// Wie viel der Kostendämpfungspauschale schon "aufgebraucht" ist.
class _DeductibleBar extends StatelessWidget {
  const _DeductibleBar({required this.summary, required this.profile});
  final YearSummary summary;
  final InsuranceProfile profile;

  @override
  Widget build(BuildContext context) {
    final deductible = profile.beihilfeAnnualDeductible;
    final share = summary.grossShare(Payer.beihilfe, summary.beihilfeInvoices);
    if (!deductible.isPositive) {
      return Text('Beihilfe-Anteil aller Rechnungen: ${formatEuro(share)}. '
          'Keine Kostendämpfungspauschale eingestellt.');
    }
    final progress = (share.cents / deductible.cents).clamp(0.0, 1.0);
    final over = share - deductible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
            value: progress, minHeight: 10, borderRadius: BorderRadius.circular(5)),
        const SizedBox(height: 6),
        Text(over.isPositive
            ? 'Pauschale von ${formatEuro(deductible)} überschritten. '
                'Beihilfe-Anteil darüber: ${formatEuro(over)}.'
            : 'Beihilfe-Anteil ${formatEuro(share)} von '
                '${formatEuro(deductible)} Pauschale. '
                'Erst darüber zahlt die Beihilfe.'),
      ],
    );
  }
}

/// Vergleich PKV-Anteil der Rechnungen mit der Beitragsrückerstattung.
class _PkvComparison extends StatelessWidget {
  const _PkvComparison({required this.summary, required this.profile});
  final YearSummary summary;
  final InsuranceProfile profile;

  Future<void> _editRefund(BuildContext context) async {
    final state = AppScope.read(context);
    final year = summary.year;
    final own = profile.premiumRefundByYear.containsKey(year);
    final controller =
        TextEditingController(text: own ? euroInput(summary.premiumRefund) : '');
    final result = await showDialog<(bool, Euro?)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Beitragsrückerstattung $year'),
        content: TextField(
          key: const Key('refund-year-input'),
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            suffixText: '€',
            helperText: 'Leer lassen für den Standardwert '
                '(${formatEuro(profile.expectedPremiumRefund)})',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen')),
          FilledButton(
            key: const Key('refund-year-save'),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) {
                Navigator.pop(ctx, (true, null));
                return;
              }
              final value = parseEuro(text);
              if (value != null) Navigator.pop(ctx, (true, value));
            },
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
    if (result == null || !result.$1) return;
    await state.saveProfile(profile.withPremiumRefundFor(year, result.$2));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final share = summary.grossShare(Payer.pkv, summary.invoices);
    final refund = summary.premiumRefund;
    final maxCents = [share.cents, refund.cents, 1].reduce((a, b) => a > b ? a : b);

    Widget bar(String label, Euro value, Color color) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(width: 130, child: Text(label)),
              Expanded(
                child: LinearProgressIndicator(
                  value: value.cents / maxCents,
                  color: color,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              SizedBox(
                  width: 90,
                  child: Text(formatEuro(value), textAlign: TextAlign.right)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar('Anteil Rechnungen', share, scheme.primary),
        bar('Rückerstattung ${summary.year}', refund, scheme.tertiary),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('edit-refund-year'),
            onPressed: () => _editRefund(context),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(profile.premiumRefundByYear.containsKey(summary.year)
                ? 'BRE ${summary.year} ändern'
                : 'BRE ${summary.year} eintragen (sonst Standardwert)'),
          ),
        ),
        if (summary.premiumRefundAlreadyLost)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Dieses Jahr wurde schon eingereicht, die '
                'Rückerstattung entfällt.'),
          ),
      ],
    );
  }
}
