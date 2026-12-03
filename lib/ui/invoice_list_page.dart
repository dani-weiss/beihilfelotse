import 'package:flutter/material.dart';
import 'package:lotse_core/lotse_core.dart';

import '../state/app_state.dart';
import 'format.dart';
import 'invoice_form_page.dart';

enum _Filter { all, openBeihilfe, openPkv, pending }

class InvoiceListPage extends StatefulWidget {
  const InvoiceListPage({super.key});

  @override
  State<InvoiceListPage> createState() => _InvoiceListPageState();
}

class _InvoiceListPageState extends State<InvoiceListPage> {
  _Filter _filter = _Filter.all;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Invoice i) {
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty &&
        !i.provider.toLowerCase().contains(q) &&
        !(i.note?.toLowerCase().contains(q) ?? false)) {
      return false;
    }
    return switch (_filter) {
      _Filter.all => true,
      _Filter.openBeihilfe => i.beihilfe.status == ClaimStatus.open,
      _Filter.openPkv => i.pkv.status == ClaimStatus.open,
      _Filter.pending => i.beihilfe.status == ClaimStatus.submitted ||
          i.pkv.status == ClaimStatus.submitted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.selectedProfile!;
    final all = state.invoicesOfSelected;
    final invoices = all.where(_matches).toList();
    final theme = Theme.of(context);

    // Nach Behandlungsjahr gruppiert, neueste zuerst.
    final items = <Object>[];
    int? year;
    for (final i in invoices) {
      if (i.year != year) {
        year = i.year;
        final ofYear = invoices.where((x) => x.year == year);
        items.add((year, ofYear.length, Euro.sum(ofYear.map((x) => x.amount))));
      }
      items.add(i);
    }

    return Column(
      children: [
        if (all.length > 5)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Praxis oder Notiz suchen',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: const OutlineInputBorder(),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Suche löschen',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              for (final (f, label) in [
                (_Filter.all, 'Alle'),
                (_Filter.openBeihilfe, 'Offen Beihilfe'),
                (_Filter.openPkv, 'Offen ${profile.pkvName}'),
                (_Filter.pending, 'Warten auf Bescheid'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(label),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: invoices.isEmpty
              ? _EmptyList(
                  filtered: all.isNotEmpty,
                  onReset: () => setState(() {
                    _filter = _Filter.all;
                    _search.clear();
                  }),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: items.length,
                  itemBuilder: (context, n) {
                    final item = items[n];
                    if (item is (int, int, Euro)) {
                      final (y, count, sum) = item;
                      return Container(
                        color: theme.colorScheme.surfaceContainerHighest,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Row(
                          children: [
                            Text('$y', style: theme.textTheme.titleSmall),
                            const Spacer(),
                            Text(
                                '${count == 1 ? '1 Rechnung' : '$count Rechnungen'}'
                                ' · ${formatEuro(sum)}',
                                style: theme.textTheme.bodySmall),
                          ],
                        ),
                      );
                    }
                    return _InvoiceTile(
                        invoice: item as Invoice, profile: profile);
                  },
                ),
        ),
      ],
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.filtered, required this.onReset});
  final bool filtered;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.receipt_long_outlined,
                  size: 48, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(filtered ? 'Keine passenden Rechnungen' : 'Keine Rechnungen',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Für diesen Filter gibt es nichts.'
                    : 'Tippe unten auf „Rechnung“, um die erste zu erfassen.',
                textAlign: TextAlign.center,
              ),
              if (filtered)
                TextButton(
                    onPressed: onReset, child: const Text('Alle anzeigen')),
            ],
          ),
        ),
      );
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({required this.invoice, required this.profile});

  final Invoice invoice;
  final InsuranceProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget badge(String who, ClaimStatus s) => Container(
          margin: const EdgeInsets.only(right: 6, top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: statusColor(s, scheme)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('$who: ${statusLabel(s)}',
              style: TextStyle(fontSize: 12, color: statusColor(s, scheme))),
        );

    return Column(
      children: [
        ListTile(
          title: Text(invoice.provider),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(formatDate(invoice.treatmentDate)),
                  if (invoice.attachments.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Icon(Icons.attach_file,
                          size: 14,
                          semanticLabel: 'mit Anhang',
                          color: scheme.onSurfaceVariant),
                    ),
                  if (invoice.foreignAmount != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text(invoice.foreignAmount!.currency,
                          style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
              if (invoice.note != null)
                Text(invoice.note!,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              Wrap(children: [
                badge('Beihilfe', invoice.beihilfe.status),
                badge(profile.pkvName, invoice.pkv.status),
              ]),
            ],
          ),
          trailing: Text(formatEuro(invoice.amount),
              style: Theme.of(context).textTheme.titleMedium),
          isThreeLine: true,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => InvoiceFormPage(invoice: invoice))),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
