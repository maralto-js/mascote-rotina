# Fase 0 — Ambiente e projeto vazio (1 dia)

**Objetivo:** sair do zero absoluto para um APK rodando no seu celular, com repositório git e keystore já criada. Nada de funcionalidade aqui.

**Critério de saída:** `flutter doctor` limpo na parte de Android, `flutter run --release` abre o app no aparelho, e a keystore existe com duas cópias de backup.

Legenda: **[V]** verificado em documentação oficial · **[D]** decisão de engenharia · **[P]** herdado do plano original, não reconferido.

---

## 1. Onde criar o projeto

**Não crie o projeto dentro de `/home/maraltinho/Área de trabalho/Trabalhos/app`.** O caminho tem espaço e acento — `Área de trabalho` — e isso quebra ferramentas do Android (Gradle, NDK, CMake tratam mal caminho com caractere não-ASCII). Você vai perder um dia debugando um erro que não existe.

```bash
mkdir -p ~/dev && cd ~/dev
```

Caminho recomendado: `~/dev/mascote_rotina`, sem espaço e sem acento **[D]**.

---

## 2. Flutter

Não use o pacote `snap`: ele costuma ficar atrás da versão estável e o pdfrx 3.2 exige Flutter 3.50+ **[V: requisito do pdfrx]**.

```bash
cd ~/dev
git clone https://github.com/flutter/flutter.git -b stable --depth 1
echo 'export PATH="$HOME/dev/flutter/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
flutter --version          # conferir 3.50 ou superior
flutter doctor -v
```

O que precisa estar verde em `flutter doctor`:
- Flutter (canal stable)
- Android toolchain (`android-37` instalado, licenças aceitas)
- Connected device

Se aparecer "Android license status unknown": `flutter doctor --android-licenses`.

**[D]** Java: use o JDK embutido no Android Studio (`flutter config --jdk-dir="<caminho do jbr>"`). AGP 9.x exige JDK 17 ou superior; usar o JDK do sistema é a fonte mais comum de erro de build.

---

## 3. Android Studio e SDK

Instale o Android Studio (grátis) e, no SDK Manager:

| Item | Versão | Motivo |
|---|---|---|
| Android SDK Platform | **36** | 37 não existe no repositório; o plugin fica fixado em 22.0.1 **[V: sdkmanager, 04/12/2026]** |
| Android SDK Build-Tools | mais recente | — |
| Android SDK Command-line Tools | mais recente | `sdkmanager`, `adb` |
| NDK | não instalar agora | pdfrx usa binário pré-compilado; só instale se o build pedir |

`adb` precisa enxergar o aparelho:

```bash
adb devices    # deve listar o G17 como "device", não "unauthorized"
```

No celular: Opções do desenvolvedor → Depuração USB. No Moto G17, toque 7 vezes em "Número da versão" para liberar as opções.

---

## 4. Criar o projeto

```bash
cd ~/dev
flutter create --org br.maraltinho --platforms=android mascote_rotina
cd mascote_rotina
```

`--platforms=android` de propósito: sem iOS, sem web, sem desktop. Menos arquivo para manter **[D]**.

Ajuste imediato em `android/app/build.gradle.kts`:

```kotlin
android {
  compileSdk = 36
  defaultConfig { multiDexEnabled = true }
  compileOptions {
    isCoreLibraryDesugaringEnabled = true
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
}
dependencies {
  coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

O template do Flutter 3.50.1 já gera **AGP 9.3.1** e **Gradle 9.5.0** em `android/settings.gradle.kts`, que atendem ao mínimo exigido **[V: build real, 04/12/2026]**. Não força versão mais baixa.

Faça isso **antes** de adicionar qualquer pacote. Descobrir o desugaring na Fase 1, com o app já grande, custa horas.

---

## 5. Keystore no primeiro dia

Não deixe para a Fase 6. Se você perder a chave, não consegue atualizar o app por cima — só desinstalar e perder os dados **[P]**.

```bash
mkdir -p ~/keys
keytool -genkey -v \
  -keystore ~/keys/mascote.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias mascote
```

- `android/key.properties` (fora do git):

```properties
storePassword=...
keyPassword=...
keyAlias=mascote
storeFile=/home/maraltinho/keys/mascote.jks
```

- `android/.gitignore` precisa conter `key.properties` e `*.jks`.
- **Duas cópias de backup** fora do computador (pendrive + nuvem). Sem a chave, sem atualização.
- Anote a senha em local seguro. Não no chat, não no repositório.

---

## 6. Git e primeiro commit

```bash
cd ~/dev/mascote_rotina
git init
git add .
git commit -m "chore: projeto Flutter criado"
```

O `flutter create` já gera `.gitignore` adequado. Confirme que `build/`, `.dart_tool/` e `android/key.properties` estão ignorados.

---

## 7. Prova de que o ambiente funciona

Antes de escrever uma linha de código de app:

```bash
flutter run --release        # abre no aparelho
flutter build apk --release  # gera o APK assinado
```

Anote três números do primeiro build, porque eles viram referência:

| Medida | Onde ver | Por que importa |
|---|---|---|
| tempo do build release | saída do comando | builds acima de 5 min travam o ciclo de trabalho |
| tamanho do APK vazio | `build/app/outputs/flutter-apk/` | o pdfrx vai somar ~15-25 MB |
| tempo até a primeira tela | cronômetro manual | baseline para a Fase 6 |

Se o build falhar, pare aqui e resolva. Fase 0 só termina com build verde.

---

## 8. Aceite

| # | Teste | Critério |
|---|---|---|
| 1 | `flutter doctor` | Android toolchain verde |
| 2 | `flutter run --release` | app abre no G17 |
| 3 | `flutter build apk --release` | APK gerado sem erro |
| 4 | Keystore | arquivo existe, duas cópias, senha anotada |
| 5 | Git | commit inicial feito, `key.properties` ignorado |
| 6 | `adb devices` | aparelho reconhecido como `device` |

---

## 9. Riscos

| Risco | Mitigação |
|---|---|
| Caminho com acento/espaço | projeto em `~/dev`, nunca em `Área de trabalho` |
| Gradle baixando dependências na primeira build | conexão estável; a primeira build é a mais lenta |
| JDK errado | apontar `flutter config --jdk-dir` para o JBR do Android Studio |
| Aparelho "unauthorized" | revogar autorizações USB e reconectar |
| Perder a keystore | backup em dois lugares no mesmo dia da criação |

---

## 10. Execução real (04/12/2026)

O que de fato aconteceu, para não repetir erro:

| Item | Plano | Realidade |
|---|---|---|
| Android Studio | instalado | **não instalado** — só cmdline-tools, SDK e `adb` |
| sudo | não mencionado | **nenhum** — JDK e SDK em `~/dev` e `~/Android` |
| Flutter | git clone | **tarball oficial 3.50.1** — o clone `--depth 1` faz o tool baixar 1,1 milhão de objetos só para ler a versão |
| Platform | 37 | **36** — 37 não existe, nem no canal canário |
| Build | — | 7 min no primeiro, APK **43,1 MB** assinado com a keystore real |
| Instalação | `flutter run` por USB | **HTTP na rede local** — o cabo não enumerou (`Maybe the USB cable is bad`) e o aparelho não tem "Depuração sem fio" |

Fluxo de instalação usado, quando o USB falhar:

```bash
cd build/app/outputs/flutter-apk
python3 -m http.server 8000 --bind 0.0.0.0
# no celular: http://<ip-do-pc>:8000/app-release.apk
```

Firewall do Mint bloqueia a porta; liberar com `sudo ufw allow 8000/tcp` e revogar depois.
