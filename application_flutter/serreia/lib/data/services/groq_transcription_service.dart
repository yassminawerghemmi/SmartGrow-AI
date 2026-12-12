
import 'dart:convert';

import 'package:http/http.dart' as http;

class GroqTranscriptionService {
  // Mets ici la même clé Groq que dans groq_service.dart.
  // Ne partage jamais cette clé dans une conversation.
  static const String _apiKey = '';


  static const String _endpoint =
      'https://api.groq.com/openai/v1/audio/transcriptions';

  Future<String> transcribeAudio(
    String audioPath, {
    required String language,
  }) async {
    if (_apiKey.isEmpty ||
        _apiKey == 'COLLE_TA_CLE_GROQ_ICI') {
      throw Exception('Clé API Groq manquante.');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(_endpoint),
    );

    request.headers['Authorization'] = 'Bearer $_apiKey';

    request.fields['model'] = 'whisper-large-v3-turbo';
    request.fields['response_format'] = 'json';
    request.fields['temperature'] = '0';

    // Whisper accepte ici les codes de langue :
    // fr = français
    // ar = arabe (pour la Derja tunisienne)
    request.fields['language'] = language;

    request.files.add(
      await http.MultipartFile.fromPath('file', audioPath),
    );

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 90),
    );

    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 200) {
      String message = 'Erreur de transcription';

      try {
        final data = jsonDecode(response.body);
        message = data['error']?['message'] ?? message;
      } catch (_) {
        message = response.body;
      }

      throw Exception(
        'Groq Whisper (${response.statusCode}) : $message',
      );
    }

    final data = jsonDecode(response.body);
    final transcription = (data['text'] ?? '').toString().trim();

    if (transcription.isEmpty) {
      throw Exception('Aucune parole reconnue. Réessaie.');
    }

    return transcription;
  }
}
