import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/widgets.dart';
import '../clients/client_api.dart';
import 'project_api.dart';

/// New project, or edit [project].
class ProjectFormScreen extends StatelessWidget {
  const ProjectFormScreen({super.key, this.project});
  final Project? project;

  @override
  Widget build(BuildContext context) {
    final clientApi = context.read<ClientApi>();
    final title = project == null ? 'New project' : 'Edit project';
    return AsyncBody<List<Client>>(
      load: clientApi.list,
      frame: detailFrame(context, title),
      builder: (context, clients, _) => _ProjectForm(project: project, clients: clients, title: title),
    );
  }
}

class _ProjectForm extends StatefulWidget {
  const _ProjectForm({required this.project, required this.clients, required this.title});
  final Project? project;
  final List<Client> clients;
  final String title;

  @override
  State<_ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<_ProjectForm> {
  final _formKey = GlobalKey<FormState>();
  late String? _clientId = widget.project?.clientId;
  late final _name = TextEditingController(text: widget.project?.name);
  late final _description = TextEditingController(text: widget.project?.description);
  late final _budget = TextEditingController(
      text: widget.project == null || widget.project!.budget == 0 ? '' : NumberFormat('#,##0.##').format(widget.project!.budget));
  late ProjectStatus _status = widget.project?.status ?? ProjectStatus.notStarted;
  late DateTime? _startDate = widget.project?.startDate;
  late DateTime? _deadline = widget.project?.deadline;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _budget.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final input = ProjectInput(
      clientId: _clientId!,
      name: _name.text.trim(),
      description: _description.text.trim(),
      status: _status,
      budget: double.tryParse(_budget.text.replaceAll(',', '')) ?? 0,
      startDate: _startDate,
      deadline: _deadline,
    );
    try {
      final api = context.read<ProjectApi>();
      final existing = widget.project;
      if (existing == null) {
        await api.create(input);
      } else {
        await api.update(existing.id, input);
      }
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.pop(context);
      showMessage(context, existing == null ? 'Project created.' : 'Project saved.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = context.watch<AppSettings>().currency;
    final symbol = NumberFormat.simpleCurrency(name: currency).currencySymbol;
    // Archived clients only show up if this project already belongs to one.
    final clients = widget.clients.where((c) => !c.archived || c.id == _clientId).toList();

    return Scaffold(
      appBar: detailAppBar(context, widget.title),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (clients.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 18),
                child: ErrorBanner('Add a client first, from the Clients tab.'),
              ),
            LabeledField(
              label: 'Client',
              child: DropdownButtonFormField<String>(
                initialValue: _clientId,
                isExpanded: true,
                hint: const Text('Choose a client'),
                items: [for (final c in clients) DropdownMenuItem(value: c.id, child: Text(c.name))],
                onChanged: (id) => setState(() => _clientId = id),
                validator: (v) => v == null ? 'Choose a client.' : null,
              ),
            ),
            LabeledField(
              label: 'Project name',
              child: TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'e.g. Brand site'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Project name is required.' : null,
              ),
            ),
            LabeledField(
              label: 'Status',
              child: DropdownButtonFormField<ProjectStatus>(
                initialValue: _status,
                items: [for (final s in ProjectStatus.values) DropdownMenuItem(value: s, child: Text(s.label))],
                onChanged: (s) => setState(() => _status = s ?? _status),
              ),
            ),
            LabeledField(
              label: 'Budget (optional)',
              child: TextFormField(
                controller: _budget,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(prefixText: '$symbol '),
              ),
            ),
            LabeledField(
              label: 'Start date (optional)',
              child: DateField(value: _startDate, clearable: true, onChanged: (d) => setState(() => _startDate = d)),
            ),
            LabeledField(
              label: 'Deadline (optional)',
              child: DateField(value: _deadline, clearable: true, onChanged: (d) => setState(() => _deadline = d)),
            ),
            LabeledField(
              label: 'Description (optional)',
              child: TextFormField(controller: _description, maxLines: 3, textCapitalization: TextCapitalization.sentences),
            ),
            if (_error != null) ErrorBanner(_error!),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(children: [
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(widget.project == null ? 'Create project' : 'Save changes'),
        ),
      ]),
    );
  }
}
