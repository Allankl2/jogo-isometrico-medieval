# Arquitetura do jogo

Como o código está montado e as regras técnicas que valem para o projeto todo. Para o design (o que o jogo é), veja o [GDD](GDD.md).

Atualizado em 17/12/2026 (Etapa 1: base navegável).

## Visão geral

```
Jogo (autoload)  ──recursos_mudaram──►  HUD (ui/hud)
                                         ▲ instanciado dentro de
Base (base/base.tscn)
├── Chao        TileMapLayer iso 64x64 (base/chao.tres), base 24x24 no meio
├── Selecao     losango da casa tocada (atrás dos objetos)
├── Objetos     Node2D com y_sort: castelo, torre de comando, árvores, pedras
├── SelecaoFrente  mesmo losango, por cima, 50% transparente
├── Balao       nome do objeto tocado (temporário)
├── Camera      base/camera_base.gd ──toque_no_mundo──► mapa_base.gd
└── HUD         ui/hud.tscn
```

| Peça | Arquivo | Responsabilidade |
| --- | --- | --- |
| Jogo | `autoload/jogo.gd` | Estado global da partida. Hoje: recursos (`tem`, `gastar`, `adicionar`) e o sinal `recursos_mudaram`. |
| Base | `base/mapa_base.gd` | Gera o chão, coloca castelo, árvores e pedras, guarda a grade de ocupação, converte tela ↔ casa e reage ao toque. |
| Câmera | `base/camera_base.gd` | Arrastar, zoom (pinça, rodinha, teclado), limites do mapa e decide se um gesto foi toque ou arrasto. |
| HUD | `ui/hud.gd` | Mostra os recursos e os botões; respeita a área segura do celular. |
| Tropa | `tropas/tropa.gd` | Animação e direção de uma tropa (ainda só usada na cena de teste). |

**Regra de comunicação:** de baixo para cima por **sinais**, de cima para baixo por **chamada de função**. O HUD não conhece o mapa; o mapa não conhece o HUD. Quem precisa de recursos fala com o autoload `Jogo`.

## Coordenadas isométricas

É a parte que mais gera bug em jogo isométrico. Três sistemas de coordenadas convivem:

| Sistema | Tipo | Exemplo | Onde aparece |
| --- | --- | --- | --- |
| **Tela** | `Vector2` | posição do dedo | eventos de toque e mouse |
| **Mundo** | `Vector2` | posição de um Sprite2D | nós, câmera |
| **Casa** (tile) | `Vector2i` | `(31, 32)` | grade de ocupação, TileMapLayer |

- Tile: **32 x 16 px** (losango 2:1), TileSet `Diamond Down`. Terreno de 64 x 64 casas (ver "Mundo e base").
- No `Diamond Down`, `x + 1` anda meia casa para a **direita e para baixo** na tela e `y + 1` anda para a **esquerda e para baixo**; `(x + 1, y + 1)` fica logo abaixo.
- **Tela → mundo:** só pela câmera, `camera.tela_para_mundo(pos_tela)` (considera zoom, posição e a escala do stretch).
- **Mundo → casa:** `mapa.casa_da_posicao(pos_mundo)`.
- **Casa → mundo:** `mapa.centro_da_casa(casa)` devolve o **centro do losango**.
- Nunca faça a conta isométrica à mão; use sempre essas funções.
- Direções das tropas seguem os eixos do mapa: direita-baixo = sudeste, esquerda-baixo = sudoeste, direita-cima = nordeste, esquerda-cima = noroeste.

## Ponto de apoio, offset e y_sort

Quem fica na frente é decidido pelo `y_sort` do nó `Objetos`: **quem tem o `y` maior é desenhado por cima**. Para isso funcionar, a posição de cada nó tem que ser o **ponto onde ele pisa no chão**, não o canto da imagem.

- Sprites usam `centered = false` e `offset = -(ponto de apoio)`. O ponto de apoio de cada arte está em [`assets/LISTA.md`](../assets/LISTA.md).
- Assim, `position` = centro da casa onde o objeto pisa.
- Construção 2x2 (castelo): a posição é o meio das 4 casas, e a grade de ocupação marca as 4.
- Em empate de `y`, vale a ordem na árvore de nós.

## Mundo e base

| Constante (`base/mapa_base.gd`) | Valor | O que é |
| --- | --- | --- |
| `TAMANHO_MUNDO` | 64 | casas de lado do terreno todo |
| `INICIO_BASE` | 20 | primeira casa (x e y) da base |
| `TAMANHO_BASE` | 24 | casas de lado da base (casas 20 a 43) |
| `CENTRO_BASE` | 32 | o castelo ocupa 31..32 x 31..32 |
| `CASA_TORRE_COMANDO` | (34, 32) | torre de comando, 1 casa afastada da face de baixo à direita do castelo (colada, se misturava com o desenho dele) |

- **Nunca use número solto** para tamanho ou posição do mapa: use as constantes e as funções `dentro_do_mapa()` (terreno), `dentro_da_base()` (onde se constrói), `na_divisa()` e `no_caminho()`.
- **Chão:** piso de pedra 6x6 em volta do castelo; caminhos de terra em cruz cruzando o terreno todo pelo meio (x ou y = 31, 32); **divisa** = anel de terra logo fora da base (casas 19 e 44), para não ocupar espaço de construção; lagoa dentro da base; rochas na borda do terreno.
- **Objetos:** 15 árvores e 6 pedras na base (mais perto das bordas dela) e 140 árvores e 45 pedras fora, todos com a semente fixa 2026. Ordem: castelo → torre de comando → objetos da base → objetos de fora.
- **Torre de comando:** ficha `construcoes/fichas/torre_comando.tres` (arte da torre de arqueiros, sem custo, `construivel = false`, `movivel = false`, `maximo_por_base = 1`).
- A câmera pode ver o terreno todo (limites = terreno + 2 casas de margem).

## Grade de ocupação

`mapa_base.gd` guarda `ocupacao: Dictionary` de `Vector2i` (casa) → nó que está nela.

- Uma casa está **livre** se está dentro do mapa, não está na `ocupacao` e não é água (`esta_livre`).
- Todo objeto colocado no mapa **precisa** ser registrado na `ocupacao` e ter os metadados `nome` e `casa`.
- Na Etapa 2 (construir), mover e remover construções vai passar por aqui: é o ponto central para testar.

## Toque: HUD × mapa × arrasto

1. A câmera recebe todo evento de toque e mouse.
2. Se o toque começou num controle do grupo **`hud_bloqueia`** (barra de cima, botões), a câmera ignora: o HUD trata.
3. Se o dedo andou mais de `LIMIAR_TOQUE` (10 px de tela) entre apertar e soltar, foi **arrasto**: move a câmera e não seleciona nada.
4. Dois dedos = **pinça**: zoom, e também não seleciona.
5. Senão, foi **toque**: a câmera emite `toque_no_mundo(pos_mundo)`.
6. O mapa usa `casa_tocada()`: se o ponto cai num **pixel visível** de um objeto (ex.: copa da árvore), seleciona a casa do objeto; senão, a casa do chão. Objetos são checados de frente para trás.

Painel novo do HUD que deve bloquear o toque no mapa: adicione ao grupo `hud_bloqueia`.

## Pixel art nítida

- Filtro **Nearest** no projeto inteiro (`default_texture_filter=0`).
- Zoom da câmera: durante o gesto pode ter valor quebrado, mas ao soltar **encaixa em 2, 3 ou 4** (`ZOOM_MIN`, `ZOOM_MAX`). Nunca deixe zoom quebrado parado.
- Tela base 1280 x 720, stretch `canvas_items` com aspecto `expand`; orientação `sensor_landscape` (paisagem para os dois lados).
- HUD afastado do recorte da câmera do celular pela área segura (`DisplayServer.get_display_safe_area`), refeito ao girar.

## Fichas de dados

Os números do jogo (custo, tempo, vida, dano, produção) ficam em **fichas**: arquivos `.tres` de um `Resource` com `class_name`. O código e os testes leem do mesmo lugar; para balancear, mude a ficha, não o código. O GDD continua sendo a referência de design.

| Ficha | Script | Arquivos |
| --- | --- | --- |
| Construção | `construcoes/dados_construcao.gd` (`DadosConstrucao`) | `construcoes/fichas/<id>.tres`: castelo, serraria, fazenda, quartel, torre_arqueiros |
| Tropa e monstro | `tropas/dados_tropa.gd` (`DadosTropa`) | `tropas/fichas/<id>.tres`: soldado, arqueiro, mago, goblin, esqueleto, ogro |

**Campos de `DadosConstrucao`:** `id`, `nome`, `custo` (ex.: `{"ouro": 50}`), `tempo_obra` (s), `tamanho` (1x1 ou 2x2); combate: `vida`, `dano`, `alcance` (casas), `intervalo_ataque` (s) — `dano` 0 = não ataca; produção: `producao_tipo`, `producao_por_minuto`, `capacidade`; visual: `textura`, `ponto_apoio`.

**Campos de `DadosTropa`:** `id`, `nome`, `custo` (vazio nos monstros), `tempo_treino` (s), `vida`, `dano`, `alcance` (casas; 1 = corpo a corpo), `velocidade` (px/s), `intervalo_ataque` (s), `animacoes` (SpriteFrames de `tropas/animacoes/`).

**Regra de ouro: ficha é só leitura.** A Godot carrega cada `.tres` uma vez e entrega **a mesma cópia** para todo mundo; se o código mudasse a vida na ficha do goblin, todos os goblins mudariam. Por isso:

- Nada altera uma ficha em tempo de execução. Vida atual, obra em andamento, produção guardada ficam no nó ou no estado do `Jogo`.
- Para usar um valor que vai mudar, copie: `var vida := ficha.vida`. Para dicionários, `ficha.custo.duplicate()` antes de alterar.
- O teste "fichas continuam iguais ao disco" roda as operações e compara cada ficha com uma cópia lida de novo do disco.

**Valores provisórios:** o que o GDD ainda não define tem valor de partida e o nome do campo listado em `provisorios` na própria ficha. Fica num campo, e não num comentário, porque o editor da Godot apaga comentários ao salvar um `.tres`. Arte que ainda não existe (hoje: a fazenda) deixa `textura` vazia e `"textura"` em `provisorios`.

**Animações das tropas:** `tropas/animacoes/<id>.tres`, gerados por `tools/gera_spriteframes.py`. Recursos iniciais: `autoload/jogo.gd`.

## Testes

- `testes/rodar_testes.gd` roda sem plugin: carrega `base/base.tscn` de verdade, espera 2 frames e testa recursos, fichas (`testes/testes_fichas.gd`), mapa, câmera e as correções já feitas. Sai com código 1 se algo falhar.
- `testes/cenas/teste_mapa.tscn` é uma cena de vitrine (mapa 12x12 com construções e tropas, para conferir o `y_sort`) usada em prévias; não faz parte do jogo.
- `base/mapa_base.gd` tem um modo `--demo` (simula mouse) para gravar prévias: `godot --path . -- --demo`.
