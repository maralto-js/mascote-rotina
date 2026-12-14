# Fase 10 — Avisos antecipados e exclusão visível (1.6.0)

**Objetivo:** avisar 1 hora e 30 minutos antes do horário da tarefa e dar um
jeito óbvio de apagar tarefa — o swipe existia, mas ninguém adivinha um gesto.

**Status:** entregue na `1.6.0+22` (14/12/2026). Nenhuma dependência nova,
nenhuma permissão nova.

## 1. O que entrou

| Item | Como ficou |
|---|---|
| Aviso 1 h antes | notificação silenciosa "Em 1 hora.", título da tarefa, toque abre a tarefa |
| Aviso 30 min antes | idem, "Em 30 minutos." |
| Ajuste | Ajustes → Notificações → **Avisar antes** (ligado por padrão). Desligado, fica só o lembrete no horário exato |
| Excluir tarefa | botão de lixeira no cabeçalho do editor, com confirmação e **Desfazer** no snackbar |
| Onde funciona | tarefas da aba Tarefas, do detalhe de projeto e da caixa de entrada (o editor é o mesmo); o swipe para excluir continua |

O aviso na hora continua como era: alta prioridade, "Adiar 10 min" e "Anotar".
Os antecipados usam canal próprio (`early`), sem som nem vibração, para não
transformar um dia normal em três alarmes por tarefa.

## 2. Regras

- Só tarefa com **data e hora** ganha os três avisos. "Hoje" sem mexer na hora
  assume 09:00, como antes.
- Aviso cujo horário já passou é descartado: tarefa para daqui 40 minutos ganha
  o de 30 min e o da hora, não o de 1 h.
- Concluir, excluir ou adiar cancela os três e reagenda o que ainda faz sentido.
- Agendamento segue **inexato** (`inexactAllowWhileIdle`, sem
  `SCHEDULE_EXACT_ALARM`): em Doze pode atrasar alguns minutos. É o mesmo
  contrato do lembrete na hora.
- Trocar o switch reancora tudo na hora; não precisa esperar a próxima abertura.

## 3. Exclusão

- O botão só aparece ao **editar** uma tarefa existente (tarefa nova não tem o
  que excluir).
- Confirmação com o título, ação destrutiva em vermelho e aviso de que a tarefa
  sai da lista.
- **Desfazer** recria a tarefa com título, notas, data/hora, repetição, projeto
  e estado de conclusão. O id muda; nada fora do banco guarda o id antigo.
- O swipe para a esquerda continua funcionando nas duas listas.

## 4. Testes

- `test/task_delete_test.dart`: botão presente ao editar, confirmação, exclusão,
  Desfazer devolvendo o conteúdo, e ausência do botão em tarefa nova.
- `test/notifications_test.dart`: leads de 1 h e 30 min, ids estáveis fora das
  faixas do lembrete na hora e do resumo, sem colisão entre os dois leads.
- Suíte total: **67/67**; `flutter analyze` limpo.
- No emulador API 36: excluir e desfazer uma tarefa pela folha de edição; desligar
  "Avisar antes" em Ajustes deixou só o alarme das 09:00, religar devolveu
  08:00, 08:30 e 09:00 (`dumpsys alarm`, `origWhen`).

## 5. O que ficou para depois

- Medir no G17 se o aviso de 30 min chega perto do horário com a tela apagada.
- Registro no Developer Console (conta e 2FA do dono do app).

APK arm64-v8a: 30.429.045 bytes (versionCode 2022), SHA-256
`3f9fb288e333aa37b124da76a37b132063147ebf4e83b00eaf99e792b8f3c989`;
`mapping.txt` e `mapping.prt` em `~/keys/mapping-1.6.0.*`.

## 6. Correção na 1.6.1: repetição ao concluir

**Problema:** o editor gravava `repeatKind`/`repeatDays` e o cartão mostrava
"Diária"/"Semanal", mas nada lia esses campos ao concluir — a tarefa ia para as
concluídas e não voltava.

**Correção:** `TaskDao.setCompleted` agora cria a próxima ocorrência quando a
tarefa concluída tem repetição, com o mesmo título, notas, projeto e regra:

| Regra | Próxima data |
|---|---|
| Diária | `dueAt + 1 dia` |
| Semanal com dias | próximo dia marcado (1 = seg … 7 = dom) |
| Semanal sem dias | `+7 dias` |
| Mensal | mesmo dia no mês seguinte; 31 vira 28/29 em mês curto |

- A concluída fica no histórico; a nova entra como aberta e o aviso é reagendado
  (a conclusão espera o banco gravar antes de sincronizar as notificações).
- Tarefa atrasada pula para a primeira data depois de agora, não para ontem.
- Concluir → reabrir → concluir de novo não duplica a próxima (checagem por
  título, data, regra e projeto).
- Sem `dueAt`, a base é 09:00 de hoje; a ocorrência seguinte nasce com data.
- 7 testes novos em `test/task_dao_test.dart`; suíte em **74/74**.

APK arm64-v8a da `1.6.1`: 30.429.045 bytes (versionCode 2023), SHA-256
`b95871a3cbb0a59062411eaa953140900df9be3f324418f9fbae1f1ca6bd3b29`;
`mapping.txt` e `mapping.prt` em `~/keys/mapping-1.6.1.*`.

