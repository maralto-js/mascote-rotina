# Plano mestre — app de rotina com mascote

**Regra dura do projeto:** custo recorrente **zero**. Nada de assinatura, nada de crédito de API pago, nada de loja paga.

Legenda: **[V]** verificado em fonte oficial · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 1. Índice dos arquivos

| Arquivo | Conteúdo | Status |
|---|---|---|
| `00-Roadmap-e-Custos.md` | este documento: índice, arquitetura, custos | pronto |
| `Fase-0-Ambiente.md` | toolchain, projeto, keystore, primeiro APK | pronto |
| `Fase-1-v0.1.md` | tarefas, lembretes, Capi, saúde dos lembretes | pronto |
| `Fase-2-Biblioteca-Leitor-PDF.md` | importação, leitor, `page_reads`, já lidos | pronto |
| `Fase-3-Projetos-Revisao-Semanal.md` | projetos, captura, revisão de 5 min | pronto |
| `Fase-4-Modo-Foco.md` | bloqueio ativado por você, 20 páginas | pronto |
| `Fase-5-IA-Opcional.md` | Gemini opcional, com portão de decisão | pronto (cortável) |
| `Fase-6-Release.md` | backup, acessibilidade, assinatura, 14 dias | pronto |
| `Fase-7-Capi-Vivo.md` | rig 2D, olhar, reações e toque | pronto na `1.2.0+16`; fala na `1.2.1` |
| `Fase-8-Coerencia-Visual.md` | cabeçalho, barra do sistema, brilho e ícones | pronto na `1.3.0+17` |
| `Fase-9-Polimento-e-Auditoria.md` | atalhos de triagem, auditoria de segurança, otimização e registro do pacote | pronto na `1.5.0+21` |
| `Fase-10-Avisos-e-Exclusao.md` | avisos 1 h/30 min antes e exclusão com Desfazer no editor | pronto na `1.6.0+22` |
| `Registro-Developer-Android.md` | verificação de desenvolvedor do Android (conta limitada, gratuita) | passo a passo pronto; falta a conta |
| `../PRIVACIDADE.md` | o que fica no aparelho, permissões e backup | pronto na `1.5.0+21` |
| `Mascote-Capi.md` | identidade, estados, animação em Flutter | aprovado |

---

## 2. Roadmap

| Fase | Entrega | Versão | Duração | Depende de |
|---|---|---|---|---|
| 0 | Ambiente, projeto, keystore | — | 1 dia | — |
| 1 | Tarefas + lembretes + mascote | **v0.1** | 10-12 dias | 0 |
| 2 | Biblioteca PDF + leitor + 20 páginas | **v0.2** | 12-15 dias | 1 |
| 3 | Projetos + revisão semanal | **v0.3** | 5-7 dias | 1 |
| 4 | Modo foco (bloqueio) | **v0.4** | 2-3 semanas | 2 |
| 5 | IA opcional | v0.5 | 1 semana | 3 e 4 |
| 6 | Polimento + release | **v1.0** | 1 semana | todas |
| 7 | Capi vivo (opcional) | **v1.2** | 3-5 dias | 6 |
| 8 | Coerência visual (opcional) | **v1.3** | 1 dia | 6 |
| 9 | Polimento, auditoria e registro (opcional) | **v1.5** | 1 dia | 6 |
| 10 | Avisos antecipados e exclusão visível | **v1.6** | 1 dia | 6 |

**Total: 9 a 11 semanas em tempo parcial** (≈ 2 meses e meio); as fases 7 e 8 são opcionais e somam 4 a 6 dias. A Fase 3 pode rodar em paralelo com a 2, mas a 4 só faz sentido depois que o leitor e a contagem de páginas existirem de verdade.

**Caminho crítico:** 0 → 1 → 2 → 4 → 6. Se o tempo apertar, a Fase 5 é a primeira a cair, e a 3 pode esperar. A Fase 7 é o polimento que transforma o mascote em companheiro animado — entra depois do v1.0, sem segurar o release.

---

## 3. Arquitetura (vale para todas as fases)

| Decisão | Escolha | Motivo |
|---|---|---|
| Estado | **streams do Drift + `StreamBuilder`**; `setState` para estado efêmero | sem pacote de estado; uma fonte de verdade |
| Navegação | `Navigator` 1.0 com rotas nomeadas | app pequeno; `go_router` não paga o custo |
| Camadas | `features/<área>/` com repositório + DAO; sem camada de entidade separada | linhas do Drift são os modelos |
| Banco | Drift, **um banco**, `schemaVersion` incrementa por fase | migração testada, sem banco paralelo |
| Erros | exceção capturada na borda do repositório, convertida em mensagem | nenhum erro cru na tela |
| Tempo | `Clock` injetável | testar datas sem esperar |
| Segredos | nenhum no APK | regra global |
| Tema | tokens de cor e espaçamento | claro/escuro sem cor solta |
| Mascote | `MascotPresenter` + Capi em `CustomPainter` | trocar visual sem tocar em regra |

### 3.1 Estrutura de pastas alvo (v1.0)

```
lib/
  main.dart                 # bootstrap: tz, DB, notificações, foco
  app.dart                  # MaterialApp, temas, rotas
  core/
    db/                     # app_database + tables + daos
    ids.dart
    time/clock.dart
    theme/tokens.dart
    backup/                 # exportar/importar (Fase 6)
  features/
    home/
    tasks/
    reminders/
    projects/
    review/
    library/                # importação, biblioteca, mapa de páginas
    reader/                 # pdfrx
    focus/                  # MethodChannel + overlay
    mascot/
    settings/
android/
  app/src/main/kotlin/.../FocusBlockerService.kt
  app/src/main/kotlin/.../LockOverlayActivity.kt
```

### 3.2 Evolução do schema

| Versão | Fase | Tabelas |
|---|---|---|
| v1 | 1 | `tasks`, `app_settings`, `notification_log` |
| v2 | 2 | `books`, `chapters`, `reading_sessions`, `page_reads`, `book_reads` |
| v3 | 3 | `projects`, `weekly_reviews`, `review_focus` + coluna `tasks.bucket` |

Fase 4 não cria tabela: usa `page_reads` e `app_settings`. Fase 5 não cria tabela: usa `app_settings`. Fase 6 não cria tabela: exporta o banco inteiro.

**Regra:** cada fase que muda o schema inclui teste de migração com banco da versão anterior **preenchido**, não vazio.

---

## 4. Custo real de cada peça

| Item | Custo | Fonte |
|---|---|---|
| Flutter, Dart, Android Studio | R$ 0 | — |
| drift, pdfrx, file_picker, flutter_svg, crypto | R$ 0 — MIT **[V]** | licenças dos repositórios |
| PDFium (motor do pdfrx) | R$ 0 — BSD | — |
| flutter_local_notifications | R$ 0 — open source | — |
| Firebase AI Logic + Gemini Developer API | R$ 0 na camada gratuita **[V]** | docs do AI Logic: "at no cost" |
| Google Drive (leitura via seletor do sistema) | R$ 0 | SAF, sem OAuth **[V]** |
| Android Developer Console, distribuição limitada | R$ 0, até **50 aparelhos**, sem documento **[V]** | developer.android.com/developer-verification |
| Google Play Console | **US$ 25 uma vez** | evitar: distribuir só por APK |

---

## 5. As três armadilhas do "grátis"

**1. Rive mostra splash screen no plano gratuito.**
"On the Free plan, exported files play a Rive splash screen" **[V: rive.app docs]**; remover exige Cadet, US$ 9/mês **[V: rive.app/pricing]**.
→ **Rive está fora.** Capi é animado em Flutter nativo. Ver `Mascote-Capi.md`.

**2. Publicar na Play custa US$ 25 uma vez.**
Fora da Play não custa nada, e a conta de distribuição limitada cobre até 50 aparelhos **[V]**.

**3. Arte e animação custam tempo, não dinheiro.**
Sem artista, o mascote precisa ser construído de forma que você consiga manter. Vetor em código resolve isso e é o que permite animar de graça. A geração de imagens por IA falhou por falta de saldo — e não é necessária.

---

## 6. Correções ao plano original

| Plano original | Verificado |
|---|---|
| Conta de distribuição limitada: 20 aparelhos | **50 aparelhos** **[V]** |
| Mascote em Rive na Fase 7 | **Fora**, por causa do splash no plano grátis **[V]** |
| Livros via Open Library | **Fora** — PDFs importados pelo usuário |
| Meta: 1 capítulo por dia | **20 páginas por dia** |
| Fase 2B com bloqueio no meio | Bloqueio é fase própria, depois do leitor existir |
| Bloqueio de dia inteiro ou por janela | **Ativado manualmente ao começar a ler** |
| Drive exigiria OAuth | **Seletor do sistema já resolve** (nível A) |

---

## 7. Regras que valem para todas as fases

- **Nenhum segredo no APK.** Chaves só em serviço; o APK é legível por qualquer um.
- **Permissões mínimas.** Só o que a fase usa de fato; revisar a cada release.
- **Toda ação por gesto tem alternativa por botão.**
- **Contraste ≥ 4,5:1**, alvo de toque ≥ 48 dp, fonte em `sp`.
- **Animar apenas `transform`/`opacity`/`filter`**; respeitar "reduzir animações".
- **Nada de cobrança silenciosa:** sem billing configurado, sem cartão.
- **Offline first:** só a Fase 5 usa rede, e é opcional.
- **Antes de adicionar pacote:** conferir última publicação e licença no pub.dev.
- **Aceite é no G17 físico.** Emulador não conta.

---

## 8. Definição de pronto (por fase)

Uma fase só termina quando **todas** as condições valem:

1. Critério de saída da fase cumprido no aparelho real.
2. `flutter analyze` sem erro.
3. Testes da fase verdes.
4. Migração testada com banco da versão anterior.
5. Nenhuma funcionalidade da fase anterior quebrada.
6. Uma frase registrada: o que ficou fora e por quê.

---

## 9. Riscos globais

| Risco | Mitigação |
|---|---|
| Lembretes mortos por economia de bateria (maior risco técnico) | tela "Saúde dos lembretes", teste após reiniciar |
| Memória em HQ grande no G17 | 32 MB de cache, progressive loading, um documento por vez |
| Perder todos os dados ao trocar de celular | exportação do banco + lembrete mensal (Fase 6) |
| Perder a keystore | backup em dois lugares desde a Fase 0 |
| Escopo crescer e o app nunca sair | fases com critério de saída; lista explícita do que está fora |
| Regras de instalação de APK mudarem em 2027 | registrar o app na conta limitada agora |
| IA gratuita mudar de termos ou preço | IA é opcional; Camada 0 é o produto |
| Bloqueio virar armadilha e ser desinstalado | "Encerrar sessão" sempre visível + passe de 5 minutos |

---

## 10. Polimento pendente (registrado na 0.3.0)

Itens conscientemente deixados fora das fases e que entram no polimento, sem bloquear a próxima fase:

| Item | Origem | Por que ficou fora | Onde entra |
|---|---|---|---|
| Adiar tarefa **com alarme** (o adiamento de data já existe) | Fase 1 | entregue em 0.6.0: ação "Adiar 10 min" na notificação reagenda a tarefa e o alarme | feito |
| **Captura pela ação da notificação** ("Anotar" direto da gaveta) | Fase 1/3 | entregue em 0.6.0: a ação `capture` abre a captura rápida | feito |
| Atalhos de teclado `1`–`4` na triagem da revisão | Fase 3 | entregue em 1.5.0: tecla física decide o item do topo, na caixa e na revisão; o toque continua sendo o caminho principal | feito |
| Widget de tela inicial (M5 opcional) | Fase 3 | dependência extra e licença a conferir; conveniência | polimento |
| Lembrete mensal de backup | Fase 6 | entregue com as notificações agendadas (0.6.0) | feito |
| Verificação de desenvolvedor do Android | Fase 9 | exige conta Google e 2FA; passo a passo em `Registro-Developer-Android.md` | ação sua |

Regra: nada desta lista vira bloqueio de release. Se um item for feito, sai daqui e entra no README da versão.

## 11. Convenção de entrega

- Toda versão publicada tem release no GitHub **e** o APK commitado em `apk/mascote-rotina-<versão>.apk`, com SHA-256 registrado em `apk/README.md`.
- O APK é o mesmo arquivo assinado que vai para o celular; não há build separado.
- Instalar por cima mantém os dados porque a keystore não muda desde a 0.1.0.
