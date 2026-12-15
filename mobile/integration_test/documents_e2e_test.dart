// Documents end to end on a simulator or device, against a REAL local API in development mode
// (see auth_e2e_test.dart for how to run). A test can't tap through the system's photo picker,
// Files app, viewer or share sheet, so those four are stood in for (they hand over and
// record bytes); everything between them and the server is real: the upload link, the PUT
// to storage, the "it arrived" check, the download link and the bytes that come back.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/documents/device_files.dart';
import 'package:freelancehq_mobile/features/documents/document_api.dart';
import 'package:freelancehq_mobile/main.dart' as app;
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:integration_test/integration_test.dart';

import 'helpers.dart';

class _StandInFiles extends DeviceFiles {
  List<XFile> files = [];
  final viewed = <Uri>[];
  final shared = <(List<int>, String)>[];

  @override
  Future<List<XFile>> pickFiles() async => files;
  @override
  Future<List<XFile>> pickPhotos() async => files;
  @override
  Future<bool> view(Uri url) async {
    viewed.add(url);
    return true;
  }

  @override
  Future<void> share(BuildContext context, List<int> bytes, Document doc) async => shared.add((bytes, doc.name));
}

Future<XFile> _tempFile(String name, List<int> bytes) async {
  final dir = await Directory.systemTemp.createTemp('e2e-docs-'); // its own folder, so the name stays exact
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes);
  return XFile(file.path);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('upload a PDF filed under a client, view it, save it, refuse an .exe, delete it', (t) async {
    final email = 'e2e-docs-${DateTime.now().millisecondsSinceEpoch}@freelancehq.test';
    final standIn = _StandInFiles();
    appDeviceFiles = standIn;
    await const FlutterSecureStorage().deleteAll();
    final errorWidgetBuilder = ErrorWidget.builder;
    app.main();
    try {
      await waitForPage(t, find.text('No account yet?'));
      await signUp(t, email, 'documents-pass-1');
      await answerFaceIdOffer(t, turnOn: false);

      // A client to file it under.
      await tapText(t, 'Clients');
      await waitFor(t, find.byTooltip('Add client'));
      await hideKeyboard(t);
      await t.tap(find.byTooltip('Add client'));
      await waitForPage(t, find.text('Add client'));
      await t.enterText(field('e.g. BrightLabs'), 'Kemi Interiors');
      await t.enterText(field('team@company.com'), 'kemi@example.com');
      await tapText(t, 'Add client');
      await waitFor(t, find.text('Client added.'));
      await t.pump(const Duration(seconds: 5));

      await tapText(t, 'More');
      await waitFor(t, find.text('Documents'));
      await tapText(t, 'Documents');
      await waitForPage(t, find.text('Showing (and uploading to)'));
      await waitFor(t, find.text('No documents here yet.'));
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await waitFor(t, find.text('Kemi Interiors'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Kemi Interiors').last);
      await t.pump(const Duration(milliseconds: 800));

      // A real (tiny) PDF, and a file type the server refuses.
      final pdf = utf8.encode('%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n');
      standIn.files = [await _tempFile('Signed contract.pdf', pdf), await _tempFile('setup.exe', [1, 2, 3])];
      await hideKeyboard(t);
      await t.tap(find.text('Upload'));
      await waitFor(t, find.text('Photo library')); // the menu, sliding up
      await t.pump(const Duration(milliseconds: 800));
      await t.tap(find.widgetWithText(ListTile, 'Files'));
      await waitFor(t, find.text('File uploaded.'));
      await waitFor(t, find.textContaining('setup.exe: That type of file is not supported.'));
      await waitFor(t, find.textContaining('Signed contract.pdf', findRichText: true));
      expect(find.textContaining('Kemi Interiors'), findsWidgets);

      // View: a link the phone can open, serving the same bytes.
      await t.pump(const Duration(seconds: 5));
      await tapText(t, 'Signed contract.pdf');
      await waitFor(t, find.text('Signed contract.pdf'));
      for (var i = 0; i < 50 && standIn.viewed.isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final viewUrl = standIn.viewed.single;
      final client = HttpClient();
      final response = await (await client.getUrl(viewUrl)).close();
      expect(response.statusCode, 200);
      expect(response.headers.contentType?.mimeType, 'application/pdf');
      expect(response.headers.value('content-disposition'), startsWith('inline'));
      expect(await response.expand((chunk) => chunk).toList(), pdf);
      client.close();

      // Save or send: the app downloads the bytes itself.
      await t.tap(find.byTooltip('Options for Signed contract.pdf'));
      await waitFor(t, find.text('Save or send'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Save or send'));
      for (var i = 0; i < 50 && standIn.shared.isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(standIn.shared.single.$2, 'Signed contract.pdf');
      expect(Uint8List.fromList(standIn.shared.single.$1), Uint8List.fromList(pdf));

      // Delete it.
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byTooltip('Options for Signed contract.pdf'));
      await waitFor(t, find.text('Delete'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('Delete'));
      await waitFor(t, find.text('Delete this file?'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Delete').last);
      await waitFor(t, find.text('File deleted.'));
      await waitFor(t, find.text('No documents here yet.'));
    } finally {
      ErrorWidget.builder = errorWidgetBuilder;
      appDeviceFiles = const DeviceFiles();
    }
  });
}
