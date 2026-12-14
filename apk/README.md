# APKs versionados

Cada versão publicada fica aqui, com o nome `mascote-rotina-<versão>.apk`.

O repositório é **privado**, então o download exige estar logado na conta do GitHub:

- Pela release: <https://github.com/maralto-js/mascote-rotina/releases> (anexo de cada versão).
- Pelo arquivo: abra o `.apk` nesta pasta no GitHub e clique em **Download**.

Link `raw.githubusercontent.com` não serve aqui: ele ignora a sessão do navegador e responde 404 em repositório privado.

| Versão | Arquivo | SHA-256 |
|---|---|---|
| 0.3.0 | `mascote-rotina-0.3.0.apk` | `0a10ccce268263f2a30b83586376038354152ce896ad2fbe1a5b80a4ec5a2388` |
| 0.4.0 | `mascote-rotina-0.4.0.apk` | `249ebf0b82ccbc317ed2863aa5598a8dffb22578a29a9b6b9635de85501955fb` |
| 0.5.0 | `mascote-rotina-0.5.0.apk` | `ac0f5730d97b2748f7e416cfea0b13a395884b3fbf39c15b7820fbfec1876d6f` |
| 1.0.0 | `mascote-rotina-1.0.0.apk` (arm64-v8a) | `0bb754f611ae74003282c8ffdd5425a93e404301c4557de8154d8b589b7098cb` |
| 1.1.0 | `mascote-rotina-1.1.0.apk` (arm64-v8a) | `1507965c16d56923cfc5a9175fcd19f92b1dc95b12fc9ba14a4f9cc03d3f6b8c` |
| 1.2.0 | `mascote-rotina-1.2.0.apk` (arm64-v8a) | `7ef2d69782c703e167ed1defc7a2532ec34cad681d8870c7cd60714ad5e31878` |
| 1.3.0 | `mascote-rotina-1.3.0.apk` (arm64-v8a) | `0a0894dcc191623f1a1fe0da8f5a7d014bc3b30206652edd598a202e89c1c9bd` |
| 1.3.1 | `mascote-rotina-1.3.1.apk` (arm64-v8a) | `78fa354dc688fae382e54fc620ff30755b139d74bd1c27373bc272a8b48e67fc` |
| 1.3.2 | `mascote-rotina-1.3.2.apk` (arm64-v8a) | `b12c02b3c0becb6a0bbceb5b5340a9d909b8f9e873569f6e683c58e5ac94d321` |
| 1.4.0 | `mascote-rotina-1.4.0.apk` (arm64-v8a) | `4d2ada042c3184563d9bf704cdff1bafcef3261bb13ae9d576096819560bf7e6` |
| 1.5.0 | `mascote-rotina-1.5.0.apk` (arm64-v8a) | `9bfc91b3d8d22a05a724334e8678c77a19db61cb59fad024a6f771ffe1a2557b` |
| 1.6.0 | `mascote-rotina-1.6.0.apk` (arm64-v8a) | `3f9fb288e333aa37b124da76a37b132063147ebf4e83b00eaf99e792b8f3c989` |
| 1.6.1 | `mascote-rotina-1.6.1.apk` (arm64-v8a) | `b95871a3cbb0a59062411eaa953140900df9be3f324418f9fbae1f1ca6bd3b29` |

Instalação: copie o APK para o celular, abra e permita a instalação de fontes desconhecidas para o app de arquivos. A assinatura é a mesma desde a 0.1.0, então instalar por cima mantém os dados.

A partir da 1.0.0 o APK é dividido por ABI (`--split-per-abi`): o arquivo desta pasta é o **arm64-v8a** (~30 MB), que serve na maioria dos celulares. Para um aparelho 32 bits, gere o `armeabi-v7a` a partir do código.

O GitHub também publica cada versão em <https://github.com/maralto-js/mascote-rotina/releases>.
