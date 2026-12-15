import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../clients/client_api.dart';
import '../projects/project_api.dart';
import 'documents_panel.dart';

/// All documents in one place. The "Showing" choice does two jobs, as on the web: it filters
/// the list, and it is where new uploads are filed. Its value is '', `client:<id>` or `project:<id>`.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  String _scope = '';

  Future<(List<Client>, List<Project>)> _load() async {
    final (clients, projects) = await (context.read<ClientApi>().list(), context.read<ProjectApi>().list()).wait;
    return (clients.where((c) => !c.archived).toList(), projects);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AsyncBody<(List<Client>, List<Project>)>(
      load: _load,
      frame: detailFrame(context, 'Documents'),
      builder: (context, data, reload) {
        final (clients, projects) = data;
        final [kind, id] = _scope.isEmpty ? ['', ''] : _scope.split(':');
        // A header row in the menu that can't be chosen.
        DropdownMenuItem<String> heading(String label) => DropdownMenuItem(
              value: '#$label',
              enabled: false,
              child: Text(label.toUpperCase(),
                  style: text.labelMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
            );

        return Scaffold(
          appBar: detailAppBar(context, 'Documents'),
          body: RefreshIndicator(
            onRefresh: () async => context.read<DataChanges>().changed(), // reloads the list and the documents
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text('Contracts, briefs, receipts and other files, filed by client and project.',
                    style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                const SizedBox(height: 16),
                const FieldLabel('Showing (and uploading to)'),
                DropdownButtonFormField<String>(
                  initialValue: _scope,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All documents')),
                    if (clients.isNotEmpty) heading('Clients'),
                    for (final c in clients)
                      DropdownMenuItem(value: 'client:${c.id}', child: Text(c.name, overflow: TextOverflow.ellipsis)),
                    if (projects.isNotEmpty) heading('Projects'),
                    for (final p in projects)
                      DropdownMenuItem(
                          value: 'project:${p.id}', child: Text('${p.name} · ${p.clientName}', overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _scope = v ?? ''),
                ),
                const SizedBox(height: 6),
                Text('New uploads are filed under the client or project chosen here.',
                    style: text.bodySmall?.copyWith(color: AppColors.muted)),
                DocumentsPanel(
                  clientId: kind == 'client' ? id : null,
                  projectId: kind == 'project' ? id : null,
                  showOwner: true,
                  emptyMessage: 'No documents here yet.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
