import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'ffmpeg_service.dart';

void main() => runApp(const VideoEditorApp());

class VideoEditorApp extends StatelessWidget {
  const VideoEditorApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video Editor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ffmpeg = FfmpegService();
  List<String> selected = [];
  String mode = 'trim';
  double progress = 0;
  String status = 'Siap';
  String? outputPath;

  // Trim
  final startCtrl = TextEditingController(text: '0');
  final endCtrl = TextEditingController(text: '10');
  // Convert
  String convertFormat = 'mp4';
  // Compress
  String crf = '28';
  // Audio
  String audioFormat = 'mp3';

  @override
  void initState() {
    super.initState();
    _askPermission();
  }

  Future<void> _askPermission() async {
    await [Permission.storage, Permission.videos, Permission.audio].request();
  }

  Future<void> _pickVideos() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: mode == 'merge',
    );
    if (res != null) {
      setState(() {
        selected = res.paths.whereType<String>().toList();
        outputPath = null;
      });
    }
  }

  Future<void> _run() async {
    if (selected.isEmpty) {
      setState(() => status = 'Pilih video dulu');
      return;
    }
    setState(() { progress = 0; status = 'Memproses...'; outputPath = null; });

    final svc = ffmpeg;
    svc.onProgress = (p) {
      setState(() => progress = p);
    };

    try {
      String out;
      switch (mode) {
        case 'trim':
          out = await svc.trim(
            input: selected.first,
            start: double.parse(startCtrl.text),
            end: double.parse(endCtrl.text),
          );
          break;
        case 'merge':
          if (selected.length < 2) {
            throw 'Merge butuh minimal 2 video';
          }
          out = await svc.merge(inputs: selected);
          break;
        case 'convert':
          out = await svc.convert(input: selected.first, format: convertFormat);
          break;
        case 'compress':
          out = await svc.compress(input: selected.first, crf: int.parse(crf));
          break;
        case 'audio':
          out = await svc.extractAudio(
            input: selected.first,
            format: audioFormat,
          );
          break;
        default:
          throw 'Mode tidak dikenal';
      }
      setState(() {
        outputPath = out;
        status = 'Selesai ✅';
        progress = 1;
      });
    } catch (e) {
      setState(() {
        status = 'Error: $e';
      });
    }
  }

  Widget _modeField() {
    switch (mode) {
      case 'trim':
        return Row(children: [
          Expanded(child: TextField(
            controller: startCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Start (detik)'),
          )),
          const SizedBox(width: 8),
          Expanded(child: TextField(
            controller: endCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'End (detik)'),
          )),
        ]);
      case 'convert':
        return DropdownButtonFormField<String>(
          value: convertFormat,
          decoration: const InputDecoration(labelText: 'Format output'),
          items: const [
            DropdownMenuItem(value: 'mp4', child: Text('MP4')),
            DropdownMenuItem(value: 'webm', child: Text('WebM')),
            DropdownMenuItem(value: 'mov', child: Text('MOV')),
            DropdownMenuItem(value: 'mkv', child: Text('MKV')),
          ],
          onChanged: (v) => setState(() => convertFormat = v!),
        );
      case 'compress':
        return DropdownButtonFormField<String>(
          value: crf,
          decoration: const InputDecoration(labelText: 'Kualitas (CRF: makin kecil makin bagus)'),
          items: const [
            DropdownMenuItem(value: '18', child: Text('Tinggi (CRF 18)')),
            DropdownMenuItem(value: '23', child: Text('Sedang (CRF 23)')),
            DropdownMenuItem(value: '28', child: Text('Rendah (CRF 28)')),
            DropdownMenuItem(value: '35', child: Text('Sangat kecil (CRF 35)')),
          ],
          onChanged: (v) => setState(() => crf = v!),
        );
      case 'audio':
        return DropdownButtonFormField<String>(
          value: audioFormat,
          decoration: const InputDecoration(labelText: 'Format audio'),
          items: const [
            DropdownMenuItem(value: 'mp3', child: Text('MP3')),
            DropdownMenuItem(value: 'aac', child: Text('AAC')),
            DropdownMenuItem(value: 'wav', child: Text('WAV')),
          ],
          onChanged: (v) => setState(() => audioFormat = v!),
        );
      default:
        return const Text('Merge: pilih beberapa video');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🎬 Video Editor Lokal')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            DropdownButtonFormField<String>(
              value: mode,
              decoration: const InputDecoration(labelText: 'Mode'),
              items: const [
                DropdownMenuItem(value: 'trim', child: Text('✂️ Trim (potong)')),
                DropdownMenuItem(value: 'merge', child: Text('🔗 Merge (gabung)')),
                DropdownMenuItem(value: 'convert', child: Text('🎞️ Convert')),
                DropdownMenuItem(value: 'compress', child: Text('🗜️ Compress')),
                DropdownMenuItem(value: 'audio', child: Text('🎵 Extract Audio')),
              ],
              onChanged: (v) => setState(() { mode = v!; selected = []; }),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _pickVideos,
              icon: const Icon(Icons.video_file),
              label: Text(
                selected.isEmpty
                    ? 'Pilih Video'
                    : '${selected.length} video dipilih',
              ),
            ),
            if (selected.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  selected.map((s) => p.basename(s)).join('\n'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            const SizedBox(height: 12),
            _modeField(),
            const SizedBox(height: 20),
            LinearProgressIndicator(value: progress == 0 ? null : progress),
            const SizedBox(height: 8),
            Text(status),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _run,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Proses'),
            ),
            if (outputPath != null) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('✅ Hasil tersimpan di:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      SelectableText(outputPath!),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}