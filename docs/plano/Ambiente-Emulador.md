# Emulador Android para verificação rápida

**Objetivo:** instalar o APK, navegar e tirar screenshots sem depender do aparelho físico. O G17 continua sendo o teste de aceitação final.

## 1. Instalação (uma vez)

```bash
export JAVA_HOME="$HOME/dev/jdk17"
export PATH="$JAVA_HOME/bin:$HOME/Android/Sdk/cmdline-tools/latest/bin:$PATH"

yes | sdkmanager --install "emulator" "system-images;android-36;default;x86_64"
echo no | avdmanager create avd -n capi \
  -k "system-images;android-36;default;x86_64" -d medium_phone --force
```

- `/dev/kvm` precisa estar legível/gravável (grupo `kvm`).
- A imagem `default` (sem Google APIs) basta: o app não usa Play Services.
- Download do emulador + imagem: ~1,5 GB.

## 2. Subir headless

```bash
~/Android/Sdk/emulator/emulator -avd capi \
  -no-window -gpu swiftshader_indirect -no-snapshot \
  -no-audio -no-boot-anim -no-metrics -memory 2048 \
  > /tmp/opencode/emu.log 2>&1 &
```

Espera o boot (~90 s na primeira vez):

```bash
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ]; do sleep 5; done
```

Tela: **1080 × 2400**, densidade 420 (equivalente ao G17).

## 3. Ciclo de verificação

```bash
cd ~/dev/mascote_rotina
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am force-stop br.maraltinho.mascote_rotina
adb shell monkey -p br.maraltinho.mascote_rotina \
  -c android.intent.category.LAUNCHER 1
adb exec-out screencap -p > /tmp/opencode/shot.png
```

Tema escuro:

```bash
adb shell cmd uimode night yes   # ou "no"
```

Interação por coordenada (a tela é 1080 × 2400):

```bash
adb shell input tap 540 2178        # FAB "Nova tarefa"
adb shell input text "Ler%spaginas" # %s = espaço
adb shell input keyevent 4          # fecha o teclado
adb shell input tap 540 2165        # botão salvar do editor
```

## 4. Desligar

```bash
adb emu kill
```

## 5. Limites

- Emulador x86_64 não reproduz o desempenho do Helio G81; serve para layout, fluxo e contraste.
- Sem Google Drive/SAF real: a Fase 2 precisa de um PDF de teste empurrado com `adb push` e escolhido pelo seletor.
- Teste de aceitação (instalar pelo navegador, notificação, foco) continua no aparelho físico.
