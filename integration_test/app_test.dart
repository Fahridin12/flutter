import 'package:integration_test/integration_test.dart';

import 'app_flow.dart';

/// Неделя 13: integration-тест на эмуляторе / устройстве.
///   flutter test integration_test -d <device>
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineAppFlowTests();
}
