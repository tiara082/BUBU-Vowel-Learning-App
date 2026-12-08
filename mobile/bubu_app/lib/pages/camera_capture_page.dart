import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraCapturePage extends StatefulWidget {
  const CameraCapturePage({super.key});

  @override
  State<CameraCapturePage> createState() => _CameraCapturePageState();
}

class _CameraCapturePageState extends State<CameraCapturePage> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedIdx = 0;
  bool _isInitializing = true;
  bool _isTakingPhoto = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializing = true;
      _error = null;
    });

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _error = 'Kamera tidak ditemukan di perangkat ini.';
        });
        return;
      }

      // Utamakan kamera belakang jika ada, lalu coba kamera lain jika gagal
      final backIdx = _cameras
          .indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      final order = <int>[
        if (backIdx >= 0) backIdx,
        for (var i = 0; i < _cameras.length; i++)
          if (i != backIdx) i,
      ];

      Object? lastError;
      for (final idx in order) {
        _selectedIdx = idx;
        final err = await _tryStartController(_cameras[idx]);
        if (err == null) return;
        lastError = err;
      }

      if (!mounted) return;
      final errText = lastError.toString();
      setState(() {
        _isInitializing = false;
        _error = errText.contains('cameraNotReadable')
            ? 'Kamera tidak bisa diakses (cameraNotReadable).\n\n'
                'Pastikan:\n'
                '1. Kamera tidak sedang dipakai aplikasi lain (Zoom/Meet/OBS/Camera).\n'
                '2. Izin Kamera aktif di Windows Settings → Privacy & security → Camera.\n'
                '3. Penutup/tombol kamera laptop dalam keadaan terbuka.'
            : 'Gagal membuka kamera: $errText';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _error = 'Izin kamera ditolak atau kamera gagal dibuka: $e';
      });
    }
  }

  Future<Object?> _tryStartController(CameraDescription camera) async {
    final prev = _controller;
    final next = CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await prev?.dispose();
    _controller = next;

    try {
      await next.initialize();
      if (!mounted) return null;
      setState(() {
        _isInitializing = false;
        _error = null;
      });
      return null;
    } catch (e) {
      await next.dispose();
      _controller = null;
      return e;
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing) return;
    setState(() {
      _isInitializing = true;
      _error = null;
    });
    _selectedIdx = (_selectedIdx + 1) % _cameras.length;
    final err = await _tryStartController(_cameras[_selectedIdx]);
    if (err != null && mounted) {
      setState(() {
        _isInitializing = false;
        _error = 'Gagal beralih kamera: $err';
      });
    }
  }

  Future<void> _capture() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isTakingPhoto) return;

    setState(() => _isTakingPhoto = true);
    try {
      final file = await ctrl.takePicture();
      if (!mounted) return;
      Navigator.of(context).pop<XFile>(file);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTakingPhoto = false;
        _error = 'Gagal mengambil foto: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Foto Huruf Vokal'),
        actions: [
          if (_cameras.length > 1)
            IconButton(
              onPressed: _switchCamera,
              icon: const Icon(Icons.cameraswitch_rounded),
              tooltip: 'Ganti Kamera',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _isInitializing
                    ? const CircularProgressIndicator(color: Colors.orange)
                    : _error != null
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.videocam_off_rounded,
                                  color: Colors.orange,
                                  size: 56,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 15),
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  onPressed: _initCamera,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('Coba Lagi'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF7043),
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : CameraPreview(_controller!),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20),
              color: Colors.black,
              child: Center(
                child: GestureDetector(
                  onTap: _isInitializing || _error != null ? null : _capture,
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFFF7043),
                        width: 5,
                      ),
                    ),
                    child: _isTakingPhoto
                        ? const Padding(
                            padding: EdgeInsets.all(18),
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : const Icon(
                            Icons.camera_alt_rounded,
                            size: 34,
                            color: Color(0xFFFF7043),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
