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
