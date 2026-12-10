
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/return_code.dart';

import 'storage_service.dart';

class FFmpegService {
  // Memotong video berdasarkan detik awal dan akhir.
  static Future<File> trimVideo({
    required String inputPath,
    required double startSeconds,
    required double endSeconds,
  }) async {
    if (startSeconds < 0) {
      throw Exception('Waktu awal tidak boleh negatif.');
    }

    if (endSeconds <= startSeconds) {
      throw Exception('Waktu akhir harus lebih besar dari waktu awal.');
    }

    final File inputFile = File(inputPath);

    if (!await inputFile.exists()) {
      throw Exception('Video sumber tidak ditemukan.');
    }

    final double duration = endSeconds - startSeconds;

    final String outputPath =
        await StorageService.createExportPath();

    final String command = [
      '-y',
      '-ss',
      startSeconds.toStringAsFixed(3),
      '-i',
      _quote(inputPath),
      '-t',
      duration.toStringAsFixed(3),
      '-map',
      '0:v:0',
      '-map',
      '0:a?',
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-crf',
      '23',
      '-c:a',
      'aac',
      '-b:a',
      '128k',
      '-movflags',
      '+faststart',
      _quote(outputPath),
    ].join(' ');

    final session = await FFmpegKit.execute(command);

    final returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode)) {
      final File outputFile = File(outputPath);

      if (await outputFile.exists() &&
          await outputFile.length() > 0) {
        return outputFile;
      }

      throw Exception('File hasil edit tidak berhasil dibuat.');
    }

    final logs = await session.getLogs();

    final String errorMessage = logs
        .map((log) => log.getMessage())
        .whereType<String>()
        .join('\n');

    throw Exception(
      'Proses FFmpeg gagal.\n$errorMessage',
    );
  }

  // Mengamankan nama/path file saat dimasukkan ke perintah FFmpeg.
  static String _quote(String value) {
    final String escaped = value.replaceAll(
      "'",
      "'\\''",
    );

    return "'$escaped'";
  }
}
