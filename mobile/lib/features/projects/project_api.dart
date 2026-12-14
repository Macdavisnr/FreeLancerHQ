import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import 'package:flutter/material.dart';

enum ProjectStatus {
  notStarted('not_started', 'Not started', AppColors.muted, Color(0xFFEBEBF3)),
  inProgress('in_progress', 'In progress', AppColors.blue, AppColors.blueSoft),
  review('review', 'Review', AppColors.amber, AppColors.amberSoft),
  completed('completed', 'Completed', AppColors.green, AppColors.greenSoft);

  const ProjectStatus(this.api, this.label, this.color, this.background);
  final String api;
  final String label;
  final Color color;
  final Color background;

  static ProjectStatus parse(String? s) => values.firstWhere((v) => v.api == s, orElse: () => notStarted);
}

/// Mirrors src/types/project.ts.
class Project {
  Project({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.name,
    required this.description,
    required this.status,
    required this.budget,
    required this.startDate,
    required this.deadline,
    required this.invoiced,
  });

  final String id;
  final String clientId;
  final String clientName;
  final String name;
  final String description;
  final ProjectStatus status;
  final double budget;
  final DateTime? startDate;
  final DateTime? deadline;
  final double invoiced;

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: j['id'] as String,
        clientId: j['clientId'] as String,
        clientName: j['clientName'] as String? ?? '',
        name: j['name'] as String? ?? '',
        description: j['description'] as String? ?? '',
        status: ProjectStatus.parse(j['status'] as String?),
        budget: toDouble(j['budget']),
        startDate: parseDate(j['startDate'] as String?),
        deadline: parseDate(j['deadline'] as String?),
        invoiced: toDouble(j['invoiced']),
      );

  ProjectInput toInput() => ProjectInput(
        clientId: clientId,
        name: name,
        description: description,
        status: status,
        budget: budget,
        startDate: startDate,
        deadline: deadline,
      );
}

class Task {
  Task({required this.id, required this.projectId, required this.title, required this.done, required this.dueDate});
  final String id;
  final String projectId;
  final String title;
  bool done;
  final DateTime? dueDate;

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as String,
        projectId: j['projectId'] as String,
        title: j['title'] as String? ?? '',
        done: j['done'] as bool? ?? false,
        dueDate: parseDate(j['dueDate'] as String?),
      );
}

class ProjectInput {
  ProjectInput({
    required this.clientId,
    required this.name,
    this.description = '',
    this.status = ProjectStatus.notStarted,
    this.budget = 0,
    this.startDate,
    this.deadline,
  });

  final String clientId;
  final String name;
  final String description;
  final ProjectStatus status;
  final double budget;
  final DateTime? startDate;
  final DateTime? deadline;

  ProjectInput copyWith({ProjectStatus? status}) => ProjectInput(
        clientId: clientId,
        name: name,
        description: description,
        status: status ?? this.status,
        budget: budget,
        startDate: startDate,
        deadline: deadline,
      );

  Map<String, dynamic> toJson() => {
        'clientId': clientId,
        'name': name,
        'description': description,
        'status': status.api,
        'budget': budget,
        'startDate': startDate == null ? null : isoDate(startDate!),
        'deadline': deadline == null ? null : isoDate(deadline!),
      };
}

/// How far along each project is, from its tasks: { projectId: (done, total) }.
typedef TaskProgress = Map<String, (int, int)>;

class ProjectApi {
  ProjectApi(this._api);
  final ApiClient _api;

  Future<List<Project>> list({String? clientId}) async {
    final data = await _api.get('/projects', query: {'clientId': ?clientId});
    return [for (final p in data['projects'] as List) Project.fromJson(p as Map<String, dynamic>)];
  }

  Future<(Project, List<Task>)> get(String id) async {
    final data = await _api.get('/projects/$id');
    return (
      Project.fromJson(data['project'] as Map<String, dynamic>),
      [for (final t in data['tasks'] as List) Task.fromJson(t as Map<String, dynamic>)],
    );
  }

  /// GET /api/tasks lists every task with its projectId; we count them per project.
  Future<TaskProgress> taskProgress() async {
    final data = await _api.get('/tasks');
    final result = <String, (int, int)>{};
    for (final t in data['tasks'] as List) {
      final projectId = t['projectId'] as String;
      final (done, total) = result[projectId] ?? (0, 0);
      result[projectId] = (done + ((t['done'] as bool? ?? false) ? 1 : 0), total + 1);
    }
    return result;
  }

  Future<Project> create(ProjectInput input) async =>
      Project.fromJson((await _api.post('/projects', input.toJson()))['project'] as Map<String, dynamic>);

  Future<Project> update(String id, ProjectInput input) async =>
      Project.fromJson((await _api.put('/projects/$id', input.toJson()))['project'] as Map<String, dynamic>);

  Future<Task> addTask(String projectId, String title) async =>
      Task.fromJson((await _api.post('/projects/$projectId/tasks', {'title': title}))['task'] as Map<String, dynamic>);

  Future<void> setTaskDone(String taskId, bool done) => _api.patch('/tasks/$taskId', {'done': done});

  Future<void> deleteTask(String taskId) => _api.delete('/tasks/$taskId');
}

double progressOf(TaskProgress progress, String projectId, ProjectStatus status) {
  if (status == ProjectStatus.completed) return 1;
  final (done, total) = progress[projectId] ?? (0, 0);
  return total == 0 ? 0 : done / total;
}
