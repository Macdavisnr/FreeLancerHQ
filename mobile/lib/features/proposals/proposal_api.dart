import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/theme.dart';

enum ProposalStatus {
  draft('draft', 'Draft', AppColors.muted, Color(0xFFEBEBF3)),
  sent('sent', 'Sent', AppColors.blue, AppColors.blueSoft),
  accepted('accepted', 'Accepted', AppColors.green, AppColors.greenSoft),
  declined('declined', 'Declined', AppColors.red, AppColors.redSoft);

  const ProposalStatus(this.api, this.label, this.color, this.background);
  final String api;
  final String label;
  final Color color;
  final Color background;

  static ProposalStatus parse(String? s) => values.firstWhere((v) => v.api == s, orElse: () => draft);

  /// Draft and sent proposals can still be edited; accepted and declined ones are final.
  bool get editable => this == draft || this == sent;

  /// Only drafts and declined proposals can be deleted.
  bool get deletable => this == draft || this == declined;
}

enum ProposalTone {
  professional('professional', 'Professional'),
  friendly('friendly', 'Friendly'),
  concise('concise', 'Concise');

  const ProposalTone(this.api, this.label);
  final String api;
  final String label;
}

class TimelinePhase {
  TimelinePhase({this.phase = '', this.duration = '', this.description = ''});
  factory TimelinePhase.fromJson(Map<String, dynamic> j) => TimelinePhase(
        phase: j['phase'] as String? ?? '',
        duration: j['duration'] as String? ?? '',
        description: j['description'] as String? ?? '',
      );
  String phase, duration, description;
  Map<String, dynamic> toJson() => {'phase': phase, 'duration': duration, 'description': description};
}

class PriceLine {
  PriceLine({this.item = '', this.amount = 0});
  factory PriceLine.fromJson(Map<String, dynamic> j) => PriceLine(item: j['item'] as String? ?? '', amount: toDouble(j['amount']));
  String item;
  double amount;
  Map<String, dynamic> toJson() => {'item': item, 'amount': amount};
}

List<String> _strings(Object? v) => [for (final s in (v as List? ?? const [])) s as String];

/// The written parts of a proposal: what the AI produces and what the person edits.
/// Mirrors ProposalContent in src/types/proposal.ts.
class ProposalContent {
  ProposalContent({
    this.title = '',
    this.summary = '',
    this.scope = '',
    List<String>? deliverables,
    List<TimelinePhase>? timeline,
    List<PriceLine>? pricing,
    List<String>? questions,
    this.terms = '',
  })  : deliverables = deliverables ?? [],
        timeline = timeline ?? [],
        pricing = pricing ?? [],
        questions = questions ?? [];

  factory ProposalContent.fromJson(Map<String, dynamic> j) => ProposalContent(
        title: j['title'] as String? ?? '',
        summary: j['summary'] as String? ?? '',
        scope: j['scope'] as String? ?? '',
        deliverables: _strings(j['deliverables']),
        timeline: [for (final t in (j['timeline'] as List? ?? const [])) TimelinePhase.fromJson(t as Map<String, dynamic>)],
        pricing: [for (final p in (j['pricing'] as List? ?? const [])) PriceLine.fromJson(p as Map<String, dynamic>)],
        questions: _strings(j['questions']),
        terms: j['terms'] as String? ?? '',
      );

  String title, summary, scope, terms;
  List<String> deliverables, questions;
  List<TimelinePhase> timeline;
  List<PriceLine> pricing;

  double get pricingTotal => pricing.fold(0, (sum, p) => sum + p.amount);

  Map<String, dynamic> toJson() => {
        'title': title,
        'summary': summary,
        'scope': scope,
        'deliverables': deliverables,
        'timeline': [for (final t in timeline) t.toJson()],
        'pricing': [for (final p in pricing) p.toJson()],
        'questions': questions,
        'terms': terms,
      };
}

/// Mirrors Proposal in src/types/proposal.ts.
class Proposal {
  Proposal({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.projectId,
    required this.projectName,
    required this.status,
    required this.currency,
    required this.budget,
    required this.brief,
    required this.aiGenerated,
    required this.content,
    required this.sentAt,
    required this.respondedAt,
    required this.createdAt,
  });

  factory Proposal.fromJson(Map<String, dynamic> j) => Proposal(
        id: j['id'] as String,
        clientId: j['clientId'] as String,
        clientName: j['clientName'] as String? ?? '',
        projectId: j['projectId'] as String?,
        projectName: j['projectName'] as String?,
        status: ProposalStatus.parse(j['status'] as String?),
        currency: j['currency'] as String? ?? 'USD',
        budget: toDouble(j['budget']),
        brief: j['brief'] as String? ?? '',
        aiGenerated: j['aiGenerated'] as bool? ?? false,
        content: ProposalContent.fromJson(j),
        sentAt: DateTime.tryParse(j['sentAt'] as String? ?? ''),
        respondedAt: DateTime.tryParse(j['respondedAt'] as String? ?? ''),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );

  final String id;
  final String clientId;
  final String clientName;
  final String? projectId;
  final String? projectName;
  final ProposalStatus status;
  final String currency;
  final double budget;
  final String brief;
  final bool aiGenerated;
  final ProposalContent content;
  final DateTime? sentAt;
  final DateTime? respondedAt;
  final DateTime createdAt;

  String get title => content.title;
}

/// What POST and PUT /api/proposals take.
class ProposalInput {
  ProposalInput({
    required this.clientId,
    required this.currency,
    required this.budget,
    required this.brief,
    required this.aiGenerated,
    required this.content,
  });
  final String clientId;
  final String currency;
  final double budget;
  final String brief;
  final bool aiGenerated;
  final ProposalContent content;

  Map<String, dynamic> toJson() => {
        'clientId': clientId,
        'currency': currency,
        'budget': budget,
        'brief': brief,
        'aiGenerated': aiGenerated,
        ...content.toJson(),
      };
}

/// Everything under /api/proposals.
class ProposalApi {
  ProposalApi(this._api);
  final ApiClient _api;

  Proposal _one(dynamic data) => Proposal.fromJson(data['proposal'] as Map<String, dynamic>);

  Future<List<Proposal>> list() async {
    final data = await _api.get('/proposals');
    return [for (final p in data['proposals'] as List) Proposal.fromJson(p as Map<String, dynamic>)];
  }

  Future<Proposal> get(String id) async => _one(await _api.get('/proposals/$id'));
  Future<Proposal> create(ProposalInput input) async => _one(await _api.post('/proposals', input.toJson()));
  Future<Proposal> update(String id, ProposalInput input) async => _one(await _api.put('/proposals/$id', input.toJson()));

  /// draft -> sent -> accepted / declined (and back to draft); the API refuses anything else.
  Future<Proposal> setStatus(String id, ProposalStatus status) async =>
      _one(await _api.patch('/proposals/$id/status', {'status': status.api}));

  Future<void> delete(String id) => _api.delete('/proposals/$id');

  /// An accepted proposal becomes a project; its deliverables become tasks. Returns the project id.
  Future<String> convertToProject(String id) async {
    final data = await _api.post('/proposals/$id/convert');
    return data['projectId'] as String;
  }

  /// POST /api/proposals/generate: the AI writes a draft. Nothing is saved; the person edits and saves it.
  Future<ProposalContent> generate({
    required String? clientId,
    required String jobTitle,
    required String description,
    required String requirements,
    required double? budget,
    required String currency,
    required String timelineHint,
    required ProposalTone tone,
  }) async {
    final data = await _api.post('/proposals/generate', {
      'clientId': clientId ?? '',
      'jobTitle': jobTitle,
      'description': description,
      'requirements': requirements,
      'budget': budget,
      'currency': currency,
      'timelineHint': timelineHint,
      'tone': tone.api,
    });
    return ProposalContent.fromJson(data['proposal'] as Map<String, dynamic>);
  }
}
