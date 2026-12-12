
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/models/mqtt_config.dart';

class SettingsState {
  final MqttConfig mqttConfig;

  final String llmProvider;
  final String modelName;
  final String ollamaUrl;
  final String voiceLanguage;
  final String themeMode;

  final bool demoMode;

  const SettingsState({
    required this.mqttConfig,
    this.llmProvider = 'gemini',
    this.modelName = 'gemini-2.5-flash',
    this.ollamaUrl = 'http://192.168.1.100:11434',
    this.voiceLanguage = 'fr_FR',
    this.themeMode = 'system',
    this.demoMode = false,
  });

  SettingsState copyWith({
    MqttConfig? mqttConfig,
    String? llmProvider,
    String? modelName,
    String? ollamaUrl,
    String? voiceLanguage,
    String? themeMode,
    bool? demoMode,
  }) {
    return SettingsState(
      mqttConfig: mqttConfig ?? this.mqttConfig,
      llmProvider: llmProvider ?? this.llmProvider,
      modelName: modelName ?? this.modelName,
      ollamaUrl: ollamaUrl ?? this.ollamaUrl,
      voiceLanguage: voiceLanguage ?? this.voiceLanguage,
      themeMode: themeMode ?? this.themeMode,
      demoMode: demoMode ?? this.demoMode,
    );
  }
}

class SettingsController extends AsyncNotifier<SettingsState> {
  static const FlutterSecureStorage _secureStorage =
      FlutterSecureStorage();

  @override
  Future<SettingsState> build() async {
    final prefs = await SharedPreferences.getInstance();

    final config = MqttConfig(
      host: prefs.getString('mqtt_host') ??
          'broker.hivemq.com',
      port: prefs.getInt('mqtt_port') ?? 1883,
      useTls: prefs.getBool('mqtt_tls') ?? false,
      prefix: prefs.getString('mqtt_prefix') ??
          'serre_CHANGEZ_MOI_123',
    );

    return SettingsState(
      mqttConfig: config,
      llmProvider:
          prefs.getString('llm_provider') ?? 'gemini',
      modelName:
          prefs.getString('llm_model') ?? 'gemini-2.5-flash',
      ollamaUrl:
          prefs.getString('ollama_url') ??
              'http://192.168.1.100:11434',
      voiceLanguage:
          prefs.getString('voice_language') ?? 'fr_FR',
      themeMode:
          prefs.getString('theme_mode') ?? 'system',
      demoMode:
          prefs.getBool('demo_mode') ?? false,
    );
  }

  Future<void> saveMqttConfig(MqttConfig config) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('mqtt_host', config.host);
    await prefs.setInt('mqtt_port', config.port);
    await prefs.setBool('mqtt_tls', config.useTls);
    await prefs.setString('mqtt_prefix', config.prefix);

    state = AsyncData(
      state.requireValue.copyWith(mqttConfig: config),
    );
  }

  Future<void> saveLlmSettings({
    required String provider,
    required String model,
    required String ollamaUrl,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('llm_provider', provider);
    await prefs.setString('llm_model', model);
    await prefs.setString('ollama_url', ollamaUrl);

    state = AsyncData(
      state.requireValue.copyWith(
        llmProvider: provider,
        modelName: model,
        ollamaUrl: ollamaUrl,
      ),
    );
  }

  Future<void> saveApiKey(String apiKey) async {
    if (apiKey.trim().isEmpty) {
      throw Exception('La clé API est vide.');
    }

    await _secureStorage.write(
      key: 'llm_api_key',
      value: apiKey.trim(),
    );
  }

  Future<String?> readApiKey() async {
    return _secureStorage.read(
      key: 'llm_api_key',
    );
  }

  Future<void> deleteApiKey() async {
    await _secureStorage.delete(
      key: 'llm_api_key',
    );
  }

  Future<void> saveVoiceLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('voice_language', language);

    state = AsyncData(
      state.requireValue.copyWith(
        voiceLanguage: language,
      ),
    );
  }

  Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('theme_mode', mode);

    state = AsyncData(
      state.requireValue.copyWith(
        themeMode: mode,
      ),
    );
  }

  Future<void> saveDemoMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('demo_mode', enabled);

    state = AsyncData(
      state.requireValue.copyWith(
        demoMode: enabled,
      ),
    );
  }
}
