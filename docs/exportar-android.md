# Exportar o jogo para Android (APK de teste)

Atualizado em 17/12/2026.

## Resumo e versões

Este guia gera um APK de teste (debug) do jogo para Android a partir do Windows 10, sem Android Studio. O resultado é `builds/android/jogo-teste.apk`, com 27,5 MB, só para celulares arm64 e Android 7.0 ou mais novo. As versões seguem a página [Exporting for Android da Godot 4.7](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html).

| Programa ou pacote | Versão instalada | Versão pedida pela documentação | Onde fica |
| --- | --- | --- | --- |
| Godot (editor Mono/C#) | 4.7-stable mono win64 | 4.7 | `C:\Users\Allan\Desktop\Godot_v4.7` |
| Modelos de exportação Godot | 4.7.stable.mono | mesma versão do editor | `%APPDATA%\Godot\export_templates\4.7.stable.mono` |
| OpenJDK (Eclipse Temurin) | 17.0.21.1+2 (winget: 17.0.21.102) | OpenJDK 17 | `C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot` |
| Android SDK Command-line Tools | 24.0 (pacote `commandlinetools-win-17093898_latest.zip`) | latest | `C:\Android\sdk\cmdline-tools\latest` |
| Android CLI (vem dentro do cmdline-tools) | 1.1.17205650 | — | `C:\Android\sdk\cmdline-tools\latest\bin\android.exe` |
| Platform-Tools (adb) | 37.0.3 | 35.0.0 ou mais nova | `C:\Android\sdk\platform-tools` |
| Build-Tools | 35.0.1 | 35.0.1 | `C:\Android\sdk\build-tools\35.0.1` |
| SDK Platform | android-35, revisão 2 | android-35 | `C:\Android\sdk\platforms\android-35` |
| NDK | 28.1.13356709 (r28b) | 28.1.13356709 | `C:\Android\sdk\ndk\28.1.13356709` |
| CMake | 3.10.2.4988404 | 3.10.2.4988404 | `C:\Android\sdk\cmake\3.10.2.4988404` |
| winget (usado para instalar o JDK) | 1.30.320 | — | já vinha no Windows |
| Python + Pillow (só para gerar o ícone) | Python 3.14.6, Pillow 12.2.0 | — | já estavam instalados |

O Oracle JDK 21 (21.0.12.1) que já existia continua instalado e segue como Java padrão do Windows. Só a Godot usa o JDK 17. As variáveis `JAVA_HOME` e `ANDROID_HOME` não foram criadas.

Espaço ocupado: Android SDK 2,6 GB, modelos de exportação 1,9 GB, JDK 17 cerca de 0,3 GB. Total de aproximadamente 4,8 GB.

## Antes de começar: conferir o PC

Antes de instalar, veja o que o PC já tem e se há uns 6 GB livres no disco C:. Rode no PowerShell:

```powershell
java -version
"JAVA_HOME=$env:JAVA_HOME"; "ANDROID_HOME=$env:ANDROID_HOME"
Get-ChildItem "$env:APPDATA\Godot\export_templates"
Get-PSDrive C
```

Confira também qual é o editor da Godot. Se o nome do arquivo tiver `mono` (`Godot_v4.7-stable_mono_win64.exe`), ele é a versão C# e só aceita os modelos de exportação Mono. Isso vale mesmo que o jogo use só GDScript.

## Passo 1: instalar o OpenJDK 17

Instale o Eclipse Temurin 17 pelo winget. O instalador fica em `C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot`.

```powershell
winget install --id EclipseAdoptium.Temurin.17.JDK -e --accept-package-agreements --accept-source-agreements --silent
```

Para conferir, rode o java desse JDK pelo caminho completo. Ele deve mostrar `Temurin-17.0.21.1+2`.

```powershell
& "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot\bin\java.exe" -version
```

O `java -version` sozinho continua mostrando o Java 21 do sistema. Isso está certo, porque a Godot recebe o caminho do JDK 17 no Passo 4.

## Passo 2: instalar o Android SDK em C:\Android\sdk

O SDK é montado só com as ferramentas de linha de comando, sem o Android Studio. A pasta `cmdline-tools` do zip precisa ficar como `C:\Android\sdk\cmdline-tools\latest`.

1. Baixe e coloque o cmdline-tools no lugar:

```powershell
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest https://dl.google.com/android/repository/commandlinetools-win-17093898_latest.zip -OutFile $env:TEMP\clt.zip
Expand-Archive $env:TEMP\clt.zip $env:TEMP\clt -Force
New-Item -ItemType Directory -Force C:\Android\sdk\cmdline-tools | Out-Null
Move-Item $env:TEMP\clt\cmdline-tools C:\Android\sdk\cmdline-tools\latest
```

2. Aponte o Java 17 só nesta janela do PowerShell e aceite as licenças:

```powershell
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot"
$a = "C:\Android\sdk\cmdline-tools\latest\bin\android.exe"
& C:\Android\sdk\cmdline-tools\latest\bin\sdkmanager.bat --sdk_root=C:\Android\sdk --licenses
```

Nesta versão o sdkmanager repassa tudo para a ferramenta nova do Google (Android CLI). Ela diz que `--licenses` não é mais necessário e cria sozinha o arquivo `C:\Android\sdk\licenses\android-sdk-license`.

3. Instale os pacotes com o Android CLI. Os nomes levam barra (`/`), não ponto e vírgula:

```powershell
& $a --no-metrics --sdk=C:\Android\sdk sdk install platform-tools "platforms/android-35" "build-tools/35.0.1" "cmake/3.10.2.4988404" "ndk/28.1.13356709"
```

4. Confira a lista instalada:

```powershell
& $a --no-metrics --sdk=C:\Android\sdk sdk list
```

A lista deve trazer `build-tools/35.0.1`, `cmake/3.10.2.4988404`, `ndk/28.1.13356709`, `platform-tools` e `platforms/android-35`.

## Passo 3: modelos de exportação Mono da Godot 4.7

O editor Mono precisa do arquivo `Godot_v4.7-stable_mono_export_templates.tpz` (1.145 MB). Ele é um zip com uma pasta `templates`, que vira `4.7.stable.mono` dentro da pasta da Godot.

```powershell
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest https://github.com/godotengine/godot/releases/download/4.7-stable/Godot_v4.7-stable_mono_export_templates.tpz -OutFile $env:TEMP\t.zip
Expand-Archive $env:TEMP\t.zip $env:TEMP\tpl -Force
Get-Content $env:TEMP\tpl\templates\version.txt   # deve mostrar 4.7.stable.mono
$dst = "$env:APPDATA\Godot\export_templates\4.7.stable.mono"
New-Item -ItemType Directory -Force $dst | Out-Null
Move-Item $env:TEMP\tpl\templates\* $dst -Force
```

A pasta final deve ter `android_debug.apk`, `android_release.apk` e `android_source.zip`, além dos modelos das outras plataformas. Pelo editor dá para fazer o mesmo em Editor › Gerenciar Modelos de Exportação › Instalar de Arquivo.

## Passo 4: configurar a Godot

A Godot precisa saber onde estão o JDK 17, o Android SDK e a chave de depuração. Feche o editor antes de mexer nesses arquivos, porque ele sobrescreve as configurações quando fecha.

**Chave de depuração.** A Godot 4.7 deixou o caminho anotado, mas não criou o arquivo. Crie com o keytool do JDK 17 (alias `androiddebugkey`, senha `android`):

```powershell
$ks = "$env:APPDATA\Godot\keystores\debug.keystore"
New-Item -ItemType Directory -Force (Split-Path $ks) | Out-Null
& "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot\bin\keytool.exe" -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore $ks -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12
```

**Configurações do Editor.** Em Editor › Configurações do Editor › Exportar › Android, preencha os campos abaixo. Eles ficam gravados em `%APPDATA%\Godot\editor_settings-4.7.tres`.

| Campo | Valor |
| --- | --- |
| Java SDK Path | `C:/Program Files/Eclipse Adoptium/jdk-17.0.21.10002-hotspot` |
| Android SDK Path | `C:/Android/sdk` |
| Debug Keystore | `C:/Users/Allan/AppData/Roaming/Godot/keystores/debug.keystore` |
| Debug Keystore Pass | `android` |

O usuário da chave (`androiddebugkey`) já é o padrão da Godot e não precisa ser preenchido. Existe uma cópia das configurações antigas em `editor_settings-4.7.tres.bak`.

## Passo 5: preparar o projeto

Quatro mudanças no projeto deixam a exportação pronta. Todas já estão no commit `01d6a6f`.

**Predefinição "Android"** em `export_presets.cfg` (Projeto › Exportar no editor):

| Opção | Valor |
| --- | --- |
| Nome do app (`package/name`) | Hollowstone |
| Pacote (`package/unique_name`) | com.allan.jogomedieval |
| Arquiteturas | só `arm64-v8a` |
| Ícone (`launcher_icons/main_192x192`) | `res://assets/ui/icone_app.png` |
| Gradle build | desligado (usa o modelo pronto) |
| Versão | código 1, nome 0.1 |
| Tela cheia (`screen/immersive_mode`) | ligado |
| Arquivo de saída | `builds/android/jogo-teste.apk` |
| Excluir da exportação | `builds/*, testes/*, assets/_preview/*, medidor/*` |

**Orientação.** Na Godot 4 ela vem das Configurações do Projeto e não da predefinição. O `project.godot` já tinha `window/handheld/orientation=4`, que é `sensor_landscape` (paisagem que gira com o celular).

**Compressão de textura.** O Android exige ETC2/ASTC. Esta linha foi adicionada na seção `[rendering]` do `project.godot`:

```
textures/vram_compression/import_etc2_astc=true
```

**Ícone.** É o castelo (`assets/construcoes/castelo/castelo.png`) recortado, aumentado para 150 px de altura sem suavizar os pixels e centralizado num fundo verde `#4A8A3A` de 192×192. O script em Python com Pillow é este:

```python
from PIL import Image
im = Image.open('assets/construcoes/castelo/castelo.png').convert('RGBA')
im = im.crop(im.getbbox())
s = 150 / max(im.size)
im = im.resize((round(im.width*s), round(im.height*s)), Image.NEAREST)
bg = Image.new('RGBA', (192, 192), (74, 138, 58, 255))
bg.alpha_composite(im, ((192-im.width)//2, (192-im.height)//2))
bg.save('assets/ui/icone_app.png')
```

**Git.** O `.gitignore` ganhou `/builds/`, para o APK não ir para o repositório. A linha `export_presets.cfg` saiu de lá, então a predefinição agora é versionada. Ela não tem senha, porque a chave fica nas configurações do editor.

## Passo 6: gerar o APK e conferir

A exportação leva uns 15 segundos. Na primeira vez, importe os arquivos do projeto antes de exportar. Use o executável `_console`, que mostra as mensagens no terminal:

```powershell
$g = "C:\Users\Allan\Desktop\Godot_v4.7\Godot_v4.7-stable_mono_win64_console.exe"
New-Item -ItemType Directory -Force builds\android | Out-Null
& $g --headless --path . --import
& $g --headless --path . --export-debug "Android" builds/android/jogo-teste.apk
```

O APK aparece em poucos segundos, mas o comando de exportação não devolve o terminal (veja Problemas). Quando `builds\android\jogo-teste.apk` existir, feche o processo `Godot_v4.7-stable_mono_win64_console` e o `adb` que ele abriu, pelo Gerenciador de Tarefas ou com `Stop-Process -Id <número>`.

Para conferir o APK com as ferramentas do Android:

```powershell
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-17.0.21.10002-hotspot"
$bt = "C:\Android\sdk\build-tools\35.0.1"
& "$bt\apksigner.bat" verify --print-certs builds\android\jogo-teste.apk
& "$bt\aapt.exe" dump badging builds\android\jogo-teste.apk | Select-String "^package|application-label:|native-code|sdkVersion"
```

Resultado da build de 17/12/2026:

| Item | Valor |
| --- | --- |
| Tamanho | 27,5 MB (28.827.341 bytes) |
| Assinatura | CN=Android Debug, O=Android, C=US |
| Pacote | com.allan.jogomedieval, versão 0.1 (código 1) |
| Nome do app | Hollowstone |
| Arquitetura | arm64-v8a |
| Android mínimo / alvo | SDK 24 (Android 7.0) / SDK 36 |
| Orientação no manifesto | userLandscape, que é como a Godot traduz `sensor_landscape` |

## Passo 7: instalar e abrir no celular

O APK é instalado direto no celular, sem passar pela Play Store.

1. Conecte o celular por USB, escolha "Transferência de arquivos" e copie `jogo-teste.apk` para a pasta Download. Google Drive ou WhatsApp também servem.
2. No celular, abra o app Arquivos (ou Meus Arquivos), vá em Download e toque em `jogo-teste.apk`.
3. Quando o Android pedir, toque em Configurações, ative "Permitir desta fonte" e volte.
4. Toque em Instalar. Se o Play Protect avisar, toque em "Instalar mesmo assim".
5. Toque em Abrir, ou procure o ícone do castelo com o nome "Hollowstone" na lista de apps.

O jogo abre em paisagem. Se a rotação automática estiver desligada, ligue no painel rápido.

**Pelo cabo, como alternativa.** Ative as Opções do desenvolvedor: em Configurações › Sobre o telefone, toque 7 vezes em "Número da versão" (em Samsung fica em "Informações do software"). Depois ligue "Depuração USB" nas Opções do desenvolvedor, rode o comando abaixo no PC e aceite o aviso que aparece no celular:

```powershell
C:\Android\sdk\platform-tools\adb.exe install -r builds\android\jogo-teste.apk
```

Para atualizar, instale o APK novo por cima. Os dados do jogo continuam no celular, porque a chave de depuração é a mesma.

## Problemas encontrados e soluções

| Problema | Causa | Solução |
| --- | --- | --- |
| `Package build-tools not found` ao instalar pelo sdkmanager | O sdkmanager novo repassa os comandos para o Android CLI, e o `;` do nome do pacote quebra o argumento | Instalar pelo `android.exe sdk install` com barra: `build-tools/35.0.1` |
| `No url for build-tools. Ignoring.` | O formato `build-tools@35.0.1` não encontra o pacote | Usar o caminho completo com barra, como acima |
| `Warning: The --licenses option is no longer needed.` | O Android CLI aceita as licenças sozinho | Nada a fazer; o arquivo da licença é criado |
| A Godot não exporta sem modelos | O editor é Mono e não aceita os modelos comuns | Instalar `Godot_v4.7-stable_mono_export_templates.tpz` |
| Exportação bloqueada por falta de compressão de textura (ligada antes de exportar, por prevenção) | O Android exige ETC2/ASTC | `textures/vram_compression/import_etc2_astc=true` no `project.godot` |
| Chave de depuração inexistente | A Godot anotou o caminho, mas não criou o arquivo | Criar com o keytool (Passo 4) |
| `--export-debug` não devolve o terminal | O servidor adb que a Godot abre fica preso à saída do terminal | Esperar o APK aparecer e fechar o processo da Godot console e o `adb` |
| `EditorSettings not instantiated yet` no fim do `--import` | Aviso da Godot ao fechar no modo headless | Inofensivo; a importação termina normalmente |

## O que fica fora do APK

O `exclude_filter` do preset Android em `export_presets.cfg` tira `builds/*`, `testes/*`, `assets/_preview/*` (a penúltima já tem `.gdignore`) e `medidor/*`. Por isso nada do jogo pode carregar um arquivo de `res://testes/`: o teste "APK" em `testes/testes_luta_tropas.gd` confere o filtro e essa regra.

## APK de teste com o medidor de lag

O segundo preset, **"Android medidor"**, é igual ao normal com estas diferenças: tem a marca `medidor` (custom feature), leva a pasta `medidor/` e, de `testes/`, só a cena de teste da visão de cima (`testes/cenas/teste_cima.*`, `heroi_cima*`, `chao_cima.tres`; o filtro tira o resto arquivo por arquivo) e usa outro pacote (`com.allan.jogomedieval.medidor`, nome "Hollowstone medidor"), para instalar ao lado do jogo normal sem mexer no save dele. O `Telas` só liga o medidor com essa marca. Como gerar, medir e ler o resultado: `docs/medir-lag.md`. Os testes do medidor (`testes/testes_medidor.gd`) conferem os dois presets.
