import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';

import 'data/vowel_content.dart';
import 'pages/camera_capture_page.dart';
import 'services/vowel_classifier.dart';

void main() {
  runApp(const BubuApp());
}

class BubuApp extends StatelessWidget {
  const BubuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BUBU - Belajar Huruf Vokal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF7043)),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _scaleAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );
    _controller.forward();

    _navTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const BubuHomePage(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    });
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8E1), Color(0xFFFFE0B2)],
          ),
        ),
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: _scaleAnim,
                  child: Container(
                    width: 164,
                    height: 164,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(38),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF9800).withOpacity(0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(38),
                      child: Image.asset(
                        'assets/images/bubu_logo.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'BUBU',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE65100),
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Belajar Huruf Vokal Anak',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF8D6E63),
                  ),
                ),
                const SizedBox(height: 36),
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Color(0xFFFF7043),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BubuHomePage extends StatefulWidget {
  const BubuHomePage({super.key});

  @override
  State<BubuHomePage> createState() => _BubuHomePageState();
}

class _BubuHomePageState extends State<BubuHomePage> {
  final ImagePicker _picker = ImagePicker();
  final VowelClassifier _classifier = VowelClassifier();
  final FlutterTts _tts = FlutterTts();
  final Random _random = Random();

  Uint8List? _selectedImageBytes;
  PredictionResult? _prediction;
  VowelExample? _currentExample;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initApp();
  }

  bool _voiceConfigured = false;

  Future<void> _initApp() async {
    _tts.setErrorHandler((msg) {
      // Abaikan error sementara SpeechSynthesis Web dan reset voice ke default id-ID
      _voiceConfigured = false;
    });
    await _configureIndonesianVoice();
    await _classifier.checkHealth();
  }

  Future<void> _configureIndonesianVoice() async {
    await _tts.setLanguage('id-ID');
    await _tts.setSpeechRate(kIsWeb ? 0.92 : 0.48);
    await _tts.setPitch(1.05);

    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        Map<String, String>? chosen;
        for (final v in voices) {
          if (v is Map) {
            final locale = (v['locale'] ?? '').toString().toLowerCase();
            final name = (v['name'] ?? '').toString();
            if (locale.startsWith('id') ||
                name.toLowerCase().contains('indonesia')) {
              chosen = {
                'name': name,
                'locale': (v['locale'] ?? 'id-ID').toString(),
              };
              // Utamakan voice lokal Microsoft / offline agar tidak gagal saat jaringan lambat
              if (name.toLowerCase().contains('microsoft') ||
                  name.toLowerCase().contains('natural')) {
                break;
              }
            }
          }
        }
        if (chosen != null) {
          await _tts.setVoice(chosen);
          _voiceConfigured = true;
        }
      }
    } catch (_) {}
  }

  Future<void> _showServerUrlDialog() async {
    final controller = TextEditingController(text: _classifier.baseUrl);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pengaturan Server'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'http://localhost:8000',
            helperText: 'Web: localhost:8000 | Emulator: 10.0.2.2:8000',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      _classifier.baseUrl = updated;
      final ok = await _classifier.checkHealth();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Berhasil terhubung ke server.'
              : 'Tidak dapat terhubung ke server.'),
        ),
      );
    }
  }

  Future<void> _openCamera() async {
    final bytes = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => const CameraCapturePage()),
    );
    if (bytes == null) return;
    await _classifyBytes(bytes, 'camera.png');
  }

  Future<void> _pickFromGallery() async {
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal membuka galeri: $e';
      });
      return;
    }
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    await _classifyBytes(bytes, picked.name);
  }

  VowelExample _pickRandomExample(VowelInfo info, {VowelExample? exclude}) {
    final pool = info.examples.length > 1 && exclude != null
        ? info.examples.where((e) => e.word != exclude.word).toList()
        : info.examples;
    return pool[_random.nextInt(pool.length)];
  }

  Future<void> _classifyBytes(Uint8List bytes, String filename) async {
    setState(() {
      _selectedImageBytes = bytes;
      _isProcessing = true;
      _prediction = null;
      _currentExample = null;
      _errorMessage = null;
    });

    try {
      final result = await _classifier.predict(bytes, filename: filename);
      if (!mounted) return;
      if (!result.found) {
        setState(() {
          _prediction = null;
          _currentExample = null;
          _isProcessing = false;
          _errorMessage =
              result.message ?? 'Objek huruf tidak terdeteksi. Coba lagi ya!';
        });
        return;
      }
      final info = kVowelContent[result.label];
      final example = info != null ? _pickRandomExample(info) : null;
      setState(() {
        _prediction = result;
        _currentExample = example;
        _isProcessing = false;
      });
      await _speakVowel(result.label, example: example);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage =
            'Belum bisa mengenali gambar. Pastikan server aktif lalu coba lagi.';
      });
    }
  }

  Future<void> _nextExample(VowelInfo info) async {
    final next = _pickRandomExample(info, exclude: _currentExample);
    setState(() {
      _currentExample = next;
    });
    await _speakVowel(info.letter, example: next);
  }

  Future<void> _speakVowel(String letter, {VowelExample? example}) async {
    final info = kVowelContent[letter];
    if (info == null) return;
    final chosen = example ?? _pickRandomExample(info);
    try {
      if (!_voiceConfigured) {
        await _configureIndonesianVoice();
      }
      if (!kIsWeb) {
        await _tts.stop();
      }
      await _tts.speak(info.spokenText(chosen));
    } catch (_) {}
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vowelInfo =
        _prediction != null ? kVowelContent[_prediction!.label] : null;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF9800),
        elevation: 0,
        title: const Text(
          'BUBU • Huruf Vokal',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _showServerUrlDialog,
            icon: const Icon(Icons.settings, color: Colors.white),
            tooltip: 'Pengaturan Server',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ayo Kenali Huruf Vokal!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5D4037),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border:
                          Border.all(color: const Color(0xFFFFCC80), width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.orange.withOpacity(0.10),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _selectedImageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(21),
                            child: Image.memory(
                              _selectedImageBytes!,
                              fit: BoxFit.contain,
                            ),
                          )
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.edit_note_rounded,
                                  size: 68, color: Color(0xFFFF9800)),
                              SizedBox(height: 8),
                              Text(
                                'Foto atau unggah tulisan\nhuruf vokal (A, I, U, E, O)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 16, color: Colors.black54),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _openCamera,
                          icon: const Icon(Icons.camera_alt_rounded, size: 24),
                          label: const Text('Kamera',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF7043),
                            foregroundColor: Colors.white,
                            elevation: 2,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isProcessing ? null : _pickFromGallery,
                          icon:
                              const Icon(Icons.photo_library_rounded, size: 24),
                          label: const Text('Galeri',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF29B6F6),
                            foregroundColor: Colors.white,
                            elevation: 2,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_isProcessing)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 14, color: Colors.red.shade800),
                      ),
                    ),
                  if (vowelInfo != null && _prediction != null)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: vowelInfo.cardColor,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: vowelInfo.cardColor.withOpacity(0.35),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            vowelInfo.displayPair,
                            style: const TextStyle(
                              fontSize: 56,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(_currentExample ?? vowelInfo.examples.first).emoji}  ${(_currentExample ?? vowelInfo.examples.first).word}',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => _speakVowel(
                                  vowelInfo.letter,
                                  example: _currentExample,
                                ),
                                icon: const Icon(Icons.volume_up_rounded),
                                label: const Text('Dengarkan Suara'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: vowelInfo.cardColor,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () => _nextExample(vowelInfo),
                                icon: const Icon(Icons.autorenew_rounded),
                                label: const Text('Kata Lain'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withOpacity(0.22),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: const BorderSide(
                                        color: Colors.white70),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  if (vowelInfo == null && !_isProcessing) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Ketuk huruf untuk mendengar suaranya:',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: kVowelContent.values.map((info) {
                        return InkWell(
                          onTap: () => _speakVowel(info.letter),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: info.cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: info.cardColor.withOpacity(0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                info.letter,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
