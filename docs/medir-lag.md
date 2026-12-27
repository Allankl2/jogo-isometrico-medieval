# Medir o lag no Redmi 13C (lote M0)

O medidor existe só no **APK de teste** ("Hollowstone medidor"). O APK normal não leva a pasta `medidor/` nem liga nada disso.

## O que ele mostra e grava

- **Painel no alto da tela:** FPS, tempo do quadro (médio e pior dos últimos 2 s), engasgos (quadros acima de 33 ms e acima de 50 ms), nós, objetos e desenhos do quadro, memória e o pedaço de 16x16 casas onde o herói está.
- **Registro:** cada quadro vira uma linha de um arquivo `lag_<data>_<hora>.csv` no celular, com cena, casa e pedaço do herói. Os eventos também entram: troca de cena e de pedaço, saída e volta do app, passeio e o resumo da rua. O arquivo é gravado em blocos de 120 linhas, nunca a cada quadro, para a própria medição não dar lag. Para não encher o celular, cada registro para em **20 MB** (uns 70 min a 60 FPS) e anota `# limite` no fim. Ao abrir o app, só os **5 registros mais novos** ficam; os mais velhos são apagados. Puxe o registro para o PC antes de abrir o app mais vezes.
- **Botão "Passeio" (só na rua):** o herói anda sozinho um percurso fixo de cerca de 1 min 30 s. Ele segue o caminho até a outra borda, atravessa 10 vezes cada emenda de pedaço (x = 16 e x = 32) e volta para perto da ponte. Goblin perto: para e dá estocada. Tocar de novo ("Parar") interrompe.
- **Passeio no mundo de noite (lote D2):** no mundo grande o botão "Passeio" também aparece. O herói dá uma volta num quadrado de 24 casas em volta de onde está, cruza 10 vezes a emenda de pedaço mais perto e volta ao começo. Durante o passeio a noite fica **forçada** (o escuro no máximo, com a luz do herói), mesmo de dia. Só a tela muda: o relógio do dia e o save ficam iguais. O registro anota `noite:forcada`.
- **Botão "Cena de cima" (só na tela inicial):** abre a cena de teste da visão de cima (mapa 24x24 com o chão e o herói novos). Nela o herói anda com o dedo: o joystick aparece onde o dedo encosta na metade esquerda da tela, e um toque rápido na metade direita dá o golpe. O botão vira **"Sair"** e volta para a tela inicial. Só este APK leva essa cena; o APK do jogo continua sem nada de `testes/`.

## 1. Gerar o APK de teste

```powershell
$g = "C:\Users\Allan\Desktop\Godot_v4.7\Godot_v4.7-stable_mono_win64_console.exe"
& $g --headless --path . --export-debug "Android medidor" builds/android/jogo-medidor.apk
```

Como no APK normal: termina em uns 15 s, mas o terminal não volta (o adb segura). Rode em segundo plano e confira o arquivo.

## 2. Instalar

```powershell
adb install -r builds/android/jogo-medidor.apk
```

Ele entra como **outro app** ("Hollowstone medidor", pacote `com.allan.jogomedieval.medidor`), com save próprio: o jogo normal e o save dele não mudam. Na primeira vez é preciso criar o personagem e atravessar a ponte até a rua.

## 3. Medir (roteiro)

1. Celular carregado, outros apps fechados, brilho como de costume.
2. Na rua, tocar em **Passeio** e esperar terminar. Fazer isso **3 vezes**.
3. Depois, **10 minutos jogando à mão** (andar, lutar, ir e voltar pela ponte), para ver se o celular esquenta e fica mais lento.
4. Visão de cima: na tela inicial, tocar em **Cena de cima** e andar com o dedo por **2 minutos** (as 4 direções, a diagonal, encostar na água e dar golpes). Depois tocar em **Sair**.
5. Fechar o app pelo botão Voltar (o registro é gravado ao sair, pausar ou perder o foco).

## 4. Puxar o registro para o PC

```powershell
adb shell run-as com.allan.jogomedieval.medidor ls files/medidor
adb exec-out run-as com.allan.jogomedieval.medidor cat files/medidor/<arquivo>.csv > builds/medicoes/<arquivo>.csv
```

Funciona porque o APK de teste é de depuração. A pasta `builds/` fica fora do git.

## 5. Relatório

```powershell
python tools/relatorio_medidor.py builds/medicoes/<arquivo>.csv
```

Mostra, para o jogo todo e só para o passeio:

- **Tempo do quadro:** comum (50%), 95%, 99% e pior.
- **Quadros acima de 16,7 ms**, em porcentagem.
- **Engasgos por minuto** (acima de 33 ms) e **engasgos fortes** (acima de 50 ms).
- **Engasgos perto de uma troca de pedaço.**
- **Rua maior (M4):** no APK de teste a rua tem 8x8 pedaços (128x128 casas) e só os 3x3 em volta do herói ficam montados. O passeio vai até a outra borda e cruza as emendas. A coluna `montar_us` do registro é o tempo que a rua gastou montando e desmontando pedaços em cada quadro; o relatório mostra o 95% e o pior (meta: no máximo 2 ms). Na rua maior o medidor não grava o resumo da rua (só parte dela está montada); a conferência PC × celular fica com os mundos de prova.
- **Mundos de prova (M1):** ao abrir, o medidor gera o mundo 3x3 e o 12x12 com mar (semente 2027) e mostra se o resumo é **IGUAL** ao do PC e quanto tempo o celular levou. Esse primeiro quadro fica fora da conta do lag.
- **Resumo da rua:** se é **IGUAL** ao do PC (`RESUMO_RUA_2027` em `medidor/resumo_mapa.gd`). Diferente quer dizer que o mesmo mapa saiu diferente no celular. Só compara quando a semente da rua é 2027 (save de antes do M2); numa partida nova a semente é sorteada e o relatório só mostra o resumo.

O quadro logo depois de voltar ao app fica fora da conta (é o tempo que o app ficou em segundo plano).

## Metas (Allan, 22/12; provisórias)

- 95% dos quadros abaixo de 16,7 ms (60 FPS estáveis).
- Nenhum quadro acima de 50 ms andando ou lutando.
- No máximo 1 quadro acima de 33 ms por minuto.
- Abrir o mapa em menos de 2 s.
