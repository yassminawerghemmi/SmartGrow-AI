
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/providers/greenhouse_controller_provider.dart';
import '../../data/services/groq_service.dart';
import '../../data/services/groq_transcription_service.dart';

class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final FlutterTts _tts = FlutterTts();

  final GroqService _groqService = GroqService();
  final GroqTranscriptionService _transcriptionService =
      GroqTranscriptionService();

  // Deux langues uniquement :
  // fr = Français
  // tn = Arabe tunisien
  String _selectedLanguage = 'fr';

  bool _isRecording = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;

  String _recognizedText = '';
  String _answer = '';
  String _status = 'Choisis ta langue et appuie sur le microphone';

  @override
  void initState() {
    super.initState();
    _initializeTts();
  }

  Future<void> _initializeTts() async {
    await _tts.setSpeechRate(0.42);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setStartHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = true);
      }
    });

    _tts.setCompletionHandler(() {
      if (mounted) {
        setState(() => _isSpeaking = false);
      }
    });

    _tts.setErrorHandler((message) {
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _status = 'Erreur de lecture vocale : $message';
        });
      }
    });
  }

  Future<void> _changeLanguage(String? value) async {
    if (value == null || _isRecording || _isProcessing) return;

    await _tts.stop();

    setState(() {
      _selectedLanguage = value;
      _recognizedText = '';
      _answer = '';
      _status = value == 'fr'
          ? 'Langue sélectionnée : Français'
          : 'اللغة المختارة: تونسي';
    });
  }

  Future<void> _startRecording() async {
    try {
      if (_isProcessing) return;

      final hasPermission = await _recorder.hasPermission();

      if (!hasPermission) {
        setState(() {
          _status = 'Autorise le microphone dans les paramètres Android.';
        });
        return;
      }

      await _tts.stop();

      final directory = await getTemporaryDirectory();

      final audioPath =
          '${directory.path}/serre_ia_${DateTime.now().millisecondsSinceEpoch}.wav';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: audioPath,
      );

      if (!mounted) return;

      setState(() {
        _isRecording = true;
        _isSpeaking = false;
        _recognizedText = '';
        _answer = '';
        _status = _selectedLanguage == 'fr'
            ? 'Je t’écoute en français...'
            : 'نسمع فيك بالتونسي...';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _status = 'Erreur microphone : $e';
      });
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;

    try {
      final audioPath = await _recorder.stop();

      if (!mounted) return;

      setState(() {
        _isRecording = false;
        _isProcessing = true;
        _status = 'Transcription de ta voix...';
      });

      if (audioPath == null || !await File(audioPath).exists()) {
        throw Exception('Fichier audio introuvable.');
      }

      // Français = fr
      // Arabe tunisien = ar pour Whisper
      final whisperLanguage =
          _selectedLanguage == 'fr' ? 'fr' : 'ar';

      // 1. Reconnaissance vocale
      final transcription =
          await _transcriptionService.transcribeAudio(
        audioPath,
        language: whisperLanguage,
      );

      if (!mounted) return;

      setState(() {
        _recognizedText = transcription;
        _status = _selectedLanguage == 'fr'
            ? 'Préparation de la réponse...'
            : 'نحضّر في الإجابة...';
      });

      // 2. Contexte de la serre
      final greenhouseContext = _getGreenhouseContext();

      // 3. Consigne de langue pour Groq
      final languageInstruction = _selectedLanguage == 'fr'
          ? '''
Réponds exclusivement en français.
N'utilise pas l'arabe ni l'anglais.
'''
          : '''
Réponds exclusivement en arabe tunisien parlé (Derja tunisienne).
Utilise des expressions naturelles de Tunisie.
Évite l'arabe littéraire et l'arabe standard.
N'utilise ni le français ni l'anglais, sauf si un terme technique
n'a pas d'équivalent naturel.
Écris en caractères arabes.
''';

      final fullContext = '''
$greenhouseContext

Consigne linguistique obligatoire :
$languageInstruction
''';

      // 4. Réponse de l'assistant IA
      final response = await _groqService.sendMessage(
        transcription,
        greenhouseContext: fullContext,
      );

      if (!mounted) return;

      setState(() {
        _answer = response;
        _status = _selectedLanguage == 'fr'
            ? 'Réponse prête'
            : 'الإجابة حاضرة';
      });

      // 5. Lecture de la réponse
      await _speak(response);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _status = 'Erreur : ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  String _getGreenhouseContext() {
    final state = ref.read(greenhouseControllerProvider);
    final sensor = state.sensor;

    if (sensor == null) {
      return '''
Tu es l'assistant vocal de Serre IA.
Aucune mesure de capteur n'est disponible actuellement.
Connexion MQTT : ${state.connectionState}
Ne devine jamais les valeurs des capteurs.
Ne prétends jamais avoir commandé un équipement.
''';
    }

    return '''
Tu es l'assistant intelligent de Serre IA.

Données actuelles :
Température : ${sensor.temperature} °C
Humidité de l'air : ${sensor.humidity} %
Humidité du sol : ${sensor.soilMoisture} %
Pompe : ${sensor.pumpOn ? 'Activée' : 'Arrêtée'}
Ventilateur : ${sensor.fanOn ? 'Activé' : 'Arrêté'}
Connexion MQTT : ${state.connectionState}
Données anciennes : ${state.isStale}

Réponds clairement aux questions sur la serre.
N'invente jamais de mesures.
Ne prétends jamais avoir activé un équipement si aucune
commande n'a réellement été envoyée et confirmée.
''';
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.stop();

      if (_selectedLanguage == 'fr') {
        await _tts.setLanguage('fr-FR');
      } else {
        // Android utilise une voix arabe disponible.
        // La voix peut être standard et non spécifiquement tunisienne.
        await _tts.setLanguage('ar-SA');
      }

      await _tts.setSpeechRate(0.42);
      await _tts.setVolume(1.0);
      await _tts.speak(text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Réponse affichée, lecture vocale indisponible.';
        });
      }
    }
  }

  Future<void> _stopSpeaking() async {
    await _tts.stop();

    if (mounted) {
      setState(() {
        _isSpeaking = false;
        _status = 'Lecture arrêtée';
      });
    }
  }

  @override
  void dispose() {
    _recorder.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
     body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 15),

              const Icon(
                Icons.mic_none_rounded,
                size: 65,
                color: Color(0xFF2D6A4F),
              ),

              const SizedBox(height: 15),

              const Text(
                'Parle avec ta serre',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B4332),
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Français ou arabe tunisien',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),

              const SizedBox(height: 30),

              const Text(
                'Choisir la langue',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 10),

              DropdownButtonFormField<String>(
                value: _selectedLanguage,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(
                    Icons.language,
                    color: Color(0xFF2D6A4F),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'fr',
                    child: Text('🇫🇷 Français'),
                  ),
                  DropdownMenuItem(
                    value: 'tn',
                    child: Text('🇹🇳 Arabe tunisien (Derja)'),
                  ),
                ],
                onChanged: (_isRecording || _isProcessing)
                    ? null
                    : _changeLanguage,
              ),

              const SizedBox(height: 35),

              Center(
                child: GestureDetector(
                  onTap: _isProcessing
                      ? null
                      : (_isRecording
                          ? _stopRecording
                          : _startRecording),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 125,
                    height: 125,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isRecording
                          ? Colors.red
                          : const Color(0xFF2D6A4F),
                      boxShadow: [
                        BoxShadow(
                          color: (_isRecording
                                  ? Colors.red
                                  : const Color(0xFF2D6A4F))
                              .withValues(alpha: 0.25),
                          blurRadius: 25,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isRecording ? Icons.stop : Icons.mic,
                      size: 55,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Text(
                _status,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                ),
              ),

              if (_isProcessing) ...[
                const SizedBox(height: 20),
                const Center(
                  child: CircularProgressIndicator(),
                ),
              ],

              const SizedBox(height: 30),

              if (_recognizedText.isNotEmpty)
                _buildMessageCard(
                  title: 'Texte reconnu',
                  text: _recognizedText,
                  icon: Icons.record_voice_over,
                ),

              if (_answer.isNotEmpty)
                _buildMessageCard(
                  title: 'Réponse de Serre IA',
                  text: _answer,
                  icon: Icons.smart_toy,
                ),

              if (_isSpeaking)
                OutlinedButton.icon(
                  onPressed: _stopSpeaking,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Arrêter la lecture'),
                ),

              const SizedBox(height: 20),

              const Text(
                'Exemples de questions',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 10),

              if (_selectedLanguage == 'fr') ...[
                _example('Quelle est la température de ma serre ?'),
                _example('Est-ce que le sol a besoin d’eau ?'),
              ] else ...[
                _example('شنية درجة الحرارة في السرة؟'),
                _example('التربة تستحق الماء وإلا لا؟'),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageCard({
    required String title,
    required String text,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EDE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF2D6A4F)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B4332),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            text,
            textDirection: _selectedLanguage == 'tn'
                ? TextDirection.rtl
                : TextDirection.ltr,
            style: const TextStyle(
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _example(String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        textDirection: _selectedLanguage == 'tn'
            ? TextDirection.rtl
            : TextDirection.ltr,
      ),
    );
  }
}
