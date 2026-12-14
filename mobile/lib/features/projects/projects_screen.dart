import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'project_api.dart';
import 'project_detail_screen.dart';
import 'project_form_screen.dart';

enum _Filter { all, active, review, done }

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  _Filter _filter = _Filter.all;

  bool _matches(Project p) => switch (_filter) {
        _Filter.all => true,
        _Filter.active => p.status == ProjectStatus.notStarted || p.status == ProjectStatus.inProgress,
        _Filter.review => p.status == ProjectStatus.review,
        _Filter.done => p.status == ProjectStatus.completed,
      };

  @override
  Widget build(BuildContext context) {
    final api = context.read<ProjectApi>();

    return Scaffold(
      floatingActionButton: FloatingActionButton.large(
        heroTag: null,
        tooltip: 'New project',
        onPressed: () => pushScreen(context, const ProjectFormScreen()),
        child: const Icon(LucideIcons.plus, size: 32),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageTitle('Projects'),
            FilterPills<_Filter>(
              options: const [(_Filter.all, 'All'), (_Filter.active, 'Active'), (_Filter.review, 'Review'), (_Filter.done, 'Done')],
              selected: _filter,
              onSelected: (f) => setState(() => _filter = f),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: AsyncBody<(List<Project>, TaskProgress)>(
                load: () async {
                  final r = await Future.wait([api.list(), api.taskProgress()]);
                  return (r[0] as List<Project>, r[1] as TaskProgress);
                },
                builder: (context, data, reload) {
                  final (projects, progress) = data;
                  final shown = projects.where(_matches).toList();
                  return RefreshIndicator(
                    onRefresh: reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      itemCount: shown.isEmpty ? 1 : shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => shown.isEmpty
                          ? EmptyState(
                              _filter == _Filter.all ? 'No projects yet. Tap + to start one.' : 'Nothing here.',
                              icon: LucideIcons.folderKanban,
                            )
                          : _ProjectCard(shown[i], progressOf(progress, shown[i].id, shown[i].status)),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard(this.project, this.progress);
  final Project project;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = project;
    final due = p.deadline == null ? 'No deadline' : 'Due ${shortDate(p.deadline!)}';

    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => pushScreen(context, ProjectDetailScreen(projectId: p.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    Text(p.clientName, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(p.status.label, color: p.status.color, background: p.status.background),
            ],
          ),
          const SizedBox(height: 14),
          ProgressLine(progress),
          const SizedBox(height: 10),
          Text('$due · ${(progress * 100).round()}% done', style: text.bodyLarge?.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }
}

/// Compact project row used on the client screen.
class ProjectRow extends StatelessWidget {
  const ProjectRow(this.project, {super.key});
  final Project project;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = project;
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => pushScreen(context, ProjectDetailScreen(projectId: p.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: text.titleMedium),
                Text(p.deadline == null ? 'No deadline' : 'Due ${shortDate(p.deadline!)}',
                    style: text.bodyLarge?.copyWith(color: AppColors.muted)),
              ],
            ),
          ),
          StatusBadge(p.status.label, color: p.status.color, background: p.status.background),
        ],
      ),
    );
  }
}
