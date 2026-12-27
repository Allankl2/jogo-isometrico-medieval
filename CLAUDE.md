# Regras para o Claude neste projeto

## Aprovação (regra principal)

**Nunca faça nada sem aprovação do usuário.** Antes de criar, editar, mover ou apagar arquivos, rodar comandos que mudam algo, gerar arte ou som (PixelLab, ElevenLabs), fazer commit ou push: diga o que pretende fazer e espere o "ok". Uma aprovação vale só para a ação aprovada. Ler arquivos para responder perguntas é permitido.

- Push para o GitHub só quando o usuário pedir.
- Responda e escreva documentação em português do Brasil, em linguagem simples.

## Comandos

Godot (use o executável `_console` pelo terminal):
`C:\Users\Allan\Desktop\Godot_v4.7\Godot_v4.7-stable_mono_win64_console.exe`

- Testes: `<godot> --headless --path . --fixed-fps 60 -s res://testes/rodar_testes.gd` → precisa terminar com `0 FALHOU`. Rode antes e depois de qualquer mudança no jogo.
- Reimportar depois de mover arquivos: `<godot> --headless --path . --import`
- APK: ver `docs/exportar-android.md`. O `--export-debug` termina em ~15 s mas o terminal não volta (o adb segura a saída): rode em segundo plano, confira o APK e feche só os processos que você abriu.
- Prévia em vídeo/GIF: `--write-movie <pasta>/f.png --fixed-fps 30 --quit-after N` e depois ffmpeg. Prévias vão para `assets/_preview/` (fora do git).

## Estrutura e convenções

- Pastas **por funcionalidade** (`base/`, `tropas/`, `ui/`…); veja o README. Funcionalidade nova = pasta nova na raiz.
- Nomes de arquivos e pastas em `snake_case`, minúsculos, em português sem acento.
- GDScript seguindo o guia oficial: tipagem estática, comentários `##` nas funções públicas, sinais no passado (`recursos_mudaram`).
- Ao mover arquivos, mova junto o `.uid`/`.import`, atualize os caminhos `res://` e rode os testes.
- **Commit a cada lote de alterações aprovado** (um commit por etapa/fase, como no histórico), com os testes passando. Mensagens em português, curtas, sem acento.
- **Linha do canal em todo commit:** toda mensagem de commit termina com uma linha `Canal: <nome do canal do Claude Duet ou da sessão do Claude Code>` (ex.: `Canal: debatedor-de-ideias`), para saber quem fez cada commit. Vale para todos os canais e sessões.

## Regras técnicas (sempre)

- **Ficha é só leitura:** nada altera um `.tres` de `construcoes/fichas/` ou `tropas/fichas/` em tempo de execução. Estado que muda fica no nó ou no `Jogo`; copie (`duplicate()`) antes de alterar um Dictionary vindo de ficha.
- Número que o GDD não define: valor provisório + nome do campo em `provisorios` da ficha. Não invente sem marcar.
- Arte que ainda não existe: `textura` vazia, sem imagem provisória.
- **Tempo pela hora do sistema:** obra, produção e treino usam `Jogo.agora()` e as funções de tempo do `Jogo`, nunca `_process`, contagem de quadros ou um `Timer` contando. O único Timer é o `Jogo/Segundo` (1 s), só para atualizar a tela.
- **Exceção, o relógio do dia (dia e noite):** é tempo de jogo, não hora do sistema. Ele anda pelo `_process` do `Jogo` (`Jogo.avancar_relogio`, no máximo 0,25 s por quadro), só com o mundo aberto, fora de menu e com o app em primeiro plano. Obras, produção e treino continuam no `Jogo/Segundo`, na hora do sistema.
- Estado da partida só em dados simples no `Jogo` (nada de nós ou Resources); mudanças emitem `estado_mudou`, e quem grava é só o Save.
- **Gravação agrupada:** nunca gravar a cada mudança. Mudanças só emitem `estado_mudou` (ou `Jogo.marcar_mudanca()`); o Save grava a cada 10 s no máximo, ao pausar/fechar, ou quando alguém chama `Save.salvar_agora()` depois de uma mudança importante. Posição do herói nunca chama `salvar_agora()`.
- **Combate:** dano acontece num **quadro da animação** (sinais `frame_changed`/`animation_finished`), nunca num tempo solto. Valores de combate (dano, alcance, recarga, empurrão) em **constantes nomeadas** (`combate/golpes.gd`, `heroi/espada.gd`) ou na ficha, nunca número solto.
- **Inimigo** (o que a espada acerta): grupo `"inimigos"`, `pos_mapa`, `esta_vivo()`, `receber_golpe(dano, empurrao)`. Andar com colisão só por `mapa.cabe()` / `mapa.deslizar()`.
- **Troca de cena só pelo `Telas`** (`Telas.ir_para("rua")`), nunca `change_scene_*` direto: ele grava, mostra "Carregando…" e carrega em segundo plano.
- Modo da câmera ("chao"/"torre") só por `Jogo.mudar_modo_camera()`; quem precisa reagir ouve `modo_camera_mudou` (nada de ligar/desligar câmera, herói ou joystick direto de outro lugar).
- Save só em JSON com dados simples; mudou o formato, suba `Save.VERSAO` e converta o antigo.
- Tamanho e posições do mapa só pelas constantes e funções de cada mapa (`base/mapa_base.gd`: `TAMANHO_BASE`, `dentro_da_base()`, `no_fosso()`…; `rua/mapa_rua.gd`: `TAMANHO`), nunca número solto.

## Documentos

- `docs/GDD.md` é **cópia** do GDD oficial no Claude Docs. Não edite aqui; mudanças de design são feitas no oficial e copiadas.
- `assets/LISTA.md` é a fonte única sobre a arte (situação, tamanho, ponto de apoio, como gerar). Atualize ao criar ou mudar arte.
- Andamento do projeto: seção "Ordem de trabalho" do GDD.

## Arte

- Tiles e natureza: PixelLab (créditos limitados; pergunte antes de gerar).
- Tropas, construções e ícones: desenhados em código (`tools/*.py`, Pillow). Nunca edite os PNGs à mão; mude o script e gere de novo.
- Exceção, **arte recebida pronta** (marcada no `assets/LISTA.md`, hoje o goblin e os golpes invertido/subindo do herói): só copiar, nunca gerar de novo nem redesenhar. O `tools/tropas_mini.py` pula o que está em `PRONTOS`.
- Tropa nova: dicionário `CH` em `tools/tropas_mini.py`, depois `python tools/tropas_mini.py` e `python tools/gera_spriteframes.py .`
- Na Godot: `centered = false` e `offset` = menos o ponto de apoio (pé), para pisar no tile e o `y_sort` funcionar.
- Pixel art: filtro Nearest e zoom só em números inteiros.
