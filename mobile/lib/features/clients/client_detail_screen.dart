import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../invoices/invoice_api.dart';
import '../documents/documents_panel.dart';
import '../invoices/invoices_screen.dart';
import '../invoices/new_invoice_screen.dart';
import '../projects/project_api.dart';
import '../projects/projects_screen.dart';
import 'client_api.dart';
import 'client_form_screen.dart';

class ClientDetailScreen extends StatelessWidget {
  const ClientDetailScreen({super.key, required this.clientId});
  final String clientId;

  @override
  Widget build(BuildContext context) {
    final clientApi = context.read<ClientApi>();
    final projectApi = context.read<ProjectApi>();
    final invoiceApi = context.read<InvoiceApi>();

    return AsyncBody<(Client, List<Project>, List<Invoice>)>(
      load: () async {
        final r = await Future.wait([
          clientApi.get(clientId),
          projectApi.list(clientId: clientId),
          invoiceApi.list(clientId: clientId),
        ]);
        return (r[0] as Client, r[1] as List<Project>, r[2] as List<Invoice>);
      },
      frame: detailFrame(context, 'Client'),
      builder: (context, data, reload) {
        final (client, projects, invoices) = data;
        return Scaffold(
          appBar: detailAppBar(context, 'Client', actions: [
            IconButton(
              tooltip: 'Edit client',
              icon: const Icon(LucideIcons.pencil),
              onPressed: () => pushScreen(context, ClientFormScreen(client: client)),
            ),
          ]),
          body: RefreshIndicator(
            onRefresh: reload,
            child: _ClientBody(client: client, projects: projects, invoices: invoices),
          ),
        );
      },
    );
  }
}

class _ClientBody extends StatelessWidget {
  const _ClientBody({required this.client, required this.projects, required this.invoices});
  final Client client;
  final List<Project> projects;
  final List<Invoice> invoices;

  Future<void> _launch(BuildContext context, Uri uri) async {
    if (!await launchUrl(uri) && context.mounted) showMessage(context, 'Could not open ${uri.scheme == 'tel' ? 'the phone app' : 'your email app'}.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;
    final c = client;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Center(child: InitialsAvatar(c.name, size: 88)),
        const SizedBox(height: 14),
        Text(c.name, textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(c.email, textAlign: TextAlign.center, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _QuickAction(
              icon: LucideIcons.phone,
              label: 'Call',
              onTap: c.phone.isEmpty
                  ? () => showMessage(context, 'No phone number saved for ${c.name}.')
                  : () => _launch(context, Uri(scheme: 'tel', path: c.phone)),
            ),
            _QuickAction(
              icon: LucideIcons.mail,
              label: 'Email',
              onTap: () => _launch(context, Uri(scheme: 'mailto', path: c.email)),
            ),
            _QuickAction(
              icon: LucideIcons.plus,
              label: 'Invoice',
              onTap: () => pushScreen(context, NewInvoiceScreen(clientId: c.id)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        TwoUp(
          StatCard(
            icon: LucideIcons.banknote,
            tone: Tone.green,
            label: 'Billed',
            value: money(c.totalBilled, currency),
            note: '${c.invoiceCount} invoice${c.invoiceCount == 1 ? '' : 's'}',
          ),
          StatCard(
            icon: LucideIcons.hourglass,
            tone: Tone.amber,
            label: 'Outstanding',
            value: money(c.outstanding, currency),
            note: c.outstanding > 0 ? 'Awaiting payment' : 'Nothing due',
          ),
        ),
        const SectionTitle('Projects'),
        if (projects.isEmpty)
          const AppCard(child: Text('No projects yet.', style: TextStyle(color: AppColors.muted)))
        else
          for (final p in projects) Padding(padding: const EdgeInsets.only(bottom: 12), child: ProjectRow(p)),
        const SectionTitle('Invoices'),
        if (invoices.isEmpty)
          const AppCard(child: Text('No invoices yet.', style: TextStyle(color: AppColors.muted)))
        else
          for (final i in invoices) Padding(padding: const EdgeInsets.only(bottom: 12), child: InvoiceCard(i, compact: true)),
        DocumentsPanel(clientId: c.id, showOwner: true, emptyMessage: 'No documents for ${c.name} yet.'),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            IconTile(icon, color: AppColors.primaryDark, background: AppColors.primaryTint, size: 60),
            const SizedBox(height: 8),
            Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
