import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../documents/documents_panel.dart';
import 'project_api.dart';
import 'project_form_screen.dart';

class ProjectDetailScreen extends StatelessWidget {
  const ProjectDetailScreen({super.key, required this.projectId});
  final String projectId;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ProjectApi>();
    return AsyncBody<(Project, List<Task>)>(
      load: () => api.get(projectId),
      frame: detailFrame(context, 'Project'),
      builder: (context, data, reload) => _ProjectView(project: data.$1, tasks: data.$2, reload: reload),
    );
  }
}

class _ProjectView extends StatefulWidget {
  const _ProjectView({required this.project, required this.tasks, required this.reload});
  final Project project;
  final List<Task> tasks;
  final Future<void> Function() reload;

  @override
  State<_ProjectView> createState() => _ProjectViewState();
}

class _ProjectViewState extends State<_ProjectView> {
  Project get _p => widget.project;

  Future<void> _toggle(Task task, bool done) async {
    setState(() => task.done = done); // update instantly, undo if the server says no
    final changes = context.read<DataChanges>();
    try {
      await context.read<ProjectApi>().setTaskDone(task.id, done);
      changes.changed(); // so the Projects list shows the new % done
    } catch (e) {
      if (!mounted) return;
      setState(() => task.done = !done);
      showError(context, e);
    }
  }

  Future<void> _addTask() async {
    final api = context.read<ProjectApi>();
    final changes = context.read<DataChanges>();
    final title = await showDialog<String>(context: context, builder: (_) => const _AddTaskDialog());
    if (title == null || title.trim().isEmpty) return;
    try {
      await api.addTask(_p.id, title.trim());
      changes.changed();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _deleteTask(Task task) async {
    final api = context.read<ProjectApi>();
    final changes = context.read<DataChanges>();
    try {
      await api.deleteTask(task.id);
      changes.changed();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _setStatus(ProjectStatus status) async {
    try {
      await context.read<ProjectApi>().update(_p.id, _p.toInput().copyWith(status: status));
      if (mounted) context.read<DataChanges>().changed();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final currency = context.watch<AppSettings>().currency;
    final tasks = widget.tasks;
    final done = tasks.where((t) => t.done).length;
    final progress = _p.status == ProjectStatus.completed ? 1.0 : (tasks.isEmpty ? 0.0 : done / tasks.length);

    return Scaffold(
      appBar: detailAppBar(context, 'Project', actions: [
        PopupMenuButton<ProjectStatus>(
          tooltip: 'Change status',
          onSelected: _setStatus,
          itemBuilder: (_) => [
            for (final s in ProjectStatus.values) CheckedPopupMenuItem(value: s, checked: s == _p.status, child: Text(s.label)),
          ],
          child: StatusBadge(_p.status.label, color: _p.status.color, background: _p.status.background),
        ),
        IconButton(
          tooltip: 'Edit project',
          icon: const Icon(LucideIcons.pencil),
          onPressed: () => pushScreen(context, ProjectFormScreen(project: _p)),
        ),
      ]),
      body: RefreshIndicator(
        onRefresh: widget.reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(_p.name, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            Text(_p.clientName, style: text.titleMedium?.copyWith(color: AppColors.muted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 18),
            TwoUp(
              StatCard(
                icon: LucideIcons.wallet,
                tone: Tone.blue,
                label: 'Budget',
                value: money(_p.budget, currency),
                note: 'Fixed price',
              ),
              StatCard(
                icon: LucideIcons.calendarDays,
                tone: Tone.amber,
                label: 'Deadline',
                value: _p.deadline == null ? '—' : shortDate(_p.deadline!),
                note: _p.status == ProjectStatus.completed
                    ? 'Completed'
                    : _p.deadline == null
                        ? 'No deadline'
                        : 'Due ${relativeDays(_p.deadline!)}',
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Progress', style: text.titleMedium)),
                      Text('${(progress * 100).round()}%', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ProgressLine(progress),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Tasks', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Divider(),
                  if (tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No tasks yet. Add the first one below.', style: TextStyle(color: AppColors.muted)),
                    ),
                  for (final (i, t) in tasks.indexed) ...[
                    if (i > 0) const Divider(),
                    Dismissible(
                      key: ValueKey(t.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 12),
                        color: AppColors.redSoft,
                        child: const Icon(LucideIcons.trash2, color: AppColors.red),
                      ),
                      onDismissed: (_) => _deleteTask(t),
                      child: CheckboxListTile(
                        value: t.done,
                        onChanged: (v) => _toggle(t, v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.title, style: text.bodyLarge?.copyWith(fontSize: 17)),
                        subtitle: t.dueDate == null ? null : Text('Due ${shortDate(t.dueDate!)}'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (tasks.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Swipe a task left to delete it.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.hint)),
              ),
            DocumentsPanel(projectId: _p.id, emptyMessage: 'No documents for this project yet.'),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(children: [
        FilledButton(onPressed: _addTask, child: const Text('Add task')),
      ]),
    );
  }
}

class _AddTaskDialog extends StatefulWidget {
  const _AddTaskDialog();

  @override
  State<_AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<_AddTaskDialog> {
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add task'),
      content: TextField(
        controller: _title,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'e.g. Client feedback'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _title.text), child: const Text('Add')),
      ],
    );
  }
}
