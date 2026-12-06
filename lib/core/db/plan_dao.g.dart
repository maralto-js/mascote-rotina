// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plan_dao.dart';

// ignore_for_file: type=lint
mixin _$PlanDaoMixin on DatabaseAccessor<AppDatabase> {
  $TasksTable get tasks => attachedDatabase.tasks;
  $ProjectsTable get projects => attachedDatabase.projects;
  $WeeklyReviewsTable get weeklyReviews => attachedDatabase.weeklyReviews;
  $ReviewFocusTable get reviewFocus => attachedDatabase.reviewFocus;
  $BooksTable get books => attachedDatabase.books;
  $PageReadsTable get pageReads => attachedDatabase.pageReads;
  $FocusSessionsTable get focusSessions => attachedDatabase.focusSessions;
  $AppSettingsTable get appSettings => attachedDatabase.appSettings;
  PlanDaoManager get managers => PlanDaoManager(this);
}

class PlanDaoManager {
  final _$PlanDaoMixin _db;
  PlanDaoManager(this._db);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db.attachedDatabase, _db.tasks);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db.attachedDatabase, _db.projects);
  $$WeeklyReviewsTableTableManager get weeklyReviews =>
      $$WeeklyReviewsTableTableManager(_db.attachedDatabase, _db.weeklyReviews);
  $$ReviewFocusTableTableManager get reviewFocus =>
      $$ReviewFocusTableTableManager(_db.attachedDatabase, _db.reviewFocus);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db.attachedDatabase, _db.books);
  $$PageReadsTableTableManager get pageReads =>
      $$PageReadsTableTableManager(_db.attachedDatabase, _db.pageReads);
  $$FocusSessionsTableTableManager get focusSessions =>
      $$FocusSessionsTableTableManager(_db.attachedDatabase, _db.focusSessions);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db.attachedDatabase, _db.appSettings);
}
