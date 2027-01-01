# Lista de assets

Prévias (só no PC, fora do git): `assets/_preview/lote1.png`, `assets/_preview/soldado_folha.png`, `assets/_preview/soldado_animado.gif`, `assets/_preview/teste_mapa.png`, `assets/_preview/teste_mapa.gif`, `assets/_preview/teste_mapa_mini.png`, `assets/_preview/teste_mapa_mini.gif`

| Nome | Arquivo | Pedido usado | Tamanho | Data | Situação |
|---|---|---|---|---|---|
| grama | tiles/grama/grama.png | bright saturated green grass with tiny yellow and white flowers on top of brown dirt, medieval fantasy, warm colors, light from top-left (thick tile, lineless, basic shading) | 32x32 | 2026-12-16 | aprovado (REFERÊNCIA DE ESTILO para todos os tiles) |
| terra | tiles/terra/terra.png | packed brown dirt path with small pebbles on top of darker dirt, medieval fantasy, warm saturated colors, light from top-left (thick tile) | 32x32 | 2026-12-16 | aprovado |
| agua | tiles/agua/agua.png | flat deep blue water surface covering the entire top face edge to edge, seamless, no rim, no border, no stone edge, small white wave highlights, brown dirt sides, medieval fantasy, light from top-left (thick tile, lineless, basic shading) | 32x32 | 2026-12-16 | aguardando aprovação |
| piso_pedra | tiles/piso_pedra/piso_pedra.png | rough jagged grey stone rock surface with cracks, solid bedrock, on top of grey stone sides, medieval fantasy, light from top-left (thick tile) | 32x32 | 2026-12-16 | guardado para o chão do castelo |
| rocha | tiles/rocha/rocha.png | rough natural grey rock outcrop, uneven jagged surface, dark cracks, warm grey tones, brown dirt sides, not bricks, not tiles, medieval fantasy, light from top-left (thick tile, lineless, basic shading; mesmos ajustes da grama) | 32x32 | 2026-12-16 | aguardando aprovação |
| arvore | natureza/arvore/arvore.png | single leafy green oak tree with brown trunk, round chibi cartoon shape, isometric view, medieval fantasy, warm saturated colors, light from top-left, shadow to bottom-right (high top-down, contorno 1 cor) | 64x64 | 2026-12-16 | aprovado |
| pedra_grande | natureza/pedra_grande/pedra_grande.png | single large grey boulder rock with a few cracks and small moss spots, minable stone, isometric view, medieval fantasy, light from top-left, shadow to bottom-right (high top-down, contorno 1 cor) | 64x64 | 2026-12-16 | aprovado |


### Chão da visão de cima (ARTE RECEBIDA PRONTA)

Feito pelo desenho-do-game (branch `claude/project-thread-blocos-topdown-xokgnz`, commit 274b1f8). Só copiar: nunca gerar de novo nem redesenhar aqui. Copiados para a main só os que a cena de teste usa (23/12/2026): `tiles/topdown/grama/grama_1..4.png`, `tiles/topdown/terra/terra_1..5.png` e `tiles/topdown/agua/agua_1..3.png`, todos 32x32, sem transparência. A cena de teste (`testes/cenas/chao_cima.tres`) usa os 12 juntos numa folha só, `tiles/topdown/folha_chao.png` (160x96; linha 0 grama 1–4, linha 1 terra 1–5, linha 2 água 1–3), para desenhar o chão com uma textura só (de ~460 para 10 desenhos por quadro). A folha só copia os pixels, sem mudar nenhum: é montada por `python tools/folha_chao_cima.py` (rode de novo se um PNG mudar) e um teste confere cada tile, pixel a pixel, com o PNG recebido. A folga entre os tiles fica com a Godot (`use_texture_padding`), para não aparecer risco na emenda. A cena escolhe a variação pela casa. O resto (natureza) fica no branch até ser preciso; o retrato veio no lote 5 da etapa 2. Ainda não existem as bordas entre chãos: hoje os chãos se encontram em corte reto. Desde o lote 3 da etapa 2 (23/12/2026) a base e a rua usam o chão de cima, em folhas próprias montadas pelo mesmo script: `tiles/topdown/folha_base.png` (160x160; linhas grama 1–4, terra 1–5, água 1–3, rocha 1–3, piso lajes 1 e 2 com musgo) e `tiles/topdown/folha_rua.png` (160x256; terra 1–5, terra roxa 1–4, grama roxa 1–3, estrada 1–3, estrada roxa 1–3, água 1–3, água escura 1–3, água roxa 1–3; o anel do meio usa a estrada normal até ter arte própria, decisão do Allan). Copiados nessa hora do 274b1f8, sem mudar: `tiles/topdown/rocha/` (rocha 1–3, cascalho 1–2), `tiles/topdown/piso_pedra/` (lajes 1, lajes 2 com musgo, seixos 1–2), `tiles/topdown/rua/` (todos os 23) e `tiles/topdown/grama/grama_fechada_1.png`; cascalho, seixos, grama fechada e as marcas da estrada ainda sem uso. Um teste confere cada tile das folhas, pixel a pixel. A seleção da casa (`ui/selecao.png`) virou um quadrado 32x32 (desenhado em `tools/ui_icones.py`).

### Árvores e pedras da visão de cima (ARTE RECEBIDA PRONTA)

Do mesmo commit 274b1f8 (branch `claude/project-thread-blocos-topdown-xokgnz`), copiadas sem mudar nenhum byte para `natureza/topdown/` em 24/12/2026 (lote 3). Só copiar: nunca gerar de novo nem redesenhar aqui. Duas variações de cada; qual vai em cada casa sai da semente e da casa (`mapa_iso.gd`, `variacao_objeto`; na base a semente fixa 2026, na rua a da partida), sem mudar onde elas nascem.

| Arquivo | Tamanho | Ponto de apoio (pé) | Onde |
|---|---|---|---|
| natureza/topdown/arvore/arvore_1.png e _2 | 128x128 | (64, 120) | base |
| natureza/topdown/pedra/pedra_1.png e _2 | 64x64 | (32, 56) | base; rua níveis 0 e 1 |
| natureza/topdown/arvore_seca/arvore_seca_1.png e _2 | 128x128 | (64, 120) | rua níveis 0 e 1 |
| natureza/topdown/arvore_roxa/arvore_roxa_1.png e _2 | 128x128 | (64, 120) | rua nível 2 |
| natureza/topdown/cristal_roxo/cristal_roxo_1.png e _2 | 64x64 | (32, 56) | rua nível 2 |

Na Godot: `centered = false` e `offset` = menos o pé, que fica no meio da casa. A árvore continua ocupando 1 casa; a copa (uns 92 px, quase 3 casas) fica meio transparente quando cobre o herói, uma tropa ou a prévia (regra do C3). A arte antiga de 64x64 (`natureza/arvore`, `arvore_seca`, `arvore_roxa`, `pedra_grande`, `pedra_roxa`) fica no projeto sem uso no jogo (só a cena de teste `testes/cenas/teste_mapa.tscn`), até o ok do Allan no celular.

### Tiles de cor lisa (PROVISÓRIOS, só da cena de teste da visão de cima)

Liberados pelo Allan em 23/12/2026 só para a cena de teste `testes/cenas/teste_cima.tscn` (lote T1). Desde o lote seguinte ao T2 a cena usa o chão de cima de verdade e estes tiles ficaram sem uso (guardados até a troca terminar). O jogo de verdade não pode usar: um teste confere que nenhum arquivo fora de `testes/`, `tools/` e `assets/_preview/` aponta para eles. Script: `python tools/tiles_lisos.py`. Cor lisa com borda de 1 pixel um pouco mais escura, para ver a grade.

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| grama lisa | tiles/lisos/grama.png | 32x32 | 2026-12-23 | provisório (só teste) |
| terra lisa | tiles/lisos/terra.png | 32x32 | 2026-12-23 | provisório (só teste) |
| água lisa | tiles/lisos/agua.png | 32x32 | 2026-12-23 | provisório (só teste) |

## Personagens (desenhados em código, sem IA, sem custo)

### Herói da visão de cima (ARTE RECEBIDA PRONTA)

Feito pelo desenho-do-game (branch `claude/project-thread-heroi-topdown-0j42lp`, commit 57b1da7, a pasta copiada inteira como está nesse commit em 23/12/2026; antes era a do 64cf010), aprovado pelo Allan. Só copiar: nunca gerar de novo nem redesenhar aqui. Pasta `tropas_mini/heroi_topdown/`: 16 tiras de quadros 64x64 (`parado_*` 4 quadros, `andando_*` 6 (384x64), `correndo_*` 6 (384x64; as 4 do commit 4a0db12, copiadas em 23/12/2026, espada erguida), `ataque_*` 3, nas direções baixo, cima, direita e esquerda) e `folha.png` (256x768, só para conferir). A cena de teste usa `correndo_*` (1,7 casa por segundo, 10 quadros por segundo: um quadro a cada 5,44 px de chão andado, o ritmo informado por quem desenhou); as tiras `andando_*` ficam sem uso. A `folha.png` ainda mostra a corrida antiga: valem as 4 tiras separadas. Pé em (32, 55): na Godot `centered = false` e `offset = (-32, -55)`, filtro Nearest. SpriteFrames: `python tools/heroi_cima_frames.py .` grava `testes/cenas/heroi_cima_frames.tres` (a cena de teste) e `heroi/heroi_cima.tres` (o herói do jogo, desde o lote 4 da etapa 2: parado, correndo, ataque e morrer). `morrer_*` (4 quadros 64x64, 256x64, espada erguida que cai ao lado; pé na linha 55): copiadas em 23/12/2026 do commit 1a0d144 do mesmo branch (iguais às do 5dd09a5 no branch dos blocos). Os 5 golpes usam a tira `ataque_*` até ter a arte de cada um (provisório); a luz da espada (rastro) fica escondida, porque a arte dela é isométrica.


### Soldado grande (antigo)

Era gerado por `tools/soldado.py`, quadros 32x32. Removido; continua no histórico do git.

| Nome | Arquivos | Data | Situação |
|---|---|---|---|
| soldado grande (parado, andar, atacar, morrer) | (removido) | 2026-12-16 | substituído pelas tropas mini |

### Tropas mini

Script: `tools/tropas_mini.py`. Cada arquivo é uma tira horizontal: parado 2 quadros, andar 4, atacar 3, morrer 4. Direções: sudeste, sudoeste, nordeste, noroeste.
SpriteFrames prontos em `tropas/animacoes/<nome>.tres` (gerados por `python tools/gera_spriteframes.py .`): parado 3 fps, andar 8, atacar 10, morrer 8 sem loop. Na Godot: `centered = false` e offset = menos o pé.
Cada pasta também tem `folha.png`, que junta todas as animações do personagem (só para conferir, o jogo não usa).

**Gerar de novo ou criar personagem:** edite o dicionário `CH` em `tools/tropas_mini.py`, rode `python tools/tropas_mini.py` e depois `python tools/gera_spriteframes.py .` (na pasta `game/`).

**Arte recebida pronta** (não sai do script; não gerar de novo nem editar): o goblin inteiro (o script pula os nomes em `PRONTOS`) e os golpes `golpe_horizontal_invertido` / `golpe_vertical_subindo` do herói (o script não gera esses arquivos).

| Nome | Arquivos | Quadro | Pé (offset) | Data | Situação |
|---|---|---|---|---|---|
| heroi | tropas_mini/heroi/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-17 | aprovado (corpo a corpo; capa vermelha, tiara dourada) |
| heroi: golpes | tropas_mini/heroi/golpe_horizontal_<direção>.png e golpe_vertical_<direção>.png (4 quadros, sem loop) | 24x24 | x 11, y 21 | 2026-12-17 | aprovado |
| heroi: golpes no outro sentido | tropas_mini/heroi/golpe_horizontal_invertido_<direção>.png e golpe_vertical_subindo_<direção>.png (4 quadros, sem loop) | 24x24 | x 11, y 21 | 2026-12-18 | aprovado (recebidos prontos no zip golpes_novos; não estão no `tropas_mini.py`, não gerar de novo) |
| heroi novo (garoto da abertura) | tropas_mini/heroi_novo/<animação>_<direção>.png: as mesmas 32 tiras do heroi (parado, andar, atacar, morrer e os 4 golpes), mesmos nomes e tamanhos | 24x24 | x 11, y 21 (conferido no P1: os 116 quadros pisam na mesma linha do heroi antigo) | 2026-12-21 | aprovado (recebido pronto, branch claude/project-thread-ru6buq, commit d9621e6; não sai do `tropas_mini.py`, não gerar de novo). Em uso do P1 até o lote 3 da etapa 2 (`tropas/animacoes/heroi_novo.tres`, gerado por `gera_spriteframes.py`); desde o lote 4 o jogo usa o herói de cima (`heroi_topdown/`). Este e o heroi antigo continuam guardados e só saem depois do ok do Allan |
| soldado | tropas_mini/soldado/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-17 | aprovado |
| arqueiro | tropas_mini/arqueiro/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-17 | aprovado |
| mago | tropas_mini/mago/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-17 | aprovado |
| goblin | tropas_mini/goblin/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-18 | aprovado (goblin novo, recebido pronto no zip goblin_novo; fora do `tropas_mini.py`, que o pula em `PRONTOS`) |
| esqueleto | tropas_mini/esqueleto/<animação>_<direção>.png | 24x24 | x 11, y 21 | 2026-12-17 | aprovado |
| ogro | tropas_mini/ogro/<animação>_<direção>.png | 32x32 | x 15, y 29 | 2026-12-17 | aprovado |

### Biomas da rua (gerados em código)

Script: `tools/corrupcao.py` (rode na pasta `game/`). Recolore a arte que já existe, sem PixelLab: verde vira roxo da corrupção e marrom vira cinza-arroxeado; "meio" troca metade dos pixels de um pelo outro (sempre igual). Se um tile original mudar, rode o script de novo.

Na rua, cada casa tem um **nível** pela distância do portão, com ruído para a borda ficar irregular: **0** = terra seca, **1** = transição, **2** = corrupção. Dentro da base continua a grama verde.

| Nível | Chão | Caminho | Água | Árvore | Pedra |
|---|---|---|---|---|---|
| 0 | tiles/terra/terra.png | tiles/rua/estrada.png | tiles/agua/agua.png | natureza/arvore_seca/arvore_seca.png | natureza/pedra_grande/pedra_grande.png |
| 1 | tiles/rua/terra_roxa_meio.png | tiles/rua/estrada_meio.png | tiles/rua/agua_meio.png | natureza/arvore_seca/arvore_seca.png | natureza/pedra_grande/pedra_grande.png |
| 2 | tiles/rua/grama_roxa.png | tiles/rua/estrada_roxa.png | tiles/rua/agua_roxa.png | natureza/arvore_roxa/arvore_roxa.png | natureza/pedra_roxa/pedra_roxa.png |

Tamanhos e pontos de apoio iguais aos originais (tiles 32x32; árvore e pedra 64x64). Aprovado em 2026-12-17. Desde o lote 3 (24/12/2026) as árvores e pedras da rua usam a arte nova de cima (veja "Árvores e pedras da visão de cima"); as colunas Árvore e Pedra acima são da arte antiga.

### Efeitos

Script: `tools/efeitos.py`. Rastro da espada do herói, tiras de 3 quadros de 48x48 (aparecendo, completo, sumindo), pé do herói em x 24, y 40 do quadro (o sprite 24x24 do herói fica em 13, 19). Nas direções de costas (nordeste, noroeste) o rastro vai **atrás** do herói; nas de frente, **na frente**. Toca junto com os quadros 2 a 4 do golpe.

| Nome | Arquivos | Quadro | Ponto de apoio | Data | Situação |
|---|---|---|---|---|---|
| rastro horizontal | efeitos/rastro_horizontal_<direção>.png | 48x48 | x 24, y 40 | 2026-12-17 | aprovado |
| rastro vertical | efeitos/rastro_vertical_<direção>.png | 48x48 | x 24, y 40 | 2026-12-17 | aprovado |
| rastro horizontal invertido | efeitos/rastro_horizontal_invertido_<direção>.png | 48x48 | x 24, y 40 | 2026-12-18 | aprovado (recebido pronto no zip golpes_novos; não está no `efeitos.py`) |
| rastro vertical subindo | efeitos/rastro_vertical_subindo_<direção>.png | 48x48 | x 24, y 40 | 2026-12-18 | aprovado (recebido pronto no zip golpes_novos; não está no `efeitos.py`) |

## Construções isométricas (desenhadas em código; não usadas desde o lote C2)

Scripts: `tools/construcoes.py` (castelo, quartel, serraria, muro) e `tools/torre_arqueiros.py`. Na Godot: `centered = false` e offset = menos o ponto de apoio, para a construção pisar certinho no tile e o `y_sort` funcionar.

**Gerar de novo:** `python tools/construcoes.py` e `python tools/torre_arqueiros.py` (este ainda tem caminhos fixos da prévia no fim do script; ajuste antes de rodar).

| Nome | Arquivo | Tamanho | Ponto de apoio | Data | Situação |
|---|---|---|---|---|---|
| castelo | construcoes/castelo/castelo.png | 128x150 (2x2 tiles) | x 64, y 118 | 2026-12-17 | aprovado |
| quartel | construcoes/quartel/quartel.png | 128x128 (2x2 tiles) | x 60, y 104 | 2026-12-17 | aprovado |
| serraria | construcoes/serraria/serraria.png | 128x128 (2x2 tiles) | x 64, y 104 | 2026-12-17 | aprovado |
| torre de arqueiros | construcoes/torre_arqueiros/torre_arqueiros.png | 64x96 (1 tile) | x 32, y 84 | 2026-12-17 | aprovado |
| fazenda | construcoes/fazenda/fazenda.png | 128x128 (2x2 tiles) | x 64, y 104 | 2026-12-19 | aprovado (recebida pronta, fora dos scripts; ponto de apoio conferido no chão em 19/12/2026) |
| pedreira | construcoes/pedreira/pedreira.png | 128x128 (2x2 tiles) | x 64, y 104 | 2026-12-19 | aprovado (recebida pronta, fora dos scripts; ponto de apoio conferido no chão em 19/12/2026) |
| mina de ouro | construcoes/mina_de_ouro/mina_de_ouro.png | 128x128 (2x2 tiles) | x 64, y 104 | 2026-12-19 | aprovado (recebida pronta, fora dos scripts; ponto de apoio conferido no chão em 19/12/2026) |
| muro reto A | construcoes/muro/muro_reto_a.png | 64x64 (1 tile) | x 32, y 48 | 2026-12-17 | aprovado |
| muro reto B | construcoes/muro/muro_reto_b.png | 64x64 (1 tile) | x 32, y 48 | 2026-12-17 | aprovado |
| muro poste | construcoes/muro/muro_poste.png | 64x64 (1 tile) | x 32, y 48 | 2026-12-17 | aprovado |

## Construções de cima (4 estágios, recebida pronta, usada no jogo desde o lote C2)

Arte recebida pronta no commit `922dee6` (48 PNG e o `COMO_USAR.md`), copiada sem mudar nenhum byte para `construcoes/topdown/<pasta>/<pasta>_estagio1.png` a 4. **Não gerar de novo nem editar** (um teste confere o sha256 de cada PNG). Estágios: 1 palha e estaca, 2 madeira, 3 pedra, 4 fortificado. O ponto de apoio é o meio da borda de baixo da área (não o centro). Qual estágio aparece: o nível do castelo em uso em todas, menos o quartel, que segue o nível dele (decisão do Allan; o 4º desenho do quartel fica sem uso). A torre de comando usa o desenho da torre de arqueiros.

| Construção | Arquivos | Área | Tamanho do PNG | Ponto de apoio | Situação |
|---|---|---|---|---|---|
| castelo | construcoes/topdown/castelo/castelo_estagio1.png a 4 | 4x4 | 160x192 | x 80, y 184 | usado |
| quartel, serraria, fazenda, pedreira, mina de ouro | construcoes/topdown/<pasta>/<pasta>_estagio1.png a 4 | 3x3 | 128x176 | x 64, y 168 | usado (quartel até o estágio 3) |
| torre de arqueiros e torre de comando | construcoes/topdown/torre_arqueiros/torre_arqueiros_estagio1.png a 4 | 1x1 | 64x136 | x 32, y 128 | usado |
| muralha (horizontal, vertical, poste, meias peças) | construcoes/topdown/muralha/*_estagio1.png a 4 | ver `COMO_USAR.md` | ver `COMO_USAR.md` | ver `COMO_USAR.md` | usado no jogo (lote C4): `muralha/muro.gd` escolhe a peça pelos vizinhos |

## Fogueira e tocha de cima (recebidas prontas, lote F2)

Arte recebida pronta na branch `claude/project-thread-fogueira-tocha-j2pbao` (commit `00018d9`), juntada na `vila/f2-fogueira` sem mudar nenhum byte, com o `COMO_USAR.md` dela (as medidas). Feita por código por quem desenhou, sem IA de imagem. **Não gerar de novo nem editar.** Tiras de 6 quadros, 110 ms cada, em ciclo; sem halo de luz no PNG (a luz é do jogo).

| Arte | Arquivo | Área | Tira / quadro | Ponto de apoio | Situação |
|---|---|---|---|---|---|
| fogueira (pedras, lenha e fogo) | construcoes/topdown/fogueira/fogueira.png | 2x2 | 960x192 / 160x192, 6 quadros | x 80, y 152 (base do 2x2, 1 casa acima do pé do castelo: os dois têm o mesmo centro) | usado (lote F2): anima também na visão de cima e para com o jogo pausado |
| terra em volta da fogueira | construcoes/topdown/fogueira/fogueira_chao.png | dentro do 4x4 | 160x192, 1 quadro | o mesmo encaixe da fogueira | usado (lote F2): na camada do chão, embaixo de quem anda; some ao virar castelo |
| tocha (estágios 1 a 4) | construcoes/topdown/tocha/tocha_estagio1.png a 4 | 1x1 | 384x96 / 64x96, 6 quadros | x 32, y 88 | usado (lote F3): a tocha da loja, estágio pelo nível do castelo (1 na fogueira) |

As artes antigas (as duas seções abaixo) continuam no projeto até o ok do Allan no celular.

## Acampamento do senhor da floresta (recebido pronto, lote L1b)

Arte recebida pronta na branch `claude/project-thread-urko9i` (commit `ca0f074`, do desenho-do-game), trazida sem mudar nenhum byte. Feita por código por quem desenhou, sem IA de imagem. **Não gerar de novo nem editar.**

| Arte | Arquivo | Área | Tamanho / quadro | Ponto de apoio | Situação |
|---|---|---|---|---|---|
| fogueira do acampamento | construcoes/topdown/acampamento/fogueira_acampamento.png | 2x2 | 384x112 / 64x112, 6 quadros (110 ms, em ciclo) | x 32, y 104 (base do 2x2); base do fogo em (32, 80), centro da luz | usado (lote L1b) |
| chão queimado | construcoes/topdown/acampamento/fogueira_acampamento_chao.png | 2x2 | 64x112 | o mesmo encaixe da fogueira | usado (lote L1b): na camada do chão, embaixo de quem anda |
| barraca | construcoes/topdown/acampamento/barraca.png | 2x2 | 64x96 | x 32, y 88 | usado (lote L1b): ao lado da fogueira |
| bilhete no chão | construcoes/topdown/acampamento/bilhete.png | 1x1 | 32x32 | x 16, y 32 | usado (lote L1b) |
| machado velho (ícone) | ui/icones/machado_velho.png | | 16x16 | | usado (lote L1b): ao lado do "+ Machado velho" no mundo |
| machado velho (ícone grande) | ui/icones/machado_velho_32.png | | 32x32 | | usado (lote L1b): na linha do item, na mochila |

Ainda provisório: o **senhor** é o herói de cima (`heroi/heroi_cima.tres`, `parado_baixo`) tingido de marrom (`COR_SENHOR` em `senhor/acampamento.gd`), pé em (32, 55). Falta o senhor parado (4 direções ou só de frente), quadro 64x64 como o herói, pé em (32, 55). Falta também o herói golpeando com o machado (hoje usa os golpes da espada).

## Evolução das construções (4 estágios, recebida pronta, isométrica, não usada no jogo)

Arte dos 4 estágios do GDD (palha e estaca, madeira, pedra, fortificado), recebida pronta nos branches `claude/project-thread-0zs14u` (castelo e quartel), `claude/project-thread-2p4zxt` (muralha, madeira estilo viking) e `claude/project-thread-lonn5q` (serraria, fazenda, pedreira e mina), juntados em 21/12/2026. **Ainda não é usada no jogo**: o jogo continua com as imagens de cima. Não gerar de novo nem editar. Os pontos de apoio são os mesmos das imagens de hoje do mesmo tamanho, a conferir no chão quando os estágios entrarem no jogo.

| Construção | Arquivos | Tamanho | Ponto de apoio (a conferir) | Situação |
|---|---|---|---|---|
| castelo | construcoes/castelo/estagios/castelo_estagio1.png a 4 | 128x150 | x 64, y 118 | aprovado, não usado |
| quartel | construcoes/quartel/estagios/quartel_estagio1.png a 4 | 128x128 | x 60, y 104 | aprovado, não usado |
| serraria | construcoes/serraria/estagios/serraria_estagio1.png a 4 | 128x128 | x 64, y 104 | aprovado, não usado |
| fazenda | construcoes/fazenda/estagios/fazenda_estagio1.png a 4 | 128x128 | x 64, y 104 | aprovado, não usado |
| pedreira | construcoes/pedreira/estagios/pedreira_estagio1.png a 4 | 128x128 | x 64, y 104 | aprovado, não usado |
| mina de ouro | construcoes/mina_de_ouro/estagios/mina_de_ouro_estagio1.png a 4 | 128x128 | x 64, y 104 | aprovado, não usado |
| muralha (poste, reto A, reto B) | construcoes/muro/estagios/muro_poste_estagio1.png a 4, muro_reto_a_estagio1.png a 4, muro_reto_b_estagio1.png a 4 | 64x64 | x 32, y 48 | aprovado, não usado |

## Interface

### Tela inicial (recebida pronta)

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| fundo animado do castelo | ui/inicial/fundo_castelo_anim.png | 3200x1080: 12 quadros de 800x360 (4 colunas x 3 linhas), 110 ms, em ciclo; mostrado em dobro (1600x720), centralizado | 2026-12-27 | usado (lote inicio/castelo; recebido pronto, commit `2a65203`, aprovado pelo Allan; não gerar de novo nem editar) |
| fundo parado do castelo | ui/inicial/fundo_castelo.png | 1600x720 | 2026-12-27 | aprovado, não usado (recebido pronto no mesmo commit) |
| degradê de cima | ui/inicial/degrade_cima.png | 4x150; esticado só na largura, no topo | 2026-12-27 | usado (lote inicio/castelo; recebido pronto) |
| degradê de baixo | ui/inicial/degrade_baixo.png | 4x170; esticado só na largura, embaixo | 2026-12-27 | usado (lote inicio/castelo; recebido pronto) |
| título Hollowstone | ui/inicial/titulo_hollowstone.png | 484x60; em x (L − 480) / 2, y 18 | 2026-12-27 | usado (lote inicio/castelo; recebido pronto; no lugar do título em texto) |
| lanterna do menu | ui/inicial/marca_lanterna.png | 144x36: 6 quadros de 24x36, 110 ms, em ciclo; mostrada em dobro (48x72), y 588 | 2026-12-27 | usado (lote inicio/castelo; recebido pronto; no lugar da tocha). Também marca o item escolhido do menu de pausa (48x72 em x 32, topo da linha + 4) |
| fundo da tela inicial (fogueira) | ui/inicial/inicial_fogueira.png | 1600x720 | 2026-12-21 | aprovado, não usado desde o lote inicio/castelo (recebido pronto do canvas "Criação de personagem", desenho "B: fogueira"; fica no projeto; não gerar de novo nem editar) |
| tocha do menu | ui/inicial/chama_menu.png | 48x120 (desenho 24x60 em dobro) | 2026-12-21 | aprovado, não usado desde o lote inicio/castelo (recebido pronto do mesmo canvas; fica no projeto) |

### Pausa (recebida pronta)

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| engrenagem | ui/icones/engrenagem.png | 16x16; mostrada em 32x32 (dobro), Nearest | 2026-12-27 | usado (lote pausa/menu): o botão da pausa no canto de cima à esquerda do HUD (recebido pronto no commit `2a65203`) |
| engrenagem apertada | ui/icones/engrenagem_apertada.png | 16x16; mostrada em 32x32 (dobro), Nearest | 2026-12-27 | usado (lote pausa/menu): com o dedo em cima e com a pausa aberta (recebido pronto no mesmo commit) |

### Tela de nome (recebida pronta)

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| clareira à noite (fundo da tela de nome) | ui/nome/clareira_noite.png | 1600x720 | 2026-12-22 | aprovado (recebido pronto do canvas "Criação de personagem", desenho "Nome B", decisão 8 do Allan; cortada no meio em telas mais estreitas; não gerar de novo nem editar). O herói em cima dela é o quadro `parado_sudeste` do heroi novo aumentado 8x (192x192) |

### Vídeo da abertura (recebido pronto)

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| vídeo da abertura (história até ele abrir os olhos na floresta) | video/abertura.ogv | Ogg Theora + Vorbis, 1280x720, 24 fps, 78 s, 29,2 MB (30.623.841 bytes) | 2026-12-22 | aprovado (recebido pronto do Allan como `abertura_hollowstone_jogo_v2`, salvo na pasta do jogo com a extensão `.bin`; só trocado o nome e a extensão, o conteúdo é o mesmo: SHA-256 `3bc8780f…72ee136`). Legenda gravada na imagem, embaixo e no meio. Toca no Novo jogo, depois da tela de status; o som sai no canal "Master" (só o volume do aparelho). **Não gerar de novo nem editar.** Versão nova: trocar o arquivo pelo mesmo nome (só a versão final vai para o git: cada versão soma uns 30 MB no histórico) |

Sem o vídeo (arquivo faltando ou estragado), a abertura mostra no lugar as 6 telas de texto do P4 (telas pretas só com a frase, sem imagem provisória).

### Retratos

| Nome | Arquivo | Tamanho | Data | Situação |
|---|---|---|---|---|
| retrato do heroi novo | ui/retratos/heroi_novo.png | 48x48 | 2026-12-21 | aprovado (recebido pronto, mesmo branch do heroi novo). Usado do P1 ao lote 4 da etapa 2; guardado |
| retrato do heroi de cima | ui/retratos/heroi_topdown.png | 48x48 | 2026-12-23 | recebido pronto (desenho-do-game, commit 274b1f8, copiado sem mudar no lote 5 da etapa 2). HUD em 1x, 48x48; tela de status aumentado 5x, 240x240. A tela de nome mostra o herói de cima `parado_baixo` aumentado 4x (256x256) |

- Botões de ação do HUD: só ícone em pixel art, sem fundo, com área de toque mínima de 48x48 px. Ícones novos saem de tools/ui_icones_botoes.py.

### Desenhado direto no jogo (provisório, sem PNG)

Peças que ainda não têm arte e são desenhadas com `_draw()` no código. Quando a arte existir, troque e tire daqui.

| Peça | Script | Como é |
|---|---|---|
| ponte | `mundo/ponte.gd` | losangos marrons com tábuas, 1 por casa |
| sinal do golpe forte carregado | `heroi/sinal_forte.gd` | faísca dourada de 4 pontas com contorno escuro, 50 px acima do pé do herói, pulsando de leve (formato provisório) |
| seta da ponte | `ui/seta_borda.gd` | triângulo dourado com contorno escuro e o texto "Ponte para a base" |
| número de dano | `combate/numero_dano.gd` | texto branco com contorno escuro que sobe e some |
| moeda | `inimigos/moeda.gd` | losango dourado pequeno com sombra e brilho piscando |
| loja de construções | `construir/loja.gd`, `construir/estilo.gd` | janela marrom escura com cartões (arte da construção reduzida, nome, custo com ícones) e botão dourado |
| prévia de construir | `construir/posicionador.gd` | a arte meio transparente e losangos verdes (pode) ou vermelhos (não pode) por casa; botões dourados Cancelar e Construir |
| área da base e pátios | `construir/area_base.gd` | casas travadas escurecidas, contorno dourado da área e losangos claros (vermelhos se não cabem) dos pátios, só na torre |
| botão Voltar | `ui/botao_voltar.gd` | botão dourado 180x64 no canto de baixo à esquerda, igual em toda tela e painel |
| tela inicial | `inicio/tela_inicial.gd` | menu em texto (fila no centro), frase, versão e os painéis da pergunta de apagar e das opções; o resto é arte pronta (castelo, degradês, título, lanterna) |
| tela de status | `personagem/tela_status.gd` | ficha escura com molduras marrons, brasas laranja, botões − vermelho e + azul, painel do status escolhido (cores e textos do canvas "Status A") |
| balão de ação | `construir/balao_acao.gd` | janela marrom escura com título e botão dourado (Limpar, Melhorar) em cima do objeto |
| barra da obra | `construcoes/barra_obra.gd` | barra dourada em fundo escuro em cima da construção, com os segundos que faltam |

