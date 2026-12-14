import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'focus_dao.dart';
import 'library_dao.dart';
import 'plan_dao.dart';
import 'tables.dart';
import 'task_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Tasks,
    AppSettings,
    NotificationLog,
    Books,
    Chapters,
    ReadingSessions,
    PageReads,
    BookReads,
    Projects,
    WeeklyReviews,
    ReviewFocus,
    FocusSessions,
  ],
  daos: [TaskDao, LibraryDao, PlanDao, FocusDao],
)
class AppDatabase extends _$AppDatabase {
  /// O executor é injetável para os testes usarem `NativeDatabase.memory()`.
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(books);
        await m.createTable(chapters);
        await m.createTable(readingSessions);
        await m.createTable(pageReads);
        await m.createTable(bookReads);
      }
      if (from < 3) {
        await m.addColumn(tasks, tasks.bucket);
        await m.createTable(projects);
        await m.createTable(weeklyReviews);
        await m.createTable(reviewFocus);
      }
      if (from < 4) {
        await m.createTable(focusSessions);
      }
    },
    beforeOpen: (details) async {
      // Cascatas de capítulos, sessões, páginas e leituras dependem disso.
      await customStatement('PRAGMA foreign_keys = ON');
      // Vale para banco novo e para quem vem da v1 sem as chaves.
      await into(appSettings).insert(
        const AppSettingsCompanion(
          key: Value('daily_page_goal'),
          value: Value('20'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      await into(appSettings).insert(
        const AppSettingsCompanion(
          key: Value('reader_keep_awake'),
          value: Value('true'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      await into(appSettings).insert(
        const AppSettingsCompanion(
          key: Value('daily_summary'),
          value: Value('true'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      await into(appSettings).insert(
        const AppSettingsCompanion(
          key: Value('capi_reactions'),
          value: Value('true'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      await into(appSettings).insert(
        const AppSettingsCompanion(
          key: Value('early_reminders'),
          value: Value('true'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    },
  );

  static QueryExecutor _open() => driftDatabase(
    name: 'mascote',
    native: const DriftNativeOptions(
      databaseDirectory: getApplicationSupportDirectory,
    ),
  );
}
