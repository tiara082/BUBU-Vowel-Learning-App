import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class CameraCapturePage extends StatefulWidget {
  const CameraCapturePage({super.key});

  @override
  State<CameraCapturePage> createState() => _CameraCapturePageState();
}

class _CameraCapturePageState extends State<CameraCapturePage> {
  static int _viewCounter = 0;

  late final String _viewType;
  late final web.HTMLVideoElement _video;
  web.MediaStream? _stream;
  List<web.MediaDeviceInfo> _cameras = [];
  int _selectedIdx = 0;
  bool _isInitializing = true;
  bool _isTakingPhoto = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _viewType = 'bubu-web-camera-${_viewCounter++}';
    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'contain';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _video,
    );

    _initCamera();
  }

  bool _isVirtualCamera(String label) {
    final lower = label.toLowerCase();
    return lower.contains('virtual') ||
        lower.contains('eshare') ||
        lower.contains('obs') ||
        lower.contains('droidcam');
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializing = true;
      _error = null;
    });

    try {
      final devices =
          await web.window.navigator.mediaDevices.enumerateDevices().toDart;
      final videoInputs = devices.toDart
          .where((d) => d.kind == 'videoinput')
          .toList(growable: false);

      if (videoInputs.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _error = 'Kamera tidak ditemukan di perangkat ini.';
        });
        return;
      }

      // Prioritaskan kamera fisik (bukan EShare/Virtual Camera)
      final realCams =
          videoInputs.where((d) => !_isVirtualCamera(d.label)).toList();
      final virtualCams =
          videoInputs.where((d) => _isVirtualCamera(d.label)).toList();
      _cameras = [...realCams, ...virtualCams];

      Object? lastError;
      for (var i = 0; i < _cameras.length; i++) {
        _selectedIdx = i;
        final err = await _tryOpenDevice(_cameras[i].deviceId);
        if (err == null) return;
        lastError = err;
      }

      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _error = 'Semua kamera gagal diakses: $lastError\n\n'
            'Pastikan izin kamera di browser diizinkan dan tidak dipakai aplikasi lain.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _error = 'Gagal mengakses kamera browser: $e';
      });
    }
  }

  void _stopStream() {
    final stream = _stream;
    if (stream != null) {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
      _stream = null;
    }
    _video.srcObject = null;
  }

  Future<Object?> _tryOpenDevice(String deviceId) async {
    _stopStream();
    try {
      final videoConstraint = deviceId.isNotEmpty
          ? <String, Object>{
              'deviceId': <String, Object>{'exact': deviceId},
            }.jsify()
          : true.toJS;

      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(video: videoConstraint!))
          .toDart;

      _stream = stream;
      _video.srcObject = stream;
      await _video.play().toDart;

      if (!mounted) return null;
      setState(() {
        _isInitializing = false;
        _error = null;
      });
      return null;
    } catch (e) {
      _stopStream();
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
    final err = await _tryOpenDevice(_cameras[_selectedIdx].deviceId);
    if (err != null && mounted) {
      setState(() {
        _isInitializing = false;
        _error = 'Gagal beralih kamera: $err';
      });
    }
  }

  Future<void> _capture() async {
    if (_isInitializing || _isTakingPhoto || _stream == null) return;
    setState(() => _isTakingPhoto = true);

    try {
      final vw = _video.videoWidth > 0 ? _video.videoWidth : 640;
      final vh = _video.videoHeight > 0 ? _video.videoHeight : 480;

      // Crop ke kotak panduan di tengah (65% dari sisi terpendek) agar latar ruangan tidak ikut
      final side = ((vw < vh ? vw : vh) * 0.65).round();
      final sx = ((vw - side) / 2).round();
      final sy = ((vh - side) / 2).round();

      final canvas = web.HTMLCanvasElement()
        ..width = side
        ..height = side;
      final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
      ctx.drawImage(
        _video,
        sx.toDouble(),
        sy.toDouble(),
        side.toDouble(),
        side.toDouble(),
        0,
        0,
        side.toDouble(),
        side.toDouble(),
      );

      final dataUrl = canvas.toDataURL('image/png');
      final base64Part = dataUrl.split(',').last;
      final bytes = Uint8List.fromList(base64Decode(base64Part));

      _stopStream();
      if (!mounted) return;
      Navigator.of(context).pop<Uint8List>(bytes);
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
    _stopStream();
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
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              HtmlElementView(viewType: _viewType),
                              const _CameraGuideOverlay(),
                            ],
                          ),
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

class _CameraGuideOverlay extends StatelessWidget {
  const _CameraGuideOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minSide = constraints.maxWidth < constraints.maxHeight
              ? constraints.maxWidth
              : constraints.maxHeight;
          final boxSize = minSide * 0.65;
          return Stack(
            children: [
              Center(
                child: Container(
                  width: boxSize,
                  height: boxSize,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFFFCA28),
                      width: 3,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.65),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'Posisikan 1 huruf vokal di dalam kotak',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
