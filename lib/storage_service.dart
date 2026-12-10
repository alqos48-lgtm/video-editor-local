
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

class StorageService {
  // Memilih dan menyimpan video ke folder aplikasi.
  static Future<File?> pickAndImportVideo() async {
    final PlatformFile? selectedFile = await FilePicker.pickFile(
      type: FileType.video,
    );

    if (selectedFile == null) {
      return null;
    }

    final String? sourcePath = selectedFile.path;

    if (sourcePath == null) {
      throw Exception(
        'Lokasi video tidak dapat dibaca. '
        'Pilih video yang tersimpan di perangkat.',
      );
    }

    final File sourceFile = File(sourcePath);

    if (!await sourceFile.exists()) {
      throw Exception('File video tidak ditemukan.');
    }

    final Directory appDirectory =
        await getApplicationDocumentsDirectory();

    final Directory importDirectory = Directory(
      '${appDirectory.path}/VIDEO_STUDIO/imports',
    );

    if (!await importDirectory.exists()) {
      await importDirectory.create(recursive: true);
    }

    final String extension = _getExtension(selectedFile.name);

    final String newName =
        'video_${DateTime.now().millisecondsSinceEpoch}$extension';

    final String destinationPath =
        '${importDirectory.path}/$newName';

    final File copiedFile = await sourceFile.copy(destinationPath);

    return copiedFile;
  }

  // Membuat lokasi penyimpanan hasil edit.
  static Future<String> createExportPath() async {
    final Directory appDirectory =
        await getApplicationDocumentsDirectory();

    final Directory exportDirectory = Directory(
      '${appDirectory.path}/VIDEO_STUDIO/exports',
    );

    if (!await exportDirectory.exists()) {
      await exportDirectory.create(recursive: true);
    }

    final String fileName =
        'hasil_edit_${DateTime.now().millisecondsSinceEpoch}.mp4';

    return '${exportDirectory.path}/$fileName';
  }

  static String _getExtension(String fileName) {
    final int dotIndex = fileName.lastIndexOf('.');

    if (dotIndex == -1) {
      return '.mp4';
    }

    return fileName.substring(dotIndex).toLowerCase();
  }
}
