import 'package:flutter/material.dart';
import 'package:kompass_core/kompass_core.dart';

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

  bool _matches(Invoice i) => switch (_filter) {
        _Filter.all => true,
        _Filter.openBeihilfe => i.beihilfe.status == ClaimStatus.open,
        _Filter.openPkv => i.pkv.status == ClaimStatus.open,
        _Filter.pending => i.beihilfe.status == ClaimStatus.submitted ||
            i.pkv.status == ClaimStatus.submitted,
      };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.selectedProfile!;
    final invoices = state.invoicesOfSelected.where(_matches).toList();

    return Column(
      children: [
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
              ? const Center(child: Text('Keine Rechnungen'))
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: invoices.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, n) =>
                      _InvoiceTile(invoice: invoices[n], profile: profile),
                ),
        ),
      ],
    );
  }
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

    return ListTile(
      title: Text(invoice.provider),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(formatDate(invoice.treatmentDate) +
              (invoice.note == null ? '' : ' · ${invoice.note}')),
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
    );
  }
}
