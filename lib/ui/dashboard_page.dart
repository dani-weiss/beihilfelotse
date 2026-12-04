import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../state/app_state.dart';
import 'decision_scan_page.dart';
import 'format.dart';
import 'help.dart';
import 'invoice_form_page.dart';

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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Text('Behandlungsjahr',
                style: Theme.of(context).textTheme.titleMedium),
            const HelpButton(HelpTopic.year),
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
        if (s.invoices.isEmpty && s.beihilfeInvoices.isEmpty)
          const _EmptyYear()
        else ...[
          _BalanceCard(summary: s),
          const SizedBox(height: 8),
          _KpiGrid(summary: s, profile: profile),
          if (s.outstanding.isPositive) ...[
            const SizedBox(height: 8),
            _OutstandingCard(summary: s),
          ],
          const SizedBox(height: 16),
          _SectionTitle('Was jetzt?'),
          for (final r in recs) _RecommendationCard(rec: r, profile: profile),
          const SizedBox(height: 16),
          _SectionTitle('Kosten pro Monat'),
          SizedBox(height: 200, child: _MonthlyChart(summary: s)),
          const SizedBox(height: 24),
          _SectionTitle('Beihilfe und Kostendämpfungspauschale',
              help: HelpTopic.deductible),
          _DeductibleBar(summary: s, profile: profile),
          const SizedBox(height: 24),
          _SectionTitle('PKV: Einreichen oder Rückerstattung?',
              help: HelpTopic.premiumRefund),
          _PkvComparison(summary: s, profile: profile),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.help});
  final String text;
  final HelpTopic? help;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: help == null ? 8 : 0),
        child: Row(
          children: [
            Flexible(
              child: Text(text,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            if (help != null) HelpButton(help!),
          ],
        ),
      );
}

/// Noch keine Rechnungen im gewählten Jahr.
class _EmptyYear extends StatelessWidget {
  const _EmptyYear();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Noch keine Rechnungen in diesem Jahr',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('Fotografiere eine Rechnung oder wähle ein PDF. Die '
                'App liest Betrag, Datum und Praxis aus und rechnet dann aus, '
                'wann sich das Einreichen bei Beihilfe und PKV lohnt.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const InvoiceFormPage())),
              icon: const Icon(Icons.add),
              label: const Text('Erste Rechnung erfassen'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Das wichtigste Ergebnis groß und mit Erklärung.
class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});
  final YearSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = summary.bestCaseBalance;
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: balance.isNegative
          ? scheme.errorContainer
          : scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Ergebnis ${summary.year}',
                      style: theme.textTheme.labelLarge),
                ),
                const HelpButton(HelpTopic.balance),
              ],
            ),
            Text(formatEuro(balance), style: theme.textTheme.headlineMedium),
            Text(balanceExplanation(summary)),
          ],
        ),
      ),
    );
  }
}

/// Erklärt, wie das Ergebnis zustande kommt, mit Blick auf die
/// Beitragsrückerstattung (BRE) der PKV.
@visibleForTesting
String balanceExplanation(YearSummary s) {
  final balance = s.bestCaseBalance;
  final bre = formatEuro(s.premiumRefund);
  if (!s.pkvSubmissionPaysOff && s.premiumRefund.isPositive) {
    return balance.isNegative
        ? 'Gerechnet mit der Beitragsrückerstattung der PKV ($bre), weil '
            'sich das Einreichen bei der PKV nicht lohnt. Trotzdem zahlst du '
            'voraussichtlich drauf.'
        : 'Reichst du nicht bei der PKV ein, bekommst du ihre '
            'Beitragsrückerstattung ($bre). Die ist höher als der PKV-Anteil '
            'deiner Rechnungen, du hast also voraussichtlich ein Plus.';
  }
  final lost = s.premiumRefundAlreadyLost
      ? 'Die Beitragsrückerstattung der PKV entfällt, weil schon '
          'eingereicht wurde. '
      : 'Einreichen bei der PKV lohnt sich mehr als ihre '
          'Beitragsrückerstattung. ';
  return balance.isNegative
      ? '${lost}Nach Erstattung durch Beihilfe und PKV zahlst du '
          'voraussichtlich diesen Betrag selbst.'
      : '${lost}Beihilfe und PKV erstatten voraussichtlich alles.';
}

/// Eingereichtes ohne Bescheid, mit direktem Weg zum Scannen.
class _OutstandingCard extends StatelessWidget {
  const _OutstandingCard({required this.summary});
  final YearSummary summary;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.mark_email_unread_outlined),
          title: Text('${formatEuro(summary.outstanding)} warten auf Bescheid'),
          subtitle: const Text('Bescheid da? Fotografieren und zuordnen.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const DecisionScanPage())),
        ),
      );
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary, required this.profile});
  final YearSummary summary;
  final InsuranceProfile profile;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final tiles = [
      ('Rechnungen', formatEuro(s.total),
          s.invoices.length == 1 ? '1 Rechnung' : '${s.invoices.length} Rechnungen'),
      ('Beihilfe erwartet', formatEuro(s.beihilfeExpectedTotal),
          'nach Abzug der Pauschale'),
      ('PKV', formatEuro(s.pkvBestCaseTotal),
          s.pkvSubmissionPaysOff
              ? 'Erstattung bei Einreichung'
              : 'Beitragsrückerstattung'),
    ];
    return LayoutBuilder(builder: (context, c) {
      // Drei Kacheln nebeneinander, auf schmalen Geräten untereinander.
      final perRow = c.maxWidth < 340 ? 1 : (c.maxWidth < 520 ? 2 : 3);
      final width = (c.maxWidth - 8 * (perRow - 1)) / perRow;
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
                  child: Text('Als bei ${payerDative(rec.payer)} '
                      'eingereicht markieren'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _openText(AppState state) {
    final open = state.summary!.openFor(rec.payer).toList();
    final sum = Euro.sum(open.map((i) => i.amount));
    return open.length == 1
        ? '1 offene Rechnung (${formatEuro(sum)})'
        : '${open.length} offene Rechnungen (${formatEuro(sum)})';
  }

  Future<void> _confirmSubmitAll(BuildContext context) async {
    final state = AppScope.read(context);
    final who = payerDative(rec.payer);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bei $who eingereicht?'),
        content: Text('${_openText(state)} werden mit heutigem Datum als '
            'bei $who eingereicht markiert. Du kannst das bei jeder Rechnung '
            'wieder ändern.'),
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
        bar('Rückerstattung', refund, scheme.tertiary),
        Text(
          profile.premiumRefundByYear.containsKey(summary.year)
              ? 'Eigener Wert für ${summary.year}.'
              : 'Standardwert aus dem Profil.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('edit-refund-year'),
            onPressed: () => _editRefund(context),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text('Rückerstattung für ${summary.year} anpassen'),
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
