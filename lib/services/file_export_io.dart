import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Writes an exported file into the device's documents directory on mobile/desktop.
Future<String> saveExportedFile({
  required String filename,
  required Uint8List bytes,
  required String mimeType,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final target = File(p.join(dir.path, filename));
  await target.writeAsBytes(bytes, flush: true);
  return target.path;
}
