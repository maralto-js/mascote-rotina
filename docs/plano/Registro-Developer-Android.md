# Registro no Android Developer Console

**Revisado em 09/12/2026** contra a documentação oficial (as páginas indicam
"last updated" entre junho e novembro de 2026). O que mudou em relação à
primeira versão deste documento está marcado com **atualizado**.

## Linha do tempo (o que já vale e o que ainda vem)

| Data | O que acontece |
|---|---|
| 30/09/2026 | entra em vigor para apps instalados pelas **lojas participantes** no Brasil, Indonésia, Singapura e Tailândia. Pacote não registrado deixa de instalar **por essas lojas** |
| agosto/2026 | "advanced flow" disponível: o usuário libera uma vez a instalação de apps de desenvolvedores não verificados, com espera de 24 h e biometria/PIN |
| 2027 | exigência global, incluindo instalação fora de loja |

**Atualizado:** o prazo de 30/09/2026 não bloqueia download direto nem loja fora
da lista. Instalação por `adb` continua livre, sempre, sem registro e sem espera.
O risco real é a onda global de 2027 e a atualização de um app não registrado
pelo gerenciador de arquivos quando o advanced flow estiver desligado.

Vale para aparelhos certificados com **Android 8 (API 26) ou superior**, entregue
via Google Play Services.

Fontes (consultadas em 09/12/2026):

- <https://developer.android.com/developer-verification>
- <https://developer.android.com/developer-verification/guides/android-developer-console>
- <https://developer.android.com/developer-verification/guides/limited-distribution>
- <https://developer.android.com/developer-verification/guides/faq>

## O que muda na prática para este app

| Situação | Hoje (dez/2026) | 2027 |
|---|---|---|
| `adb install` | funciona sempre, sem registro | idem |
| Instalar o APK pelo gerenciador de arquivos | funciona; se um dia pedir, é o advanced flow | exige pacote registrado (ou advanced flow) |
| Loja participante | exige registro desde 30/09/2026 | mesma regra, no mundo todo |

Conclusão: nada quebra hoje no G17; registrar o pacote agora evita o bloqueio
da onda global e transforma o "Install Anyway" em instalação normal.

## Caminho recomendado: conta de distribuição limitada

| Item | Conta limitada | Conta completa |
|---|---|---|
| Preço | **grátis** | US$ 25 uma vez |
| Documento de identidade | **não pede** | pede |
| Limite | **50 aparelhos** autorizados por QR/link | sem limite |
| Registro do pacote | sim | sim |
| Conversão | pode virar completa depois | não volta para limitada |

Precisa de: conta Google, **verificação em duas etapas ligada**, **perfil de
pagamentos do Google** vinculado (só para nome/endereço legal) e um e-mail de
contato. Nada de documento do governo.

## O que já está pronto neste repositório

| Dado exigido pelo console | Valor |
|---|---|
| Nome do pacote | `br.maraltinho.mascote_rotina` |
| SHA-256 da chave de assinatura | `fa29c8396de83ddc23e564bcdf8aefc0c0902b1ad8de45632d110d8dfd8c270c` |
| SHA-1 (referência) | `adf9c7c991646e7ec9b4024ca7f2b42b0304c375` |
| Keystore | `~/keys/mascote.jks` + `~/keys/mascote-credenciais.txt` |
| Cópia de segurança | fora do repositório, dois lugares |

O SHA-256 sai do próprio APK publicado:

```bash
$ANDROID_HOME/build-tools/37.0.0/apksigner verify --print-certs \
  apk/mascote-rotina-1.5.0.apk | grep SHA-256
```

**A keystore é a identidade.** Perdê-la significa não poder registrar (nem
atualizar) o pacote; não há recuperação de chave perdida.

## Passo a passo (só você pode fazer)

1. Entrar em <https://android.google.com/developerconsole/developers> com a
   conta Google que vai ser a dona do app.
2. Criar a conta **Limited distribution** (grátis) e aceitar os termos. A
   verificação em duas etapas e o perfil de pagamentos precisam estar ativos
   antes; o console não deixa seguir sem eles.
3. Em **Packages**, cadastrar `br.maraltinho.mascote_rotina` e colar o SHA-256
   acima. O status fica ***In review***.
4. **Prova de posse:** o console fornece um trecho (arquivo de desafio) e o nome
   exato que ele deve ter dentro de `assets/` do APK. No projeto:
   ```bash
   mkdir -p android/app/src/main/assets
   # salvar o arquivo do desafio nessa pasta, com o nome que o console indicou
   flutter build apk --release --target-platform android-arm64
   ```
   Subir esse APK no console (ele é assinado com a mesma chave do SHA-256
   cadastrado). O status vira ***Registered*** e chega um e-mail de confirmação.
5. **Limpar o desafio do app final:** apagar o arquivo de `assets/` e gerar o
   APK normal de novo. O `apk/` do repositório continua sem nada de registro.
6. Autorizar o G17 pelo handshake de **QR code ou link** (o aparelho pede
   consentimento; é o que conta como um dos 50 dispositivos).
7. Guardar o e-mail de confirmação em `~/keys/` e anotar a data no README da
   versão.

Depois do registro, a atualização continua sendo `adb install -r` ou o APK
copiado — nenhuma etapa muda no dia a dia.

**Atualizado:** o prazo de 24 h e a confirmação por biometria são do *advanced
flow* (instalar app de quem não registrou), não do registro. O console também
oferece a **Android Developer Console API** (com OAuth seu) e a **Developer ID
Status API** para automatizar cadastro e consulta; a criação da conta e os
termos continuam sendo atos seus, no navegador.

## Se preferir não registrar

O G17 pode ligar o **advanced flow**: opções de desenvolvedor → confirmação de
que ninguém está te guiando → reiniciar → esperar 24 h → biometria/PIN. Depois
disso, instalar e atualizar apps não registrados volta a funcionar por 7 dias ou
indefinidamente, com aviso de "desenvolvedor não verificado". `adb` não precisa
disso. É o plano B; registrar é melhor porque não expira e não pede espera.

## O que este repositório não faz

- Não cria a conta, não aceita termos, não liga 2FA e não mexe no perfil de
  pagamentos: é identidade e login seus, e o console não tem API pública sem
  OAuth seu.
- Não publica na Play Store: a conta limitada não publica, e a Play cobra US$ 25
  — o que contraria a regra de custo zero do projeto.
- Não liga o advanced flow do aparelho: é ajuste do G17, com espera de 24 h.
