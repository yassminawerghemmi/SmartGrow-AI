
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../presentation/controllers/greenhouse_controller.dart';
import '../../presentation/controllers/settings_controller.dart';

export 'data_providers.dart';

final greenhouseControllerProvider =
    NotifierProvider<GreenhouseController, GreenhouseState>(
  GreenhouseController.new,
);

final settingsControllerProvider =
    AsyncNotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);
