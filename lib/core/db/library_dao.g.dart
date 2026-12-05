// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_dao.dart';

// ignore_for_file: type=lint
mixin _$LibraryDaoMixin on DatabaseAccessor<AppDatabase> {
  $BooksTable get books => attachedDatabase.books;
  $ChaptersTable get chapters => attachedDatabase.chapters;
  $ReadingSessionsTable get readingSessions => attachedDatabase.readingSessions;
  $PageReadsTable get pageReads => attachedDatabase.pageReads;
  $BookReadsTable get bookReads => attachedDatabase.bookReads;
  $AppSettingsTable get appSettings => attachedDatabase.appSettings;
  LibraryDaoManager get managers => LibraryDaoManager(this);
}

class LibraryDaoManager {
  final _$LibraryDaoMixin _db;
  LibraryDaoManager(this._db);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db.attachedDatabase, _db.books);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db.attachedDatabase, _db.chapters);
  $$ReadingSessionsTableTableManager get readingSessions =>
      $$ReadingSessionsTableTableManager(
        _db.attachedDatabase,
        _db.readingSessions,
      );
  $$PageReadsTableTableManager get pageReads =>
      $$PageReadsTableTableManager(_db.attachedDatabase, _db.pageReads);
  $$BookReadsTableTableManager get bookReads =>
      $$BookReadsTableTableManager(_db.attachedDatabase, _db.bookReads);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db.attachedDatabase, _db.appSettings);
}
