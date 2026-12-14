import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/widgets.dart';
import 'client_api.dart';

/// Add a client, or edit [client].
class ClientFormScreen extends StatefulWidget {
  const ClientFormScreen({super.key, this.client});
  final Client? client;

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.client?.name);
  late final _email = TextEditingController(text: widget.client?.email);
  late final _phone = TextEditingController(text: widget.client?.phone);
  late final _company = TextEditingController(text: widget.client?.company);
  late final _address = TextEditingController(text: widget.client?.address);
  late final _notes = TextEditingController(text: widget.client?.notes);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _company, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final input = ClientInput(
      name: _name.text.trim(),
      email: _email.text.trim(),
      phone: _phone.text.trim(),
      company: _company.text.trim(),
      address: _address.text.trim(),
      notes: _notes.text.trim(),
    );
    try {
      final api = context.read<ClientApi>();
      final existing = widget.client;
      if (existing == null) {
        await api.create(input);
      } else {
        await api.update(existing.id, input);
      }
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.pop(context);
      showMessage(context, existing == null ? 'Client added.' : 'Client saved.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: detailAppBar(context, widget.client == null ? 'Add client' : 'Edit client'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            LabeledField(
              label: 'Name',
              child: TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(hintText: 'e.g. BrightLabs'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Client name is required.' : null,
              ),
            ),
            LabeledField(
              label: 'Email',
              child: TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(hintText: 'team@company.com'),
                validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email address.',
              ),
            ),
            LabeledField(
              label: 'Phone (optional)',
              child: TextFormField(controller: _phone, keyboardType: TextInputType.phone),
            ),
            LabeledField(
              label: 'Company (optional)',
              child: TextFormField(controller: _company, textCapitalization: TextCapitalization.words),
            ),
            LabeledField(
              label: 'Address (optional)',
              child: TextFormField(controller: _address, maxLines: 2, textCapitalization: TextCapitalization.words),
            ),
            LabeledField(
              label: 'Notes (optional)',
              child: TextFormField(controller: _notes, maxLines: 3, textCapitalization: TextCapitalization.sentences),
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
              : Text(widget.client == null ? 'Add client' : 'Save changes'),
        ),
      ]),
    );
  }
}
