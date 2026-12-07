import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/db/app_database.dart';
import 'core/notifications/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  // Antes do runApp: sem isso o toque numa notificação que abriu o app se perde.
  await NotificationService.instance.init();

  final database = AppDatabase();
  runApp(MascoteApp(database: database));
}
