
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/mqtt_service.dart';
import '../../data/services/demo_service.dart';
import '../../data/repositories/greenhouse_repository.dart';

final mqttServiceProvider = Provider<MqttService>((ref) {
  final service = MqttService();

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});

final greenhouseRepositoryProvider =
    Provider<GreenhouseRepository>((ref) {
  final repository = GreenhouseRepository(
    mqttService: ref.watch(mqttServiceProvider),
  );

  ref.onDispose(() {
    repository.dispose();
  });

  return repository;
});

final demoServiceProvider = Provider<DemoService>((ref) {
  final service = DemoService();

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});
