import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:freelancehq_mobile/core/api_client.dart';
import 'package:freelancehq_mobile/core/token_storage.dart';
import 'package:freelancehq_mobile/features/documents/document_api.dart';
import 'package:freelancehq_mobile/features/documents/documents_screen.dart';

import 'proposals_test.dart' show reveal, tapVisible;
import 'screens_test.dart' show FakeAdapter, clientId, deviceFiles, projectId, pumpRealApp, smallPhone;

Future<FakeAdapter> openDocuments(WidgetTester t) async {
  final (_, adapter) = await pumpRealApp(t, signedIn: true);
  await t.tap(find.text('More').last);
  await t.pumpAndSettle();
  await t.tap(find.text('Documents'));
  await t.pumpAndSettle();
  return adapter;
}

/// A picked file. On a phone its name comes from its path, as with the real pickers.
XFile file(String name, [String? content]) => bytesFile(name, Uint8List.fromList(utf8.encode(content ?? 'contents of $name')));
XFile bytesFile(String name, Uint8List bytes) => XFile.fromData(bytes, path: '/picked/$name');

/// Picks the "Showing" option [label].
Future<void> show(WidgetTester t, String label) async {
  await t.tap(find.byType(DropdownButtonFormField<String>));
  await t.pumpAndSettle();
  await t.tap(find.text(label).last);
  await t.pumpAndSettle();
}

Future<void> upload(WidgetTester t, String source) async {
  await tapVisible(t, find.text('Upload'));
  await t.tap(find.text(source));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('lists every document with its size, date and client / project', (t) async {
    await openDocuments(t);
    expect(find.byType(DocumentsScreen), findsOneWidget);
    expect(find.text('Contract.pdf'), findsOneWidget);
    expect(find.text('240 KB · 2 Oct 2026 · BrightLabs / Brand site'), findsOneWidget);
    expect(find.text('Budget.xlsx'), findsOneWidget);
    expect(find.text('18 KB · 1 Oct 2026'), findsOneWidget, reason: 'not filed under anything');
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('XLSX'), findsOneWidget);
  });

  testWidgets('"Showing" filters the list, and uploads are filed there', (t) async {
    final adapter = await openDocuments(t);
    await show(t, 'BrightLabs');
    expect(adapter.requests.last, 'GET /documents');
    expect(find.text('Contract.pdf'), findsOneWidget);
    expect(find.text('Budget.xlsx'), findsNothing);

    await show(t, 'Mobile app · BrightLabs');
    expect(find.text('No documents here yet.'), findsOneWidget);
    deviceFiles.files = [file('Brief.pdf')];
    await upload(t, 'Files');
    final saved = adapter.bodies['/documents']!.where((b) => b.isNotEmpty).single;
    expect(saved['projectId'], 'p2');
    expect(saved['clientId'], isNull);
    expect(adapter.bodies['/documents/uploads']!.single['projectId'], 'p2');
    expect(find.text('Brief.pdf'), findsOneWidget);
  });

  testWidgets('upload from Files: three steps, the file goes to storage without the login token', (t) async {
    final adapter = await openDocuments(t);
    await show(t, 'BrightLabs');
    deviceFiles.files = [file('Brief.pdf', 'the brief')];
    await upload(t, 'Files');

    final ticket = adapter.bodies['/documents/uploads']!.single;
    expect(ticket['name'], 'Brief.pdf');
    expect(ticket['size'], 9);
    expect(ticket['clientId'], clientId);
    final put = adapter.filePutHeaders.single;
    expect(put['content-type'], 'application/pdf', reason: 'exactly the type the link was signed for');
    expect(put.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')), reason: 'storage must never see the token');
    expect(adapter.requests, contains('PUT http://test/api/files/put-1'), reason: 'the relative link, on the API address');
    expect(utf8.decode(adapter.stored['u/key-1']!), 'the brief');
    expect(adapter.bodies['/documents']!.where((b) => b.isNotEmpty).single, {'key': 'u/key-1', 'name': 'Brief.pdf', 'clientId': clientId, 'projectId': null});
    expect(find.text('File uploaded.'), findsOneWidget);
    expect(find.text('Brief.pdf'), findsOneWidget);
  });

  testWidgets('several files: each one succeeds or says why not', (t) async {
    final adapter = await openDocuments(t);
    deviceFiles.files = [
      file('Notes.txt'),
      file('setup.exe'),
      bytesFile('Huge.pdf', Uint8List(10 * 1024 * 1024 + 1)),
    ];
    await upload(t, 'Files');
    expect(find.text('File uploaded.'), findsOneWidget);
    expect(find.textContaining('setup.exe: That type of file is not supported.'), findsOneWidget);
    expect(find.textContaining('Huge.pdf: Files can be at most 10 MB.'), findsOneWidget);
    expect(adapter.bodies['/documents/uploads']!.map((b) => b['name']), isNot(contains('Huge.pdf')),
        reason: 'too big is caught before asking the server');
    expect(find.text('Notes.txt'), findsOneWidget);
  });

  testWidgets('if the file never reaches storage, nothing is saved and it says so', (t) async {
    final adapter = await openDocuments(t);
    adapter.failNextFilePut = true;
    deviceFiles.files = [file('Brief.pdf')];
    await upload(t, 'Files');
    expect(find.textContaining('Brief.pdf: The transfer failed. Please try again.'), findsOneWidget);
    expect(adapter.requests, isNot(contains('POST /documents')));
    expect(find.text('File uploaded.'), findsNothing);
  });

  testWidgets('upload from the photo library', (t) async {
    final adapter = await openDocuments(t);
    deviceFiles.photos = [file('IMG_0042.jpg')];
    await upload(t, 'Photo library');
    expect(adapter.filePutHeaders.single['content-type'], 'image/jpeg');
    expect(find.text('IMG_0042.jpg'), findsOneWidget);
  });

  testWidgets('a PDF opens in the viewer; a spreadsheet goes to the share sheet; the menu does both', (t) async {
    final adapter = await openDocuments(t);
    await t.tap(find.text('Contract.pdf'));
    await t.pumpAndSettle();
    expect(adapter.linkRequests, [true], reason: 'asked for a viewable link');
    expect(deviceFiles.viewed.single, Uri.parse('http://test/api/files/get-doc-1'));

    await t.tap(find.text('Budget.xlsx'));
    await t.pumpAndSettle();
    expect(adapter.linkRequests.last, isFalse, reason: 'a download link: spreadsheets are never shown inline');
    expect(deviceFiles.shared.single.$2, 'Budget.xlsx');
    expect(utf8.decode(deviceFiles.shared.single.$1), 'bytes of Budget.xlsx');

    await t.tap(find.byTooltip('Options for Contract.pdf'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save or send'));
    await t.pumpAndSettle();
    expect(deviceFiles.shared.last.$2, 'Contract.pdf');

    await t.tap(find.byTooltip('Options for Budget.xlsx'));
    await t.pumpAndSettle();
    expect(find.text('Open'), findsNothing, reason: 'only safe types can be viewed');
  });

  testWidgets('delete asks first, then removes the file', (t) async {
    final adapter = await openDocuments(t);
    await t.tap(find.byTooltip('Options for Budget.xlsx'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(find.text('"Budget.xlsx" will be deleted. This cannot be undone.'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(adapter.documents, hasLength(2));

    await t.tap(find.byTooltip('Options for Budget.xlsx'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete').last);
    await t.pumpAndSettle();
    expect(adapter.documents.map((d) => d['id']), ['doc-1']);
    expect(find.text('Budget.xlsx'), findsNothing);
    expect(find.text('File deleted.'), findsOneWidget);
  });

  testWidgets("a project's and a client's pages show their documents", (t) async {
    final (_, adapter) = await pumpRealApp(t, signedIn: true);
    await t.tap(find.text('Projects').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Brand site'));
    await t.pumpAndSettle();
    await reveal(t, find.text('Contract.pdf'));
    expect(find.text('240 KB · 2 Oct 2026'), findsOneWidget, reason: 'no owner on its own page');
    expect(find.text('Budget.xlsx'), findsNothing);
    deviceFiles.files = [file('Sitemap.pdf')];
    await upload(t, 'Files');
    expect(adapter.bodies['/documents']!.where((b) => b.isNotEmpty).single['projectId'], projectId);

    await t.tap(find.byTooltip('Back'));
    await t.pumpAndSettle();
    await t.tap(find.text('Clients').last);
    await t.pumpAndSettle();
    await t.tap(find.text('BrightLabs'));
    await t.pumpAndSettle();
    await reveal(t, find.text('Contract.pdf'));
    expect(find.text('240 KB · 2 Oct 2026 · BrightLabs / Brand site'), findsOneWidget);
    expect(find.text('Sitemap.pdf'), findsOneWidget, reason: 'a project file is filed under its client too');
  });

  test('links: storage URLs stay as they are, local ones go on the API address', () {
    final api = ApiClient(baseUrl: 'http://192.168.1.5:4000', tokens: TokenStorage());
    expect(api.resolve('/api/files/abc').toString(), 'http://192.168.1.5:4000/api/files/abc');
    const r2 = 'https://acct.r2.cloudflarestorage.com/bucket/u/key?X-Amz-Signature=x';
    expect(api.resolve(r2).toString(), r2);
  });

  test('sizes and badges', () {
    expect(formatBytes(900), '900 B');
    expect(formatBytes(245760), '240 KB');
    expect(formatBytes(3 * 1024 * 1024 + 300000), '3.3 MB');
    Document doc(String name) => Document.fromJson({'id': 'x', 'name': name, 'mimeType': '', 'size': 0});
    expect(doc('a.docx').extension, 'DOCX');
    expect(doc('archive.backup').extension, 'BACK');
    expect(doc('README').extension, 'FILE');
  });

  testWidgets('fits a small phone at 130% text (an overflow fails the test)', (t) async {
    await openDocuments(t);
    t.view.physicalSize = smallPhone * 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    await reveal(t, find.text('Budget.xlsx'));
    await show(t, 'Mobile app · BrightLabs');
    await reveal(t, find.text('No documents here yet.'));
  });
}
