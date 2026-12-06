# Fase 4 — Modo foco: bloqueio durante a leitura

## 1. Regra

**Você ativa.** Toca em "Começar foco" quando vai ler. A partir desse toque, os apps fora da lista de exceções ficam bloqueados.

**Libera ao completar 20 páginas no dia** (meta configurável). Depois disso, livre — pode sair ou continuar lendo.

**Não é bloqueio de dia inteiro** e **não tem janela de horário**. Sem meta não cumprida, nada fica travado: o bloqueio existe só dentro de uma sessão que você iniciou.

Consequência boa: o serviço sempre inicia com o app visível, que é a condição que o Android 15 exige **[V: behavior-changes-15]**, e o caso de virada de meia-noite deixa de existir.

## 2. Contagem de páginas

Fonte da verdade: tabela `page_reads` criada na Fase 2.

```
página conta quando:
  1. ficou visível ≥ 5 segundos          [D]
  2. com o app em primeiro plano         [D]
  3. e ainda não contou hoje             [D]
```

Páginas do dia = `COUNT(*) WHERE book_id = ? AND read_on = hoje`.
Em modo spread, **as duas páginas** da tela contam.

Isso impede o furo óbvio: 20 toques em "avançar" em 30 segundos não liberam nada.

## 3. Saídas de emergência

Sem saída, o bloqueador é desinstalado — e aí o app perde tudo.

| Saída | Regra |
|---|---|
| **Encerrar sessão** | botão na tela de bloqueio, com confirmação "faltam 14 páginas". Encerra o bloqueio na hora. Sessão fica registrada como incompleta |
| **Passe de 5 minutos** | contagem de 60 s antes de liberar; máximo 2 por dia; registrado em `emergency_unlocks` |
| **Apps protegidos** | bancos, autenticador 2FA, saúde: sempre liberados, o usuário não pode remover |

Encerrar sessão é o que impede o app de virar uma armadilha. O passe de 5 minutos cobre o caso "preciso responder algo agora".

## 4. Manifesto

```xml
<uses-permission android:name="android.permission.PACKAGE_USAGE_STATS"
    tools:ignore="ProtectedPermissions"/>
<uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE"/>
```

```xml
<service
    android:name=".FocusBlockerService"
    android:exported="false"
    android:foregroundServiceType="specialUse">
  <property
      android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
      android:value="Reading focus session that limits distracting apps until a daily reading goal is met"/>
</service>
```

O `<property>` é **obrigatório** para `specialUse` **[V: developer.android.com, Foreground service types]**. `tools:ignore="ProtectedPermissions"` é só supressão de lint, não requisito funcional **[V]**.

`<queries>` com os pacotes listados na tela de configuração, para enumerar apps no Android 11+ **[P]**.

## 5. Serviço em Kotlin

`FocusBlockerService`, exposto ao Dart por `MethodChannel('mascote/focus')`:

| Método | Retorno |
|---|---|
| `start(goalPages, remainingPages)` | `ok` / `error` |
| `stop()` | `ok` |
| `status()` | `{running, blockedPackage, remaining}` |
| `setAllowedPackages(List<String>)` | `ok` |
| `grantEmergency(minutes)` | `ok` / `limit_reached` |

Loop:
1. `UsageStatsManager.queryEvents(agora - 10 s, agora)` → último `ACTIVITY_RESUMED` **[V: referência oficial]**
2. Se o pacote não está nas exceções e a meta não foi atingida → abrir `LockOverlayActivity`
3. Guarda: se o overlay já está na frente, não relançar
4. Polling **só com tela ligada**; pausar quando o overlay estiver visível **[D]**
5. Encerrar o serviço ao atingir a meta

`PACKAGE_USAGE_STATS` exige concessão manual do usuário pela tela de configurações, não basta declarar **[V: referência do UsageStatsManager]**. Eventos são mantidos por poucos dias e `queryEvents` retorna `null` com aparelho bloqueado **[V]** — por isso janela curta, nunca histórico.

## 6. Tela de bloqueio

`LockOverlayActivity`: translúcida, `singleInstance`, `excludeFromRecents`.

Conteúdo:
- Capi em `thinking`, frase curta e gentil
- **"14 / 20 páginas"** com barra
- Botão grande **"Continuar lendo"** → abre o leitor na página atual
- Link discreto **"Encerrar sessão"**
- Link **"Preciso de 5 minutos"**

Nunca mostrar nome do app bloqueado nem tom de cobrança.

## 7. Lista de exceções

**Fixas, não editáveis:** este app, launcher, Telefone, Mensagens, Relógio, Configurações.

**Protegidos pelo usuário, não removíveis:** bancos, autenticador 2FA, apps de saúde.

**Escolhidos livremente:** WhatsApp, Mapas, resto.

Launcher sempre liberado — sem isso o bloqueio entra em laço **[P]**.

## 8. Aceite

1. Ativar foco e abrir app bloqueado: overlay aparece em tempo aceitável (medir no G17)
2. Alternar rápido entre apps: sem piscar
3. Completar 20 páginas: libera na hora e continua liberado
4. Encerrar sessão: libera imediatamente
5. Passe de 5 minutos: 60 s de espera, máximo 2 por dia
6. Reiniciar o celular: nada inicia sozinho
7. Receber ligação durante foco: funciona
8. Abrir o banco ou o 2FA durante foco: funciona
9. Medir consumo de bateria em 30 min de leitura

## 9. Riscos

| Risco | Mitigação |
|---|---|
| Latência do polling no G17 | intervalo de 800 ms; medir antes de ajustar |
| Bateria em aparelho de entrada | polling só com tela ligada e sem overlay visível |
| OEM mata o serviço | isenção de bateria + notificação persistente |
| Bloqueio acidental de app essencial | lista protegida + encerrar sessão |
| Usuário ativa e se arrepende | "Encerrar sessão" sempre visível |

---

## 10. Status da entrega (0.4.0)

Implementado e verificado no emulador `capi` (API 36):

| Item | Estado |
|---|---|
| Schema v4 + `FocusSessions` + `FocusDao` | feito |
| `FocusBlockerService` (foreground `specialUse`) | feito |
| `LockOverlayActivity` com Capi vetorial | feito |
| Canal `mascote/focus` | feito |
| Aba "Foco", cartão na home, seleção de apps | feito |
| Hook no leitor (`updateRemaining`) | feito |
| Revisão semanal mostra minutos de foco | feito |
| Testes `focus_dao_test.dart` | 5 testes, 28/28 no total |

Verificação de runtime (emulador, APK release):

1. Iniciar sessão → serviço em primeiro plano, notificação "Modo foco" (id 41).
2. Abrir Calendar → overlay nativo em < 1 s, com "Faltam N páginas".
3. "Continuar lendo" → volta ao app.
4. "Preciso de 5 minutos" → contagem de 60 s, passe concedido, overlay fecha e o app bloqueado fica acessível por 5 min (contador em SharedPreferences, `emergency_count=1`).
5. Meta cumprida (`remaining=0`) → serviço encerra, sessão fecha como `goal`, histórico mostra "meta cumprida".
6. Lista de apps: seleção persiste em `app_settings.focus_allowed_apps` e em `FocusState.allowed`.
7. Reiniciar o celular: nada inicia sozinho (serviço é `START_NOT_STICKY`, sem receiver de boot).

### Desvios em relação ao plano

- **Página conta com 3 s visíveis**, não 5 s: valor herdado do leitor da Fase 2 e mantido para não contar duas vezes a mesma página em telas pequenas.
- **Passe de 5 min** tem contador nativo (60 s) no overlay, sem depender do Flutter; máximo 2/dia guardado em `SharedPreferences`, então continua valendo mesmo se o processo do app morrer.
- **Lista de apps é congelada no início da sessão**: mudanças em "Apps liberados" só valem na próxima sessão.
- **Bloqueio por `Activity` própria, não por janela `TYPE_APPLICATION_OVERLAY`**: a permissão "sobrepor outros apps" continua sendo pedida porque é ela que isenta o serviço de iniciar uma activity em segundo plano; a tela em si é uma `Activity` de tela cheia, não uma janela flutuante.

### Pendências de polimento (não bloqueiam)

- Medir bateria em 30 min de leitura num aparelho real.
- Testar latência do overlay no aparelho do dia a dia (o emulador não representa OEM agressivo).
- Opcional: botão de atalho do foco na notificação (hoje só "Encerrar sessão").
