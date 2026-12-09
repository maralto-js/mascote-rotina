# Fase 9 — Polimento, auditoria e registro (1.5.0)

**Objetivo:** fechar a lista de pendências que não bloqueava release, endurecer o
que a auditoria apontou e preparar o registro do pacote para a verificação de
desenvolvedor do Android.

**Status:** entregue na `1.5.0+21` (09/12/2026). Nenhuma dependência nova.

## 1. O que entrou

| Item | Como ficou |
|---|---|
| Atalhos de triagem | com teclado físico, `1` a `4` decidem o item do topo — Projeto, Tarefa, Algum dia, Lixo — na caixa de entrada e no passo de triagem da revisão. O toque continua sendo o caminho principal e, sem item, as teclas não fazem nada (`TriageShortcutScope`, `triageChoiceFor`) |
| Captura pela notificação | já existia desde a `0.6.0`: a ação `capture` do resumo e dos lembretes abre a captura rápida com `showsUserInterface`. A lista de pendências estava desatualizada; agora está corrigida |
| Backup automático do Android | desligado (`android:allowBackup="false"`). O banco deixa de ir para o Google Drive e de entrar na migração automática; a troca de aparelho passa a ser pelo arquivo exportado |
| Assinatura de release | o Gradle falha em `validateSigningRelease` quando `android/key.properties` não existe, em vez de assinar o release com a chave de debug |
| Política de privacidade | [`docs/PRIVACIDADE.md`](../PRIVACIDADE.md): o que fica no aparelho, cada permissão com motivo, backup e exclusão |
| Widget de tela inicial | fora de escopo: exigiria dependência nova, contra a regra de custo zero |

## 2. Auditoria de segurança

Rodei o *App Store Compliance Playbook* (guard, `agent-os/hooks/`) contra o
projeto Android: **CLEAR, 0 riscos críticos**, 5 altos e 2 médios triados um a um.

| Achado | Veredito | Ação |
|---|---|---|
| `ANDROID-R8-OPTIMIZATION-MISSING` (alto) | falso positivo do scanner, que procura `minifyEnabled` no Gradle | o R8 roda: `usage.txt` de 1,1 MB, `mapping.txt`/`mapping.prt` em `build/app/outputs/mapping/release/` e classes internas ofuscadas no dex (`FlutterLocalNotificationsPlugin$a`) |
| `GOOGLE-MISSING-PRIVACY-POLICY` (alto) | real | criada a política em `docs/PRIVACIDADE.md` |
| `BOTH-SECURE-STORAGE` (alto) | falso positivo | o app não guarda credencial; `shared_prefs` só tem o cache do plugin de notificações (`notification_plugin_cache.xml`, `scheduled_notifications.xml`) |
| `ANDROID-OVERLAY-TAPJACKING` (alto) | intencional | `SYSTEM_ALERT_WINDOW` é o que permite abrir a tela de bloqueio por cima do app distraente no Modo foco; a saída de emergência fica visível na própria tela |
| `ANDROID-RUNTIME-PERMISSIONS` (alto) | verificado | cada permissão sensível é pedida no momento do uso e justificada na política; nada é pedido na primeira abertura |
| `FLUTTER-NO-IOS-RUNNER-FOUND` (médio) | não se aplica | projeto só Android |
| `GOOGLE-12-TESTER-RULE` (médio) | não se aplica | não há Play Store no caminho |

Verificações manuais no APK final:

- permissões: `PACKAGE_USAGE_STATS`, `SYSTEM_ALERT_WINDOW`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS`,
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE` —
  **sem `INTERNET`**, então nenhum dado pode sair do processo;
- componentes: só `MainActivity` é `exported` (launcher). Serviço, overlay e
  receivers ficam `exported="false"`;
- importação de backup: valida `PRAGMA user_version` e `PRAGMA quick_check`
  antes de trocar o banco, com volta ao anterior em caso de erro;
- segredos: varredura do APK por chaves (`AIza…`, `sk-…`, `ghp_…`, `BEGIN PRIVATE KEY`)
  não achou nada; a keystore e o `mapping` vivem em `~/keys`, fora do git;
- assinatura: esquema v2 com a chave do projeto
  (`SHA-256 fa29c8396de83ddc23e564bcdf8aefc0c0902b1ad8de45632d110d8dfd8c270c`).

## 3. Otimização

| Medida | Resultado |
|---|---|
| APK arm64-v8a | 30.429.045 bytes — 12 bytes a mais que a 1.4.0 |
| Composição | `libflutter` 10,8 MB · `libapp` 8,9 MB · `libpdfium` 6,3 MB · `libsqlite3` 1,7 MB · assets 736 KB · `res` 208 KB |
| R8 | ativo, com remoção (1,1 MB de `usage.txt`) e ofuscação parcial |
| ABI | `--split-per-abi`: o celular baixa 30 MB em vez de 62 MB somados |
| Sem dependência nova | `pubspec.yaml` só mudou a versão |
| Fluidez | **não medida de forma confiável**: `dumpsys gfxinfo` reporta 0 frames do Flutter e o emulador roda com GPU por software. Fica para o G17 (Perfetto ou `flutter run --profile`) |
| Abertura | 8,4–11,1 s no emulador com SwiftShader e System UI instável; número não representa o aparelho |

## 4. Testes funcionais (clique a clique, no emulador API 36)

| Fluxo | Resultado |
|---|---|
| Quatro abas, claro e escuro | ok, cabeçalho e barra do sistema coerentes |
| Criar tarefa com data de hoje (editor) | ok: "Comprar cafe · hoje · 09:00" |
| Concluir tarefa | ok: card vira "Tudo feito", 2 de 2, Capi feliz e fala "Concluída. Eu vi, viu?" |
| Criar projeto e abrir detalhe | ok: "Site pessoal", aviso âmbar de "Sem próxima ação" |
| Criar tarefa dentro do projeto | ok: aparece em "Tarefas do projeto" |
| Captura rápida pela caixa de entrada | ok: item entra na caixa, contador "1 item esperando" |
| Atalho `3` com teclado físico | ok: item foi para "Algum dia · 1" |
| Atalho `4` com teclado físico | ok: "Teste lixo" descartado, snackbar com "Desfazer" |
| Desfazer | ok: item voltou para a caixa |
| Importar PDF pelo seletor (SAF) | ok: 24 páginas, capa renderizada, 3 capítulos no sumário |
| Leitor | ok: página 13 de 24 pelo diálogo de salto, 14 por gesto vertical, 52% |
| Contagem de páginas | ok: páginas 1, 13 e 14 contadas → "3 de 20" na meta |
| Modo foco | ok: estados de permissão e intents abrem a tela certa do sistema |
| Ajustes | ok: "Versão 1.5.0 · banco v4" |
| Exportar backup | ok: arquivo no Downloads e "Último backup: 9 dez 2026, 03:25" |
| Abrir importação de backup | ok: seletor abre; a troca de banco em si não foi concluída neste teste |
| Notificação do resumo | ok: "Tudo feito hoje ✓" + "Leitura: 0 de 20 páginas" |
| Ação "Anotar" na notificação | ok: abriu o app direto na captura rápida |
| Dados após queda do emulador | ok: tarefas, projeto, caixa e Capi voltaram iguais |

Limites deste teste: importação de backup não foi concluída; leitura de PDF com
imagem pesada, senha e rotação continuam na lista do G17; a fluidez fica para o
aparelho.

## 5. O que ficou para depois

- **Registro no Android Developer Console** — passo a passo em
  [`Registro-Developer-Android.md`](Registro-Developer-Android.md); depende da
  conta Google e da verificação em duas etapas.
- Widget de tela inicial (dependência nova).
- Medições reais no G17: abertura, fluidez, bateria em 30 min de leitura,
  TalkBack e os 14 dias de uso.

APK arm64-v8a: 30.429.045 bytes (versionCode 2021), SHA-256
`9bfc91b3d8d22a05a724334e8678c77a19db61cb59fad024a6f771ffe1a2557b`;
`mapping.txt` e `mapping.prt` em `~/keys/mapping-1.5.0.*`.
