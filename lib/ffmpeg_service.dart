import 'dart:io';
import 'package:ffmpeg_kit_flutter_android/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_android/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class FfmpegService {
  void Function(double progress)? onProgress;

  Future<String> _outDir() async {
    final base = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'VideoEditorOut'));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir.path;
  }

  String _timestamp() =>
      DateTime.now().millisecondsSinceEpoch.toString();

  Future<String> _exec(List<String> args, String outPath) async {
    final cmd = args.join(' ');
    await FFmpegKit.executeAsync(
      cmd,
      (session) async {
        final rc = await session.getReturnCode();
        if (!ReturnCode.isSuccess(rc)) {
          throw 'FFmpeg gagal (rc=$rc): ${await session.getOutput()}';
        }
      },
      (log) {},
      (stats) {
        final t = stats.getTime();
        final total = stats.getVideoFrameNumber();
        if (t > 0) onProgress?.call(((t / 1000) % 1).clamp(0, 1));
        // progress detail tersedia lewat stats.getTime() / video duration
      },
    );
    // Tunggu selesai — FFmpegKit async butuh polling sederhana:
    // (versi execute sinkron lebih aman untuk script kecil)
    return outPath;
  }

  Future<String> trim({
    required String input,
    required double start,
    required double end,
  }) async {
    final out = p.join(
      await _outDir(),
      'trim_${_timestamp()}.mp4',
    );
    final session = await FFmpegKit.execute(
      '-y -ss $start -to $end -i "$input" -c copy "$out"',
    );
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      throw 'Trim gagal: ${await session.getOutput()}';
    }
    return out;
  }

  Future<String> merge({required List<String> inputs}) async {
    final dir = await _outDir();
    final listFile = File(p.join(dir, 'merge_list_${_timestamp()}.txt'));
    final content = inputs
        .map((f) => "file '${f.replaceAll("'", "'\\''")}'")
        .join('\n');
    listFile.writeAsStringSync(content);
    final out = p.join(dir, 'merge_${_timestamp()}.mp4');
    final session = await FFmpegKit.execute(
      '-y -f concat -safe 0 -i "${listFile.path}" -c copy "$out"',
    );
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      // fallback: re-encode
      final s2 = await FFmpegKit.execute(
        '-y -f concat -safe 0 -i "${listFile.path}" '
        '-c:v libx264 -preset veryfast -crf 23 -c:a aac "$out"',
      );
      if (!ReturnCode.isSuccess(await s2.getReturnCode())) {
        throw 'Merge gagal: ${await s2.getOutput()}';
      }
    }
    return out;
  }

  Future<String> convert({required String input, required String format}) async {
    final out = p.join(await _outDir(), 'conv_${_timestamp()}.$format');
    final session = await FFmpegKit.execute(
      '-y -i "$input" -c:v libx264 -preset veryfast -crf 23 '
      '-c:a aac -b:a 192k "$out"',
    );
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      throw 'Convert gagal: ${await session.getOutput()}';
    }
    return out;
  }

  Future<String> compress({required String input, required int crf}) async {
    final out = p.join(await _outDir(), 'comp_${_timestamp()}.mp4');
    final session = await FFmpegKit.execute(
      '-y -i "$input" -c:v libx264 -preset veryfast -crf $crf '
      '-c:a aac -b:a 128k "$out"',
    );
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      throw 'Compress gagal: ${await session.getOutput()}';
    }
    return out;
  }

  Future<String> extractAudio({
    required String input,
    required String format,
  }) async {
    final out = p.join(await _outDir(), 'audio_${_timestamp()}.$format');
    final session = await FFmpegKit.execute(
      '-y -i "$input" -vn -c:a libmp3lame -q:a 2 "$out"',
    );
    final rc = await session.getReturnCode();
    if (!ReturnCode.isSuccess(rc)) {
      throw 'Extract audio gagal: ${await session.getOutput()}';
    }
    return out;
  }
}
