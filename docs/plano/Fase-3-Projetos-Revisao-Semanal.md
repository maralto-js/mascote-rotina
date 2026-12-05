# Fase 3 — Projetos e revisão semanal (v0.3)

**Objetivo:** transformar a lista de tarefas da Fase 1 num sistema que não apodrece. Projeto sem próxima ação é o que faz lista de tarefas virar cemitério.

**Duração:** 1 semana em tempo parcial.

**Critério de saída:** uma revisão semanal completa em **5 minutos**, com as 3 prioridades da semana escolhidas e todo projeto ativo com uma próxima ação escrita.

Legenda: **[V]** verificado em fonte oficial · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 1. Regras que definem a fase

| Regra | Consequência prática |
|---|---|
| **Projeto = resultado + uma próxima ação** | projeto sem próxima ação aparece em destaque na home |
| **Tarefa solta não é projeto** | "comprar pilha" é tarefa; "quitar o cartão" é projeto |
| **Toda captura cai na Caixa de Entrada** | nada é organizado no impulso; organizar é trabalho da revisão |
| **Revisão semanal é ritual, não tela** | 4 passos guiados, com tempo alvo de 5 min |
| **Projeto parado pergunta, não cobra** | Capi em `thinking`: continuar, pausar ou arquivar |
| **Revisão atrasada não gera culpa** | banner discreto; texto do mascote segue a regra "nunca culpa" |

**[D]** Fora de escopo nesta fase: kanban, subtarefas, etiquetas, dependências, Gantt, múltiplos responsáveis. É app pessoal de uma pessoa.

---

## 2. Dependências

Nenhuma nova. A Fase 3 usa Drift e notificações já instalados.

Opcional, só no marco M5:

| Pacote | Versão | Licença | Uso |
|---|---|---|---|
| home_widget | 0.10.0 (17/09/2026) | **conferir no pub.dev antes** **[P]** | widget de tela inicial |

Se a licença não for permissiva, o widget é cortado. Ele é conveniência, não requisito.

---

## 3. Schema (migração para `schemaVersion: 3`)

> A versão do schema acompanha a **ordem de construção**: v1 na Fase 1, v2 na Fase 2 (livros), v3 aqui. Se você construir esta fase antes da Fase 2, ela vira v2 — o número não importa, a sequência importa. Nunca pule número.

```dart
// lib/core/db/tables.dart

class Projects extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get outcome => text().nullable()();      // "o que é estar pronto"
  TextColumn get status =>
      text().withDefault(const Constant('active'))();  // active|paused|done|archived

  // id da tarefa marcada como próxima ação; sem FK para não criar ciclo com Tasks
  TextColumn get nextActionId => text().nullable()();

  IntColumn get staleDays => integer().withDefault(const Constant(14))();
  DateTimeColumn get lastActivityAt => dateTime().nullable()();
  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class WeeklyReviews extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  DateTimeColumn get weekStart => dateTime()();       // segunda-feira, 00:00 local
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();

  // retrato da semana: sobrevive à exclusão das tarefas
  IntColumn get tasksDoneSnapshot => integer().withDefault(const Constant(0))();
  IntColumn get tasksOpenSnapshot => integer().withDefault(const Constant(0))();
  IntColumn get pagesReadSnapshot => integer().withDefault(const Constant(0))();
  IntColumn get focusMinutesSnapshot => integer().withDefault(const Constant(0))();
  IntColumn get mood => integer().nullable()();        // 1..5

  @override
  List<Set<Column>> get uniqueKeys => [{weekStart}];
}

class ReviewFocus extends Table {
  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get reviewId =>
      text().references(WeeklyReviews, #id, onDelete: KeyAction.cascade)();
  IntColumn get rank => integer()();                   // 1..3
  TextColumn get title => text()();                    // cópia do título naquele momento
  TextColumn get taskId => text().nullable()();        // pode ser apagada depois
}
```

`Tasks` ganha uma coluna:

```dart
  TextColumn get bucket => text().withDefault(const Constant('active'))();
      // inbox|active|someday
```

**Por que `bucket` e não uma tabela `Inbox`:** captura é uma tarefa que ainda não foi triada. Tabela separada obrigaria mover registros entre tabelas na revisão, com risco de perder texto no meio **[D]**.

**Por que snapshot na revisão:** se você apagar as tarefas concluídas da semana, o histórico da revisão não pode mudar. Números congelados no fechamento **[D]**.

**Por que `nextActionId` sem FK:** `Projects → Tasks` e `Tasks → Projects` formariam ciclo de chave estrangeira. A integridade é validada na aplicação, e a revisão detecta o id órfão **[D]**.

### 3.1 Migração

```dart
@override
int get schemaVersion => 3;

@override
MigrationStrategy get migration => MigrationStrategy(
  onUpgrade: (m, from, to) async {
    if (from < 3) {
      await m.addColumn(tasks, tasks.bucket);
      await m.createTable(projects);
      await m.createTable(weeklyReviews);
      await m.createTable(reviewFocus);
    }
  },
);
```

Regra: **toda migração é testada com banco da versão anterior preenchido** (aqui, v2), nunca com banco vazio. Um `flutter run` antes e depois de atualizar o app, com dados dentro **[D]**.

---

## 4. Captura rápida

Três entradas, todas offline, todas caindo em `bucket = 'inbox'`:

| Entrada | Como | Meta de tempo |
|---|---|---|
| Botão flutuante na home | abre campo de uma linha, salva ao enviar | < 5 s |
| Ação na notificação | botão "Anotar" na notificação diária (handler da Fase 1) | < 5 s |
| Widget (opcional) | campo de texto no widget | < 5 s |

Regras **[D]**:
- Só título. Sem data, sem projeto, sem categoria no momento da captura.
- Se você tocar em "Anotar" e fechar sem digitar, nada é criado.
- A caixa de entrada mostra o contador na home. Contador > 0 é o convite para a revisão, não uma dívida.

---

## 5. Revisão semanal

### 5.1 Estrutura

| Passo | Nome | Tempo alvo | O que acontece |
|---|---|---|---|
| 1 | **Fechar** | 1 min | app mostra o que foi concluído, páginas lidas e minutos de foco; você confirma e marca humor 1-5 |
| 2 | **Esvaziar** | 2 min | cada item da caixa de entrada recebe uma decisão: projeto, tarefa, algum dia, lixo |
| 3 | **Revisar projetos** | 1 min | projetos ativos; cada um precisa de próxima ação; parados pedem decisão |
| 4 | **Escolher** | 1 min | até 3 prioridades da semana, que ficam fixadas na home |

Ao final: `completedAt = agora` e o retrato numérico é gravado.

### 5.2 Regras

- **Uma revisão por semana.** `weekStart` é única: reabrir a mesma semana edita a existente, não cria outra.
- Semana começa na **segunda-feira**, 00:00 local.
- Pode ser feita em qualquer dia. Se a semana anterior não foi fechada, a tela mostra "revisão atrasada" e permite fechar as duas em sequência.
- **Revisão nunca bloqueia o app.** É um convite, não um portão.
- Se você sair no meio, o progresso fica salvo por passo; reabrir continua de onde parou.
- Passo 2 aceita teclado: `1` projeto, `2` tarefa, `3` algum dia, `4` lixo, `Enter` confirma **[D]**.
- Passo 4 limita a 3. Quarto item é recusado com mensagem curta.

### 5.3 Projeto parado

```
parado = status == 'active'
      && lastActivityAt != null
      && hoje - lastActivityAt > staleDays
```

`lastActivityAt` é atualizado quando: tarefa do projeto é criada, concluída ou adiada.

Quando um projeto entra nesse estado, a home mostra **um** cartão do Capi em `thinking` com três botões:

| Ação | Efeito |
|---|---|
| **Continuar** | atualiza `lastActivityAt` e zera o aviso por 7 dias |
| **Pausar** | `status = 'paused'`; tarefas continuam existindo, projeto sai da revisão |
| **Arquivar** | `status = 'archived'`, `archivedAt = agora`; tarefas ficam, desvinculadas da lista de projetos |

**No máximo um projeto por dia** recebe esse cartão, e o mesmo projeto não repete antes de 7 dias **[D]**. Sem esse limite, o app vira cobrança.

---

## 6. Adiar

Adiar é a operação mais usada e a que mais quebra lembrete se for mal feita.

| Opção | Efeito |
|---|---|
| 10 minutos | `dueAt = agora + 10min`, reagenda notificação |
| Hoje à noite | hoje às 20:00 |
| Amanhã | amanhã às 09:00 |
| Escolher data | seletor |

Regra técnica **[D]**: adiar **cancela o `notifId` antigo antes de agendar o novo**. Reagendar sem cancelar deixa dois alarmes para a mesma tarefa — o usuário recebe a notificação duas vezes e não entende por quê.

---

## 7. Telas

| Tela | Conteúdo |
|---|---|
| **Projetos** | lista por status, contador de parados, botão novo projeto |
| **Detalhe do projeto** | resultado, próxima ação, tarefas do projeto, última atividade, pausar/arquivar |
| **Caixa de entrada** | itens não triados, contador, botão "revisar agora" |
| **Revisão semanal** | stepper de 4 passos, com progresso salvo |
| **Histórico de revisões** | lista por semana, com números e humor |
| **Home (alterada)** | 3 prioridades da semana, cartão de projeto parado, contador da caixa de entrada |

---

## 8. Ordem de execução

| Marco | Entrega | Critério de saída |
|---|---|---|
| M1 | Migração v2 + CRUD de projetos | cria projeto, vincula tarefa, vê no detalhe |
| M2 | Caixa de entrada + captura | captura em < 5 s e triagem funciona |
| M3 | Revisão semanal completa | 4 passos, retomada no meio, uma por semana |
| M4 | Projeto parado + prioridades na home | cartão aparece uma vez, prioridades fixadas |
| M5 (opcional) | Widget de tela inicial | captura pelo widget com app fechado |

Estimativa: **5 a 7 dias** em tempo parcial **[D]**.

---

## 9. Testes obrigatórios

| # | Teste | Critério |
|---|---|---|
| 1 | Atualizar app com banco v1 cheio | nenhuma tarefa perdida |
| 2 | Tarefa na caixa de entrada | não aparece na lista de hoje |
| 3 | Fazer a revisão duas vezes na mesma semana | uma linha só, a segunda edita |
| 4 | Apagar tarefa concluída depois da revisão | snapshot numérico não muda |
| 5 | Projeto ativo sem próxima ação | destaque na home e no detalhe |
| 6 | Projeto parado há 15 dias | cartão aparece uma vez; não repete em 7 dias |
| 7 | Adiar 10 minutos | uma notificação só, no horário novo |
| 8 | Capturar pela ação da notificação com app fechado | item aparece na caixa de entrada |
| 9 | Arquivar projeto com tarefas abertas | tarefas continuam existindo |
| 10 | Sair da revisão no passo 3 e voltar | retoma no passo 3 |

---

## 10. Riscos

| Risco | Mitigação |
|---|---|
| Escopo crescer para kanban | lista fechada do que está fora (seção 1) |
| Revisão virar tarefa chata e ser abandonada | 5 min, 4 passos, progresso salvo, sem cobrança |
| Migração quebrar dados reais | teste com banco v1 preenchido antes de instalar |
| Projeto parado virar perseguição | 1 cartão por dia, 7 dias de silêncio por projeto |
| Snapshot divergir da realidade | é retrato por definição; não é recalculado depois |
| Widget exigir licença duvidosa | M5 é opcional e cortável sem afetar o resto |

---

## 11. Status de implementação (v0.3.0+8)

### Entregue

- **Schema v3** com `Projects`, `WeeklyReviews` (mais `currentStep`), `ReviewFocus` e `Tasks.bucket`; migração `from < 3` testada sobre um banco v2 real do emulador (nenhuma tarefa, livro ou página perdida).
- **Projetos** — lista com filtros (Ativos, Parados, Pausados, Concluídos, Arquivados), contador, cartão com resultado, próxima ação e tempo desde a última atividade; detalhe com próxima ação, tarefas, editar, pausar, concluir, arquivar, restaurar e excluir (as tarefas sobrevivem soltas).
- **Caixa de entrada** — captura de uma linha pelo botão "Anotar" da home (e da própria caixa), triagem em quatro decisões (projeto, tarefa, algum dia, lixo), seção "Algum dia" para reativar ou devolver à caixa, e desfazer do lixo.
- **Revisão semanal** — 4 passos (Fechar, Esvaziar, Revisar projetos, Escolher), uma por semana, com retomada no passo salvo, humor 1–5, notas, até 3 prioridades e retrato numérico congelado no fechamento. Histórico por semana abre a revisão correspondente.
- **Home** — prioridades da revisão concluída mais recente, cartão da caixa + revisão, captura rápida e cartão de projeto parado com Capi (Continuar/Pausar/Arquivar), no máximo uma vez por dia e com 7 dias de silêncio por projeto.
- **Testes** — 23/23 verdes; 8 testes novos de DAO cobrem uma revisão por semana, retomada, snapshot imutável, limite de 3 prioridades, captura/triagem, exclusão de projeto e a regra do projeto parado.

### Decisões tomadas durante a implementação

- `WeeklyReviews.currentStep` foi adicionado ao schema para a retomada; as notas também são salvas a cada transição de passo, não só no fechamento.
- O botão flutuante da home virou **Anotar** (caixa de entrada); o editor completo de tarefa (data, repetição) fica no **+** do cabeçalho, no estado vazio e no detalhe do projeto.
- A próxima ação é validada na aplicação: se a tarefa foi concluída ou apagada, o projeto mostra "Sem próxima ação" e pede outra.
- O cartão de projeto parado usa `app_settings` (`stale_card_day` e `stale_snooze_<id>`), sem tabela nova.
- Os filtros de projeto usam `Wrap` para todos os estados ficarem visíveis em telas estreitas.

### Fora desta versão (polimento)

- **Adiar com notificação** e **captura pela ação da notificação** (testes 7 e 8 do plano): o app ainda não tem `flutter_local_notifications` instalado. O adiamento de data já existe no editor de tarefa, mas sem alarme.
- Atalhos de teclado `1`–`4` no passo 2: a triagem é toda por toque.
- Widget de tela inicial (M5 opcional).
- Sincronização entre aparelhos, kanban e qualquer forma de cobrança: continuam explicitamente fora.

### Verificação no emulador

- Instalação por cima da `0.2.1+7` com dados reais: migração v2→v3 sem perda; meta 13/30 e livro preservados.
- Fluxo completo: capturar "Comprar" → triar como tarefa → criar projeto "Organizar" → criar próxima ação "Separar" → revisão 4 passos com humor "Boa" e nota → prioridade na home → fechar, reabrir no passo 3 e retomar → projeto forçado a 30 dias sem atividade → cartão do Capi → Continuar → silêncio.
- `flutter analyze` limpo e `flutter test` 23/23.
- Screenshots em `screenshots/fase3/`.
- APK `0.3.0+8`, 84,2 MB, mesma assinatura das versões anteriores.
