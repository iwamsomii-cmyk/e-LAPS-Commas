import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Inamwonyesha mtumiaji dirisha la "Hifadhi kama" na kuandika faili.
/// Inarudisha njia ya faili, au null kama mtumiaji ameghairi.
class FileSaver {
  static Future<String?> save({
    required String fileName,
    required Uint8List bytes,
    required String extension, // mfano 'xlsx'
    String dialogTitle = 'Hifadhi faili',
  }) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: [extension],
      bytes: bytes, // Android/iOS/web: faili linaandikwa na plugin
    );
    if (path == null) return null;

    // Windows/Linux/macOS: plugin inarudisha njia tu, sisi tunaandika faili.
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final out =
          path.toLowerCase().endsWith('.$extension') ? path : '$path.$extension';
      await File(out).writeAsBytes(bytes, flush: true);
      return out;
    }
    return path;
  }
}
