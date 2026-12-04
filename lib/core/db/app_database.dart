import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'tables.dart';
import 'task_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Tasks, AppSettings, NotificationLog], daos: [TaskDao])
class AppDatabase extends _$AppDatabase {
  /// O executor é injetável para os testes usarem `NativeDatabase.memory()`.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _open() => driftDatabase(
        name: 'mascote',
        native: const DriftNativeOptions(
          databaseDirectory: getApplicationSupportDirectory,
        ),
      );
}
