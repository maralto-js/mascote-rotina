# Privacidade

**Resumo:** o Mascote não tem conta, não tem anúncio, não tem análise de uso e
não tem permissão de internet. Tudo o que você escreve ou lê fica no banco
SQLite do aparelho.

Vale para a versão `1.5.0+21` e seguintes.

## O que fica no aparelho

| Dado | Onde | Sai do aparelho? |
|---|---|---|
| Tarefas, projetos, prioridades, revisões | `files/mascote.sqlite` (banco do app) | não |
| Páginas lidas, histórico de leitura, sessões de foco | `files/mascote.sqlite` | não |
| Preferências (meta de leitura, canais, humor) | `files/mascote.sqlite` | não |
| PDFs, HQs e capas | onde o arquivo já estava (Drive, Downloads, cartão SD) | não — o app só guarda o caminho |
| Backup exportado | o arquivo que você mesmo salva | só quando você manda |

O APK **não declara `android.permission.INTERNET`**. Sem essa permissão o
processo não abre socket: não existe telemetria, crash reporting remoto,
sincronização ou chamada de API — nem por acidente.

## Permissões e por quê

| Permissão | Para quê | Quando é pedida |
|---|---|---|
| `POST_NOTIFICATIONS` | lembretes de tarefa e o resumo do dia | ao abrir Ajustes de notificação |
| `RECEIVE_BOOT_COMPLETED` | o Android reagenda lembretes que já existiam depois de reiniciar; o app não inicia sozinho | na instalação |
| `PACKAGE_USAGE_STATS` | o Modo foco saber qual app está na frente | ao ligar o Modo foco, pelas configurações do sistema |
| `SYSTEM_ALERT_WINDOW` | desenhar a tela de bloqueio do Modo foco sobre o app distraente | ao ligar o Modo foco |
| `FOREGROUND_SERVICE` / `_SPECIAL_USE` | manter a sessão de foco viva com notificação visível | ao iniciar a sessão |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | evitar que a economia de bateria mate a sessão de foco | opcional, no Modo foco |

Nenhuma permissão dá acesso a contatos, localização, câmera, microfone, SMS,
call log, saúde ou arquivos fora do que o seletor do sistema entregar.

## Backup

- O backup é **manual**: Ajustes → Exportar backup gera um arquivo do banco e
  você escolhe onde salvar (inclusive no Drive, pelo seletor do sistema).
- Desde a `1.5.0`, o backup automático do Android está desligado
  (`android:allowBackup="false"`). O banco não é copiado para o Google Drive e
  não entra na migração automática de aparelho; para trocar de celular, importe
  o arquivo exportado.
- O backup mensal é só um lembrete local; ele não envia nada.

## Exclusão

- Apagar uma tarefa ou um livro remove os registros correspondentes.
- Desinstalar o app apaga o banco e as preferências. Os PDFs continuam onde
  estavam, porque nunca foram copiados.
- Backups exportados ficam sob sua guarda; apague-os onde os salvou.

## Crianças e anúncios

O app não tem anúncio, compra, assinatura, rastreador ou SDK de terceiro com
coleta. Não é dirigido a crianças e não coleta dados de ninguém.

## Mudanças

Qualquer mudança nesta política entra no `README.md` da versão correspondente,
com o motivo. O histórico fica no Git do repositório.

## Contato

Repositório privado de uso pessoal: <https://github.com/maralto-js/mascote-rotina/issues>.
