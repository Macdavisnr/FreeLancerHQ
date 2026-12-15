import 'package:image_picker/image_picker.dart' show XFile; // file_selector hands back the same XFile
import '../../core/api_client.dart';

/// Files up to this size can be uploaded (the server checks too).
const maxFileMb = 10;

/// The same list as the server's ALLOWED_TYPES, by extension. The server still decides.
const allowedExtensions = [
  'pdf', 'png', 'jpg', 'jpeg', 'gif', 'webp', 'txt', 'csv', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'zip',
];

/// Types the server lets a browser display. Others are offered to save or send only.
const _previewable = {'application/pdf', 'image/png', 'image/jpeg', 'image/gif', 'image/webp', 'text/plain'};

/// Mirrors Document in src/types/document.ts.
class Document {
  Document({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.createdAt,
    required this.clientId,
    required this.clientName,
    required this.projectId,
    required this.projectName,
  });

  factory Document.fromJson(Map<String, dynamic> j) => Document(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'file',
        mimeType: j['mimeType'] as String? ?? '',
        size: (j['size'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        clientId: j['clientId'] as String?,
        clientName: j['clientName'] as String?,
        projectId: j['projectId'] as String?,
        projectName: j['projectName'] as String?,
      );

  final String id;
  final String name;
  final String mimeType;
  final int size; // bytes
  final DateTime createdAt;
  final String? clientId;
  final String? clientName;
  final String? projectId;
  final String? projectName;

  bool get canPreview => _previewable.contains(mimeType);

  /// "PDF", "DOCX", "FILE"
  String get extension {
    if (!name.contains('.')) return 'FILE';
    final ext = name.split('.').last;
    return (ext.length > 4 ? ext.substring(0, 4) : ext).toUpperCase();
  }
}

/// "1.2 MB", "340 KB", "12 B"
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Everything under /api/documents.
class DocumentApi {
  DocumentApi(this._api);
  final ApiClient _api;

  Future<List<Document>> list({String? clientId, String? projectId}) async {
    final data = await _api.get('/documents', query: {
      'clientId': ?clientId,
      'projectId': ?projectId,
    });
    return [for (final d in data['documents'] as List) Document.fromJson(d as Map<String, dynamic>)];
  }

  /// Uploads one file, filed under a client and/or project. Three steps, like the web (see the
  /// server's routes/documents.ts): ask for an upload link, send the bytes straight to storage,
  /// then tell the API they arrived.
  Future<Document> upload(XFile file, {String? clientId, String? projectId}) async {
    final size = await file.length();
    if (size > maxFileMb * 1024 * 1024) throw ApiException(413, 'Files can be at most $maxFileMb MB.');
    final links = {'clientId': clientId, 'projectId': projectId};
    final ticket = await _api.post('/documents/uploads', {'name': file.name, 'size': size, ...links});
    await _api.putFile(ticket['uploadUrl'] as String, await file.readAsBytes(), ticket['contentType'] as String);
    final data = await _api.post('/documents', {'key': ticket['key'], 'name': file.name, ...links});
    return Document.fromJson(data['document'] as Map<String, dynamic>);
  }

  /// A link to the file that works for about a minute. [inline] = to view it, for safe types.
  Future<Uri> link(String id, {bool inline = false}) async {
    final data = await _api.get('/documents/$id/link', query: inline ? {'inline': '1'} : null);
    return _api.resolve(data['url'] as String);
  }

  /// The file's bytes, to hand to the share sheet.
  Future<List<int>> download(String id) async => _api.getFile((await link(id)).toString());

  Future<void> delete(String id) => _api.delete('/documents/$id');
}
