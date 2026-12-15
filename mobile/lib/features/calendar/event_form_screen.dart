import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../clients/client_api.dart';
import 'calendar_api.dart';

/// Add an event on [date], or edit [event]. Pops with the saved event, or nothing.
class EventFormScreen extends StatefulWidget {
  const EventFormScreen({super.key, this.event, this.date});
  final CalendarEvent? event;
  final DateTime? date;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.event?.title);
  late final _notes = TextEditingController(text: widget.event?.notes);
  late DateTime _date = widget.event?.date ?? widget.date ?? today();
  late String? _time = widget.event?.time; // 'HH:MM', or null for all day
  late String? _clientId = widget.event?.clientId;
  List<Client>? _clients; // null while loading, or when they couldn't be loaded
  bool _clientsFailed = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    try {
      final all = await context.read<ClientApi>().list();
      if (!mounted) return;
      setState(() {
        // Archived clients are left out, unless this event already points at one.
        _clients = all.where((c) => !c.archived || c.id == _clientId).toList();
        // A client that is no longer yours can't be kept (the API would refuse it).
        if (!all.any((c) => c.id == _clientId)) _clientId = null;
      });
    } catch (_) {
      if (mounted) setState(() => _clientsFailed = true);
    }
  }

  Future<void> _pickTime() async {
    final parts = _time?.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked != null) {
      setState(() => _time = '${'${picked.hour}'.padLeft(2, '0')}:${'${picked.minute}'.padLeft(2, '0')}');
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final api = context.read<CalendarApi>();
    final existing = widget.event;
    final input = EventInput(
      title: _title.text.trim(),
      date: _date,
      time: _time,
      clientId: _clientId,
      projectId: existing?.projectId, // set on the web only; kept as it was
      notes: _notes.text.trim(),
    );
    try {
      final saved = existing == null ? await api.create(input) : await api.update(existing.id, input);
      if (!mounted) return;
      context.read<DataChanges>().changed();
      Navigator.pop(context, saved);
      showMessage(context, existing == null ? 'Event added.' : 'Event updated.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final api = context.read<CalendarApi>();
    final changes = context.read<DataChanges>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this event?'),
        content: Text('"${widget.event!.title}" will be removed from your calendar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await api.delete(widget.event!.id);
      changes.changed();
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, 'Event deleted.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final clients = _clients;

    return Scaffold(
      appBar: detailAppBar(context, widget.event == null ? 'New event' : 'Edit event', actions: [
        if (widget.event != null)
          IconButton(tooltip: 'Delete event', icon: const Icon(LucideIcons.trash2), onPressed: _saving ? null : _delete),
      ]),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            LabeledField(
              label: 'Title',
              child: TextFormField(
                controller: _title,
                autofocus: widget.event == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Client meeting'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Give the event a title.' : null,
              ),
            ),
            LabeledField(label: 'Date', child: DateField(value: _date, onChanged: (d) => setState(() => _date = d ?? _date))),
            LabeledField(
              label: 'Time (optional)',
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickTime,
                child: InputDecorator(
                  decoration: InputDecoration(
                    suffixIcon: _time == null
                        ? const Icon(LucideIcons.clock, size: 20, color: AppColors.muted)
                        : IconButton(
                            icon: const Icon(LucideIcons.x),
                            tooltip: 'All day',
                            onPressed: () => setState(() => _time = null),
                          ),
                  ),
                  child: Text(
                    _time ?? 'All day',
                    style: text.bodyLarge?.copyWith(color: _time == null ? AppColors.hint : AppColors.ink),
                  ),
                ),
              ),
            ),
            LabeledField(
              label: 'Client (optional)',
              child: clients == null
                  ? InputDecorator(
                      decoration: const InputDecoration(),
                      child: Text(_clientsFailed ? 'Could not load your clients.' : 'Loading clients…',
                          style: text.bodyLarge?.copyWith(color: AppColors.hint)),
                    )
                  : DropdownButtonFormField<String?>(
                      initialValue: _clientId,
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem(value: null, child: Text('No client')),
                        for (final c in clients)
                          DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (id) => setState(() => _clientId = id),
                    ),
            ),
            LabeledField(
              label: 'Notes (optional)',
              child: TextFormField(
                controller: _notes,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Agenda, meeting link…'),
              ),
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
              : const Text('Save event'),
        ),
      ]),
    );
  }
}
