import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Público porque o código gerado pelo Drift (em outro arquivo) usa o default.
const uuid = Uuid();

/// Tarefas do dia a dia. `lastCompletedAt` guarda a última conclusão para
/// que tarefas recorrentes possam ser reabertas sem perder o histórico.
class Tasks extends Table {
  TextColumn get id => text().clientDefault(() => uuid.v4())();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get notes => text().nullable()();

  DateTimeColumn get dueAt => dateTime().nullable()();
  TextColumn get repeatKind =>
      text().withDefault(const Constant('none'))(); // none|daily|weekly|monthly
  TextColumn get repeatDays => text().nullable()(); // "1,3,5" (seg..dom)

  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get notifId => integer().nullable()();
  TextColumn get projectId => text().nullable()(); // reservado para a Fase 3

  DateTimeColumn get createdAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt =>
      dateTime().withDefault(currentDateAndTime)();
}

/// Chave-valor para preferências simples (silêncio, meta diária, mascote).
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Histórico de notificações enviadas, usado na tela de saúde.
class NotificationLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get sentAt => dateTime()();
  TextColumn get kind => text()(); // task|streak|mascot
  TextColumn get refId => text().nullable()();
}

/// Um PDF importado. O arquivo vive no diretório privado do app; o hash
/// evita importar o mesmo arquivo duas vezes.
class Books extends Table {
  TextColumn get id => text().clientDefault(() => uuid.v4())();
  TextColumn get title => text().withLength(min: 1, max: 300)();
  TextColumn get author => text().nullable()();
  TextColumn get kind =>
      text().withDefault(const Constant('comic'))(); // book|comic|manga

  TextColumn get filePath => text()();
  TextColumn get fileHash => text().unique()();
  IntColumn get fileBytes => integer()();
  IntColumn get pageCount => integer()();
  TextColumn get coverPath => text().nullable()();

  TextColumn get shelf =>
      text().withDefault(const Constant('reading'))(); // want|reading|done|dropped
  IntColumn get lastPage => integer().withDefault(const Constant(0))();
  IntColumn get maxPage => integer().withDefault(const Constant(0))();
  TextColumn get pageMode =>
      text().withDefault(const Constant('single'))(); // single|spread

  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  DateTimeColumn get lastReadAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Capítulo do sumário do PDF ou marcado à mão. Páginas são 1-based.
class Chapters extends Table {
  TextColumn get id => text().clientDefault(() => uuid.v4())();
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get order => integer()();
  TextColumn get title => text()();
  IntColumn get startPage => integer()();
  IntColumn get endPage => integer().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tempo de leitura. Não é fonte de páginas lidas — isso fica em PageReads.
class ReadingSessions extends Table {
  TextColumn get id => text().clientDefault(() => uuid.v4())();
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get startPage => integer()();
  IntColumn get endPage => integer().nullable()();
  IntColumn get activeSeconds => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Uma linha por página, por dia. A chave composta garante "uma vez por dia".
class PageReads extends Table {
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get page => integer()();
  DateTimeColumn get readOn => dateTime()(); // dia local, à meia-noite

  @override
  Set<Column> get primaryKey => {bookId, page, readOn};
}

/// Uma linha por leitura de um livro. Reler cria uma nova linha.
class BookReads extends Table {
  TextColumn get id => text().clientDefault(() => uuid.v4())();
  TextColumn get bookId =>
      text().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
