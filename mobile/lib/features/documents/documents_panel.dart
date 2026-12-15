import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'device_files.dart';
import 'document_api.dart';

/// The web's DocumentsPanel: the files for a client, a project or everything, with upload.
/// New uploads are filed under [clientId] / [projectId] (none = not filed under anything).
class DocumentsPanel extends StatefulWidget {
  const DocumentsPanel({
    super.key,
    this.clientId,
    this.projectId,
    this.showOwner = false,
    this.emptyMessage = 'No documents yet.',
  });

  final String? clientId;
  final String? projectId;

  /// Show which client / project each file belongs to (pointless on that project's own page).
  final bool showOwner;
  final String emptyMessage;

  @override
  State<DocumentsPanel> createState() => _DocumentsPanelState();
}

class _DocumentsPanelState extends State<DocumentsPanel> {
  int _uploading = 0; // files still to upload
  String? _error;

  Future<void> _chooseAndUpload() async {
    final files = context.read<DeviceFiles>();
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.image),
              title: const Text('Photo library'),
              onTap: () => Navigator.pop(sheet, 'photos'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.folderOpen),
              title: const Text('Files'),
              subtitle: const Text('PDF, images, Office, text, ZIP · up to $maxFileMb MB'),
              onTap: () => Navigator.pop(sheet, 'files'),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final List<XFile> picked;
    try {
      picked = source == 'photos' ? await files.pickPhotos() : await files.pickFiles();
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open your ${source == 'photos' ? 'photos' : 'files'}.');
      return;
    }
    if (picked.isNotEmpty && mounted) await _upload(picked);
  }

  /// One at a time, so each file gets its own clear success or error.
  Future<void> _upload(List<XFile> picked) async {
    final api = context.read<DocumentApi>();
    final changes = context.read<DataChanges>();
    final problems = <String>[];
    setState(() {
      _error = null;
      _uploading = picked.length;
    });
    for (final file in picked) {
      try {
        await api.upload(file, clientId: widget.clientId, projectId: widget.projectId);
      } catch (e) {
        problems.add('${file.name}: $e');
      }
      if (mounted) setState(() => _uploading--);
    }
    changes.changed(); // reloads every list of documents
    if (!mounted) return;
    final done = picked.length - problems.length;
    setState(() => _error = problems.isEmpty ? null : problems.join('\n'));
    if (done > 0) showMessage(context, done == 1 ? 'File uploaded.' : '$done files uploaded.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final api = context.read<DocumentApi>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 6),
          child: Row(
            children: [
              Expanded(child: Text('Documents', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              TextButton.icon(
                onPressed: _uploading > 0 ? null : _chooseAndUpload,
                icon: _uploading > 0
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(LucideIcons.upload, size: 18),
                label: Text(_uploading > 0 ? 'Uploading $_uploading…' : 'Upload'),
              ),
            ],
          ),
        ),
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 10)],
        AsyncBody<List<Document>>(
          key: ValueKey('${widget.clientId}/${widget.projectId}'), // a new filter loads afresh
          load: () => api.list(clientId: widget.clientId, projectId: widget.projectId),
          builder: (context, docs, reload) => docs.isEmpty
              ? DashedBox(
                  height: 120,
                  onTap: _uploading > 0 ? null : _chooseAndUpload,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.emptyMessage, textAlign: TextAlign.center, style: text.bodyLarge?.copyWith(color: AppColors.muted)),
                        const SizedBox(height: 4),
                        Text('Tap to upload · up to $maxFileMb MB',
                            textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: AppColors.hint)),
                      ],
                    ),
                  ),
                )
              : AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    children: [
                      for (final (i, doc) in docs.indexed) ...[
                        if (i > 0) const Divider(height: 1, indent: 66),
                        _DocumentRow(doc, showOwner: widget.showOwner),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Coloured badge with the extension, name, "1.2 MB · 15 Dec 2026 · BrightLabs / Brand site",
/// and a menu. Tapping opens a viewable file, or offers the others to save or send.
class _DocumentRow extends StatefulWidget {
  const _DocumentRow(this.doc, {required this.showOwner});
  final Document doc;
  final bool showOwner;

  @override
  State<_DocumentRow> createState() => _DocumentRowState();
}

class _DocumentRowState extends State<_DocumentRow> {
  bool _busy = false;

  Document get _doc => widget.doc;

  /// The web's badge colours per kind of file.
  (Color, Color) get _badge {
    final m = _doc.mimeType;
    if (m == 'application/pdf') return (Tone.red.strong, Tone.red.faint);
    if (m.startsWith('image/')) return (Tone.violet.strong, Tone.violet.faint);
    if (m.contains('sheet') || m.contains('excel') || m == 'text/csv') return (Tone.green.strong, Tone.green.faint);
    if (m.contains('word') || m.contains('opendocument.text')) return (Tone.blue.strong, Tone.blue.faint);
    if (m.contains('presentation') || m.contains('powerpoint')) return (const Color(0xFFC2410C), const Color(0xFFFFF7ED));
    return (const Color(0xFF334155), const Color(0xFFF1F5F9));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _view() => _run(() async {
        final url = await context.read<DocumentApi>().link(_doc.id, inline: true);
        if (!mounted) return;
        if (!await context.read<DeviceFiles>().view(url) && mounted) showMessage(context, 'Could not open this file.');
      });

  Future<void> _saveOrSend() => _run(() async {
        final bytes = await context.read<DocumentApi>().download(_doc.id);
        if (mounted) await context.read<DeviceFiles>().share(context, bytes, _doc);
      });

  Future<void> _delete() async {
    final api = context.read<DocumentApi>();
    final changes = context.read<DataChanges>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this file?'),
        content: Text('"${_doc.name}" will be deleted. This cannot be undone.'),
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
    await _run(() async {
      await api.delete(_doc.id);
      changes.changed();
      if (mounted) showMessage(context, 'File deleted.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final doc = _doc;
    final (color, background) = _badge;
    final owner = [doc.clientName, doc.projectName].whereType<String>().join(' / ');
    final details = [
      formatBytes(doc.size),
      longDate(doc.createdAt),
      if (widget.showOwner && owner.isNotEmpty) owner,
    ].join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _busy ? null : (doc.canPreview ? _view : _saveOrSend),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(doc.extension,
                    style: text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800, letterSpacing: 0.3)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.name,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                  Text(details, style: text.bodySmall?.copyWith(color: AppColors.muted)),
                ],
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              PopupMenuButton<String>(
                tooltip: 'Options for ${doc.name}',
                icon: const Icon(LucideIcons.ellipsisVertical, color: AppColors.muted),
                onSelected: (choice) => switch (choice) {
                  'view' => _view(),
                  'share' => _saveOrSend(),
                  _ => _delete(),
                },
                itemBuilder: (_) => [
                  if (doc.canPreview) const PopupMenuItem(value: 'view', child: Text('Open')),
                  const PopupMenuItem(value: 'share', child: Text('Save or send')),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete', style: TextStyle(color: AppColors.danger)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
