# Registro no Android Developer Console

**Por que agora:** desde 30/09/2026 o Android exige verificação de desenvolvedor
para instalar apps em aparelhos certificados, começando por Brasil, Indonésia,
Singapura e Tailândia nas lojas participantes; em 2027 a exigência vale para
todos os apps. O aparelho do projeto é um G17 no Brasil — o alvo exato da
primeira onda.

Fontes oficiais (consultadas em 09/12/2026):

- <https://developer.android.com/developer-verification>
- <https://developer.android.com/developer-verification/guides/limited-distribution>
- <https://developer.android.com/developer-verification/guides/android-developer-console>
- <https://developer.android.com/developer-verification/guides/faq>

## O que muda na prática para este app

| Situação | Hoje | 2027 |
|---|---|---|
| `adb install` | funciona sempre, sem registro | idem (o Google mantém ADB fora da verificação) |
| Instalar o APK pelo gerenciador de arquivos | funciona (a exigência de 30/09 vale para as lojas participantes) | exige pacote registrado ou o "fluxo avançado" do usuário |
| Loja alternativa | depende da loja | mesma regra |

Conclusão: nada quebra hoje; registrar o nome do pacote agora evita um bloqueio
silencioso quando o G17 receber a atualização global.

## Caminho recomendado: conta de distribuição limitada

É o encaixe exato de "app pessoal, um aparelho, custo zero":

| Item | Conta limitada | Conta completa |
|---|---|---|
| Preço | **grátis** | US$ 25 uma vez |
| Documento de identidade | **não pede** | pede |
| Limite | 50 aparelhos autorizados por QR/link | sem limite |
| Registro do pacote | sim | sim |

Precisa de: conta Google, verificação em duas etapas ligada, perfil de pagamentos
do Google vinculado (só para nome/endereço legal) e um e-mail de contato.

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
atualizar) o pacote; por isso ela vive fora do git e com cópia.

## Passo a passo (só você pode fazer)

1. Entrar em <https://android.google.com/developerconsole> com a conta Google
   que vai ser a dona do app.
2. Criar a conta **Limited distribution** (grátis) e aceitar os termos.
3. Em **Packages**, cadastrar `br.maraltinho.mascote_rotina` e colar o SHA-256
   acima. O status fica *In review*.
4. Prova de posse: o console gera um trecho para colocar na pasta de assets do
   APK; gerar um APK assinado com ele e enviar. Neste projeto:
   ```bash
   mkdir -p android/app/src/main/assets
   # salvar o arquivo do desafio dentro dessa pasta, com o nome indicado
   flutter build apk --release --target-platform android-arm64
   # subir build/app/outputs/flutter-apk/app-release.apk no console
   rm -rf android/app/src/main/assets   # não deixar o desafio no app final
   ```
5. Autorizar o G17 (QR ou link) na conta limitada.
6. Guardar o e-mail de confirmação em `~/keys/` e anotar a data no README da
   versão.

Depois do registro, a atualização continua sendo `adb install -r` ou o APK
copiado — nenhuma etapa muda no dia a dia.

## O que este repositório não faz

- Não cria a conta, não aceita termos e não faz a verificação em duas etapas: é
  identidade e login seus, e o console não tem API pública sem OAuth seu.
- Não publica na Play Store: a conta de distribuição limitada não publica, e a
  Play cobra US$ 25 — o que contraria a regra de custo zero do projeto.
- Não liga o "fluxo avançado" do aparelho: é um ajuste do G17, com espera de
  24 h, e só faz sentido se o pacote continuar sem registro.
