
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'ffmpeg_service.dart';
import 'storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VideoStudioApp());
}

class VideoStudioApp extends StatelessWidget {
  const VideoStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VIDEO STUDIO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101116),
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueAccent,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const VideoEditorPage(),
    );
  }
}

class VideoEditorPage extends StatefulWidget {
  const VideoEditorPage({super.key});

  @override
  State<VideoEditorPage> createState() => _VideoEditorPageState();
}

class _VideoEditorPageState extends State<VideoEditorPage> {
  File? _videoFile;
  VideoPlayerController? _controller;

  final TextEditingController _startController =
      TextEditingController(text: '0');

  final TextEditingController _endController =
      TextEditingController(text: '0');

  bool _isProcessing = false;

  String _status = 'Silakan pilih video untuk memulai.';

  @override
  void dispose() {
    _controller?.dispose();
    _startController.dispose();
    _endController.dispose();
    super.dispose();
  }

  // Memilih video dari HP.
  Future<void> _pickVideo() async {
    try {
      final File? file =
          await StorageService.pickAndImportVideo();

      if (file == null) return;

      await _loadVideo(file);

      if (!mounted) return;

      setState(() {
        _status = 'Video berhasil dimuat.';
      });
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  // Memuat video ke pemutar.
  Future<void> _loadVideo(File file) async {
    final VideoPlayerController newController =
        VideoPlayerController.file(file);

    try {
      await newController.initialize();
    } catch (error) {
      await newController.dispose();
      rethrow;
    }

    if (!mounted) {
      await newController.dispose();
      return;
    }

    final VideoPlayerController? oldController = _controller;

    setState(() {
      _videoFile = file;
      _controller = newController;

      _startController.text = '0';

      _endController.text =
          (newController.value.duration.inMilliseconds / 1000)
              .toStringAsFixed(2);
    });

    await oldController?.dispose();
  }

  // Play atau Pause.
  Future<void> _togglePlayback() async {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }

    if (mounted) {
      setState(() {});
    }
  }

  // Memotong video menggunakan FFmpeg.
  Future<void> _trimVideo() async {
    if (_videoFile == null || _controller == null) {
      _showMessage('Pilih video terlebih dahulu.');
      return;
    }

    final double? start =
        double.tryParse(_startController.text);

    final double? end =
        double.tryParse(_endController.text);

    final double totalDuration =
        _controller!.value.duration.inMilliseconds / 1000;

    if (start == null || end == null) {
      _showMessage('Masukkan waktu awal dan akhir dengan benar.');
      return;
    }

    if (start < 0 || end <= start || end > totalDuration) {
      _showMessage(
        'Periksa waktu. Akhir harus lebih besar dari awal '
        'dan tidak melebihi durasi video.',
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _status = 'Sedang memotong video...';
    });

    try {
      await _controller!.pause();

      final File result = await FFmpegService.trimVideo(
        inputPath: _videoFile!.path,
        startSeconds: start,
        endSeconds: end,
      );

      await _loadVideo(result);

      if (!mounted) return;

      setState(() {
        _status = 'Berhasil! Video hasil edit tersimpan.';
      });

      _showMessage('Video berhasil dipotong.');
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _status = 'Proses gagal.';
      });

      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final int minutes = duration.inMinutes;
    final int seconds = duration.inSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'VIDEO STUDIO',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF191B24),
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [

            // AREA PREVIEW
            Container(
              width: double.infinity,
              height: 230,
              decoration: BoxDecoration(
                color: const Color(0xFF20232D),
                borderRadius: BorderRadius.circular(14),
              ),
              child: controller != null &&
                      controller.value.isInitialized
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: controller.value.aspectRatio,
                          child: VideoPlayer(controller),
                        ),
                      ),
                    )
                  : const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.video_library_outlined,
                            size: 55,
                            color: Colors.white38,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'PREVIEW VIDEO',
                            style: TextStyle(color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
            ),

            const SizedBox(height: 12),

            // INFORMASI DURASI DAN PEMUTAR
            if (controller != null &&
                controller.value.isInitialized) ...[
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, child) {
                  return Column(
                    children: [
                      VideoProgressIndicator(
                        controller,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: Colors.blueAccent,
                          bufferedColor: Colors.white24,
                          backgroundColor: Colors.white10,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(value.position),
                          ),
                          Text(
                            _formatDuration(value.duration),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: _togglePlayback,
                        iconSize: 42,
                        icon: Icon(
                          value.isPlaying
                              ? Icons.pause_circle
                              : Icons.play_circle,
                          color: Colors.blueAccent,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],

            const SizedBox(height: 12),

            // PILIH VIDEO
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _pickVideo,
              icon: const Icon(Icons.video_file),
              label: const Text('PILIH VIDEO DARI HP'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),

            if (_videoFile != null) ...[
              const SizedBox(height: 12),

              Text(
                'File: ${_videoFile!.uri.pathSegments.last}',
                style: const TextStyle(color: Colors.white70),
              ),

              const SizedBox(height: 20),

              const Text(
                'POTONG VIDEO',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _startController,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Waktu awal (detik)',
                  hintText: 'Contoh: 5',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.first_page),
                ),
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _endController,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Waktu akhir (detik)',
                  hintText: 'Contoh: 20',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.last_page),
                ),
              ),

              const SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed:
                    _isProcessing ? null : _trimVideo,
                icon: const Icon(Icons.content_cut),
                label: Text(
                  _isProcessing
                      ? 'SEDANG MEMPROSES...'
                      : 'POTONG VIDEO',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                ),
              ),

              if (_isProcessing) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
            ],

            const SizedBox(height: 20),

            // STATUS APLIKASI
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF20232D),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _status,
                style: const TextStyle(color: Colors.white70),
              ),
            ),

            const SizedBox(height: 20),

            const Center(
              child: Text(
                'VIDEO STUDIO • LOCAL VIDEO EDITOR',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
