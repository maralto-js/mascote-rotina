# Fase 1 — v0.1 executável: tarefas + lembretes + mascote fixo

**Objetivo:** um app que você instala no Moto G17 em ~2 semanas e usa de verdade por 66+ dias, para que o hábito exista antes de o bloqueador de apps entrar em cena.

**Escopo:** CRUD de tarefas, lembretes com hora, notificações com ações, tela de saúde dos lembretes, mascote com 5 imagens.

**Fora do escopo:** livros, PDF, bloqueio de apps, IA, projetos, widget, Rive.

Legenda de confiança: **[V]** verificado em documentação oficial ou código-fonte · **[D]** decisão de engenharia, sem fonte · **[P]** herdado do plano original, não reconferido.

---

## 0. Pré-requisitos (Fase 0 já concluída)

| Item | Valor | Motivo |
|---|---|---|
| Flutter / Dart | 3.50+ / 3.14+ | pdfrx 3.2 exige; fln 22 exige 3.38+ **[V]** |
| `compileSdk` | **36** | `android-37` não existe no repositório do SDK (nem no canal canário) **[V: sdkmanager, 04/12/2026]** |
| AGP | 9.3.1 | versão que o template do Flutter 3.50.1 gera **[V: build real]** |
| Gradle | 9.5.0 | idem **[V]** |
| Desugaring | ligado sempre | exigido mesmo sem alarmes agendados **[V]** |

> **Correção importante (04/12/2026):** o `flutter_local_notifications` 23.x exige `compileSdk 37`, mas a plataforma 37 **não está publicada** — o SDK só oferece 36, 36.1 e extensões. Instalar a 23.x deixa o build sem saída. Solução: **fixar a 22.0.1**, que exige `compileSdk 36` **[V: CHANGELOG do plugin]**. Revisar quando a plataforma 37 for publicada.

```bash
flutter create --org br.maraltinho --platforms=android mascote_rotina
cd mascote_rotina
flutter pub add drift:^2.35.4 drift_flutter:^0.3.1 path_provider:^2.1.6 uuid:^4.6.0 intl:^0.20.3
flutter pub add flutter_local_notifications:^22.0.1 timezone:^0.11.2 flutter_timezone:^5.1.1 permission_handler:^13.0.2
flutter pub add --dev drift_dev:^2.35.3 build_runner:^2.17.1
```

`android/app/build.gradle.kts` **[V: README flutter_local_notifications, "Gradle setup"]**:

```kotlin
android {
  compileSdk = 36                                    // 37 não existe no SDK estável
  defaultConfig { multiDexEnabled = true }
  compileOptions {
    isCoreLibraryDesugaringEnabled = true      // obrigatório mesmo sem alarmes
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
}
dependencies {
  coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

`android/settings.gradle.kts`: `id("com.android.application") version "9.1.1" apply false` **[V]**.

---

## 1. Estrutura de arquivos

```
lib/
  main.dart                      # bootstrap: tz, DB, notificações
  app.dart                       # MaterialApp, tema claro/escuro
  core/
    db/
      app_database.dart          # @DriftDatabase + schemaVersion
      app_database.g.dart        # gerado
      tables.dart                # Tasks, AppSettings, NotificationLog
      task_dao.dart
    ids.dart                     # Uuid + nextNotifId()
    time/clock.dart              # abstração para testar datas
  features/
    home/home_page.dart
    tasks/
      task_repository.dart
      task_repeat.dart           # nextOccurrence()
      tasks_page.dart
      task_editor_sheet.dart
    reminders/
      notification_service.dart
      notification_actions.dart  # handler do isolate de fundo
      reminder_health_page.dart
    mascot/
      mascot_state.dart
      mascot_presenter.dart
      mascot_rules.dart
      mascot_widget.dart
    settings/settings_page.dart
test/
  task_repeat_test.dart
  mascot_rules_test.dart
```

---

## 2. Schema Drift

```dart
// lib/core/db/tables.dart
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

class Tasks extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get notes => text().nullable()();

  DateTimeColumn get dueAt => dateTime().nullable()();
  TextColumn get repeatKind =>
      text().withDefault(const Constant('none'))(); // none|daily|weekly|monthly
  TextColumn get repeatDays => text().nullable()(); // "1,3,5" (seg..dom)

  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get notifId => integer().nullable()();   // necessário para cancelar
  TextColumn get projectId => text().nullable()();   // reservado para a Fase 3

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

class AppSettings extends Table {   // chave-valor: silêncio, limite diário, mascote
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

class NotificationLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get sentAt => dateTime()();
  TextColumn get kind => text()();          // task|streak|mascot
  TextColumn get refId => text().nullable()();
}
```

```dart
// lib/core/db/app_database.dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Tasks, AppSettings, NotificationLog])
class AppDatabase extends _$AppDatabase {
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
```

Geração: `dart run build_runner build --delete-conflicting-outputs` **[V: doc oficial do Drift, /setup]**.

**Por que UUID:** evita colisão se um dia houver sincronização; o custo agora é zero **[P: seção 5 do plano]**.

**Por que `notifId` na tabela:** `zonedSchedule` exige `int id`; sem guardar o id você não consegue cancelar nem substituir um lembrete específico **[V: assinatura do plugin]**.

---

## 3. Regras de repetição

Uma função pura, testável, sem dependência de plugin:

```dart
// lib/features/tasks/task_repeat.dart
DateTime? nextOccurrence({
  required String repeatKind,
  required String? repeatDays,
  required DateTime anchor,     // dueAt da tarefa
  required DateTime from,       // "agora"
}) {
  switch (repeatKind) {
    case 'none':
      return anchor.isAfter(from) ? anchor : null;
    case 'daily':
      return _advanceTo(anchor, from, (d) => d.add(const Duration(days: 1)));
    case 'weekly':
      final days = (repeatDays ?? '')
          .split(',').where((s) => s.isNotEmpty).map(int.parse).toSet();
      return _advanceTo(anchor, from, (d) => d.add(const Duration(days: 1)),
          allowedWeekdays: days);
    case 'monthly':
      return _advanceTo(anchor, from, _addMonthClamped);
    default:
      return null;
  }
}
```

Casos que os testes devem cobrir:

| Caso | Esperado |
|---|---|
| Tarefa única no passado | `null` |
| Diária, `from` antes do horário de hoje | hoje no horário original |
| Diária, `from` depois | amanhã no horário original |
| Semanal com dia já passado | próxima semana naquele dia |
| Mensal dia 31 em mês de 30 dias | último dia do mês **[D]** |
| `from` exatamente igual a `anchor` | devolver `anchor` (não pular) |

`_addMonthClamped` evita o bug clássico de 31 de janeiro virar 3 de março **[D]**.

---

## 4. Notificações

### 4.1 Manifesto

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
<uses-permission android:name="android.permission.INTERNET"/>
```

Dentro de `<application>` — os três receivers são **obrigatórios e manuais** **[V: README, "AndroidManifest.xml setup"]**:

```xml
<receiver android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />

<receiver android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
  <intent-filter>
    <action android:name="android.intent.action.BOOT_COMPLETED"/>
    <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
    <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
    <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
  </intent-filter>
</receiver>

<receiver android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver" />
```

### 4.2 Inicialização

```dart
// lib/features/reminders/notification_service.dart
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Future<void> initTimeZone() async {
  tzdata.initializeTimeZones();
  final info = await FlutterTimezone.getLocalTimezone(); // Future<TimezoneInfo>
  tz.setLocalLocation(tz.getLocation(info.identifier));
}
```

`FlutterTimezone.getLocalTimezone()` retorna `TimezoneInfo` **[V: API docs do flutter_timezone 5.1.1]**.

### 4.3 Agendamento

Assinatura do plugin 22.0.1 — `id` é **nomeado**; confirmar na fonte da versão instalada antes de escrever o código **[P: verificado na 23.x, mesma API]**.

```dart
await plugin.zonedSchedule(
  id: task.notifId!,
  title: task.title,
  body: task.notes ?? 'Está na hora.',
  scheduledDate: tz.TZDateTime.from(when, tz.local),
  notificationDetails: details,
  androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
  payload: task.id,
);
```

Modos disponíveis **[V: `schedule_mode.dart`]**: `alarmClock`, `exact`, `exactAllowWhileIdle`, `inexact`, `inexactAllowWhileIdle`.

### 4.4 Recorrência — a armadilha principal

O plugin **não chama Dart quando a notificação dispara com o app fechado**. Não existe callback de entrega no Android; o receiver do sistema apenas mostra a notificação. Consequência: "reagendar a cada disparo" só acontece se você reagendar na abertura do app **[V: ausência de callback no README; arquitetura do plugin]**.

**Estratégia [D]:**

| Tipo de lembrete | Como agendar | Precisão |
|---|---|---|
| Tarefa com hora, única | `zonedSchedule` + `exactAllowWhileIdle` | exata |
| "Hora de ler" recorrente | `zonedSchedule` + `matchDateTimeComponents` + `inexactAllowWhileIdle` | janela de minutos |
| Tarefa recorrente que precisa de hora exata | agendar **só a próxima ocorrência** como única; reagendar em `reconcileAll()` | exata por ocorrência |

`matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime` para semanal, `DateTimeComponents.time` para diário **[V: README, "Scheduling a notification"]**.

**Limites reais:** Samsung limita a **500 alarmes** no AlarmManager **[V: README, "Scheduled Android notifications"]**. Mantenha no máximo 64 notificações pendentes, agendando em ordem de `dueAt`. Isso resolve o teto e evita consumo de bateria.

### 4.5 Ações na notificação

```dart
const details = NotificationDetails(
  android: AndroidNotificationDetails(
    'tasks_reminders',
    'Lembretes de tarefas',
    channelDescription: 'Lembretes com hora marcada',
    importance: Importance.max,
    priority: Priority.high,
    actions: [
      AndroidNotificationAction('done', 'Concluir'),
      AndroidNotificationAction('snooze10', 'Adiar 10 min'),
      AndroidNotificationAction('tomorrow', 'Amanhã'),
    ],
  ),
);
```

Handler de fundo, com o pragma obrigatório **[V: README, "Notification Actions"]**:

```dart
@pragma('vm:entry-point')
Future<void> onActionBackground(NotificationResponse r) async {
  final db = AppDatabase();               // abre conexão própria no isolate
  final taskId = r.payload!;
  switch (r.actionId) {
    case 'done':
      await db.completeTask(taskId);
    case 'snooze10':
      await db.snoozeTask(taskId, const Duration(minutes: 10));
    case 'tomorrow':
      await db.snoozeToTomorrow(taskId);
  }
  await db.close();
}
```

Dois cuidados **[V: README; D]**:
- No isolate de fundo **não há `Activity`**. Não abra UI, não use plugin que dependa de Activity. Plugins de disco (drift, path_provider) funcionam.
- `snooze` reagenda com o **mesmo `notifId`** — agendar com id repetido substitui o alarme anterior, o que é exatamente o comportamento desejado.

### 4.6 Reconciliação

`reconcileAll()` roda em três momentos: abertura do app, retorno do background, e após editar tarefa.

```
1. plugin.cancelAll()
2. seleciona tarefas não concluídas com dueAt futuro, ordenadas, limite 64
3. para cada uma: garante notifId, calcula próxima ocorrência, agenda
4. grava em AppSettings: last_reconcile_at
```

Custa segundos e elimina a classe inteira de bugs "o lembrete sumiu depois de reiniciar".

---

## 5. Tela "Saúde dos lembretes"

Toda checagem tem botão que abre a tela do sistema. Nenhuma falha pode ser silenciosa.

| Checagem | API verificada | Ação do botão |
|---|---|---|
| Notificações habilitadas | `AndroidFlutterLocalNotificationsPlugin.areNotificationsEnabled()` → `Future<bool?>` **[V: linha 624]** | `requestNotificationsPermission()` |
| Alarme exato concedido | `canScheduleExactNotifications()` → `Future<bool?>` **[V: linha 638]** | `requestExactAlarmsPermission()` **[V: linha 179]** |
| Bateria sem restrição | `Permission.ignoreBatteryOptimizations.status` **[D: permission_handler 13]** | `Permission.ignoreBatteryOptimizations.request()` |
| Último envio | consulta `NotificationLog` | — |

Se alarme exato for negado, o plugin **loga erro e não agenda** — por isso a checagem vem antes, não depois **[V: README]**.

Comportamento esperado da tela: qualquer item vermelho bloqueia a criação de lembretes com hora e oferece o caminho de correção. Lembrete inexato continua funcionando.

---

## 6. Mascote

```dart
enum MascotState { idle, happy, thinking, sleeping, celebrating }

abstract interface class MascotPresenter {
  void set(MascotState state);
}
```

Implementação: **Capi**, capivara vetorial desenhada em `CustomPainter` e animada com `AnimationController`. Sem PNG, sem splash, sem custo. Especificação completa em `Mascote-Capi.md`.

Regras de humor **[P: seção 7 do plano + D]**:

| Gatilho | Estado | Duração |
|---|---|---|
| Tarefa concluída | `happy` | 3 s, depois `idle` |
| Tarefa criada | `thinking` | 2 s |
| Nenhuma atividade até 20h | `sleeping` | persistente |
| 3+ dias ativos seguidos | `celebrating` | 5 s na abertura |
| Dia perdido | `idle` com frase neutra | nunca culpar |

Limite: **uma mensagem espontânea por período do dia**, controlado por `AppSettings['mascot_last_spoken_at']`.

**Rive está descartado:** o plano gratuito exporta `.riv` com splash screen do Rive e remover custa US$ 9/mês **[V: rive.app docs + pricing]**. A animação é feita no próprio Flutter (respiração, piscada, transições), o que mantém a regra de custo zero e respeita "reduzir animações".

---

## 7. Telas

**Home** — 3 blocos: mascote + frase do dia · "Hoje" (tarefas do dia) · botão grande de captura rápida.

**Tarefas** — lista agrupada (Atrasadas / Hoje / Amanhã / Depois), swipe para concluir, toque para editar.

**Editor** — título, notas, data/hora, repetição (nenhuma/diária/semanal/mensal), dias da semana quando semanal.

**Saúde dos lembretes** — tabela da seção 5.

**Ajustes** — horário de silêncio, limite diário de notificações, meta de leitura (reservado).

---

## 8. Ordem de execução

| Marco | Entrega | Critério de saída |
|---|---|---|
| M1 | Schema + DAO + lista de tarefas | `build_runner` ok, `flutter analyze` limpo, insere e lê do banco |
| M2 | Editor completo + repetição | testes de `nextOccurrence` passando |
| M3 | Notificação única exata | toca com app fechado no G17 |
| M4 | Ações + reconciliação + boot | botão "Concluir" na notificação marca a tarefa no banco |
| M5 | Saúde dos lembretes | cada item detecta corretamente quando você revoga a permissão |
| M6 | Mascote + polimento | APK release instalado e usado 3 dias |

Estimativa: **10 a 12 dias** em tempo parcial **[D]**.

---

## 9. Testes

**Unitários (obrigatórios):**
- `nextOccurrence` nos 6 casos da seção 3
- regra de humor do mascote não repete mensagem no mesmo período
- limite de 64 notificações respeita ordem de `dueAt`

**De dispositivo (obrigatórios, no G17):**

1. Lembrete toca com app fechado e tela bloqueada
2. Lembrete toca com economia de bateria ligada
3. Lembrete sobrevive a reinício do aparelho
4. Revogar "Alarmes e lembretes" → tela de saúde acusa; recriar lembrete falha de forma visível
5. Trocar fuso manualmente → horário não desloca
6. Modo avião → CRUD funciona, sem erro na tela
7. Fonte do sistema em 200% → nada cortado
8. TalkBack → botões e mascote com rótulo correto

*Nota:* o Brasil não adota horário de verão desde 2019 **[contexto]**, então o caso 5 vale para viagem e relógio manual, não para DST.

---

## 10. Riscos desta fase

| Risco | Probabilidade | Mitigação |
|---|---|---|
| OEM mata alarme mesmo com permissão | alta **[P]** | tela de saúde + teste no aparelho real antes de seguir |
| Drift em isolate de fundo falha no Android | média **[D]** | testar M4 cedo; plano B: só gravar no banco na abertura do app |
| Usuário nega alarme exato e nada avisa | alta se ignorado | checagem bloqueante na seção 5 |
| Teto de 500 alarmes (Samsung) | baixa | limite de 64 pendentes |
| `compileSdk 37` inexistente no SDK | **confirmada** (04/12/2026) | fln fixado em 22.0.1; revisar quando a plataforma 37 sair |

---

## Apêndice — cobertura Open Library em português (teste real, 04/12/2026)

Método: 20 livros, consulta `search.json` com `language:por`, `User-Agent` identificado, 0,4 s entre chamadas (≈2,5 req/s, abaixo do limite de 3/s).

| Métrica | Resultado |
|---|---|
| Com alguma edição em português | **20/20** |
| Com capa | **20/20** |
| Com contagem de páginas em alguma edição | **20/20** |
| Mesma obra com capa **e** páginas | **18/20** |
| Só capa (sem páginas) | 2/20 — *O Cortiço*, *O Avesso da Pele* |

**Conclusão:** a cobertura em português é boa, ao contrário do que o risco nº 4 do plano supunha. A falha é de **dado**, não de acervo: `number_of_pages_median` é mediana entre edições, não a sua edição.

**Regras para a Fase 2:**
1. Sempre incluir `language:por` na busca — sem o filtro, a obra inglesa domina o ranking.
2. Não usar o primeiro resultado às cegas: escolher o primeiro com capa **e** páginas.
3. Contagem de páginas sempre editável pelo usuário.
4. Para PDF importado, a contagem vem do arquivo, não da API.
5. Manter cadastro manual desde o dia 1 — livros recentes com uma única edição (ex.: *Torto Arado*) têm pouca redundância para corrigir dados ruins.

**Limite do teste:** amostra de 20 livros populares que eu sabia existirem. Isso mede a qualidade do dado, não a probabilidade de um livro aleatório estar lá.

---

## 11. Execução real — M1 (04/12/2026)

**Entregue:**

- `lib/core/db/tables.dart`, `app_database.dart`, `task_dao.dart` + gerados
- `lib/core/theme/app_theme.dart`: tokens `AppColors` (claro/escuro) e tipografia variável (Fraunces + Public Sans)
- `lib/features/tasks/`: `tasks_page.dart`, `task_tile.dart`, `task_editor_sheet.dart`, `task_format.dart`
- `test/task_dao_test.dart` — 5 testes cobrindo criar, atualizar, concluir/reabrir e excluir

**Desvios e descobertas:**

| Item | Plano | Realidade |
|---|---|---|
| UUID no schema | `const _uuid` privado | o Drift gera o `clientDefault` em `app_database.g.dart`, que não enxerga símbolo privado de outro arquivo → `uuid` ficou público em `tables.dart` |
| Localização pt-BR | não previsto | `material_ui` já depende de `flutter_localizations` e expõe `GlobalMaterialLocalizations.delegates`; não é preciso adicionar nada ao `pubspec.yaml` |
| Datas | — | `intl` + `initializeDateFormatting('pt_BR')` no `main`; sem isso o `DateFormat` lança em runtime |
| Ícones/ilustração | — | círculo de conclusão e anel de progresso desenhados com widgets; nenhum asset novo |
| APK | 43 MB | **59,6 MB** — `libsqlite3.so` para 3 ABIs (+16 MB) |

**Verificação:** `flutter analyze` sem issues · `flutter test` 5/5 · APK `0.1.0+2` assinado com a mesma keystore.

**Bug pego na revisão:** o `_MetaLine` usava `Row` dentro de `Flexible`; com prazo + repetição longos estourava a linha. Trocado por `Flexible` em cada texto com `ellipsis`.

---

## 12. Passe de design — 04/12/2026

**Readout aplicado (organic editorial):**

| Token | Valor |
|---|---|
| Fundo / ink | `#FBF6EE` / `#2A1F1A` |
| Accent / âmbar | `#2F6F6A` / `#B8752F` |
| Tipografia | Fraunces (display) + Public Sans (texto), variável |
| Movimento | entrada 240 ms, check 160 ms, respiração 3 s — só `transform`/`opacity` |
| Superfície | glow radial no topo, cartões hairline, uma luz só |

**Capi:** `lib/features/mascot/capi_portrait.dart` — medalhão 100% vetor (`CustomPainter`), paleta travada no `Mascote-Capi.md`, respiração de 3 s, `RepaintBoundary`, respeita `MediaQuery.disableAnimations`, `Semantics(image: true)`.

**Telas:**

- `tasks_page.dart`: header editorial, cartão **SEU DIA** com progresso full-width e Capi, seções com ponto de cor + contagem (concluídas colapsáveis), swipe vermelho "Excluir" com confirmação, haptic na conclusão, scrim atrás do FAB, `AnnotatedRegion` para a status bar.
- `task_tile.dart`: cartão com check animado, time pill, meta com prazo/repetição, entrada de 240 ms.
- `task_editor_sheet.dart`: footer fixo, safe-area + teclado, chips de repetição em uma linha, semana em `Wrap`.

**Referências usadas:** Material 3 (alvos ≥44 dp, escala tipográfica, tonal surfaces), sample oficial `material_3_demo`, Refactoring UI (hierarquia por contraste e espaço), padrões de bottom sheet/`StreamBuilder` do Stack Overflow, e o skill `ui-motion-design-craft`.

**Decisão de dependências:** `flutter_slidable` e `flutter_animate` foram avaliados e **descartados** — `Dismissible` + animações nativas entregam o mesmo comportamento com menos APK e menos risco de quebra.

**Contraste corrigido:** danger escuro `#F2A48D`, done escuro `#B3A294`, modal barrier 0.34, FAB elevação 1.

**QA visual:** goldens temporários inspecionados em claro, escuro, editor, editor semanal e vazio; layout e contraste aprovados. Os arquivos foram removidos depois — o Drift deixa timer de duração zero no `fake_async` e o teste falha por timer pendente.

**Verificação:** `flutter analyze` limpo · `flutter test` 5/5 · APK `0.1.0+3` (59,7 MB), label **Mascote**, assinatura `FA:29:C8:39:…:0C`.

**Revisão do mascote (mesmo dia):** o retrato frontal foi reprovado e trocado por um **perfil** inspirado nos emojis do Noto Emoji e do Twemoji; ver `Mascote-Capi.md` §6. A barra de navegação do Android passou a ignorar o contraste automático (`systemNavigationBarContrastEnforced: false`), corrigindo a faixa clara no tema escuro.

**Verificação no emulador:** Android 16 (API 36), 1080 × 2400, imagem `default;x86_64`, KVM. Fluxo completo validado — vazio, criação, tarefa de hoje, conclusão, seção de concluídas, editor e tema escuro. Receita em `Ambiente-Emulador.md`. APK final `0.1.0+4`, 59,8 MB, mesma assinatura.

**Protótipo do Capi vivo (`0.1.0+5`):** respiração, piscada, twitch de orelha, olhar que segue o dedo e leve inclinação de cabeça. Implementado em `capi_portrait.dart` com `AnimationController` + `CustomPainter`, sem dependência nova. Vídeo em `screenshots/capi-vivo.gif` e `screenshots/capi-vivo.mp4`.
