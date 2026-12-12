
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/greenhouse_controller_provider.dart';
import '../../data/services/groq_service.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController =
      TextEditingController();

  final ScrollController _scrollController =
      ScrollController();

  final GroqService _groqService = GroqService();

  final List<Map<String, String>> _messages = [
    {
      'role': 'assistant',
      'message':
          'Bonjour ! 🌱\n\n'
          'Je suis Serre IA, ton assistant intelligent.\n\n'
          'Je peux analyser les conditions de ta serre, '
          'répondre à tes questions et te proposer des conseils '
          'pour prendre soin de tes plantes.\n\n'
          'Comment puis-je t’aider aujourd’hui ?',
    },
  ];

  bool _isLoading = false;

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Récupérer les mesures MQTT sans les afficher dans l'interface.
  String _getGreenhouseContext() {
    final state = ref.read(greenhouseControllerProvider);
    final sensor = state.sensor;

    if (sensor == null) {
      return '''
Aucune donnée de capteur disponible actuellement.
Ne fabrique aucune mesure.
Informe l'utilisateur si sa question nécessite ces données.
''';
    }

    return '''
Données actuelles de la serre :

Température : ${sensor.temperature.toStringAsFixed(1)} °C
Humidité de l'air : ${sensor.humidity.toStringAsFixed(1)} %
Humidité du sol : ${sensor.soilMoisture.toStringAsFixed(1)} %
Pompe : ${sensor.pumpOn ? 'Activée' : 'Désactivée'}
Ventilateur : ${sensor.fanOn ? 'Activé' : 'Désactivé'}

Connexion MQTT : ${state.isConnected ? 'Connectée' : 'Déconnectée'}
Données anciennes : ${state.isStale ? 'Oui' : 'Non'}

Utilise ces données pour analyser la serre.
Ne fabrique aucune valeur.
Si les données sont anciennes, précise-le.
''';
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();

    if (message.isEmpty || _isLoading) return;

    setState(() {
      _messages.add({
        'role': 'user',
        'message': message,
      });
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      final context = _getGreenhouseContext();

      final answer = await _groqService.sendMessage(
        message,
        greenhouseContext: context,
      );

      if (!mounted) return;

      setState(() {
        _messages.add({
          'role': 'assistant',
          'message': answer,
        });
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _messages.add({
          'role': 'assistant',
          'message':
              'Une erreur est survenue. Vérifie ta connexion Internet et réessaie.',
        });
        _isLoading = false;
      });

      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // Affichage des messages avec espacement et mise en forme.
  Widget _buildMessage(Map<String, String> message) {
    final isUser = message['role'] == 'user';

    return Padding(
      padding: EdgeInsets.only(
        top: 8,
        bottom: 8,
        left: isUser ? 55 : 0,
        right: isUser ? 0 : 35,
      ),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              height: 34,
              width: 34,
              decoration: const BoxDecoration(
                color: Color(0xFFE8F5EC),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.eco_outlined,
                color: Color(0xFF287A48),
                size: 19,
              ),
            ),
            const SizedBox(width: 9),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFFE4F2E8)
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 5),
                  bottomRight: Radius.circular(isUser ? 5 : 18),
                ),
                border: isUser
                    ? null
                    : Border.all(color: const Color(0xFFE9EDE9)),
              ),
              child: SelectableText(
                message['message'] ?? '',
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.65,
                  letterSpacing: 0.1,
                  color: const Color(0xFF26332B),
                  fontWeight:
                      isUser ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestion(String text) {
    return GestureDetector(
      onTap: _isLoading
          ? null
          : () {
              _messageController.text = text;
              _sendMessage();
            },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFDCE9DF)),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF287A48),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF8),
      
      body: SafeArea(
        child: Column(
          children: [
            // Suggestions au début de la conversation.
            if (_messages.length == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _buildSuggestion('Analyse ma serre'),
                      _buildSuggestion('Humidité du sol ?'),
                      _buildSuggestion('Conseils pour mes plantes'),
                      _buildSuggestion('Température idéale ?'),
                    ],
                  ),
                ),
              ),

            // Conversation uniquement : aucune carte de capteurs.
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  return _buildMessage(_messages[index]);
                },
              ),
            ),

            if (_isLoading)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    const SizedBox(
                      height: 17,
                      width: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF287A48),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Serre IA prépare une réponse...',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

            // Zone de saisie.
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(
                    color: Color(0xFFEDF0ED),
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: !_isLoading,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Écris ton message...',
                        hintStyle: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF5F7F5),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: const BorderSide(
                            color: Color(0xFF8BC49B),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  SizedBox(
                    height: 47,
                    width: 47,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _sendMessage,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF287A48),
                        foregroundColor: Colors.white,
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        elevation: 0,
                      ),
                      child: const Icon(
                        Icons.arrow_upward_rounded,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
