import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'document_api.dart';

/// What the app provides. On-device tests swap it before starting the app, because a test
/// can't tap through the system's photo picker, Files app or share sheet.
DeviceFiles appDeviceFiles = const DeviceFiles();

/// The phone's side of documents: choosing files, viewing one, and the share sheet.
/// Provided in main.dart, so tests can swap in a fake (these all open system screens).
class DeviceFiles {
  const DeviceFiles();

  /// Photos from the library. iPhone photos (HEIC) come back as JPEG, which the API accepts.
  Future<List<XFile>> pickPhotos() => ImagePicker().pickMultiImage();

  /// Files from the Files app (iCloud Drive, Downloads...), limited to the types the API takes.
  Future<List<XFile>> pickFiles() => openFiles(acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Documents',
          extensions: allowedExtensions,
          // iOS filters by these type ids rather than by extension.
          uniformTypeIdentifiers: [
            'com.adobe.pdf', 'public.png', 'public.jpeg', 'com.compuserve.gif', 'org.webmproject.webp',
            'public.plain-text', 'public.comma-separated-values-text', 'com.microsoft.word.doc',
            'org.openxmlformats.wordprocessingml.document', 'com.microsoft.excel.xls',
            'org.openxmlformats.spreadsheetml.sheet', 'com.microsoft.powerpoint.ppt',
            'org.openxmlformats.presentationml.presentation', 'org.oasis-open.opendocument.text',
            'org.oasis-open.opendocument.spreadsheet', 'public.zip-archive',
          ],
        ),
      ]);

  /// Shows a PDF, image or text file in a browser view inside the app.
  Future<bool> view(Uri url) => launchUrl(url, mode: LaunchMode.inAppBrowserView);

  /// The share sheet with the file attached: Save to Files, Mail, WhatsApp...
  Future<void> share(BuildContext context, List<int> bytes, Document doc) async {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes is Uint8List ? bytes : Uint8List.fromList(bytes), mimeType: doc.mimeType)],
      fileNameOverrides: [doc.name],
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }
}
