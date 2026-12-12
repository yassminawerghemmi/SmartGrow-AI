
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../presentation/controllers/greenhouse_controller.dart';

final greenhouseControllerProvider =
    NotifierProvider<GreenhouseController, GreenhouseState>(
  GreenhouseController.new,
);
