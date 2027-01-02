# Arquitetura do jogo

Como o código está montado e as regras técnicas que valem para o projeto todo. Para o design (o que o jogo é), veja o [GDD](GDD.md).

Atualizado em 18/12/2026 (Rua e combate: goblins, ouro e desmaio; golpe pelo sentido do arrasto).

## Visão geral

```
Jogo (autoload) ──recursos_mudaram──► HUD (ui/hud)
  │  estado da partida      ──segundo_passou──► construções (1 Timer só)
  │  tempo real             ──estado_mudou──► Save (autoload) ──► user://save.json
  │                         ──modo_camera_mudou──► mapa_base.gd (troca câmera, herói, joystick)
  ▼ lido por
Telas (autoload) ── troca de cena: base ⇄ rua, com "Carregando…"

Base (base/base.tscn) — mapa_base.gd herda de construcoes/mapa_vila.gd → mundo/mapa_iso.gd (desde o M5f2)
├── Chao        TileMapLayer iso (base/chao.tres): base 24x24 + divisa + fosso (casas 17..46)
├── Ponte       mundo/ponte.gd: ponte de madeira desenhada em código sobre o fosso
├── Selecao     quadrado da casa tocada (atrás dos objetos)
├── Objetos     Node2D com y_sort: construções (construcoes/construcao.tscn, montadas de Jogo.construcoes), árvores, pedras
│   └── Heroi   heroi/heroi.tscn (criado de Jogo.heroi), com a Camera do modo "chao"
├── SelecaoFrente  mesmo quadrado, por cima, 50% transparente
├── Balao       nome do objeto tocado (temporário)
├── Camera      base/camera_base.gd (modo "torre") ──toque_no_mundo──► mapa_base.gd
└── HUD         ui/hud.tscn
    ├── Joystick  ui/joystick.tscn ──toque_rapido──► mapa_base.gd
    └── Desempenho  ui/desempenho.gd (contador, só na versão de teste)

Rua (rua/rua.tscn) — mapa_rua.gd herda de combate/luta_no_mapa.gd → mundo/pedacos.gd → construcoes/mapa_vila.gd → mundo/mapa_iso.gd (M5f1 e M5f2)
├── Chao        48x48 (rua/chao_rua.tres), fosso nas colunas x = 0 e 1, tiles pelo nível
├── Ponte       volta para a base
├── Objetos     (y_sort) árvores, pedras, o Heroi, goblins (inimigos/goblin.tscn) e moedas
├── Goblins     inimigos/gerador_goblins.gd: nascer, renascer, vez de atacar, moedas
└── HUD         o mesmo ui/hud.tscn: selo do saque e a entrada de ataque (sem bolinha), sem Subir/Tropas/Atacar
    └── Raiz/SetaPonte  ui/seta_borda.gd ("Ponte para a base" quando ela sai da tela)
```

| Peça | Arquivo | Responsabilidade |
| --- | --- | --- |
| Jogo | `autoload/jogo.gd` | A "foto" da partida (recursos, construções, herói, modo da câmera, contador de batalhas) e as contas de tempo real. **Não** desenha nada, **não** grava arquivo e **não** conhece o mapa. |
| Save | `autoload/save.gd` | Grava e carrega o arquivo `user://save.json`. **Não** sabe as regras do jogo: pede a foto ao `Jogo` (`exportar_estado`) e devolve (`aplicar_estado`). |
| Construção | `construcoes/construcao.gd` | Mostra uma construção: lê a entrada de `Jogo.construcoes` e a ficha. Fica meio transparente enquanto a obra não termina. |
| Telas | `autoload/telas.gd` | **Toda troca de cena passa por aqui** (`Telas.ir_para("rua")`): avisa o `Jogo`, grava, mostra "Carregando…", carrega a cena em segundo plano e troca. Ao abrir o jogo, leva para a cena onde a partida foi salva. |
| Mapa iso | `mundo/mapa_iso.gd` | O que a base e a rua têm em comum: grade de ocupação, tela ↔ casa, `pode_andar`, ponte, criar o herói e conferir se ele pisou no fim da ponte. |
| Camada da vila | `construcoes/mapa_vila.gd` | As regras de construir que a base e o mundo grande usam iguais (lote M5f2): área pelo nível do castelo, onde cabe, pátio do quartel, não fechar a vila, construir, mover, pôr de volta, limpar, melhorar castelo e quartel, muro, e as ferramentas do modo torre. Cada mapa diz o que é dele pelos ganchos. |
| Base | `base/mapa_base.gd` | Gera o chão (base, divisa, fosso), monta as construções a partir de `Jogo.construcoes`, coloca árvores e pedras, liga a ponte para a rua e reage ao toque. |
| Rua | `rua/mapa_rua.gd` | Área de luta fora da base (48x48): chão, caminho, lagoas, árvores e pedras pelo nível de corrupção; ponte de volta; seta para a ponte. |
| Golpes | `combate/golpes.gd` | Regras puras do combate: tabela dos golpes e quem a área acerta. |
| Mira | `combate/mira.gd` | Regras puras do ataque sem a bolinha: para que lado o herói golpeia e que golpe o jeito de tocar pede. |
| Espada | `heroi/espada.gd` | Faz o golpe do herói (animação, quadros de dano, rastro, empurrão, pausa de impacto, tremida). |
| Entrada de ataque | `ui/entrada_ataque.gd` | Ataque da rua: lê o toque e o mouse e pede o golpe para o ponto. |
| Sinal do forte | `heroi/sinal_forte.gd` | Faísca em cima do herói quando o golpe forte carregou. |
| Goblin | `inimigos/goblin.gd` | Máquina de estados do goblin (parado, vagando, perseguir, atacar, voltar, morrer), com os números da ficha. |
| Bando | `inimigos/gerador_goblins.gd` | Faz nascer e renascer os goblins, decide quem pode atacar (máx. 2) e cuida das moedas. |
| Bioma | `rua/bioma.gd` | Nível de corrupção de cada casa (função pura `nivel_corrupcao`). |
| Seta | `ui/seta_borda.gd` | Seta na borda da tela apontando um ponto do mundo fora da tela. |
| Ponte | `mundo/ponte.gd` | Desenha as tábuas da ponte em código (provisório, até haver arte). |
| Câmera | `base/camera_base.gd` | Câmera do modo torre: arrastar, zoom (pinça, rodinha, teclado), limites do mapa e decide se um gesto foi toque ou arrasto. No modo chão fica presa (`livre = false`), mas continua decidindo os toques. |
| Herói | `heroi/heroi.gd` | Anda com o joystick ou WASD/setas, bate nos objetos, escolhe a animação e tem a câmera do modo chão. Avisa o `Jogo` quando muda de casa. |
| Joystick | `ui/joystick.gd` | Joystick flutuante da metade esquerda da tela; toque rápido sem arrastar vira toque no mundo. Perder o foco (janela, aplicação, pausa) solta o dedo. |
| HUD | `ui/hud.gd` | Mostra os recursos, o aviso de ataque e os botões de cada modo (Subir/Descer trocam o modo pelo `Jogo` e gravam na hora); respeita a área segura do celular. |
| Tropa | `tropas/tropa.gd` | Animação e direção de uma tropa (as do pátio e a cena de teste). |
| Tropas no pátio | `tropas/tropas_patio.gd` | Desenha o exército pronto parado no pátio do quartel (nó `TropasPatio` do mapa da base). |
| Caminho | `caminho/caminho_base.gd` | Busca de caminho das tropas na área da base (`AStarGrid2D`), refeita só quando o mapa muda. |
| Tropa que luta | `tropas/tropa_luta.gd` | Tropa que luta sozinha (T4), por enquanto só na arena de teste. Regras e números provisórios em `combate/luta_tropas.gd`. |

**Regra de comunicação:** de baixo para cima por **sinais**, de cima para baixo por **chamada de função**. O HUD não conhece o mapa; o mapa não conhece o HUD. Quem precisa de recursos fala com o autoload `Jogo`.

## Coordenadas isométricas

É a parte que mais gera bug em jogo isométrico. Três sistemas de coordenadas convivem:

| Sistema | Tipo | Exemplo | Onde aparece |
| --- | --- | --- | --- |
| **Tela** | `Vector2` | posição do dedo | eventos de toque e mouse |
| **Mundo** | `Vector2` | posição de um Sprite2D | nós, câmera |
| **Casa** (tile) | `Vector2i` | `(31, 32)` | grade de ocupação, TileMapLayer |

- Tile: **32 x 32 px**, casa quadrada (desde o lote 3 da etapa 2; antes era o losango 32 x 16). Mapa da base: casas 17 a 46 (30 x 30, ver "Mundo e base"); rua: 48 x 48 (`TAMANHO` em `rua/mapa_rua.gd`).
- `x + 1` anda uma casa (32 px) para a **direita** na tela e `y + 1` uma casa para **baixo**.
- Chão: uma folha por mapa (`assets/tiles/topdown/folha_base.png` e `folha_rua.png`, montadas por `tools/folha_chao_cima.py`). Cada fonte do TileSet é um tipo de chão e aponta para uma linha da folha (`margins`), então o id da fonte continua dizendo o tipo; a variação de cada casa sai de `mapa.pintar_chao(casa, fonte)` (sempre a mesma para a mesma casa). Os arquivos ainda se chamam `mapa_iso.gd` por história.
- **Tela → mundo:** só pela câmera, `camera.tela_para_mundo(pos_tela)` (considera zoom, posição e a escala do stretch).
- **Mundo → casa:** `mapa.casa_da_posicao(pos_mundo)`.
- **Casa → mundo:** `mapa.centro_da_casa(casa)` devolve o **centro da casa**.
- Nunca faça a conta da casa à mão; use sempre essas funções.
- Direções das tropas e do goblin: a arte ainda é isométrica (sudeste, sudoeste, nordeste, noroeste). Na grade quadrada, `Tropa.direcao_de(v, atual)` escolhe a direção reta do movimento na tela, com a folga na diagonal, e mostra a arte do mesmo eixo do mapa (direita = sudeste, baixo = sudoeste, cima = nordeste, esquerda = noroeste). O ritmo do "andar" segue a velocidade (`Tropa.ritmo_andar`, pedido do QA na etapa 2): cada tropa anda no chão os mesmos px por quadro de antes (`PX_POR_QUADRO_ANDAR`: soldado, arqueiro e esqueleto 3,75; mago 3,125; ogro 2,5; goblin 4,5; provisório até medir o passo na arte), então o pé não escorrega com a casa de 32 px; o goblin vagando, na metade da velocidade, anda na metade do ritmo.
- Direções do herói (desde o lote 2 da etapa 2, `heroi/direcoes.gd`): as 4 retas `direita`, `baixo`, `cima` e `esquerda`. Desde o lote 4 o herói usa a arte de cima com o mesmo nome da direção (`parado_direita`, `correndo_baixo`, `ataque_cima`, `morrer_esquerda`; `heroi/heroi_cima.tres`, quadros 64x64, pé em 32,55). `Direcoes.arte` (direita = sudeste, baixo = sudoeste, cima = nordeste, esquerda = noroeste) ficou para o goblin, as tropas e os rastros guardados, que ainda são isométricos.

## Ponto de apoio, offset e y_sort

Quem fica na frente é decidido pelo `y_sort` do nó `Objetos`: **quem tem o `y` maior é desenhado por cima**. Para isso funcionar, a posição de cada nó tem que ser o **ponto onde ele pisa no chão**, não o canto da imagem.

- Sprites usam `centered = false` e `offset = -(ponto de apoio)`. O ponto de apoio de cada arte está em [`assets/LISTA.md`](../assets/LISTA.md).
- Assim, `position` = centro da casa onde o objeto pisa.
- Construção 2x2 (castelo): a posição é o meio das 4 casas, e a grade de ocupação marca as 4.
- Em empate de `y`, vale a ordem na árvore de nós.

## Estado da partida

O autoload `Jogo` guarda tudo o que precisa ser salvo, **só em dados simples** (Dictionary, Array, int, float, String), nunca nós nem Resources. Assim o Save grava em JSON e o estado não depende da tela aberta.

| Campo | Exemplo | O que guarda |
| --- | --- | --- |
| `recursos` | `{"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50}` | os 4 recursos |
| `construcoes` | `[{"id_unico": 1, "tipo": "castelo", "casa": [31, 31], "fim_obra": 1765990000, "ultima_coleta": 1765990000}]` | `casa` = canto de menor x e y; tempos em segundos Unix inteiros |
| `heroi` | `{"vida": 100, "posicoes": {"base": {"casa": [35, 33], "direcao": "direita"}, "rua": {...}}}` | vida (0 a 100) e a última posição em cada cena; `Jogo.posicao_heroi(cena)` / `guardar_posicao_heroi()` |
| `cena_atual` | `"base"` ou `"rua"` | onde a partida está; o jogo abre nela |
| `saque_saida` | `0` | ouro juntado na rua; vira ouro de verdade ao entrar na base pela ponte |
| `modo_camera` | `"chao"` ou `"torre"` | |
| `batalhas_desde_ataque` | `0` | a cada 2 batalhas, ataque à base (por enquanto só o contador) |
| `proximo_id` | `3` | próximo `id_unico` |
| `hora_maxima` | `1765990000` | maior hora já vista, para perceber o relógio voltando |

- **Jogo novo** (`novo_jogo()`): recursos iniciais, castelo e torre de comando já prontos, herói ao lado da torre, modo `"chao"`. As casas vêm das constantes do mapa.
- O mapa **monta** as construções a partir da lista: primeiro as fixas (castelo, torre de comando), depois árvores e pedras (semente fixa, sempre nos mesmos lugares), depois as demais.
- `recursos_mudaram` só é emitido quando um valor muda de verdade (somar 0, gastar custo vazio ou tirar de quem já está em 0 não emite). O HUD atualiza na hora quando ele chega: compra e coleta são raras.
- `estado_mudou` avisa que há algo para salvar; **não** grava nada (ver Salvamento, lote C). Para mudanças fora das funções do `Jogo`, chame `Jogo.marcar_mudanca()`.
- **Um único Timer** (`Jogo/Segundo`, 1 s) emite `segundo_passou`: o que muda com o tempo (obra, produção, contagem) se atualiza nele. Nunca um Timer por construção, nunca `_process` para isso.

## Salvamento

**Arquivo:** `user://save.json` (pasta privada do app; no PC, `%APPDATA%\Godot\app_userdata\Jogo Isometrico Medieval\`). Só JSON com dados simples, nunca `.tres` nem `store_var` de objetos (um `.tres` vindo de fora pode carregar código).

```json
{
	"versao": 6,
	"recursos": {"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50},
	"construcoes": [
		{"id_unico": 1, "tipo": "castelo", "casa": [31, 31], "fim_obra": 1765990000, "ultima_coleta": 1765990000},
		{"id_unico": 2, "tipo": "torre_comando", "casa": [35, 32], "fim_obra": 1765990000, "ultima_coleta": 1765990000}
	],
	"heroi": {"vida": 100, "posicoes": {"base": {"casa": [35, 33], "direcao": "direita"}}},
	"cena_atual": "base",
	"saque_saida": 0,
	"modo_camera": "chao",
	"batalhas_desde_ataque": 0,
	"proximo_id": 3,
	"hora_maxima": 1765990000,
	"removidos": [],
	"fila": [],
	"exercito": {},
	"personagem": {"nome": "", "status": {"forca": 1, "vigor": 1, "agilidade": 1, "inteligencia": 1, "percepcao": 1, "labia": 1}, "criado": false}
}
```

**Gravação segura:** escreve `save.tmp` e depois renomeia para `save.json` (o renomear substitui o antigo). Se o app for cortado no meio da escrita, o `save.json` anterior continua inteiro. Antes de renomear, o `Save` relê o `.tmp` e confere os bytes com o texto que escreveu. Se o arquivo não ficou inteiro (aparelho sem espaço), ele apaga o `.tmp`, avisa e devolve `false`, e o `save.json` anterior não é tocado. As cópias de segurança (`copiar_antes_de_reorganizar` e `copiar_antes_do_mundo`) passam por `_copiar_inteiro(destino)`: copia para um `.tmp`, confere os bytes com o `save.json` e só então dá o nome final. Cópia cortada não fica, e a próxima tentativa copia de novo.

**Quando grava — nunca a cada mudança:**

| Quando | Como |
| --- | --- |
| Mudança importante (subir/descer da torre, atravessar a ponte, construir, coletar) | quem fez a mudança chama `Save.salvar_agora()` |
| App perde o foco ou vai para segundo plano (celular), fecha (PC) ou recebe o "Voltar" do Android | `NOTIFICATION_APPLICATION_FOCUS_OUT`, `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_CLOSE_REQUEST`, `NOTIFICATION_WM_GO_BACK_REQUEST` (o "Voltar" fecha o jogo por padrão) — só se houver mudança pendente |
| Fora disso | no tique de 1 s do `Jogo`, só se houver mudança e se a última gravação foi há 10 s ou mais |

O `Jogo` só **avisa** (`estado_mudou`); o `Save` decide. **A posição do herói nunca dispara gravação imediata:** ele muda a cada passo e entra só pelo agrupamento de 10 s (ou ao pausar/fechar).

**Ao carregar:** o JSON devolve todo número como `float`; o `Save` valida cada campo e converte para `int`. Depois chama `Jogo.verificar_relogio()`. Arquivo faltando: fica o jogo novo. Arquivo corrompido ou inválido (texto quebrado, campo faltando, tipo de construção que não existe, versão do futuro, status fora de 1 a 6): guarda uma cópia com data e hora no nome (`save.corrompido-AAAA-MM-DD_HH-MM-SS.json`; um segundo arquivo recusado não apaga a cópia do primeiro), começa um jogo novo só na memória, registra um aviso e **bloqueia a gravação** (`Save.bloqueado`): nada é escrito por cima do `save.json` até o jogador escolher Novo jogo na tela inicial. `Save.estado_carga` diz como foi: "sem_save", "ok" ou "recusado".

**Versão:** `Save.VERSAO` (hoje 9; a v8 troca as direções do herói pelos nomes retos, e direção desconhecida vira `baixo`; a v9 aceita `"guardada": true` e `"guardada_em"` numa construção, e o `_validar` copia os dois). Ao mudar o formato, suba a versão e converta os arquivos antigos em `_converter` (chamado no começo do `_validar`), para não apagar o progresso de quem já joga.

- **1 → 2** (lote R1): o herói `{casa, direcao}` vira `posicoes.base` (se a casa ainda existe no mapa novo; senão ele nasce ao lado da torre), vida cheia, `cena_atual` = base, saque 0.
- **2 → 3** (19/12/2026): a torre de comando muda de (34, 32) para (35, 32); se o herói estava parado na casa nova, vai para a casa ao lado dela.
- **3 → 4** (20/12/2026): campo `removidos` (casas das árvores e pedras limpas, vazio ao converter); a entrada do castelo pode ter `nivel` (opcional, 1 a 3).
- **4 → 5** (21/12/2026): campos `fila` (treinos do quartel) e `exercito` (tropas prontas), vazios ao converter; a entrada do quartel pode ter `nivel` (1 a 3).
- **5 → 6** (21/12/2026): campo `personagem` (`{nome, status, criado}`), com os status todos em 1 e `criado` = false ao converter (o save antigo mostra a criação uma vez).
- **6 → 7** (22/12/2026, lote M2 do mapa novo): campo `semente_rua`, a semente que o gerador do mundo usa para montar a rua. Fica gravada como **texto** (ex.: `"4611686018427387905"`), porque o JSON guarda número como `float` e perde os algarismos acima de 2^53. O save antigo recebe `"2027"`; a base não muda. No Novo jogo a semente é sorteada (número positivo até 2^63). Semente estragada (letras, `"+5"`, `"007"`, maior que 64 bits) faz o save ser recusado.
- **9 → 10** (lote C2): o castelo vai para o canto novo (30, 30) e entra o campo `limpar_patios` = true (sem o campo: false). Na primeira abertura da base, as árvores e pedras dos pátios dos quartéis (no nível de cada um, já no lugar novo) saem como se tivessem sido limpas (vão para `removidos`, sem render) e o campo volta para false, tudo na mesma gravação do fim do `_ready`. A marca fica no save até a base abrir (um save v9 aberto primeiro na rua é regravado como v10 com ela). Se só a natureza saiu, a base também faz a cópia do save e grava. Entra também `avisar_reorganizada` (sem o campo: false). Fora da conversão, natureza no pátio continua avisando para mover o quartel; limpar a pedra ou árvore da frente apaga o aviso na hora, e a melhoria bloqueada só por natureza diz "Limpe a frente do quartel ou mova-o".

- **10 → 11** (lote M5c do mundo grande; **só com a chave do mundo grande ligada**): entram `semente_mundo` (texto, como a da rua; ao converter, a mesma da rua), `vila` e `mudar_para_mundo`. `vila` é `{}` antes de fundar, ou `{"centro": [x, y], "portao": [x, y], "fundada_em": hora}` em casas do mundo. Ao converter, ela fica `{"centro": [32, 32], "portao": [44, 31], "fundada_em": 0}`: a vila de sempre, com o portão na chegada da ponte, e `fundada_em` 0 marca a vila de antes do mundo grande. `mudar_para_mundo` fica `true`. Nenhuma casa muda na conversão. Antes de abrir um save até a v10 com a chave ligada, o `Save` guarda o arquivo como estava em `save.antes_mundo_v11.json` (`copiar_antes_do_mundo`), e uma cópia que já existe nunca é regravada. Quem abrir o mundo (M5h) acha o lugar e chama `Jogo.mudar_vila_para(centro)`. Ela guarda a cópia, se ainda não existe, e anda tudo a mesma diferença (`Jogo.deslocar_vila`): construções, guardadas e muros também, o herói na base, as árvores e pedras limpas, o centro e o portão. Fila, exército, recursos e obras não têm casa e ficam iguais. Depois ela tira a marca e grava.
- **A chave:** `Jogo.MUNDO_GRANDE` (constante, `true` desde o lote M5h2) é o valor de partida de `Jogo.mundo_grande`, e só os testes mudam essa variável. `Save.versao()` dá a versão gravada e a maior aceita: 11 com a chave ligada, `Save.VERSAO` (10) com ela desligada. Com a chave desligada, o jogo grava e abre a v10 como antes, sem os campos novos, e um save v11 é recusado sem gravar por cima. A cópia de antes de reorganizar continua com o nome da v10.
- **Centro da vila:** `Jogo.aplicar_estado()` lê `vila.centro` do save (v11) para `Jogo.centro_vila` antes de a cena da base abrir. O mapa lê o centro ao abrir. Sem a vila (v10), o centro é o padrão (32, 32). A grade das tropas assina o canto da área com x e y (`canto_area()`), e não só o x.

**Testes:** usam `user://save_teste.json` e começam de um jogo novo; nunca mexem no save de verdade.

## Tempo real

Obra, produção e treino contam pela **hora do sistema** (`Jogo.agora()`, que usa `Time.get_unix_time_from_system()` arredondado para inteiro), nunca contando quadros nem com `Timer`. Por quê: a hora do sistema continua andando com o app fechado; um Timer só conta enquanto o jogo está aberto.

| Função | O que faz |
| --- | --- |
| `obra_pronta(c)` | `agora() >= fim_obra` |
| `segundos_para_terminar(c)` | quanto falta, nunca negativo |
| `producao_acumulada(c)` | mínimo entre a capacidade e (tempo desde a última coleta × taxa); só conta depois da obra |
| `coletar(c)` | passa a produção para os recursos; a contagem nova começa do tempo que as unidades coletadas gastaram (o resto de uma unidade pela metade não se perde); cheia, recomeça agora |
| `decorrido(desde)` | segundos desde um momento, nunca negativo |

**O jogador pode mudar o relógio do aparelho** (a documentação da Godot avisa disso):

- **Relógio voltando:** o `Jogo` guarda `hora_maxima`. A cada segundo (e ao carregar o save), `verificar_relogio()` compara; se a hora atual ficou menor, recua todos os `fim_obra` e `ultima_coleta` pela mesma diferença. Resultado: a obra continua faltando o mesmo, a produção guardada não some e não para de contar.
- **Relógio adiantado:** termina obras e enche produção antes da hora. Num jogo offline isso é aceitável (só o próprio jogador é afetado); não há como evitar sem internet.
- **Testes:** `Jogo.relogio_teste` (>= 0) troca a hora do sistema por uma hora simulada.

## Mundo e base

| Constante (`base/mapa_base.gd`) | Valor | O que é |
| --- | --- | --- |
| `INICIO_BASE` | 20 | primeira casa (x e y) da base (mantida para os saves antigos continuarem valendo) |
| `TAMANHO_BASE` | 24 | casas de lado da base (casas 20 a 43) |
| `BORDA` | 3 | casas em volta da base: 1 de divisa + `LARGURA_FOSSO` (2) de água |
| `PRIMEIRA_CASA` / `ULTIMA_CASA` | 17 / 46 | limites do mapa da base |
| `CENTRO_BASE` | 32 | o castelo ocupa 31..32 x 31..32 |
| `CASA_TORRE_COMANDO` | (35, 32) | torre de comando, 2 casas afastada da face de baixo à direita do castelo (com 1 o desenho encostava no castelo); a praça de pedra vai até a coluna dela (`PISO_FIM_X`) |
| `CASAS_PONTE` | (45..46, 31..32) | ponte 2x2 sobre o fosso (2 casas de largura, as mesmas linhas do caminho), no caminho que sai para baixo/direita na tela, perto da torre |

- **Nunca use número solto** para tamanho ou posição do mapa: use as constantes e as funções `dentro_do_mapa()` (base + borda), `dentro_da_base()` (onde se constrói), `na_divisa()`, `no_fosso()` e `no_caminho()`.
- **Vila com origem (lote M5a, preparação do mundo grande):** as constantes de posição acima (`CENTRO_BASE`, `CANTO_CASTELO`, `CASA_TORRE_COMANDO`, `INICIO_BASE`, `PRIMEIRA_CASA`/`ULTIMA_CASA`, `CASAS_PONTE`, `CASA_CHEGADA_PONTE`, `CASA_INICIAL_HEROI`) são as da **vila padrão**, com o centro em `CENTRO_PADRAO` (32, 32). O mapa lê o centro dele de `Jogo.centro_vila` no começo do `_ready` (`centro_vila`, fixo depois) e tudo sai dele pelas funções: `canto_castelo()`, `casa_torre_comando()`, `casa_inicial_heroi()`, `inicio_base()`, `primeira_casa()`/`ultima_casa()`, `canto_area()`/`ultima_da_area()` (Vector2i: com o centro fora da diagonal, x e y diferem), `casas_da_ponte()`, `casas_de_saida_ponte()`, `casa_chegada_ponte()` (a entrada da muralha) e `no_centro(casa_padrao)`; sem cena, `no_centro_em(casa_padrao, centro)` (o `Jogo` usa no jogo novo, no desmaio e na chegada pela ponte). Chão, divisa, fosso, cruz de terra, lagoa, natureza, área de construir, pátio, muralha, reorganizar, caminho das tropas e área desenhada na torre seguem o centro.
  - **Com a chave do mundo grande desligada, o centro é sempre o padrão:** o save é v10 e não guarda a vila, então `aplicar_estado` volta o centro para o padrão. Ligada (lote M5c), o centro vem de `vila.centro` no save v11 (seção "Salvamento"). `Jogo.novo_jogo(centro)` e `Jogo.mudar_vila_para(centro)` também mudam o centro; os testes usam (90, 70).
  - `inicio_area()`/`fim_area()` (int) ficaram para os testes antigos: dão o x, que só vale para y na vila padrão. O código do jogo usa `canto_area()`/`ultima_da_area()`, e desde o M5c a assinatura da grade das tropas (`caminho_base.assinatura`) também.
  - **Fixo de propósito:** as conversões do save (`save.gd`, v1→v2, v2→v3 e v9→v10) usam as constantes da vila padrão, porque todo save até a v10 tem a vila nela; a rua (`rua/mapa_rua.gd`, o `telas.gd` com a linha da ponte da rua, o passeio e o resumo do medidor) não depende da vila; o `muralha/muro.gd` só tem tamanhos de desenho em pixels.
- **Chão:** piso de pedra em volta do castelo (casas 29 a 35 em x, 29 a 34 em y, até a torre de comando); caminhos de terra em cruz pelo meio da base (x ou y = 31, 32) até a divisa; **divisa** = anel de terra logo fora da base (casas 19 e 44); **fosso** = 2 casas de água em volta (17-18 e 45-46); lagoa dentro da base. Sem muro: só a água separa a base da rua.
- **Objetos:** 15 árvores e 6 pedras, só dentro da base, com a semente fixa 2026. Ordem: castelo → torre de comando → árvores e pedras → demais construções.
- **Torre de comando:** ficha `construcoes/fichas/torre_comando.tres` (arte da torre de arqueiros, sem custo, `construivel = false`, `movivel = false`, `maximo_por_base = 1`).
- A câmera pode ver o mapa todo (limites = mapa + 2 casas de margem).

## Ponte e troca de cena (Telas)

A base e a rua são **cenas separadas**; só uma fica carregada. A ponte é o único caminho entre elas.

1. O mapa (`mapa_iso.gd`) confere a cada quadro se o herói está numa das **casas de saída** (as 2 casas da ponta da ponte, `CASAS_SAIDA_PONTE`). Se está, chama `Telas.ir_para(destino)` uma vez só.
2. `Telas.ir_para()` chama `Jogo.entrar_pela_ponte(cena)`: guarda a posição de chegada do herói na outra cena (logo depois da ponte, virado para longe dela), muda `cena_atual`, volta ao modo chão e, **se for a base, deposita o saque** em ouro. Depois `Save.salvar_agora()`.
3. Mostra a tela "Carregando…" (bloqueia toques), pede a cena com `ResourceLoader.load_threaded_request` e, quando ela fica pronta, `change_scene_to_packed`. Ao terminar, esconde a tela e emite `cena_trocada(nome)`.
   - **Indo para a rua** (lote M2): ao mesmo tempo, `preparar_mundo(Jogo.semente_rua, 3)` gera os dados do mundo numa thread (`WorkerThreadPool`). A tela continua desenhando o "Carregando…"; a troca só acontece com a cena carregada **e** o mundo pronto. A rua pega os dados com `Telas.mundo_da_rua(semente)` e só monta os pedaços. O último mundo fica na memória: voltar para a rua não gera de novo. Se a rua abrir sem passar pelo Telas (prévias), gera na hora. Fechar o jogo no meio da geração espera a thread terminar.
4. **Abrir o jogo:** a cena principal é sempre a base. No `_ready`, o mapa pergunta `Telas.abrir_cena_salva()`; se a partida foi salva na rua, o Telas troca (só na primeira cena do jogo) e a base nem se monta.

| Constante | Base | Rua |
| --- | --- | --- |
| `CASAS_SAIDA_PONTE` (levam para a outra cena) | (46, 31) e (46, 32) | (0, 24) e (0, 25) |
| `CASA_CHEGADA_PONTE` (onde o herói aparece) | (44, 31), virado para a esquerda | (2, 24), virado para a direita |

**Regra:** nunca use `get_tree().change_scene_*` direto; peça ao `Telas`.

## Rua e bioma

**Desde o lote M2 a rua sai do gerador do mundo** (seção "Gerador do mundo por semente"): 3x3 pedaços de 16x16 casas (48x48), com a semente da partida (`Jogo.semente_rua`: sorteada no Novo jogo; 2027 nos saves antigos). A rua dos saves antigos mudou de desenho (Allan, 22/12); se o herói estava numa casa que virou árvore ou água, ele nasce na casa livre mais perto.

- **Pedaços e reserva de nós:** `montar_pedaco(p)` pinta o chão do pedaço e põe as árvores e pedras dele; `desmontar_pedaco(p)` apaga o chão e guarda os objetos numa **reserva** (fora da árvore de nós e da ocupação). Montar de novo reaproveita os nós da reserva, sem criar nó novo. Montar um pedaço inteiro leva uns 1,5 ms no PC.
- **Pedaços que seguem o herói (lote M4):** a cada quadro, `atualizar_pedacos(casa do herói)` mantém montados os **3x3 pedaços em volta dele** (`JANELA`). Perto da borda do mundo a janela é puxada para dentro, então são sempre 9 pedaços; na rua normal (3x3) são os 9 de sempre e nada muda.
  - **Folga:** a janela só troca quando o herói passa `FOLGA_PEDACO` (2) casas da borda do pedaço. Andar para lá e para cá em cima da borda não monta nem desmonta nada.
  - **Orçamento:** monta e desmonta **uma linha de 16 casas por vez**, até gastar `ORCAMENTO_US` (2 ms) no quadro. Primeiro desmonta o que saiu da janela (os nós voltam para a reserva), depois monta do pedaço mais perto do herói para o mais longe. Trocar a janela inteira (9 pedaços saem, 9 entram, 288 linhas) leva uns 11 quadros no PC, com o pior quadro em uns 2,1 ms.
  - **Casa não montada não deixa andar** (sem chão = bloqueada) e os goblins só nascem na parte montada (`area_montada()`). Os limites da câmera são os do mundo todo (`_casas_do_mundo()`), não os da parte montada.
  - **Na abertura** a janela inteira é montada de uma vez, ainda atrás do "Carregando…".
  - **Rua maior só no APK de teste** (Allan, 22/12): com a marca `medidor` (`MARCA_APK_TESTE`), `lado_pedacos()` dá `LADO_PEDACOS_TESTE` (8x8 pedaços, 128x128 casas), para medir no Redmi o montar e desmontar andando. A ponte fica na mesma linha da rua normal (o gerador recebe `linha_ponte`). O APK normal e o PC continuam com 3x3. Os testes forçam o tamanho com `lado_forcado`.
- **O chão continua numa camada só** (`Chao`, um `TileMapLayer`). Se vale a pena separar por pedaço, mede-se no Redmi.

Cada casa da rua tem um **nível de corrupção** (`rua/bioma.gd`), pela distância `d` até a ponta da ponte (`ORIGEM_CORRUPCAO`) e um ruído suave (`FastNoiseLite`, de 0 a 1, com a semente da rua):

```
t = clamp((d - 4) / 12, 0, 1)
v = t * 1.3 - ruido * 0.6
nível 0 se v < 0.25; nível 1 se v < 0.5; senão nível 2
```

Até 4 casas da ponte é sempre 0 (terra seca); de 16 em diante é sempre 2 (roxo); no meio o ruído deixa a borda irregular. O nível escolhe os tiles (`rua/chao_rua.tres`: ids `CHAO` 0-2, `CAMINHO` 3-5, `AGUA` 6-8) e a arte da árvore e da pedra, pela tabela do `assets/LISTA.md`. `nivel_em(casa)` dá o nível de qualquer casa (os goblins do R4 nascem no nível 2).

- **Caminho:** sai reto da ponte por 6 casas e depois segue um ruído suave (±6 casas) até a outra borda.
- **Objetos (provisório):** lagoas, árvores e pedras na densidade da rua de antes (perto de 3 lagoas, 70 árvores e 25 pedras), fora do caminho, sem encostar e nada a até 4 casas da chegada da ponte.
- **HUD da rua:** retrato e vida (`Jogo.heroi.vida`), recursos, selo "Saque: N" (`Jogo.saque_saida`, atualizado pelo `estado_mudou`) e a seta "Ponte para a base" quando a ponte sai da tela. Sem torre e sem construir.

## Combate do herói

**Ataque sem a bolinha** (lote A1, GDD de 23/12/2026). `ui/entrada_ataque.gd` fica no HUD da rua (tela inteira, lê em `_input`) e pede o golpe com o ponto da tela (sinal `golpe_pedido(golpe, ponto)` → `rua.pedir_golpe`). A rua passa o ponto para o mundo e chama `heroi.atacar_para(golpe, lado)`; o lado é `Mira.direcao_para(Mira.origem(pé), ponto)`: o mais perto entre os 4, sem folga, medido 10 px acima do pé (`ALTURA_CORPO`), porque o jogador toca no corpo do goblin. O herói só vira se o golpe sair (fora da recarga e de outro golpe) e não anda até o ponto.
- PC: clique esquerdo = estocada; segurar o esquerdo 0,4 s (`Mira.TEMPO_FORTE`) e soltar = forte; clique direito = arco.
- Celular: toque rápido = estocada; segurar parado 0,4 s e soltar = forte; deslizar mais de 20 px (`Mira.ARCO_PX`) = arco, que sai na hora para o lado onde o dedo encostou. Vale o que acontecer primeiro (`Mira.Toque`): passou de 20 px antes de 0,4 s = arco; chegou a 0,4 s dentro dos 20 px = forte, e deslizar depois não muda. Soltar antes dos dois = estocada (também entre 0,25 e 0,4 s).
- Golpe forte carregado: `carga_mudou(true)` → `heroi.mostrar_carga` mostra a faísca de `heroi/sinal_forte.gd`; some ao soltar ou cortar.
- Joystick: sem ninguém andando, o primeiro dedo na metade esquerda é dele; o toque rápido ali (`toque_rapido`) vira a estocada para o ponto (ligado na rua). Com o joystick em uso, outro dedo ataca em qualquer lugar.
- Não vira ataque: toque que começa num botão do grupo `hud_bloqueia` (mesmo soltando fora), o mouse que a Godot cria do toque (`DEVICE_ID_EMULATION`), e toque cortado: `canceled`, perder o foco (`NOTIFICATION_APPLICATION_FOCUS_OUT`, `WM_WINDOW_FOCUS_OUT`, pausa do app) e o desmaio (`definir_ativo(false)`) soltam sem golpe, e o toque seguinte funciona.
- Na base não há ataque (a entrada só existe na rua). Provisório, para o Redmi: `TEMPO_FORTE`, `ARCO_PX`, `ALTURA_CORPO`, os danos e o formato do sinal.

**Golpes** (`combate/golpes.gd`, constantes provisórias):

| Golpe | Animação | Dano | Área | Alvos | Recarga | Rastro |
|---|---|---|---|---|---|---|
| Estocada | `atacar_*` | 6 | 1 casa, ±45° | 1 | 0,35 s | não |
| Horizontal (arco) | `golpe_horizontal_*` | 5 | 1,6 casa, meio-círculo (±90°) | até 3 | 0,70 s (2 x a estocada) | sim |
| Vertical (forte) | `golpe_vertical_*` | 12 | 2 casas, cone estreito (±25°) | 1 | 0,8 s | sim |

Lote A2 (23/12/2026): saíram o horizontal invertido e o vertical subindo, que só existiam para o lado do arrasto na bolinha (decisão do Allan). A arte deles continua guardada. A recarga do arco é `RECARGA_ESTOCADA * 2` (o GDD pede maior que a da estocada, sugestão o dobro); provisória até o teste no Redmi.

- Distâncias medidas no mapa (casas); o corpo do alvo conta com `RAIO_ALVO` = 0,3 casa. A frente é a direção da arte (`heroi.direcao`).
- **Visão de cima (lote 4 da etapa 2):** os 5 golpes tocam a mesma tira `ataque_<direção>` (3 quadros, `Espada.animacao_de`) até ter a arte de cada um (provisório, decisão do Allan); os números de cada golpe não mudaram. A luz da espada fica escondida (`Espada.RASTRO_LIGADO = false`): a arte dela é isométrica.
- **Dano num quadro da animação**, nunca por tempo solto: estocada no quadro 2; horizontal e vertical nos quadros 2 e 3 (a tira tem 3 quadros; antes 2 a 4).
- **A luz da espada protege:** nos quadros de dano, todo inimigo que está ou **entra** na área leva o golpe (uma vez por golpe, até o máximo de alvos) e é empurrado 0,3 casa para longe do herói. Vale mesmo com o rastro escondido.
- Impacto: número de dano subindo, pausa de 50 ms (`Engine.time_scale` 0,05, com timer que ignora o time_scale), tremida da câmera só no golpe forte (vertical). O piscar branco é do inimigo (R4).
- Durante o golpe o herói anda a 30% e não vira. A recarga conta do começo do golpe, pelo relógio da espada (tempo de jogo, não hora do sistema: é coisa de fração de segundo).
- O golpe acaba em `animation_finished` (a tira `ataque_*` não repete; se repetisse, a espada encerraria na primeira volta, `animation_looped`).
- O rastro (quando voltar a ter arte) é filho do herói: **na frente**, menos olhando para **cima** (de costas), quando fica atrás; o arquivo vem de `Espada.caminho_rastro(tipo, direcao)`.

**Inimigo** (regra para quem a espada acerta): nó no grupo `"inimigos"` com `pos_mapa` (casas), `esta_vivo()` e `receber_golpe(dano, empurrao)` (empurrão em casas; o inimigo respeita a própria colisão).

**Vida do herói:** `Jogo.heroi.vida` (100, provisório), mudada só por `Jogo.ferir_heroi()` / `curar_heroi()`. `heroi.receber_dano()` pisca em vermelho e dá **0,5 s sem levar dano** (`INVENCIBILIDADE`). Não regenera na rua. A barra do retrato mostra a vida.

## Goblins, ouro e desmaio

**Goblin** (`inimigos/goblin.gd`, ficha `tropas/fichas/goblin.tres`: vida 30, dano 6, alcance 1, velocidade 2,0125 casas por segundo (os 36 px/s de antes), intervalo 0,8 s, todos provisórios). Estados (`enum` + `match`):

| Estado | O que faz | Sai quando |
| --- | --- | --- |
| parado / vagando | espera 1 a 3 s e passeia até 3 casas de onde nasceu (meia velocidade) | herói a até 5 casas → perseguir |
| perseguir | anda direto até o herói (colisão do mapa, escorrega; não entra na ponte) | a 1 casa e com vez → atacar; herói a mais de 9 casas → voltar |
| atacar | animação `atacar`, **dano no quadro 2**, um ataque a cada 0,8 s | herói se afasta → perseguir |
| voltar | volta para onde nasceu | chegou → parado; herói a até 5 casas → perseguir |
| morrer | animação `morrer`, sai do grupo `inimigos`, solta moedas, some depois de 1 s | — |

- Procura o herói a cada 0,2 s (`pensar()`), com horários alternados entre os goblins; o movimento roda todo quadro.
- **No máximo 2 atacam ao mesmo tempo** (`pedir_vez` / `soltar_vez` no bando); os outros esperam a uns 1,8 casa.
- Levando golpe: perde vida (a ficha não muda), pisca em branco, é empurrado com colisão e passa a perseguir.
- Goblins não se empilham: se afastam um pouco uns dos outros.

**Bando** (`inimigos/gerador_goblins.gd`): a rua abre com 3 a 5 goblins em casas de nível 2, a 8 casas ou mais do herói; no máximo 5 vivos; cada morto renasce 120 s depois. Cada morte solta 3 a 5 **moedas** (desenhadas em código, `inimigos/moeda.gd`); o herói pega passando a até 0,6 casa: 5 de ouro cada, somado ao saque (`Jogo.somar_saque`) com "+N ouro" dourado. As moedas somem depois de 60 s. **Goblins e moedas não vão para o save**: a rua sempre abre com um bando novo. Por isso os tempos do bando (renascer, moedas) usam o relógio do próprio bando (tempo de jogo), e não a hora do sistema.

**Desmaio:** vida 0 → `heroi.desmaiar()` (animação `morrer`, não anda, não ataca, não leva dano) e o sinal `desmaiou`. A rua escurece, mostra "Você desmaiou… o saque se perdeu" e, depois de 2,5 s, chama `Telas.ir_para("base", "desmaio")`: o `Jogo.voltar_desmaiado()` zera o saque, enche a vida e põe o herói perto da torre (`Mapa.CASA_INICIAL_HEROI`); o Telas grava. Ao abrir o mapa, se a casa salva (ou essa) estiver ocupada, por exemplo por uma construção de um save antigo, o herói fica na casa livre **mais perto** (`heroi.casa_livre_perto()`, a de menor distância até 5 casas).

**Desempenho (18/12/2026, PC com GTX 1050 Ti, janela, sem vsync):** os números no PC variaram demais entre rodadas (335 FPS com 5 goblins numa rodada; 12 a 49 FPS em outras, até sem goblins), por causa da janela do Windows (foco, segundo plano, editor aberto), e não servem de referência. Com vsync ficou em 60 FPS. **O número que vale é o do celular:** contador de desempenho (3 dedos) na rua com 5 goblins; está no roteiro.

## Tela inicial

Primeira cena do jogo (`inicio/tela_inicial.tscn`), desenho do castelo (lote inicio/castelo). Arte recebida pronta em `assets/ui/inicial/`, filtro Nearest. Medidas com 720 de altura (a tela do jogo tem sempre 720; L = largura). Quem põe cada peça no lugar é `arrumar()`, ao montar e quando o tamanho muda (`resized`).

- **Fundo:** `fundo_castelo_anim.png`, 12 quadros de 800x360 (4 colunas x 3 linhas), 110 ms cada, em ciclo, em dobro (1600x720) e centralizado. Em tela mais larga que 1600 cresce até cobrir a tela. A animação (`animar(ms)`, chamada pelo `_process` com `Time.get_ticks_msec()`) só troca a região de uma `AtlasTexture`; a lanterna anda junto.
- **Degradês:** `degrade_cima.png` (150 de altura, no topo) e `degrade_baixo.png` (170, embaixo), esticados só na largura.
- **Título:** `titulo_hollowstone.png` em x (L − 480) / 2, y 18.
- **Menu:** uma fila no centro, de y 584 a 664 (`menu`, um Control com os itens e a lanterna). Cada item tem largura = texto + 92 (68 antes do texto, 24 depois), letra 44, vão de 24 entre eles. Só os itens visíveis entram na fila (Continuar só com save, Sair só no PC), e ela recentraliza quando um some.
- **Lanterna:** `marca_lanterna.png`, 6 quadros de 24x36, 110 ms, em dobro (48x72), y 588, no canto esquerdo do item marcado. O item marcado fica dourado (`COR_ITEM_MARCADO`), os outros com `COR_ITEM`; sombra de 3 px.
- **Frase e versão:** "Siga as luzes até o castelo." no centro, y 666, letra 22; a versão a 32 da direita, y 672, letra 20. As duas em A79DB8, com sombra de 2 px.
- **Painel aberto** (Opções ou a pergunta de apagar): o menu, a lanterna e a frase somem e o botão Voltar fica no canto deles; a versão continua.
- A arte antiga (`inicial_fogueira.png` e `chama_menu.png`) continua no projeto, sem uso.

- **Continuar** (só com `Save.estado_carga` = "ok"): vai para a cena salva (base ou rua). O que falta da criação vem de `Jogo.falta_na_criacao()`: save antigo com os status por escolher passa antes pelas telas de status e de nome, uma vez, **sem a abertura**; save do P3 (status já escolhidos, sem nome) e save com `criado` = true sem um nome que serve passam **só pela tela de nome** (`Telas.comecar_nome()`), uma vez, sem a abertura e sem mudar os status nem a vida. Nos dois casos volta para a base inteira.
- **Novo jogo**: sem arquivo, vai direto; com arquivo (mesmo estragado) pergunta "Começar de novo apaga o seu reino atual. Tem certeza?" (Cancelar / Apagar). Apagar só leva para a criação (`Telas.comecar_criacao(destino, true)`): status → abertura → nome, e **nada é apagado ainda**. Só no **Começar** da tela de nome o `Telas.concluir_nome()` chama `Save.apagar_e_recomecar()` (guarda `save.anterior.json`, apaga o `save.json`, libera a gravação, começa do zero) e então grava os status e o nome. Antes disso, o **Voltar** volta um passo (nome → status → tela inicial, desistindo com `Telas.desistir_criacao()`) e fechar o jogo no meio deixa o save antigo intacto (nada muda no `Jogo` antes do Começar).
- **Opções** (`inicio/opcoes.gd`, arquivo `user://opcoes.cfg`, fora do save): volume da música e dos efeitos (canais de áudio "Musica" e "Efeitos", criados no começo) e tela cheia (só no PC). Aplicadas pelo `Telas` ao abrir o jogo.
- **Sair**: só no PC. **Voltar do Android**: fecha o painel aberto (opções ou a pergunta); sem painel, fecha o jogo. Sair e fechar pelo Voltar **gravam antes** (nada é gravado se o save foi recusado). Com um painel aberto, o menu atrás dele não responde.
- **Botão Voltar** (`ui/botao_voltar.gd`): igual em toda tela e painel, sempre no canto de baixo à esquerda (24 px da borda, 180x80). Na tela inicial só aparece com um painel aberto (e fecha o painel); na tela de status volta para a inicial e na tela de nome volta para a status, sem mexer no save.
- **Regras de tela** (testadas por `testes/ui_cabe.gd` em 1280x720 e 1600x720; na tela inicial também com e sem save, no PC e no celular): cada botão e texto cabe inteiro na tela; o texto cabe dentro do próprio botão com margem interna (botões dourados: 16 px de cada lado, `Estilo.MARGEM_BOTAO_LADO`); todo botão com **80 px ou mais de altura** (uns 8 mm no Redmi 13C, o recomendado para o polegar) e espaço entre eles, sem nenhum por cima de outro; botão desligado com fundo escuro e texto claro apagado, ainda legível.
- **Música**: o `Telas` tem o tocador (`Telas.musica`, canal "Musica"), que não some ao trocar de cena; ainda sem arquivo de música, então fica em silêncio (a música vem depois, com aprovação).
- **Caminho da criação** (`Telas.comecar_criacao(destino, novo)`, lote P4): tela de status → (só no Novo jogo) abertura → tela de nome → destino. O Seguir da status só guarda os status no `Telas` (`status_escolhido`); o Começar da tela de nome (`Telas.concluir_nome()`) faz tudo de uma vez: apaga o save antigo (Novo jogo), grava status e nome com `Jogo.concluir_personagem()` (`criado` = true), enche a vida (com o Vigor novo) e grava. Voltando do nome, a status abre com os status já escolhidos (`Telas.status_para_mostrar()`). Só com a tela de nome (`Telas.so_nome`), o Voltar volta à tela inicial.
- O nome exibido é Hollowstone (título da janela e nome do app no Android); o nome do projeto (`config/name`) não muda, porque é a pasta onde fica o save.
- Como a tela inicial abre o jogo, o mapa não redireciona mais sozinho para a cena salva (`Telas.marcar_abertura()`); quem abre a partida é o Continuar.

## Personagem e status (lote P2)

`Jogo.personagem` = `{nome, status, criado}`. As regras ficam em funções puras em `personagem/status.gd` (decisões do Allan, 21/12/2026):

- 6 status (`forca`, `vigor`, `agilidade`, `inteligencia`, `percepcao`, `labia`), todos começam em 1 e vão até 6; 12 pontos (brasas) para distribuir, no máximo 5 em cada (`Status.validos()`; `parcial` aceita pontos sobrando enquanto a tela está aberta).
- Efeitos provisórios por ponto acima de 1 (com tudo em 1, o herói fica como era): **Força** +6% de dano da espada (`espada.dano_de()`, arredondado; até +30%); **Vigor** +6 de vida máxima (`Jogo.vida_maxima_heroi()`, de 100 a 130); **Agilidade** +4% de velocidade (`heroi.velocidade_atual()`) e −4% de recarga do golpe (`espada.recarga_de()`), até 20%. Inteligência, Percepção e Lábia são guardadas e ainda não fazem efeito. A tabela dos golpes (`combate/golpes.gd`) não muda: o efeito é calculado na hora.
- `Jogo.definir_status()` só aceita status válidos e baixa a vida se o novo máximo for menor. Ao carregar, a vida vai até a vida máxima com o Vigor (não é cortada em 100).
- `criado` = false até o Começar da tela de nome (P4); o save antigo convertido fica com `criado` = false para mostrar as telas uma vez. Save com `criado` = true precisa de status válidos (senão é recusado); sem um nome que serve, ele abre com `criado` = false e o Continuar pede só o nome (a base fica).
- **Tela de status** (`personagem/tela_status.tscn`, lote P3, desenho "Status A" do canvas): três colunas (retrato 240x240 e as 12 brasas; os 6 status com − e +; o painel do status escolhido com o texto do canvas e "Já vale no começo" ou quando vale). Cada status de 1 a 6; o + desliga no 6 ou sem brasa, o − no 1. "Seguir" só aparece com as 12 brasas usadas e trava depois do primeiro toque: na criação, `Telas.terminou_status()` só guarda os status e segue (abertura ou nome; nada é gravado nem apagado ainda); fora dela (testes), grava pelo `Jogo.definir_status()`. Emite `terminou(status)` uma vez. Botão Voltar no canto de baixo à esquerda. Cabe em 1280x720 (PC) e 1600x720 (Redmi 13C).
- **Abertura** (`personagem/tela_abertura.tscn`, lote P4, só no Novo jogo): o **vídeo** da história (`assets/video/abertura.ogv`, recebido pronto, Theora + Vorbis, 1280x720, 78 s) num `VideoStreamPlayer` dentro de um `AspectRatioContainer` 16:9: em 1280x720 enche a tela, numa tela mais larga (1600x720) ficam faixas pretas nos lados, sem esticar nem cortar a legenda (gravada na imagem). O som sai no canal "Master": vale só o volume do aparelho, as Opções não mexem nele (decisão do Allan, 22/12/2026). Botão **Pular** (180x80): no canto de cima à direita durante o vídeo, longe da legenda; no canto de baixo à direita nas telas de texto. No fim do vídeo (`finished`) ou no Pular vai para a tela de nome uma vez só (`acabou` trava o segundo pedido, e o Pular para o vídeo). Alt+Tab e celular em segundo plano pausam vídeo e som (`video.paused`) e, ao voltar, ele continua de onde parou. O **Voltar do Android** durante o vídeo faz o mesmo que o Pular (abre o nome uma vez só, também junto com um Pular); nas telas de texto não faz nada. **Sem o vídeo** (arquivo faltando, vazio ou que não começa como Ogg Theora, ou que a Godot não abre): mostra as 6 telas de texto do P4, telas pretas de 6 s (`TEMPO_TELA`, provisório) com as frases aprovadas pelo Allan (5 frases e uma tela preta no fim), com o mesmo Pular; o tempo delas também só anda com o jogo em primeiro plano e um quadro longo conta no máximo 0,1 s (`PASSO_MAXIMO`).
- **Tela de nome** (`personagem/tela_nome.tscn`, lote P4, desenho "Nome B" do canvas): a clareira à noite (`assets/ui/nome/clareira_noite.png`, recebida pronta) com o herói novo 8x (192x192) e a placa "Sobrevivente" com o nome ao vivo ("???" vazio); a caixa "Como você se chama?" no canto de cima à esquerda. Regras do nome em `personagem/nome.gd` (funções puras): 2 a 12 caracteres, só letras (com acento), espaço e hífen, pelo menos 2 letras; o que não vale nem entra no campo; os espaços das pontas saem. Confirma em 2 etapas (Confirmar → Começar; editar volta ao Confirmar). O Começar trava depois do primeiro toque (um herói só). Botão Voltar e Voltar do Android voltam para a status (só com a tela de nome, à tela inicial). O nome aparece no HUD, ao lado do retrato (`hud.nome_heroi`).

## Quartel e treino (Etapa 3, lote T1)

Tocar no quartel (no chão ou na torre) ou o botão **Tropas** (chão) abre o **painel do quartel** (`quartel/painel_quartel.gd`): cartões das tropas, a fila de treino, o exército e o botão Melhorar quartel.

| Nível do quartel | Tropas | Fila | Exército (a fila conta) |
| --- | --- | --- | --- |
| 1 | soldado | 3 | 4 |
| 2 | + arqueiro | 4 | 7 |
| 3 | + mago | 5 | 10 |

(`Jogo.QUARTEL_POR_NIVEL`, decisão do Allan.) O nível do quartel fica em `nivel` na entrada dele e **não passa o nível do castelo**.

- **Fila** (`Jogo.fila`: `{id, tipo, inicio, fim}`): um treino por vez, pela hora do sistema; cada um começa quando o anterior termina. Termina com o jogo fechado (`atualizar_treino()` no tique de 1 s e ao carregar passa os prontos para `Jogo.exercito`); a hora do aparelho voltando recua `inicio`/`fim` (`verificar_relogio()`), então não quebra nem acelera. O quartel mostra a barra do treino da vez.
- **Treinar** cobra o custo da ficha da tropa e grava na hora. **Cancelar** (X de cada item) devolve o custo inteiro e adianta os que vinham depois; um id que já saiu não devolve de novo, e o painel ignora toques no X por 0,35 s (`TRAVA_CANCELAR_MS`) sempre que um item sai da fila (cancelou ou terminou), porque a fila remontada põe o X seguinte embaixo do dedo. `cancelar_treino()` primeiro passa para o exército o que já terminou pelo relógio (não dá para cancelar treino pronto).
- **Motivos** (cartão apagado): "Construa um quartel", "Quartel em obra", "Quartel nível N", "Fila cheia", "Exército cheio", "Falta recurso".
- **Melhorar quartel**: custo e tempo da ficha do quartel (60 madeira + 40 pedra, 20 s, decidido pelo Allan); entra em obra e o nível novo vale quando ela termina. Precisa do castelo num nível acima e de espaço para o pátio do nível novo (4x4 no nível 3; `mapa_base.motivo_patio_melhoria_quartel()`).
- **Durante a melhoria o quartel continua treinando** (decisão do Allan, 21/12/2026; `Jogo.quartel_melhorando()`): a fila não para, e valem as tropas e os limites do nível atual; os do nível novo só quando a melhoria termina. Só a obra da construção (quartel ainda não pronto) impede treinar. A barra em cima do quartel mostra a melhoria enquanto ela dura; o título do painel diz "melhorando".
- Mover o quartel não mexe na fila (só `casa` muda).

## Grade de ocupação

`mundo/mapa_iso.gd` (base e rua) guarda `ocupacao: Dictionary` de `Vector2i` (casa) → nó que está nela.

- Uma casa está **livre** se está dentro do mapa, não está na `ocupacao` e o chão não bloqueia (água ou rocha) (`esta_livre`). Nada se constrói no fosso.
- O herói pode **pisar** (`pode_andar`) nas casas livres e nas casas da ponte.
- Todo objeto colocado no mapa **precisa** ser registrado na `ocupacao` e ter os metadados `nome` e `casa`.
- Construir (lote C1) passa por aqui: a obra marca as casas dela na `ocupacao` na hora em que é paga. Mover e remover (C3, C4) também vão passar por aqui.

## Construir (Etapa 2B)

Só no modo torre. Fluxo: botão **Construir** do HUD → **loja** (`construir/loja.gd`) → escolhe um cartão → **prévia** (`construir/posicionador.gd`) → toca no chão para levar a prévia → **Construir** (confirma) ou **Cancelar**.

| Peça | Arquivo | O que faz |
| --- | --- | --- |
| Regras de compra | `autoload/jogo.gd` | `TIPOS_LOJA` (ordem dos cartões), `nivel_castelo()`, `contar(tipo)` (obra em andamento conta), `motivo_nao_compra(tipo)` ("" = pode; senão "Castelo nível N", "Limite: N" ou "Falta recurso") e `construir(tipo, casa)` (confere de novo, cobra e cria a obra) |
| Regras da área | `base/mapa_base.gd` | `casas_da_area(canto, tamanho)`, `motivo_casa_nao_serve(casa)`, `motivo_nao_cabe(tipo, canto)`, `construir(tipo, canto)` (confere, cobra pelo `Jogo`, põe no mapa e grava na hora) e `colocar_construcao(c)` |
| Loja | `construir/loja.gd` | cartão por construção (arte, nome, custo); apagado com o motivo quando não dá para comprar; atualiza quando os recursos mudam |
| Prévia | `construir/posicionador.gd` | arte meio transparente + losango verde/vermelho por casa, com o **meio da área embaixo do dedo** (`mover_para_ponto`: no celular o dedo cobre a casa tocada); Construir desligado no vermelho |
| Barra da obra | `construcoes/barra_obra.gd` | barra e segundos que faltam em cima da construção; atualiza no tique de 1 s; some quando termina |

**Onde pode construir** (`motivo_casa_nao_serve`): a **área inteira** (não só a casa tocada) precisa estar dentro da base (24x24; a divisa e a borda não), em casa livre (sem água, rocha, árvore, pedra, construção ou **obra em andamento**), fora do caminho de terra e fora do lugar do herói (as casas do pé dele e a casa onde ele nasce, ao lado da torre).

**Nível do castelo:** `nivel_castelo` na ficha; nível 1 libera serraria, fazenda e quartel; nível 2 libera pedreira, mina e torre de arqueiros. O nível fica em `nivel` na entrada do castelo (1 quando não existe; máximo `NIVEL_MAXIMO_CASTELO` = 4, o estágio fortificado) e sobe pelo botão Melhorar (lote C4).

**Confirmar cobra uma vez só:** a prévia some **antes** de avisar o mapa, então um segundo toque rápido em Construir não encontra nada; e `Jogo.construir` confere de novo recurso e limite.

**Obra:** termina pela hora do sistema (`fim_obra` = hora da compra + `tempo_obra`), então termina com o jogo fechado; se a hora do aparelho voltar, `verificar_relogio()` recua `fim_obra` e a obra continua faltando o mesmo. A construção fica meio transparente (`self_modulate`, para a barra não ficar transparente junto).

**Descer da torre** cancela só a prévia (nada é cobrado); uma obra já paga continua (mesmo `fim_obra`), sem devolver nem perder o recurso.

**Barra da obra e ícone de cheia** ficam numa camada absoluta (`z_as_relative = false`, `z_index` 40), acima de todo o mapa e da prévia: nunca somem atrás de outra construção. O texto da barra usa a fonte do jogo (PixelifySans, 14) com contorno. A fonte tem as ligaduras desligadas na importação (`opentype_features` com `"liga": 0` no `.import`): sem isso "fi" vira uma letra só ("Conñrmar"). Fonte nova ou trocada precisa da mesma opção (`testes/testes_fonte.gd` confere).

### Área da base e pátio do quartel (antes das tropas)

**Área por nível do castelo** (`mapa_base.LADO_AREA_POR_NIVEL`, decisão do Allan): nível 1 = 14x14, nível 2 = 18x18, nível 3 = 24x24, nível 4 = 24x24 (só muda o visual, estágio "fortificado"). Centrada no castelo: `inicio_area()`/`fim_area()`/`dentro_da_area()`. O chão, o fosso e as árvores e pedras continuam gerados na base 24x24 (`dentro_da_base()`); **construir e mover só dentro da área** (`MOTIVO_FORA`). A área só cresce quando a melhoria do castelo termina. Construção que já existe fora dela (save antigo) continua onde está; só não volta para fora se for movida.

**Natureza x construção:** ao montar uma construção, uma árvore ou pedra da semente na mesma casa sai (a construção ganha). O que foi limpo continua limpo (`removidos`).

**Pátio do quartel** (`casas_patio`): 3x3 (quartel nível 1 e 2) ou 4x4 (nível 3), na frente da face da porta (y maior), centrado nela — no 3x3 a casa que sobra fica à **direita** (x maior, decisão do Allan, 21/12/2026); as tropas vão ficar nele (Etapa 3). Posicionar e mover o quartel conferem o pátio (`motivo_casa_patio`: dentro da área, sem construção, árvore, pedra ou água, fora de outro pátio; caminho e o lugar do herói servem) — a prévia mostra os losangos do pátio também. Outra construção não entra num pátio (`MOTIVO_PATIO`). Quartel cujo pátio não cabe (save antigo) faz aparecer o aviso "mova o quartel" no topo (`quarteis_sem_patio()`, `atualizar_aviso_patio()`).

**Tropas no pátio** (lote T2, `tropas/tropas_patio.gd`): cada tropa pronta de `Jogo.exercito` aparece parada no pátio, uma por casa, virada para longe do quartel. A fila (ainda treinando) não aparece; quando o treino termina pelo relógio (também com o jogo fechado), a tropa aparece. Ordem fixa: soldados, arqueiros e magos, da fileira mais perto do quartel para o fundo e da esquerda para a direita, então fechar e abrir o jogo dá o mesmo arranjo. Nada é gravado (o save não muda): a posição vem do quartel e do exército. Usa o pátio do nível **em uso**: durante a melhoria as tropas ficam onde estavam e só se espalham no 4x4 quando o nível 3 vale. Mover o quartel leva as tropas. As tropas são `AnimatedSprite2D` sem `casa` e **não entram na ocupação**: o herói passa por elas e o toque continua achando o quartel (painel, mover), a árvore ou o chão (`objeto_na_posicao` só olha `Sprite2D`). Quartel sem espaço para o pátio: nenhuma tropa aparece, o exército fica igual e o aviso continua. O mapa refaz as tropas junto com o aviso (`atualizar_aviso_patio()`), só quando o arranjo muda.

**Caminho das tropas** (lote T3, `caminho/caminho_base.gd`, criado pelo `tropas_patio`): grade `AStarGrid2D` da área liberada pelo castelo. Casa sólida = onde não se anda (`mapa.pode_andar`: construção, obra, árvore, pedra, água, rocha); a cruz de terra e o pátio são de andar. Na diagonal só passa com as duas casas do lado livres (`DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`): não corta quina. A grade **não é refeita a cada quadro**: `atualizar()` compara a assinatura do que ela usa (início e lado da área, as casas da ocupação e o estado de cada obra) e só refaz se mudou. Assim construir, mover, limpar, o castelo crescer e uma obra começar ou terminar refazem a grade sem que cada lugar precise avisar; `refeitas` conta as vezes. Com todas as tropas paradas, nem a assinatura é conferida.

**Tropas andando:** ao abrir a base cada tropa já está na casa dela (sem andar). Depois, a tropa nova sai da porta do quartel (meio da face da frente) e anda até a casa dela; quando o arranjo muda (mover o quartel, melhoria pronta) as que já existem andam até a casa nova. Se a grade foi refeita no meio (construíram na rota), quem anda refaz a rota de onde está. Se construíram em cima de onde a tropa está, ela sai para a casa livre mais perto (até `RAIO_SAIR` = 2 casas) e segue andando. Sem caminho possível (cercada), a tropa aparece direto na casa (`teleportes` conta). O tempo de um quadro conta no máximo `PASSO_MAXIMO` = 0,1 s (provisório): depois de Alt+Tab, do celular em segundo plano ou de um quadro lento, a tropa não pula casas, só continua de onde estava. Andar é movimento, como o do herói: usa o tempo do quadro, com a velocidade da ficha (casas/s). A cruz de terra não liga a base sozinha, porque o castelo e a torre de comando ficam em cima dela; por isso o caso sem caminho existe.

**Luta das tropas** (lote T4, `tropas/tropa_luta.gd`, regras em `combate/luta_tropas.gd`): máquina de estados parado > andar > atacar > morrer. A tropa procura o inimigo vivo mais perto até `VISAO` = 6 casas (provisório), anda em linha reta (com `mapa.deslizar`) até 90% do alcance da ficha e ataca. O golpe sai no quadro `QUADRO_DANO` = 1 da animação "atacar" (3 quadros a 10 por segundo, como o goblin; provisório), pelo sinal `frame_changed`, **uma vez por ataque** e **só em alvo vivo**: a tropa troca de alvo quando o dela morre (`_pensar`) e confere de novo no golpe (`_golpear`), então duas tropas matando o mesmo inimigo no mesmo quadro não dão dano duplo. Entre um ataque e outro passa o `intervalo_ataque` da ficha. O mago acerta também quem está a até `RAIO_AREA_MAGO` = 1 casa do alvo (provisório); o arqueiro (alcance 4) só dá o dano, porque ainda não há arte da flecha. Vida, dano, alcance, velocidade e intervalo vêm da ficha, que **nada altera**: a vida atual é copiada para a tropa. A animação não toca sozinha: anda pelo `passar(dt)`, com o tempo do quadro limitado a `PASSO_MAXIMO` = 0,1 s (provisório), e por isso um Alt+Tab não vira várias voltas de animação (golpes a mais). Com vida 0 a tropa morre, sai do grupo `tropas` e para.

**Arena de teste** (`testes/cenas/arena_tropas.gd`, só teste): chão aberto de 16x16 casas que faz o papel do mapa (`mundo_de`, `cabe`, `deslizar`, `inimigos()`, `tropas()`) e do "bando" do goblin, sempre negando a vez de atacar: **os goblins não atacam as tropas** (decisão do plano do T4). O goblin recebe um herói de mentira, desmaiado e longe, para não mudar nada no goblin. O alvo de treino (`testes/cenas/alvo_treino.gd`) segue o contrato de inimigo e anota cada golpe, inclusive os que chegam depois de morto. O jogador não chega à arena: a luta aparece no jogo só na Etapa 4 (batalha). Tropa que morre na arena não sai do exército: a arena não mexe no `Jogo` nem no save (não emite `estado_mudou`, não grava), e nada fora de `testes/` abre a arena (os dois têm teste).

**Melhorar sem espaço para o pátio novo:** se o 4x4 do nível 3 não cabe onde o quartel está, a melhoria fica bloqueada (nada é cobrado) e o painel mostra embaixo do Melhorar "Sem espaço para o pátio: mova o quartel" (`MOTIVO_MOVER_QUARTEL`). Durante a obra da melhoria o pátio reservado já é o do nível novo (`nivel_do_patio()`): o 4x4 inteiro fica reservado nos 20 s, enquanto as tropas continuam no 3x3. Save com quartel nível 3 onde o 4x4 não cabe: nenhuma tropa aparece, o aviso fica e o exército não perde ninguém.

**Na torre** (`construir/area_base.gd`): as casas travadas ficam escuras, a área liberada tem contorno dourado e os pátios aparecem (vermelhos quando não cabem). Quando a melhoria do castelo termina pelo relógio, o tique de 1 s redesenha a área e confere de novo o aviso "mova o quartel".

### Muralha (lote C4 das construções)

O muro é uma entrada comum de `Jogo.construcoes` (tipo `muro`, 1x1, 5 de pedra, `tempo_obra` 0): o formato do save não muda.

- **Desenho:** `muralha/muro.gd`, um `Sprite2D` só, sem Timer nem filhos. `peca_por_vizinhos()` segue o `COMO_USAR.md`: esquerda e direita = horizontal; cima e baixo = vertical; o resto = poste, com a meia peça por baixo do lado para onde o muro segue. Poste e meia viram uma imagem só, montada uma vez por combinação e estágio.
- **Quem atualiza:** `mapa_base.muros` (casa → nó). Ao pôr ou tirar um muro, só ele e os 4 do lado trocam de peça; `conferir_estagio_muros()` (tique de 1 s) troca todos só quando o nível do castelo muda.
- **Não fechar a vila:** `fecharia_passagem(casa)` compara as casas alcançáveis a partir da entrada (`CASA_CHEGADA_PONTE`) antes e depois do muro. Herói, torre de comando, cada tropa e o pátio de cada quartel (basta uma casa) não podem perder o caminho. Só vale ao pôr muro, não ao pôr ou mover outra construção.
- **Em sequência:** `em_sequencia` na ficha: a prévia continua depois de construir e para quando falta recurso ou no botão **Pronto**.
- **Remover:** `removivel` na ficha: na torre, tocar no muro mostra "Remover (+5 pedra)"; `remover_construcao()` devolve o custo inteiro e grava na hora. O muro não se arrasta (`movivel` = false).

### Limpar terreno e melhorar o castelo (lote C4)

Na torre, tocar numa árvore, numa pedra ou no castelo mostra o **balão de ação** (`construir/balao_acao.gd`, no HUD, segue o objeto): título, um botão dourado e o motivo quando o botão está desligado. O balão some no toque seguinte, ao descer da torre e ao escolher na loja. No chão, tocar na árvore só mostra o nome, como antes.

- **Limpar** (árvore ou pedra): de graça e na hora; rende `Jogo.RENDE_LIMPAR` (árvore +15 madeira, pedra +15 pedra, decidido em 20/12/2026), mostra "+15 madeira" e grava na hora. A casa fica livre para construir. `Jogo.removidos` guarda as casas limpas; ao abrir, a base gera as árvores e pedras pela semente e tira as de `removidos` antes de montar as construções do jogador (issue #8).
- **Melhorar castelo**: custo e tempo da ficha do castelo (200 ouro, 30 s). O castelo entra em obra (meio transparente, barra de tempo) e o nível novo só vale quando a obra termina (`Jogo.nivel_castelo()` devolve o nível de antes durante a melhoria). Grava na hora. Motivos: "Falta recurso", "Melhorando", "Nível máximo". O HUD mostra "Castelo nível N" no topo (só na base), atualizado pelo estado e pelo tique de 1 s.
- Botão apertado duas vezes rápido cobra e rende uma vez só: o balão some antes de fazer a ação.

### Mover construção (lote C3)

`construir/movedor.gd` (modo torre, sem prévia nem loja abertas): **segurar parado** (`TEMPO_SEGURAR` 0,4 s, provisório) em cima de uma construção **levanta** ela (meio transparente). Arrastar leva para outra casa, com losango verde/vermelho por casa (mesmas regras de construir; as casas da própria construção contam como livres, por isso ela pode cair por cima da área antiga). **Soltar no verde** muda de lugar (`mapa_base.mover_construcao` → `Jogo.mover_construcao`, ocupação e desenho) e grava na hora; **soltar no vermelho** volta para onde estava.

- Toque rápido continua sendo toque (coletar, selecionar); andar mais de 10 px antes de 0,4 s é arrasto do mapa.
- Ao levantar, o movedor chama `camera.soltar_gestos()`: o resto do gesto não arrasta o mapa e o soltar não vira toque.
- Castelo e torre de comando têm `movivel = false` e não levantam.
- A obra e a produção continuam iguais (só `casa` muda). Descer da torre com a construção levantada faz ela voltar.
- **Toque cortado pelo sistema** (`canceled`, ex.: puxar a barra de notificações) ou o app **perder o foco** (`NOTIFICATION_APPLICATION_FOCUS_OUT`, ex.: Alt+Tab) no meio do arrasto contam como cancelar: a construção volta e nada grava (igual à câmera, que não trata toque cortado como toque).
- O tempo de segurar usa o relógio do sistema em ms (`Time.get_ticks_msec`): é um gesto de interface, nada é salvo.

### Produção e coleta (lote C2)

- A construção que produz enche pela hora do sistema: `Jogo.producao_acumulada(c)` = tempo desde a última coleta (ou do fim da obra) × `producao_por_minuto`, até a `capacidade`. Conta com o jogo fechado.
- **Cheia** (guardou a capacidade inteira): mostra em cima o ícone do recurso (`icone_cheia`, os mesmos ícones do HUD). Atualiza no tique de 1 s.
- **Tocar** numa construção que produz **coleta** o que tiver guardado (qualquer quantidade, não só cheia), nas duas visões (chão e torre): `construcao.coletar()` → `Jogo.coletar(c)` e um "+N recurso" sobe em cima dela. Na obra ou sem nada guardado, nada acontece. Com a prévia de construir aberta, o toque move a prévia e não coleta.
- **Coletar grava na hora** (`Save.salvar_agora()`): fechar o app logo depois não pode perder a coleta nem deixar a construção cheia de novo.

### Reorganizar a base e guardadas (lote C1 das construções novas)

- **Quando:** toda vez que a base abre (`_montar_construcoes(false)`), sem marca no save: `base/reorganizar_base.gd` monta um plano. Vazio (tudo no lugar): não muda nada, não grava e não copia o save. Assim um save v8 salvo na rua, regravado como v9, também reorganiza quando o jogador atravessa a ponte.
- **O que move (desde o lote C2):** a construção fica onde está só se ali ela serve (`Reorganizar.serve`): dentro da área do castelo, fora da água e do caminho, sem outra construção nem pátio por baixo, e o quartel com o pátio do nível dele (3x3, ou 4x4 no nível 3). Senão ela muda de lugar. Exceção: a que já estava na casa de nascer do herói fica (o herói nasce na casa livre mais perto). Ordem de quem fica: castelo e torre de comando (nunca saem), o quartel com o pátio, depois as outras por `id_unico`.
- **Lugar novo:** primeiro os 4 encaixes que ainda cobrem a área 2x2 de antes (`Reorganizar.encaixes`: o canto de antes, depois crescendo para a esquerda, para cima e para os dois lados); depois anéis em volta, até a área inteira, pela regra de construir. Árvore e pedra contam como livres (a construção ganha da natureza). Sem sorteio: a mesma base dá sempre o mesmo resultado, e fechar no meio dá a mesma conta na próxima vez. O chão da área é conferido uma vez (`mapa_do_chao`); um tipo e nível que já não achou lugar não procura de novo (a base só enche). Base do nível 3 com 60 empilhadas: uns 0,1 s no plano; abrir a base com 97: uns 0,3 a 0,4 s.
- **O que cai na área nova:** o herói vai para a casa livre mais perto com caminho até a torre; as tropas voltam para o pátio (a posição delas vem do quartel); árvore e pedra embaixo da construção somem; a obra e a produção seguem pela hora (`fim_obra` e `ultima_coleta` não mudam).
- **Pátio no lugar novo:** o pátio de um quartel que muda de lugar não vai para casa com árvore ou pedra (o corpo vai e tira a natureza; o pátio não tira).
- **Aviso:** quando a abertura muda construções de lugar (ou guarda), aparece uma vez "Sua base foi reorganizada para as construções novas", embaixo dos avisos do topo (y 140, numa faixa da largura da tela com o texto no meio, como o aviso do pátio), some enquanto a loja ou o painel do quartel está aberto (o tempo dele para junto), e some de vez depois de `TEMPO_AVISO_REORGANIZADA` (6 s, provisório). A base grava antes de o jogador ver, então a marca `Jogo.avisar_reorganizada` fica no save e só apaga depois de o aviso aparecer inteiro (fechar antes mostra de novo). Sem nada mudar, e em jogo novo, nada aparece.
- **Segurança:** antes da primeira reorganização, `Save.copiar_antes_de_reorganizar()` guarda uma cópia igual ao arquivo, com o nome da versão (`save.antes_reorganizar_v10.json`; a do C1 era `save.antes_reorganizar.json` e fica como está). Uma cópia que já existe nunca é regravada. A base grava uma vez (`Save.salvar_agora()`) no fim do `_ready`.
- **Guardada** (sem lugar): continua em `Jogo.construcoes` com `"guardada": true` e `"guardada_em"` (hora de guardar). Conta no limite do tipo, a hora voltada recua os tempos dela (`verificar_relogio`) e o mapa não a monta. A produção rende até a `capacidade` e só se coleta depois de pôr de volta. Quartel guardado não treina nem melhora (`MOTIVO_QUARTEL_GUARDADO`); a fila fica parada e, ao voltar, anda o tempo que ele ficou guardado (a tropa em andamento falta o mesmo). Torre guardada não está no mapa, então não atira. Não há botão de guardar por vontade.
- **Pôr de volta:** o cartão do tipo na loja fica aceso, sem custo, com "Guardada, grátis" (ou "N guardadas"). Escolher abre a prévia (`posicionador.comecar_guardada`), que confere o pátio do nível dela (quartel nível 3 = 4x4); Confirmar ("Colocar") chama `mapa.por_de_volta(id, canto)`: de graça, mesmo `id_unico`, grava na hora. Um segundo Confirmar não põe outra.
- **Herói:** ao criar o herói na base, se a casa dele não tem caminho até a torre de comando (um bolso numa base lotada), ele vai para a casa com caminho mais perto (`casa_com_caminho_ate_torre`).

### Áreas e desenho das construções (lote C2)

- **Áreas:** castelo 4x4 (canto em `Mapa.CANTO_CASTELO`, (30, 30)); quartel, serraria, fazenda, pedreira e mina 3x3; torres 1x1. O pátio do quartel fica logo na frente da porta (y maior), da largura dele no nível 1 e 2 (3x3) e 4x4 no nível 3, com a casa que sobra à direita.
- **Pé:** o nó fica no meio da borda de baixo da área (`mapa.pe_da_area`); o desenho e a prévia usam o mesmo ponto, e quem está na frente ou atrás é decidido por ele. O contrário é `mapa.canto_pelo_pe` (segurar e soltar parado volta à mesma casa). A câmera da torre olha para o meio do castelo (`centro_da_area`), não para o pé.
- **Estágio do desenho:** `Jogo.estagio_desenho(c)`: o quartel segue o nível dele em uso; as outras (e a torre de comando), o nível do castelo em uso. Durante a melhoria vale o nível de antes. A ficha tem os 4 desenhos em `texturas_estagio` (`textura_do_estagio(e)`). O nó confere o estágio no tique de 1 s (`_trocar_desenho`), então a obra que termina, até com o jogo fechado, troca o desenho, e a barra e o ícone sobem ou descem com a altura. A loja e a prévia usam a mesma regra.
- **Save v10:** o conversor do v9 põe o castelo no canto novo; as outras ficam com o canto que tinham, e a base confere a regra ao abrir.

## Herói e modos da câmera

O jogo tem dois modos, guardados em `Jogo.modo_camera` e trocados só por `Jogo.mudar_modo_camera(modo)`, que emite `modo_camera_mudou`. O mapa ouve o sinal e liga/desliga as peças (`_aplicar_modo`):

| | Modo **chão** | Modo **torre** |
| --- | --- | --- |
| Câmera atual | a do herói (zoom 2x, suave, segue ele) | a da torre (`base/camera_base.gd`, livre, zoom 1x a 2x); ao subir, volta ao centro da base em 1x |
| Herói | anda (joystick, WASD/setas) | escondido e parado |
| Joystick | ligado | desligado |
| Arrastar / pinça / rodinha | nada | move e dá zoom |
| Toque no mapa | seleciona a casa; numa construção que produz, coleta | seleciona a casa; numa construção que produz, coleta (com a prévia aberta, move a prévia) |
| HUD | retrato e vida, Tropas, Atacar, "Subir na torre" (perto da torre) | selo "Torre de comando", Construir ("Em breve"), Descer |

**Como troca:** o mapa confere a cada quadro se o herói está a até `DISTANCIA_SUBIR_TORRE` (1,5 casa, provisória) da torre e chama `hud.mostrar_subir()` só quando isso muda. Os botões Subir e Descer chamam `Jogo.mudar_modo_camera()` e depois `Save.salvar_agora()` (troca de modo é mudança importante). Uma partida salva na torre já abre na torre.

**Aviso de ataque:** a cada 2 batalhas a base é atacada; com `batalhas_desde_ataque >= 1` o HUD mostra, embaixo dos recursos, que a próxima batalha traz ataque.

**Contador de desempenho** (`ui/desempenho.gd`): só na versão de teste (`OS.is_debug_build()`). F3 no PC ou 3 dedos no celular liga/desliga. Mostra FPS, tempo do quadro, tempo de CPU e número de nós, atualizado pelo `Jogo.segundo_passou`.

**Movimento do herói** (`heroi/heroi.gd`):

- Posição guardada em **casas fracionadas** (`pos_mapa`); a casa é o arredondamento. Mundo = `_eixos * pos_mapa`, com os eixos lidos do próprio mapa (`centro_da_casa`), sem número solto.
- A direção da tela (joystick ou teclado) vira direção no mapa com o inverso dos eixos (`direcao_mapa`) e é normalizada **no mapa**: a velocidade (`velocidade`, 1,7 casa/s, decisão do Allan na etapa 2; até 2,04 com a Agilidade) é a mesma andando para a direita ou para cima na tela. A corrida passa um quadro a cada 5,44 px de chão andado (`PX_POR_QUADRO`): 10 quadros por segundo a 1,7 e 12 com a Agilidade cheia.
- Colisão por casa: os 4 cantos do pé (`RAIO_PE` = 0,25 casa) precisam estar em casas onde `mapa.pode_andar()` (dentro do mapa, sem objeto, sem água, ou na ponte). Se bater, tenta andar só no eixo x do mapa, depois só no y (escorrega pela parede).
- Animação `andar_<direção>` / `parado_<direção>`: a arte tem 4 diagonais; a direção vem de `tropa.gd` (`direcao_de`).
- `Jogo.heroi` só muda quando o herói troca de casa ou para virado para outro lado, e chama `Jogo.marcar_mudanca()`. **Nunca** `salvar_agora()`.

**Joystick** (`ui/joystick.gd`): aparece onde o dedo encosta na metade esquerda (fora do `hud_bloqueia`), raio 56 px, bolinha 22 px, zona morta 15%. Segue só o dedo que o ligou (`index`); outros dedos vão para a câmera. Soltar em menos de 0,25 s sem sair da zona morta emite `toque_rapido`, que a base trata como toque no mundo e a rua como estocada para o ponto. Os toques que ele pega não chegam na câmera.

## Toque: HUD × mapa × arrasto

0. No modo chão, o joystick vê o toque primeiro (`_input`): se começou na metade esquerda, é dele (ver acima).
1. A câmera recebe todo evento de toque e mouse.
2. Se o toque começou num controle do grupo **`hud_bloqueia`** (barra de cima, botões), a câmera ignora: o HUD trata.
3. Se o dedo andou mais de `LIMIAR_TOQUE` (10 px de tela) entre apertar e soltar, foi **arrasto**: move a câmera (só no modo torre) e não seleciona nada.
4. Dois dedos = **pinça**: zoom, e também não seleciona.
5. Senão, foi **toque**: a câmera emite `toque_no_mundo(pos_mundo)`.
6. O mapa usa `casa_tocada()` (regra em `casa_do_toque`, ajuste do QA na etapa 2): se a casa do chão tocada tem **dona** (construção, árvore ou pedra), vale a dona, mesmo com outro desenho por cima (a torre cobrindo a casa de trás). Numa casa sem dona, se o ponto cai num **pixel visível** de um objeto (a sobra do desenho, para cima e para os lados), seleciona a casa do objeto; senão, a casa do chão. Objetos são checados de frente para trás.

Painel novo do HUD que deve bloquear o toque no mapa: adicione ao grupo `hud_bloqueia`.

## Pixel art nítida

- Filtro **Nearest** no projeto inteiro (`default_texture_filter=0`).
- Câmera do herói: zoom fixo 2x (`ZOOM_CAMERA`, decisão do Allan na etapa 2). Direção reta com folga de 25% na diagonal (`Direcoes.reta_de`); o herói só conta como andando se saiu do lugar (empurrando contra a água fica parado).
- Árvore, pedra ou construção desenhada na frente do herói e cobrindo o **corpo** dele fica meio transparente (`mapa_iso.gd`: `atualizar_na_frente`, `ALFA_NA_FRENTE` 0,5). Só contam os pontos de uma grade 3x3 dentro da parte pintada que caem num **pixel pintado** (`pontos_do_desenho`, `pontos_pintados`, guardados por textura): o quadro de 64x64 do herói de cima é quase todo vazio (ajuste do QA, lote 4 da etapa 2; o pixel pintado, lote C3).
- **Lote C3:** o que precisa ser visto é `desenhos_cobertos()`: o herói (visível) e, na base, as tropas do pátio (nas duas visões) e, no modo torre, a prévia de construir e a construção levantada. `objetos_cobrindo(desenhos)` descarta antes os objetos fora do retângulo de todos os pontos. Na base, `alfas_extras` dá à construção levantada o `ALFA_LEVANTADA` do movedor; o `modulate.a` dos objetos só é mudado em `atualizar_na_frente`, chamado a cada quadro e na hora por quem muda o que é visto (levantar, soltar, cancelar, fechar a prévia), então soltar, cancelar e descer da torre devolvem tudo a 1,0. Base do nível 3 lotada com 16 tropas: uns 0,5 ms por quadro no PC. O toque não mudou (dona da casa, depois o desenho, depois o chão).
- Zoom da câmera da torre: cada clique da **rodinha do mouse** vai direto para o próximo zoom inteiro (1x ↔ 2x), em volta do ponteiro, como as teclas + e −. Na **pinça**, durante o gesto pode ter valor quebrado, mas ao soltar **encaixa em 1 ou 2** (`ZOOM_MIN`, `ZOOM_MAX`; começa em `ZOOM_INICIAL` = 1). Nunca deixe zoom quebrado parado.
- Tela base 1280 x 720, stretch `canvas_items` com aspecto `expand`; orientação `sensor_landscape` (paisagem para os dois lados).
- HUD afastado do recorte da câmera do celular pela área segura (`DisplayServer.get_display_safe_area`), refeito ao girar.

## Fichas de dados

Os números do jogo (custo, tempo, vida, dano, produção) ficam em **fichas**: arquivos `.tres` de um `Resource` com `class_name`. O código e os testes leem do mesmo lugar; para balancear, mude a ficha, não o código. O GDD continua sendo a referência de design.

| Ficha | Script | Arquivos |
| --- | --- | --- |
| Construção | `construcoes/dados_construcao.gd` (`DadosConstrucao`) | `construcoes/fichas/<id>.tres`: castelo, torre_comando, serraria, fazenda, quartel, torre_arqueiros, pedreira, mina_de_ouro |
| Tropa e monstro | `tropas/dados_tropa.gd` (`DadosTropa`) | `tropas/fichas/<id>.tres`: soldado, arqueiro, mago, goblin, esqueleto, ogro |

**Campos de `DadosConstrucao`:** `id`, `nome`, `custo` (ex.: `{"ouro": 50}`), `tempo_obra` (s), `tamanho` (1x1 ou 2x2), `construivel`, `movivel`, `maximo_por_base` (0 = sem limite), `nivel_castelo` (nível que libera na loja), `removivel` e `em_sequencia` (só o muro); combate: `vida`, `dano`, `alcance` (casas), `intervalo_ataque` (s) — `dano` 0 = não ataca; produção: `producao_tipo`, `producao_por_minuto`, `capacidade`; visual: `textura`, `ponto_apoio`.

**Campos de `DadosTropa`:** `id`, `nome`, `custo` (vazio nos monstros), `tempo_treino` (s), `vida`, `dano`, `alcance` (casas; 1 = corpo a corpo), `velocidade` (casas por segundo, igual em qualquer grade; desde o lote 1 da etapa 2), `intervalo_ataque` (s), `animacoes` (SpriteFrames de `tropas/animacoes/`).

**Regra de ouro: ficha é só leitura.** A Godot carrega cada `.tres` uma vez e entrega **a mesma cópia** para todo mundo; se o código mudasse a vida na ficha do goblin, todos os goblins mudariam. Por isso:

- Nada altera uma ficha em tempo de execução. Vida atual, obra em andamento, produção guardada ficam no nó ou no estado do `Jogo`.
- Para usar um valor que vai mudar, copie: `var vida := ficha.vida`. Para dicionários, `ficha.custo.duplicate()` antes de alterar.
- O teste "fichas continuam iguais ao disco" roda as operações e compara cada ficha com uma cópia lida de novo do disco.

**Valores provisórios:** o que o GDD ainda não define tem valor de partida e o nome do campo listado em `provisorios` na própria ficha. Fica num campo, e não num comentário, porque o editor da Godot apaga comentários ao salvar um `.tres`. Arte que ainda não existe deixa `textura` vazia e `"textura"` em `provisorios` (hoje todas as construções têm arte).

**Animações das tropas:** `tropas/animacoes/<id>.tres`, gerados por `tools/gera_spriteframes.py`. Recursos iniciais: `autoload/jogo.gd`.

## Gerador do mundo por semente (lote M1 do mapa novo)

`mundo/gerador_mundo.gd` gera os **dados do mundo inteiro** de uma vez (`mundo/dados_mundo.gd`), sem nenhum nó. O mundo tem fim (até 192x192 casas), então cabe na memória e andar nunca precisa gerar nada. A cena só mostra os pedaços de 16x16. Desde o M2 a rua lê daqui (seção "Rua e bioma").

- **Dados:** listas simples (`PackedByteArray`, índice `y * tamanho + x`): chão (terra, caminho, água, fosso), nível de corrupção (0, 1, 2) e objeto (nada, árvore, pedra), mais as casas da ponte, a chegada e a origem da corrupção. `pedaco(p)` devolve um pedaço de 16x16; `resumo()` é a impressão digital (SHA-256) para comparar PC e celular.
- **Mesma semente e mesmo tamanho = mesmo mundo.** Cada etapa tem o próprio sorteio (`hash([semente, etapa])`), então mudar uma etapa não muda as outras. Aceita semente negativa e acima de 2^53.
- **Ordem:** fosso (e mar, se pedido) > caminho > lagoas > corrupção > árvores e pedras > conferência.
  - **Caminho:** da chegada da ponte até a última coluna de terra. É reto e largo nas primeiras 6 casas; depois segue um ruído suave e sobe ou desce no máximo 1 casa por coluna, com o degrau marcado nas duas linhas.
  - **Lagoas, árvores e pedras:** mesmas regras e densidades da rua de hoje (proporcionais ao tamanho).
  - **Corrupção:** a regra da rua (`rua/bioma.gd`): terra seca e segura perto da ponte, roxo mais longe. É o único bioma por enquanto (Allan, 22/12).
- **Conferência do "redondo"** (`fechar_areas`): toda casa andável tem que se ligar à chegada da ponte (andando de lado). Terra fechada por água vira água. Árvores e pedras nunca encostam uma na outra, nem na diagonal, então sozinhas não fecham passagem. A **área da base** (`protegida`, um `Rect2i`; vazia na rua) fica de fora de **todas** as etapas: mar, caminho, lagoas, árvores, pedras e a conferência. Ela sai como terra limpa; quando a base entrar no mundo, ela tem o próprio fosso, a própria ponte e a própria entrada (o caminho não passa por dentro dela).
- **Borda de mar** (opcional, para o mundo grande): 3 casas de mar em volta, menos no lado do fosso.
- **Custo no PC:** rua 3x3 (48x48) uns 16 a 28 ms; mundo 12x12 (192x192) com mar uns 365 a 390 ms. No Redmi o medidor do APK de teste gera os dois mundos no começo e grava resumo e tempo.

## Mundo grande e fundação (lote M5b)

Só dados, sem cena. Os lotes M5c a M5h1 ficaram atrás da chave `Jogo.MUNDO_GRANDE`, desligada até o M5h2, que liga de vez (seção "Chave do mundo grande ligada").

- **`mundo/mundo_grande.gd`** (`gerar(semente)`) gera o mundo de 192x192 casas (12x12 pedaços de 16x16) nos mesmos dados do M1 (`dados_mundo.gd`). Não tem fosso nem ponte e tem 3 casas de mar nos 4 lados. Usa as etapas do gerador da rua (lagoas, árvores e pedras, "redondo"), mas o gerador da rua não muda. Mesma semente = mesmo mundo; cada etapa nova tem o próprio sorteio.
  - **Centro seco:** sorteado pela semente até 24 casas do meio do mundo (`d.origem_corrupcao`, também `d.chegada`, de onde sai o "redondo").
  - **Corrupção** a partir do centro (`nivel_corrupcao`, regra pura): limpa até `RAIO_LIMPO` (20) casas, depois transição. A corrupção forte nunca aparece antes de `RAIO_FORTE` (64) casas e sempre aparece depois de 70: a borda dela é irregular entre 64 e 70. Um ruído só empurra as bordas para fora (até 4 casas no limpo e 6 no forte), então esses números valem sempre. Todos em constantes provisórias.
  - **Caminho:** de mar a mar (oeste para leste), em volta da linha do centro.
  - **Sem lagoa** a até 30 casas do centro (em x e em y). Por isso a vila com o centro no centro seco sempre serve, e lá dentro árvore e pedra sozinhas nunca fecham passagem.
  - **Nascimento do herói** (`d.nascimento`): sorteado pela semente numa casa andável da faixa seca, a até 14 casas do centro, sem objeto em volta. Depois o gerador garante 6 árvores e 3 pedras a até 12 casas dele (`garantir_perto`).
- **`mundo/fundacao.gd`** diz se dá para fundar com o centro da vila numa casa (`motivo_nao_funda(mundo, centro)`, `""` = dá). Ele confere 26x26: a base de 24x24, a mesma do `mapa_base` para aquele centro, mais o anel de 1 casa. Tudo precisa estar em terra ou caminho, sem mar, lagoa nem fosso, fora da corrupção forte (a transição serve) e sem encostar na primeira ou na última casa do mundo. Árvore e pedra não impedem. Os motivos seguem a ordem borda, mar, água e corrupção. `lugar_mais_perto(mundo, de)` acha, andando a partir de `de`, a casa mais perto onde dá para fundar (`NENHUM` se não há). Para isso usa uma tabela de somas que confere cada área com 4 leituras.
- **Garantia:** toda semente tem lugar de fundar que o herói alcança andando do nascimento.

## Cena do mundo grande, ainda sem vila (lote M5d)

Também fica **atrás da chave** (`Jogo.mundo_grande`). Com ela desligada (até o M5h2; hoje só nos testes da base e da rua), o `Telas` não conhece a cena `"mundo"` (`Telas.existe`), o save recusa a cena `"mundo"` (`Jogo.cenas()` = base e rua) e o Novo jogo é o de hoje. Jogo e save ficam iguais.

- **Cena:** `mundo/mundo.tscn`, com o script `mundo/mapa_mundo.gd`. (Desde o M5f1 ele herda de `combate/luta_no_mapa.gd`, e não mais da rua: ver "A vila no mundo grande".) No M5d ele herdava da rua (`rua/mapa_rua.gd`) o que já servia sem mudar: os pedaços de 16x16 que seguem o herói (3x3 montados, reserva de nós, até 2 ms por quadro), o chão e os objetos por nível de corrupção, a entrada de ataque e o bando de goblins. A rua não mudou. Ficou diferente do plano: `mundo/pedacos.gd` e `combate/luta_no_mapa.gd` não foram separados agora, para não mexer na rua nem nos testes dela. Isso fica para quando a vila entrar no mundo (M5f).
- **O que muda em relação à rua:** sem ponte, sem fosso e sem saída. O mar da borda é água, e ninguém pisa nela. A câmera para na borda do mundo (`MARGEM_CAMERA` = 0; a rua deixa 2 casas a mais).
- **Nascimento:** sem posição salva no mundo, o herói nasce no lugar sorteado pelo gerador na faixa seca (`DadosMundo.nascimento`), virado para baixo. Com posição salva (`Jogo.heroi.posicoes.mundo`), volta onde estava. Uma casa salva fora do mundo é jogada fora, e o herói nasce no sorteado.
- **Sem vila:** só andar, bater e pegar as moedas. O HUD é o da rua: sem Construir, Tropas, Atacar, Subir na torre e nível do castelo, com vida e saque. O modo da câmera fica sempre "chão". O contador de batalhas não anda. O botão "Fundar vila" vem no M5e.
- **Novo jogo com a chave ligada:** o `Save.apagar_e_recomecar()` chama `Jogo.novo_jogo()` e depois `Jogo.comecar_no_mundo()`. A partida fica sem castelo, sem torre e sem vila (`vila` = `{}`, `Jogo.vila_fundada()` = false), na cena `"mundo"` e sem posição salva. A criação do personagem termina no mundo (`Telas.destino_da_criacao`). O `Jogo.novo_jogo()` sozinho continua como antes (os testes do M5c contam com isso).
- **Carregando:** `Telas.ir_para("mundo")` gera o mundo numa thread (`preparar_mundo_grande`, `mundo_grande_de`), do mesmo jeito que o da rua. A tela "Carregando…" segura os toques até a cena abrir. Fechar o jogo no meio espera a thread terminar e não grava nada. A cena monta a janela de pedaços inteira antes de aparecer.
- **Desmaio antes de fundar** (decisões D5 e D7 do plano): a tela escurece com "Você desmaiou… e acordou no mesmo lugar", e o `Telas` abre o mundo de novo (`ir_para("mundo", "desmaio_mundo")`, que chama `Jogo.acordar_no_mundo()` e grava). O herói fica no mesmo lugar, com a vida cheia e no modo chão, e o saque continua guardado. Ouro e recursos não mudam. O bando nasce de novo, a 8 casas ou mais do herói. O mundo não é gerado de novo, porque o `Telas` guarda o último.
- **Saque:** as moedas vão para `Jogo.saque_saida`, que já é gravado no save. No mundo ele não vira ouro (não há ponte) e fica guardado até a fundação (M5e). Pegar moedas grava na hora (`Save.salvar_agora()` logo depois de `Jogo.somar_saque()`), no mundo e na rua: fechar o jogo logo depois não perde o saque.
- **Goblins seguindo o herói** (correção do QA): no mundo, o `inimigos/gerador_goblins.gd` liga `seguir_heroi` (o `mapa_mundo` põe `true` antes do `configurar()`; na rua fica `false` e nada muda). O tamanho do bando é sorteado ao abrir (3 a 5), e o bando de abertura nasce a 8 casas ou mais. Depois, a cada 2 s: sai (perde a vez de atacar, sai do grupo `"inimigos"` e é apagado) quem ficou fora da parte montada (`area_montada()`), e nasce o que falta (tamanho - vivos - mortos esperando), só no nível 2 e a 14 casas ou mais do herói. Se `nascer()` não achar lugar, para até a próxima conferida. O vencido não renasce no lugar: depois dos 120 s ele só sai da lista, e a vaga é preenchida na conferida. Assim, num jogo novo (que nasce na faixa seca, sem goblins), o bando aparece quando o herói chega à corrupção forte.

## Fundar a vila no mundo grande (lote M5e)

Também fica **atrás da chave** (`Jogo.mundo_grande`). Com ela desligada, `Jogo.fundar()` não faz nada, a base não mostra o botão nem o título, e o save continua o de hoje (versão 10, sem `vila`).

- **Botão:** "Fundar vila" no HUD do mundo (`hud.fundar`, criado por `hud.criar_botao()`), 170x80, embaixo à direita. Aparece só antes de fundar e com a prévia fechada. Fica longe do joystick (que nasce na metade esquerda) e da barra de cima (vida e saque). Ao lado do nome, o título do herói (`hud.titulo_heroi`, `Jogo.titulo_heroi()`): "Sobrevivente" antes de fundar e "Rei" depois. Sai de a vila existir, sem campo no save, e só aparece no mundo.
- **Prévia** (`fundar/previa_fundar.gd`): segue o herói, e o centro da vila é a casa onde ele está. Mostra um quadrado cheio de 14x14 (a vila nível 1), verde ou vermelho, e o contorno fino do 24x24. Em cima, o texto "Fundar a vila aqui?" ou o motivo de `mundo/fundacao.gd`. Tem os botões Confirmar (desligado no vermelho, com fundo apagado mas legível) e Cancelar, e o Voltar do Android também cancela. O Cancelar fica no lugar do "Fundar vila", e o Confirmar ao lado dele, para dois toques seguidos não fundarem sem ver a prévia. Um toque cortado pelo aparelho desliga o Confirmar até o quadro seguinte, então não funda. Desmaiar fecha a prévia, e desmaiado não abre nem funda. Com a prévia aberta o herói anda, mas o toque não ataca (a entrada de ataque desliga, e o toque rápido do joystick não faz a estocada).
- **Tabelas de somas:** `Fundacao.preparar_tabelas()` monta 3 tabelas (mar, água de lagoa e corrupção forte). O `Telas` prepara junto com o mundo grande, na thread do "Carregando…", e a cena prepara se faltar. Assim, `Fundacao.motivo_pela_tabela()` dá o mesmo motivo de `motivo_nao_funda()` (ordem: borda, mar, água, corrupção) com 12 leituras: 1000 conferências levam uns 9 ms no PC.
- **Confirmar** (`mapa_mundo.fundar_aqui()`): confere o lugar de novo e chama `Jogo.fundar(centro, portao)`, que funda uma vez só:
  - grava a vila como `{centro, portao, fundada_em}`;
  - põe o castelo nível 1 e a torre de comando prontos nos lugares da vila (`Mapa.no_centro_em`), sem vender nem cobrar nada;
  - transforma o saque guardado em ouro.

  Depois disso, o herói vai para a casa livre mais perto do lado da torre, os goblins e as moedas que ficaram embaixo do castelo ou da torre vão para a casa livre mais perto (`_soltar_presos()`) e o jogo grava na hora.
- **Portão** (`Fundacao.portao()`): fica numa casa do anel em volta do 24x24, no fim de um braço da cruz de terra (na linha centro − 1). Vale a ponta mais perto, em linha reta, de uma casa de caminho do mundo fora da base 24x24. No empate, ou sem caminho, a ordem é direita, baixo, esquerda, cima.
- **Casas limpas** (`Fundacao.casas_limpas()`): somem as árvores e pedras do 14x14 e as do trajeto do portão até ele que tira menos objetos (`Fundacao.passagem()`, só por terra e dentro do 26x26). Isso sai pela regra, a partir da vila e dos dados do mundo, sem ir para o save, e reabrir o save dá as mesmas casas. Na cena, `mapa_rua.objeto_da_casa()` (a rua lê dos dados como antes) é trocado no mundo para não pôr nada nessas casas.
- **Castelo e torre no mundo:** são nós `construcoes/construcao.tscn`, montados pelo `mapa_mundo.montar_vila()` ao abrir e ao fundar. Ocupam as casas deles e barram o herói, e o castelo, como na base, só barra nas 2 fileiras da frente. Ainda não têm menu nem modo torre, que ficam para o M5f.

## A vila no mundo grande (lote M5f1)

Também atrás da chave (`Jogo.mundo_grande`): desligada, jogo e save são os de hoje.

- **Camadas (o que saiu da rua):** `mundo/pedacos.gd` (pedaços de 16x16 que seguem um foco, reserva de nós, chão e objetos por nível) herda de `mundo/mapa_iso.gd`; `combate/luta_no_mapa.gd` (entrada de ataque, estocada do joystick, bando de goblins, desmaio) herda dos pedaços. A rua (`rua/mapa_rua.gd`) e o mundo (`mundo/mapa_mundo.gd`) herdam da luta. A rua continua igual: só diz o tamanho, o fosso, a ponte, o texto do desmaio e para onde vai depois dele.
  - Ganchos: `chao_da_casa()` (tipo do chão da casa; o mundo põe a cruz de terra por cima), `casa_do_foco()` (o herói; na torre, a câmera), `janela` (pedaços de cada lado: 1 = 3x3; o mundo usa 2 = 5x5 no zoom 1), `texto_desmaio()` e `_depois_do_desmaio()`, `_preparar_bando()`.
  - Testes: `testes/copia_mapa.gd` faz a cópia quebrada na camada onde o trecho está e liga as camadas de cima a ela.
- **Código da vila igual na base e no mundo:** `construcoes/vila_no_mapa.gd` (funções estáticas): pé e casas de uma área, o castelo só barrando nas fileiras da frente, peça e estágio dos muros, perto da torre, o toque numa construção (quartel abre o painel; quem tem `coletar` coleta) e o balão do nome. A base chama essas funções no lugar do código que tinha.
- **Chão:** a cruz de terra (`Fundacao.cruz_de_terra()`): colunas `centro.x - 1` e `centro.x` e linhas `centro.y - 1` e `centro.y` pelo 24x24, mais as 2 casas do anel no braço do portão. Sai da vila, sem ir para o save. Ao fundar, o chão já montado da cruz é pintado na hora.
- **Construções:** toda construção do save (menos as guardadas) vira nó ao abrir e ao fundar: `construcoes/construcao.tscn` (obra, nível, produção e coleta são do próprio nó, como na base) e `muralha/muro.gd` para o muro (peça pelos vizinhos e estágio pelo castelo, conferido a cada 1 s). Não nasce árvore nem pedra nas casas delas, nas casas limpas nem em `Jogo.removidos`.
- **Casas limpas no save:** `Jogo.fundar(centro, portao, limpas)` põe as casas limpas em `removidos`, sem repetir e sem render nada. Assim reabrir e `mudar_vila_para()` (que anda os removidos junto) mantêm.
- **Toque no chão** (`mapa_mundo.pedir_golpe()`): a estocada numa construção que produz coleta (e não golpeia); no quartel abre o painel; no resto é o golpe de sempre.
- **Modo torre:** com a vila fundada, "Subir na torre" aparece a até 1,5 casa da torre de comando (`hud.tem_torre()`). Na torre:
  - o herói some e para, o joystick e a entrada de ataque desligam;
  - o bando para (`gerador_goblins.definir_parados()`: ninguém anda, ataca, nasce ou fere);
  - a câmera livre (`base/camera_base.gd`) abre no meio do castelo, no zoom 1, presa ao 24x24;
  - tocar mostra o nome no balão (só na torre), coleta quem produz e abre o painel do quartel;
  - construir, mover, limpar, melhorar o castelo, muro e tropas vieram no M5f2 (ver a seção seguinte).
  O modo vai no save: reabrir na torre volta na torre. Sem vila, o mundo força o "chão".
- **Zoom 1 sem chão faltando:** no zoom 1 a tela de 1600 px mostra 50 casas e a janela de 3x3 tem 48. Na prévia de fundar e na torre a janela cresce para 5x5 (80 casas), montada no mesmo orçamento de 2 ms por quadro, e o zoom 1 só entra quando ela fica pronta (`_pedir_longe()`). Fechar a prévia (Confirmar, Cancelar, Voltar, desmaiar) volta ao zoom 2 e à janela 3x3.
- **Goblin fora da vista:** no mundo, `nascer()` pula as casas que aparecem na tela, com 2 casas de folga (`mapa_mundo.a_vista()`), em qualquer zoom.

## Construir na vila do mundo grande (lote M5f2)

Também atrás da chave (`Jogo.mundo_grande`): desligada, base, rua e save (versão 10) são os de hoje.

- **Uma camada só para as regras:** o que era do `mapa_base` e vale igual no mundo foi para `construcoes/mapa_vila.gd`, sem cópia: área 14/18/24/24 pelo nível do castelo em volta do centro da vila, `motivo_casa_nao_serve()`, `motivo_nao_cabe()`, o pátio do quartel (3x3, 4x4 no nível 3), a regra de não fechar a vila (`fecharia_passagem()`), construir, pôr de volta a guardada, mover, limpar, melhorar o castelo e o quartel, o muro (em sequência e remover) e as ferramentas do modo torre (prévia, mover, área, aviso do pátio, balão de ação, tropas do pátio). A base e os pedaços herdam dela; o `mapa_base` ficou com o chão, a ponte, a natureza pela semente, a reorganização do save e os ganchos dele.
- **Ganchos (cada mapa diz o seu):** `centro_da_vila()`, `entrada_da_vila()` (de onde sai a busca: base = chegada da ponte; mundo = o portão), `na_busca()` (o mundo fica no 24x24 e no anel), `casa_de_nascer_na_vila()` (o lugar do herói, reservado), `livre_para_obra()`, `chao_bloqueia()`, `pode_andar_na_vila()`, `natureza_na_casa()`, `nos_da_vila()`, `no_caminho()` e `casa_torre_comando()`.
- **Vila maior que a janela de pedaços:** no mundo esses ganchos leem os dados do mundo (`objeto_da_casa()`, `chao_da_casa()`), não só o que está montado. Árvore de pedaço não montado conta para construir e para o pátio, e `pode_andar()` de uma casa sem chão montado vem dos dados (as tropas e a busca enxergam a vila inteira).
- **Caminho:** no mundo não se constrói na cruz de terra nem nos caminhos do mundo que passam pela vila (`no_caminho()` dos pedaços).
- **Limpar:** vai para `Jogo.removidos` e para `sem_objeto`; a árvore montada volta para a reserva de pedaços. Não volta ao desmontar nem ao reabrir. Quando o castelo cresce, as árvores da área nova ficam lá para o jogador limpar.
- **Fundar:** limpa também as árvores e pedras da cruz de terra até o portão (`Fundacao.casas_da_vila()` = `casas_limpas()` + a cruz).
- **Goblin embaixo:** construir, mover ou pôr de volta em cima de um goblin ou moeda manda ele para a casa livre mais perto (`_soltar_presos()`); a tropa o `tropas_patio` já manda.
- **Dano:** o herói avisa `levou_dano`, e o mundo fecha o painel do quartel.
- **HUD:** com a vila, o mundo mostra Construir na torre e Tropas no chão (Atacar continua só na base).
- **Testes:** `testes/testes_construir_mundo.gd`. `testes/copia_mapa.gd` ganhou a cadeia da base (`[mapa_vila, mapa_base]`) e `copia_trocas()`; as cópias quebradas antigas do `mapa_base` passam pela cadeia.

## Trilha, saque, desmaio e goblins com a vila (lote M5g)

Também atrás da chave (`Jogo.mundo_grande`): desligada, o jogo e o save (versão 10) são os de hoje. Antes de fundar, o mundo faz o mesmo que no M5d.

- **Trilha** (`mundo/trilha.gd`): busca em largura do portão até a primeira casa de caminho do mundo, só por terra (terra ou caminho; nada de água ou fosso), pelos lados, sem entrar no 24x24 da vila. A ordem dos vizinhos é fixa (direita, baixo, esquerda, cima), então a mesma vila dá sempre a mesma trilha. Sai pela regra (dados do mundo, centro e portão), como a cruz de terra, sem campo no save. O portão já em cima do caminho, sem caminho no mundo ou sem rota em terra: trilha vazia.
  - A busca anda aos poucos: `avancar(limite)` olha até `limite` casas por chamada. O resultado não depende do limite. No pior caso (sem caminho) ela olha o mundo todo, cerca de 90 ms no PC.
  - Ao fundar, `montar_vila(false)` só começa a busca; o `_process` do mundo anda `CASAS_TRILHA_POR_QUADRO` (500) por quadro e, quando acaba, `aplicar_trilha()` pinta a terra na parte montada, tira as árvores e pedras (para a reserva de pedaços e `sem_objeto`), põe essas casas em `Jogo.removidos` (`Jogo.marcar_removidas()`, sem render) e grava. Ao abrir a cena, `montar_vila()` faz a trilha inteira de uma vez, atrás do "Carregando...".
  - `chao_da_casa()` devolve caminho para a cruz e para a trilha, então os pedaços montados depois já vêm com a terra.
- **Saque:** `conferir_saque()` roda a cada quadro e logo depois de o bando pegar moeda. Com a vila e o herói no 24x24 (`Fundacao.area_base`, o mesmo em todos os níveis do castelo), `Jogo.depositar_saque()` passa o saque para o ouro, aparece "+N ouro" em cima do herói e o jogo grava. Depois o saque é 0: sair e voltar não dá ouro em dobro.
- **Desmaio:** com a vila, `_ao_desmaiar()` chama `Jogo.acordar_na_vila()` (saque 0, vida cheia, chão, o herói em `casa_de_nascer_na_vila()`) e grava já no começo do desmaio. Depois o mundo pede `Telas.ir_para("mundo", "desmaio_vila")`, que faz o mesmo de novo, grava e abre a cena com um bando novo. O aviso é o da rua (`MapaRua.TEXTO_DESMAIO`). Sem vila continua o `"desmaio_mundo"` (mesmo lugar, com o saque).
- **Goblins:** `_casa_para_nascer()` do bando pergunta ao mapa `nascer_proibido(casa)`; o mundo responde sim no 26x26 da vila (`Fundacao.area`). Vale também para o bando de abertura. Nascer numa casa dada (`nascer(casa)`) e andar até o herói não mudam: o goblin pode seguir o herói até dentro da vila. A rua não tem esse gancho.
- **Testes:** `testes/testes_trilha_saque.gd`.

## A vila antiga vai para o mundo (lote M5h1)

Também atrás da chave (`Jogo.mundo_grande`; ligar de vez fica para o M5h2). Desligada, o jogo e o save (versão 10) são os de hoje.

- **Continuar:** a tela inicial pergunta `Telas.destino_do_continuar(cena)`. Com a chave, base e rua viram `"mundo"`.
- **Quando muda:** no `_process` do Telas, com a cena do mundo carregada e os dados do mundo prontos, se `Jogo.mudar_para_mundo` está marcado, `levar_vila_antiga()` chama `mundo/vila_antiga.gd` (`levar`). Se ele devolve false, o Telas abre a base (a vila antiga, como era) e a marca fica para o próximo Continuar.
- **`mundo/vila_antiga.gd`** (sem cena, só os dados do mundo e a foto do Jogo):
  - `lugar()`: varre o mundo pelas tabelas da fundação (`Fundacao.motivo_pela_tabela`) e uma tabela de somas do caminho. Fica o centro válido mais perto (em linha reta) do centro seco (`origem_corrupcao`) sem caminho no 24x24; empate, menor y e depois menor x. Sem nenhum assim, o válido mais perto. Cerca de 70 ms no PC.
  - `removidas()`: as casas com árvore ou pedra de `Fundacao.casas_da_vila` (14x14, passagem e cruz), da trilha (`Trilha.calcular`) e debaixo das construções e dos pátios dos quartéis (a guardada não conta). Os removidos antigos da base saem.
  - `muros_a_tirar()`: no 26x26, para cada grupo (os 4 lados da torre, a casa do herói e o pátio de cada quartel), uma busca 0-1 do portão novo: muro de pé custa 1, o resto 0, e outra construção, água ou árvore que fica bloqueiam. Saem os muros do trajeto mais barato de cada grupo. O que outra construção fecha não se resolve aqui.
  - `arrumar()`: a arrumação da base ao abrir (`Reorganizar.planejar`) num `BaseDaRegra` (o `mapa_base.gd` sem cena, com `chao_bloqueia()` sempre false: só área, caminho, pátios e lugar do herói contam). Devolve o plano (id → casa nova ou guardada).
  - `levar()`: só com `Save.estado_carga == "ok"`; arruma a foto pelo plano antes de calcular removidas e muros e chama `Jogo.mudar_vila_para(centro, plano)` com `"arrumar"` junto.
- **`Jogo.mudar_vila_para(centro, plano := {})` → bool:** sem `Save.copiar_antes_do_mundo()` não muda nada. Guarda uma foto do que muda, aplica a arrumação (`"arrumar"`: guarda ou move, nas casas de antes), desloca a vila, aplica o resto do plano ("portao" da regra, "removidos" novos, "tirar" os muros devolvendo o custo por `remover_construcao`, "no_mundo": herói ao lado da torre, cena do mundo, modo chão), tira a marca e grava. Se `Save.salvar_agora()` falha, a foto volta. Sem plano, faz o mesmo de antes (o deslocamento do M5c) e devolve se gravou.
- **Save:** `_validar_mundo` recusa a vila cujo 26x26 sai do mundo de 192 ou entra no mar (`vila_cabe_no_mundo`) e a que não tem o castelo em `centro - (2, 2)`. O portão que não é uma das 4 pontas da cruz (`portoes_da_vila`) é recalculado por `Fundacao.portao` num mundo gerado só para isso (caso raro, cerca de 0,5 s). Um portão numa ponta da cruz fica como está.
- **Novo jogo:** `Save.copiar_anterior()` copia o save inteiro (`_copiar_inteiro`) para `save.anterior.json`, ou vê que a cópia já é igual. O `apagar_e_recomecar()` só apaga com ela e devolve false se não deu. O `Telas.concluir_nome()` confere antes; se falha, marca `sem_copia_anterior`, devolve "" e a tela de nome mostra o aviso. Vale com a chave desligada também.
- **Testes:** `testes/testes_vila_antiga.gd`.

## Chave do mundo grande ligada (lote M5h2)

- `Jogo.MUNDO_GRANDE` é `true`: `Jogo.mundo_grande` nasce ligada, o save grava a v11 e o Telas abre o mundo no Novo jogo e no Continuar. A base e a rua antigas (v10) só com a chave desligada, como nos testes delas: o `testes/rodar_testes.gd` desliga a chave no começo e antes de cada teste da base e da rua (`_base_antiga()`); os testes do mundo ligam e desligam a deles.
- **Aviso da vila arrumada:** `Jogo.mudar_vila_para()` liga `Jogo.avisar_reorganizada` quando o plano `"arrumar"` não está vazio (a foto guarda a marca; se não gravar, ela volta). O `mapa_mundo.gd` mostra o aviso como o `mapa_base.gd` (mesma altura e tempo, `MapaBase.sem_foco_ao_abrir`, pausa com a loja e o painel do quartel e fora da janela) e só tira a marca depois de ele aparecer inteiro. O texto é `texto_aviso_reorganizada(construcoes)`: com alguma construção guardada, uma segunda linha diz que está na loja, de graça.
- **Cópia de antes do mundo de novo:** `Save.carregar()` marca `falta_copia_do_mundo` quando o save é de antes da v11 e a cópia não saiu. O `salvar()` tenta `copiar_antes_do_mundo()` antes de gravar só com a marca (sem reler o save.json nas outras gravações) e tira a marca depois de gravar, com ou sem a cópia: o save.json já é outro.
- **Tela de nome:** o aviso sem a cópia do save anterior usa `COR_AVISO` (a cor de aviso do jogo); a dica de sempre volta para `COR_TEXTO_2` no `atualizar()`.

## Relógio do dia (lote D1 de dia e noite)

- **Tempo de jogo, não hora do sistema:** é a exceção à regra do "Tempo real". O relógio anda pelo `_process` do `Jogo` (`Jogo.avancar_relogio(delta)`, no máximo `PASSO_MAXIMO_DIA` = 0,25 s por quadro). Obras, produção e treino seguem pela hora do sistema; mexer no relógio do aparelho não muda o dia.
- **Linha do tempo (números provisórios, em constantes no `Jogo`):** um dia inteiro tem 600 s. O dia vai de 0 a 420 s, e os últimos 30 s dele são o entardecer (390 a 420). A noite vai de 420 a 600 s, e os últimos 30 s dela são o amanhecer (570 a 600). Passou de 600, começa a manhã do dia seguinte e `Jogo.dia` sobe 1. A noite N é a do dia N.
- **Funções:** `fase()` devolve `"dia"`, `"entardecer"`, `"noite"` ou `"amanhecer"`. `escuro()` vai de 0 a 1: sobe em linha reta no entardecer, fica 1 de noite e desce no amanhecer. Quanto isso escurece a tela é do D2. `numero_da_noite()` é o `dia` de noite e no amanhecer, senão 0. `fase_em(hora)` e `escuro_em(hora)` fazem a mesma conta para qualquer hora.
- **Quando anda:** `relogio_do_dia_anda()` aplica a tabela `relogio_anda(no_mundo, carregando, menu, desmaio, com_foco)`. Anda só com o mundo grande aberto (o `mapa_mundo.gd` se registra em `Jogo.mapa_do_dia` no `_ready` e sai ao deixar a árvore), sem o "Carregando..." (`Telas.trocando`) e com o app em primeiro plano (`_com_foco`, pelas notificações de foco e pausa). Também não anda com a árvore pausada. O mundo diz se há menu ou desmaio (`relogio_parado()`): loja, painel do quartel, tela de desmaio ou herói desmaiado param o relógio. A prévia de fundar e o modo torre não param. A base e a rua antigas não têm relógio.
- **Gravação agrupada:** o relógio emite o sinal próprio `relogio_marcou` (não `estado_mudou`), que só o `Save._marcar` ouve. Ele sai a cada `MARCAR_DIA_A_CADA` (10 s de relógio), em cada troca de fase, ao perder o foco ou pausar e ao fechar no PC ou no Voltar do Android (esses dois só marcam, sem mexer no foco). Nos quatro últimos casos, só se o relógio andou desde a última marca. Quem grava continua sendo só o Save, no ritmo de sempre.
- **Save v12:** `dia`, `hora_do_dia` (segundos inteiros, de 0 a 599) e `noite_resolvida`, só com a chave do mundo grande. A v11 vira v12 no dia 1, de manhã, com noite resolvida 0. Valor estranho não recusa o save, ele é consertado: dia abaixo de 1 vira 1, hora fora de 0 a 599 vira 0, noite resolvida passa a ficar entre 0 e o dia. Com a chave desligada o save continua a v10, sem esses campos. `noite_resolvida` só é guardado por enquanto; o bando da noite e o desmaio usam no D5.
- **Primeira versão do mundo:** `Save.VERSAO_PRIMEIRO_MUNDO` = 11 marca o "save de antes do mundo" (abaixo dela a vila vai para o mundo e ganha a cópia) e dá o nome da cópia (`save.antes_mundo_v11.json`). Assim um save v11 nunca é copiado de novo nem muda de lugar ao virar v12.
- **Testes:** `testes/rodar_testes.gd` desliga o relógio no `_process` (`Jogo.relogio_do_dia_no_process = false`) para a hora não mudar entre gravar e abrir. O `testes/testes_relogio_dia.gd` liga o relógio só quando testa o `_process`.

## O escuro da noite (lote D2 de dia e noite)

- **Camada:** `noite/escuro.gd` é um CanvasLayer de tela cheia que só o mundo grande cria (`mapa_mundo._criar_escuro()`, em `camada_escuro`). Ele usa o shader `noite/escuro.gdshader`, que só multiplica o que já está na tela (`blend_mul`) e não lê a tela, para custar pouco no celular.
- **Ordem das camadas no mundo:** mundo (0) < escuro (1) < `AcimaDoEscuro` (2) < HUD do mundo (3) < posicionador (5) < "Carregando..." e medidor (100). O mundo sobe o HUD dele para a camada 3; a base e a rua continuam com o HUD na camada 1 e sem a camada do escuro. Loja, painel do quartel, avisos e tela de desmaio estão no HUD, então não escurecem.
- **Força:** `forca()` é o `Jogo.escuro()` (ou o `forcado` do medidor). Com força 0 (de dia) a camada fica invisível e não desenha nada. O escuro é azul-escuro (`COR_NOITE`) e chega no máximo a 70% (`FORCA_MAXIMA`). O meio da tela fica em 85% da força (`BORDA`), e as bordas chegam na força inteira.
- **Luz do herói:** raio de 6 casas (`RAIO_LUZ_CASAS`), contado pela transformação da câmera de agora (`get_canvas_transform()`). Por isso fica certo em qualquer zoom, no chão e na torre. A luz é cheia até 45% do raio (`MIOLO_LUZ`) e esmaece até a borda. No miolo ela tira 85% do escuro (`LUZ_MAXIMA`), para a noite continuar aparecendo.
- **Prévia de fundar:** de noite o quadrado e o contorno são desenhados em `AcimaDoEscuro`, que segue a câmera (`follow_viewport_enabled`). De dia, continuam no mundo, por baixo dos objetos, como antes.
- **Números provisórios:** todas as constantes de `noite/escuro.gd`.

## A luz da vila (lote D3 de dia e noite)

- **Quem dá luz:** `noite/luzes_vila.gd` (nó filho do escuro). O castelo dá luz de 7 casas (`RAIO_CASTELO_CASAS`); a torre de comando e as construções prontas, de 4 (`RAIO_CONSTRUCAO_CASAS`). Em melhoria (nível 2 ou mais) continua com luz. Muro, construção na primeira obra e guardada não dão luz. Sem vila, nenhuma. O centro é o meio da área (`centro_da_area`). **Mudou no lote F3** (ver a seção da tocha): só fogueira, castelo e tocha dão luz.
- **Escolha por quadro:** até 12 (`MAXIMO_LUZES`), pelo `definir_luzes()` do escuro: castelo e torre de comando primeiro (desde o F3: castelo e fogueira), depois as mais perto do meio da tela. Só entram as que alcançam a tela (o círculo, não só o centro).
- **Leve:** a lista das construções com luz só é refeita quando a vila muda. Cada `estado_mudou` só marca; de noite, a "assinatura" (vila fundada e, de cada construção, id, canto e se dá luz) é comparada, e só se mudou a lista é refeita. Uma primeira obra que termina também refaz (pela hora do fim dela). Por quadro, só a escolha das 12 e a conta da tela. De dia nada disso roda (a camada invisível volta antes).
- **Antes de desenhar:** o escuro conta de novo a posição de todas as luzes, também a do herói, em `RenderingServer.frame_pre_draw`, porque na troca de zoom a câmera só assenta depois dos `_process` e a luz atrasaria 1 quadro.
- **Por cima do escuro de noite:** os losangos verdes e vermelhos de construir (`construir/posicionador.gd`) e de mover (`construir/movedor.gd`) desenham em `PosicionadorAcimaDoEscuro` e `MovedorAcimaDoEscuro`, dentro de `AcimaDoEscuro`; o balão do nome vai para `AcimaDoEscuro` (`mapa_mundo.conferir_balao_noite()`). De dia, e na base e na rua, tudo como antes. A construção meio transparente da prévia continua no mundo.
- **Só a tela:** a luz não mexe em goblin, save nem regra de jogo.
- **Números provisórios:** as constantes de `noite/luzes_vila.gd`.

## Bater em árvore e pedra (lote F1 da vila nova)

- **Quem chama:** a espada (`heroi/espada.gd`). No último quadro de dano de cada golpe, se o golpe não acertou nenhum inimigo, ela chama uma vez `bater_na_natureza(golpe, origem, frente)` do mapa, se o mapa tiver essa função. Só o mundo grande tem, então a base e a rua antigas ficam iguais. Tropas e goblins não chamam.
- **Qual alvo:** `mapa_mundo.bater_na_natureza()` olha só o quadrado de 7 x 7 casas em volta do herói (`natureza/bater.gd`, `casas_em_volta()`: o maior alcance de golpe mais o corpo do alvo). Pega as árvores e pedras montadas (`ocupacao`) e escolhe a mais perto dentro da área do golpe, com `Golpes.escolher_alvos(..., 1)`, a mesma conta dos inimigos.
- **Batidas:** ficam em `mapa_mundo.batidas` (casa → número), só na memória. Na 3ª (`BATIDAS_PARA_DERRUBAR`) chama o `limpar()` de sempre: recurso (`Jogo.limpar_terreno`), "+15" na tela, `Jogo.removidos`, `sem_objeto` e `Save.salvar_agora()`. Nas outras, o desenho treme (`Bater.tremer`: gira um pouco em volta do pé e volta a 0).
- **Sem vila:** o mundo lê `Jogo.removidos` para `sem_objeto` também antes de fundar (`_marcar_removidos()`), então o que foi derrubado não volta ao reabrir. A fundação só soma casas a `removidos`; nada é devolvido.
- **Números provisórios:** as constantes de `natureza/bater.gd`.

## A tocha e a luz da vila (lote F3 da vila nova)

- **Tocha:** ficha `construcoes/fichas/tocha.tres` (5 madeira, `tempo_obra` 0, 1x1, `em_sequencia`, `removivel`, sem `movivel`), na loja (`Jogo.TIPOS_LOJA`). A arte são os 4 estágios de `assets/construcoes/topdown/tocha/` (6 quadros de 110 ms, pé (32,88)); o estágio é o de sempre (`Jogo.estagio_desenho`: o nível do castelo, 1 na fogueira).
- **Não barra o passo:** campo novo `barra_passo` na ficha (padrão true; a tocha false). `bloqueia_passo` (mapa da vila e mundo) devolve false para ela, e `fecharia_passagem` nem procura. A casa continua ocupada para construir, mover e o toque.
- **Limite:** `Jogo.LIMITE_TOCHAS_POR_NIVEL` pelo nível do castelo em uso (`nivel_castelo()`: 0 na fogueira e na obra do castelo 1), conferido em `motivo_nao_compra`.
- **Luz (`noite/luzes_vila.gd`):** só `TIPOS_COM_LUZ` (fogueira, castelo, tocha), não guardados, iluminam; o castelo também na obra. Raio `RAIO_FOGO_CASAS` (6) na fogueira e no castelo, `RAIO_TOCHA_CASAS` (4) na tocha. `centro_da_luz()`: meio da área no castelo; base do fogo na fogueira (`FOGO_FOGUEIRA`) e na tocha (`FOGO_TOCHA_Y` pelo estágio). A assinatura inclui o estágio do desenho, e o fim da obra do castelo (que muda o estágio) refaz a lista sem aviso. Máximo do jogo: 1 + 10 = 11 luzes, dentro de `Escuro.MAXIMO_LUZES` (12).
- **Desmaio:** `Jogo.casa_de_acordar_na_vila()` (na frente da fogueira, `MapaBase.CASA_FRENTE_FOGUEIRA`, enquanto ela existe; senão ao lado da torre) é usada por `Jogo.acordar_na_vila()` e por `mapa_mundo.casa_de_nascer_na_vila()`: os dois na mesma casa.
- **Save:** não muda (v13); a tocha é só mais um tipo da lista de construções.

## A vila começa pela fogueira (lote F2 da vila nova)

- **Dados (`autoload/jogo.gd`):** `fundar()` põe a construção `fogueira` (ficha `construcoes/fichas/fogueira.tres`, 2x2, não se move, não se vende, fora da loja) no 2x2 do meio do 4x4 do castelo (`MapaBase.CANTO_FOGUEIRA`). `nivel_castelo()` dá 0 sem castelo e na obra da fogueira para o castelo 1; o desenho das construções fica no estágio 1 (`estagio_desenho`). Na fogueira a loja libera só o que está em `LIMITE_NA_FOGUEIRA` (1 serraria, 1 fazenda); as fichas não mudam.
- **Virar castelo:** `Jogo.virar_castelo()` cobra `CUSTO_VIRAR_CASTELO` uma vez, tira a fogueira, põe o castelo nível 1 em obra por `TEMPO_VIRAR_CASTELO` s no canto do castelo e a torre de comando pronta. `motivo_nao_virar_castelo()` diz o que falta. No mapa, `mapa_mundo.virar_castelo()` troca os nós e chama `tirar_do_castelo()` (herói, goblins e moedas no 4x4 ou na casa da torre vão para `casa_fora_de()`), depois grava.
- **No mapa (`mundo/mapa_mundo.gd`):** `casas_reservadas()` (o 4x4 e a casa da torre) recusam obra com a fogueira (`motivo_lugar_guardado`, que a camada da vila chama em `motivo_casa_nao_serve` logo depois de "fora da área"; o mundo troca só essa função); o herói anda por elas. Ao fundar, o herói vai para `MapaBase.CASA_FRENTE_FOGUEIRA` e `conferir_botao_subir()` mostra "Construir" na hora; `hud.definir_texto_subir()` troca também o selo ("Fogueira" / "Torre de comando"). `tirar_do_castelo()` tira quem está no lugar ou só encostando (`precisa_sair_do_castelo`: casa guardada ou o pé do herói não cabe). `perto_da_fogueira()` mede 1,5 casa até a casa mais perto do 2x2 (`VilaNoMapa.perto_da_area`); o botão do HUD diz "Construir" (`hud.definir_texto_subir`) e abre o modo torre de sempre, com a câmera no meio da fogueira. `perto_da_torre()` só vale com a torre. Tocar na fogueira na visão de cima abre `mostrar_balao_fogueira()`.
- **Novo jogo:** `Save.apagar_e_recomecar()` chama `Jogo.recursos_do_novo_jogo_no_mundo()` (só a comida) depois do `comecar_no_mundo()`, que não mexe em recursos.
- **Save v13:** sem conversão. `_castelo_no_centro` aceita a vila com o castelo no canto ou com a fogueira no 2x2 do meio.
- **Desenho animado:** a ficha tem `quadros` e `ms_quadro`; `construcoes/construcao.gd` troca o quadro pelo tempo do `_process` (só desenho; para com o jogo pausado). A arte da fogueira (`assets/construcoes/topdown/fogueira/fogueira.png`, 6 quadros de 110 ms, pé (80,152) na base do 2x2) anima também na visão de cima. A terra (`fogueira_chao.png`) é um Sprite2D na `CamadaChao` do mapa (entre o `Chao` e os `Objetos`), no mesmo encaixe da fogueira: uma só (`_por_terra_fogueira`), e some ao virar castelo (`_tirar_terra_fogueira`).
- **Testes antigos:** `testes/vila_pronta.gd` liga `Jogo.fundar_com_castelo` (só nos testes) para os testes de antes do F2, que esperam o castelo e a torre logo ao fundar.

## O dia na tela (lote D4 de dia e noite, tirado depois)

- O selo "Dia N" do D4 saiu do jogo (o script e os testes dele foram apagados) a pedido do Allan: a tela não mostra o número do dia. O relógio (`Jogo.dia`, `Jogo.fase()`), a noite, as luzes e os goblins da noite não mudaram. O contador de desempenho continua no lugar para onde desceu no D4 (`ui/hud.tscn`, nó Desempenho).

## Os goblins da noite (lote D5 de dia e noite)

- **`noite/bando_noite.gd`** (Node, filho do mapa do mundo; base e rua não têm): a cada quadro `conferir()` olha `Jogo.fase()` e `Jogo.numero_da_noite()`. Na primeira olhada de cada noite rola `sorteio_da_noite(semente_mundo, n)` (`{vem, segundo}`, semente = hash da semente do mundo e do número da noite, sempre igual) com a chance de `chance_da_noite(n)` (0 nas noites 1 e 2; 30% na 3, +10% por noite, teto 70%). Constantes provisórias no topo do arquivo.
- **Nascer:** a partir do `segundo` (420 a 510 da hora do dia), fora da torre (`bando.parados`) e com o herói de pé, faz nascer até `QTD` (3) pelo bando de sempre: `gerador_goblins.nascer(casa, true)`. Casa boa (`serve()`): 14 a 22 casas do herói, na área montada, `cabe`, fora de `a_vista` e de `nascer_proibido` (26x26 da vila) e com `linha_sem_agua()` até o herói (pontos de 0,25 em 0,25 casa, `chao_bloqueia`). Sem lugar: tenta de novo a cada 2 s de jogo até o amanhecer. O morto não volta na mesma noite.
- **Contagem própria** (`gerador_goblins.gd`): o goblin tem `da_noite`; `vivos()` não conta os da noite (o máximo de 5, o `tamanho_bando` e o `_seguir_heroi` ficam como antes), `vivos_da_noite()` e `todos_vivos()` são novos, o morto da noite não entra no `renascer_em`; a vez de atacar e as moedas são as mesmas. `definir_parados` (torre) para os dois. `tirar(g)` tira um vivo e devolve a vez.
- **O goblin da noite** (`goblin.gd`): nasce em PERSEGUIR e não desiste pela distância. Não ataca construções nem tropas (o goblin só ataca o herói).
- **Somem:** quem sai da área montada; no amanhecer (e de dia) todos os vivos, mesmo na torre (o nó do bando da noite não para com o bando).
- **Resolver a noite:** `Jogo.resolver_noite(n)` (nunca volta para trás) quando a rolagem dá não, quando nasce o primeiro e no desmaio de noite (`mapa_mundo._ao_desmaiar`), sempre com `Save.salvar_agora()`. Noite resolvida não rola nem faz nascer de novo ao reabrir. O save não mudou de versão (`noite_resolvida` já existia desde o D1).

## O senhor da floresta e o machado (lote L1)

GDD oficial rev 287 ("O senhor da floresta e a primeira vila").

- **Mochila:** `Jogo.inventario` (id do item -> quantidade), só com a chave do mundo grande. O que cada item é fica em `inventario/itens.gd` (`ITENS`): nome, ferramenta, `vendivel`, `perde_no_desmaio` e `unico`. O machado velho é ferramenta de machado, não se vende, não se perde (nem no desmaio) e é único. A picareta só existe como dado: ela vem no próximo lote, vendida no Ermo da Fumaça. `Jogo.dar_item()` respeita o máximo; `Jogo.tem_ferramenta()` diz se há um item com aquela ferramenta. Nada tira item da mochila por enquanto.
- **Bater:** `mapa_mundo.bater_na_natureza()` pede a ferramenta da natureza (`Itens.ferramenta_para`: árvore → machado, pedra → picareta). Sem ela a árvore ou a pedra só treme, não conta batida nem rende, e aparece "Precisa de um machado" (ou picareta) em cima do herói. Com ela, tudo como no F1: 3 golpes, +15. O limpar pela torre (dentro da vila) não mudou.
- **Estado do senhor:** `Jogo.senhor` = `{estado, desde_dia}`, ou `{}` sem senhor. Estados: `guiando` (no acampamento), `despedida` (os 3 dias acabaram e ele deu o machado), `partindo` (fundou antes), `bilhete` (sumiu e deixou o bilhete) e `foi`. Só o Novo jogo de verdade (`Save.apagar_e_recomecar`) chama `Jogo.comecar_acampamento()`; o `novo_jogo()` dos testes fica sem senhor.
- **Os 3 dias:** `Jogo.conferir_senhor()` (chamado quando o relógio vira o dia e a cada segundo pelo acampamento): no começo do 4º dia do guia, com o herói perto (`Jogo.senhor_perto`, que o acampamento põe: 3 casas, `DISTANCIA_ENTREGA`), guiando vira despedida e o machado velho vai para a mochila. Lote L1b: com o herói longe, guiando vira `partindo` (vai sem entregar: some ao sair da tela e deixa o bilhete com o machado). Sem lugar para o acampamento conta como perto. Fundar com o bilhete no chão e sem o machado mostra "O senhor deixou um bilhete no acampamento"; fundar com a vila em cima do bilhete lê ali. Lote L1b: com o senhor guiando não dá para fundar (`Jogo.senhor_segura_a_vila()`; `Jogo.fundar()` recusa e o botão "Fundar vila" não abre a prévia, só o aviso "Espere o senhor da floresta" em cima do herói, um de cada vez). O estado `partindo` só vem de save de antes do L1b (antes, fundar com o senhor guiando deixava ele `partindo`). `Jogo.senhor_saiu_da_tela()`: despedida vira `foi` e partindo vira `bilhete`. `Jogo.ler_bilhete()`: bilhete vira `foi` e dá o machado.
- **Acampamento no mapa:** `senhor/acampamento.gd`, criado pelo `mapa_mundo._ready` logo depois de `montar_vila()` (que refaz o `sem_objeto`) e antes dos pedaços. O lugar sai do ponto de nascer (`LUGARES`: fogueira, senhor e barraca; o primeiro em terra e fora da casa de nascer), sempre o mesmo para o mesmo mundo, fora do save. A fogueira 2x2, a barraca 2x2 e o senhor barram o passo (`ocupacao`) e as casas ficam sem árvore. O chão queimado fica na camada do chão, embaixo de quem anda. A fogueira do senhor não é construção do Jogo: sem botão Construir.
- **Luz do acampamento (lote L1b):** a fogueira do senhor ilumina a noite, com vila ou sem, enquanto está no mapa. `noite/luzes_vila.gd` pergunta ao acampamento (`tem_luz`, `centro_da_luz`: a base do fogo, (32, 80) no quadro). Raio `RAIO_ACAMPAMENTO_CASAS` (4, provisório). Entra antes das tochas; com o castelo e 10 tochas são 12, o máximo do shader.
- **Fala:** perto do senhor (3 casas) aparece a fala (`senhor/falas.gd`, texto provisório), numa camada por cima do escuro. Ele aponta a vila a leste (para a direita), sem mapa. A fala troca a cada 4 s (pelo `Jogo.segundo_passou`).
- **Sumir:** na despedida e partindo, o senhor e a fogueira somem na primeira vez que o senhor sai da tela (`na_tela`, com 48 px de folga; não confere nos 2 primeiros quadros, antes de a câmera chegar). Partindo, fica o bilhete (`senhor/bilhete.gd`) na casa do senhor. Pisar a 1 casa do bilhete mostra o texto por 8 s e dá o machado velho. Cada uma dessas mudanças grava na hora. Fundar com a vila em cima do acampamento (`depois_de_fundar`) tira ele na hora e lê o bilhete ali.
- **Mochila na tela:** `ui/mochila.gd`, criada pelo HUD. O botão "Mochila" (140x80) fica no canto de cima à direita, embaixo da barra e do aviso de ataque, só no mundo grande, no chão. O painel só mostra a lista. Esc e Voltar fecham (`_fechar_outro`), e o mapa não reage a toque com ela aberta (`painel_aberto`).
- **Save v14:** `inventario` e `senhor`. Valor estranho se conserta sem recusar (item desconhecido sai; quantidade entre 1 e o máximo; estado desconhecido vira sem senhor; `desde_dia` entre 1 e o dia do relógio). A v13 ganha o machado velho (nunca viu o senhor; sem machado não teria como juntar madeira) e fica sem senhor.
- **Números provisórios:** as constantes marcadas em `senhor/acampamento.gd` (distâncias, tempos, lugares) e as falas.

## Menu de pausa (lote pausa/menu)

- **Onde:** `ui/menu_pausa.gd`, um CanvasLayer próprio (`CAMADA` 20: acima do HUD e dos botões da prévia, abaixo do "Carregando…" do Telas) que o HUD cria (`hud.pausa`). Anda com a árvore pausada (`PROCESS_MODE_ALWAYS`). A `Raiz` dele usa as mesmas margens da área segura do HUD (`definir_margens`, chamado no `_ajustar_area_segura`).
- **Engrenagem:** no chão e na torre (e na rua), toque 80x80 em (0, 0), no grupo `hud_bloqueia`; quadrado 48x48 em (14, 6) nas cores do `Estilo.aplicar_cartao()`; ícone `engrenagem.png` 32x32 em (22, 14), Nearest (`engrenagem_apertada.png` com o dedo em cima e com a pausa aberta). Para dar lugar a ela, a barra de cima ganha `MARGEM_ENGRENAGEM` (72 px) a mais na margem da esquerda.
- **Abrir e fechar:** engrenagem, Esc (`ui_cancel`) e Voltar do Android (`voltar()`). Antes de abrir, o Esc e o Voltar fecham o que estiver aberto (`fechar_outro` do HUD): loja, painel do quartel e o que o mapa põe em `hud.fechar_aberto` (`mapa_vila.fechar_o_aberto()`: construir e mover; no mundo, antes, a prévia de fundar). Com a prévia de fundar aberta, o Voltar do Android fica com ela (ela já cancela). No mapa o Voltar não fecha mais o jogo: o HUD põe `quit_on_go_back = false` ao entrar e `true` ao sair.
- **Aberto:** `get_tree().paused`. O relógio do dia para (ele já para com a árvore pausada); obras, produção e treino continuam pela hora do sistema (`Jogo.agora()`), só a tela para de atualizar.
- **Desenho:** véu 050407 a 60% na tela toda (pega o toque); faixa de x 0 a 600, 08060B a 94%, com borda direita de 3 px 5C402E; "Pausa" letra 64 em (100, 40), FFF7E0; riscos 180x6 em (100, 123) C8602E e (100, 129) 5A2A20. Linhas 560x80 em x 32: no PC Continuar 157, Música 237, Efeitos 317, Tela cheia 397 e Voltar ao menu 477, e a frase "O jogo é salvo antes de sair." em y 557 (letra 18, A79DB8, em x 100). No celular não há Tela cheia e tudo desce 40 px (197, 277, 357, 437; frase 517). Nomes em x 100, letra 44 (Continuar, Voltar ao menu) ou 30, sombra de 3 px. O escolhido fica E8B04A com a lanterna (`marca_lanterna.png`, 6 quadros de 110 ms) 48x72 em x 32, topo + 4; os outros CFC4B8.
- **Volume:** barra 260x16 em x 224, topo + 32 (fundo 1E140F, borda 3 px 5C402E, cheio F2C14E); pino 20x36 FFF7E0 em x 224 + volume × 2,4; número letra 26 em x 502. De 0 a 100, de 5 em 5; o toque e o arrasto na barra pegam os 80 de altura da linha.
- **Tela cheia:** chave 72x36 em x 272, topo + 22, pino 30x30 (à direita e fundo F2C14E quando ligada); "ligada"/"desligada" em x 362.
- **Escolha:** abre sempre no Continuar; mouse em cima escolhe; setas cima e baixo andam (sem dar a volta), esquerda e direita mudam o volume ou a tela cheia; Enter (ou o toque) faz o item.
- **Opções:** volumes e tela cheia por `inicio/opcoes.gd` (o mesmo `user://opcoes.cfg` da tela inicial), gravados e aplicados na hora.
- **Voltar ao menu:** `Save.salvar_agora()` (se o save não estiver bloqueado), despausa e `Telas.ir_para("inicio")`.

## Medidor de lag (lote M0 do mapa novo)

Pasta `medidor/`, só no APK de teste (preset "Android medidor", marca `medidor`). O `Telas.ligar_medidor()` só cria o nó com a marca (`OS.has_feature`) e com a pasta presente; no jogo normal, no PC e nos testes devolve `null`. Nada do jogo fora do `Telas` aponta para `medidor/` (teste).

- `medidor.gd` (CanvasLayer na raiz, passa por todas as cenas): painel, registro CSV em `user://medidor/` (blocos de 120 linhas; grava também ao pausar, perder o foco ou sair; cada registro para em `LIMITE_BYTES` = 20 MB com `# limite` e ficam só os `REGISTROS_GUARDADOS` = 5 mais novos) e o botão Passeio. O tempo do quadro é medido pelo relógio do sistema em microssegundos. Não muda o jogo nem o save.
- `estatistica.gd`: percentis e engasgos (funções puras; as mesmas contas estão em `tools/relatorio_medidor.py`).
- `passeio.gd`: percurso fixo na rua (função pura `rota_da_rua`). Anda mexendo só no `vetor` do joystick, como um dedo, e pede estocadas ao herói. Termina com "ok", "desmaiou", "tempo" ou "parado".
- `resumo_mapa.gd`: impressão digital do mapa gerado (chão de cada casa, árvores e pedras). Sem goblins e moedas. Mesma semente tem que dar o mesmo resumo no PC e no celular: o PC guarda `RESUMO_RUA_2027` (a rua do M2 com a semente dos saves antigos) e o relatório compara. Partida nova tem semente sorteada: o relatório só mostra o resumo, sem comparar.

Como medir no Redmi: `docs/medir-lag.md`. O contador antigo `ui/desempenho.gd` (F3 ou 3 dedos, em qualquer APK de depuração) continua como estava.

## Testes

- `testes/rodar_testes.gd` roda sem plugin: carrega `base/base.tscn` de verdade, espera 2 frames e testa recursos, fichas (`testes/testes_fichas.gd`), estado e tempo real (`testes_estado.gd`), salvamento (`testes_save.gd`), mapa, câmera da torre, as correções já feitas o herói, o joystick e os modos da câmera (`testes_heroi.gd`) e o HUD de cada modo, Subir/Descer e o contador de desempenho (`testes_hud.gd`). **Por último**, a seção PONTE E RUA atravessa a ponte de verdade (base → rua → base) pelo `Telas` e, já na rua, roda os goblins (`testes_goblins.gd`), a rua e o bioma (`testes_rua.gd`), o combate do herói (`testes_combate.gd`) e o desmaio. Sai com código 1 se algo falhar.
- **Scripts de teste:** os arquivos `testes/testes_*.gd` são carregados na hora (`load`, não `preload`) e conferidos no começo (seção SCRIPTS DE TESTE): se um não compilar, aparece FALHOU, em vez de os testes dele sumirem em silêncio.
- **Suíte rápida:** o comando leva `--fixed-fps 60` (o Godot não dorme entre os quadros; o tempo de jogo anda 1/60 s por quadro). Para o mundo gerado em paralelo acompanhar, `rodar_testes.gd` pausa `PAUSA_QUADRO_MS` (2 ms) a cada quadro. O vigia (`LIMITE_SEGUNDOS`, 240 s) conta pelo relógio real (`Time.get_ticks_msec()`, conferido a cada quadro), não por `create_timer`, que contaria tempo de jogo. Teste que mede tempo de jogo soma o `get_process_delta_time()` dos quadros (com um limite real de espera, para não travar). A suíte passa com e sem o `--fixed-fps`.
- **Erro de script conta como falha:** um `Logger` (`ContadorErros` em `rodar_testes.gd`) pega cada erro de script; no fim de cada seção eles viram FALHOU ("erro de script (o teste parou no meio)"), porque um erro desses para a função de teste em silêncio. O executor confere o próprio contador no começo. O total mostra quantos testes rodaram.
- **Vigia:** se os testes passarem de 240 s (180 s até o lote M5d, que pôs a cena do mundo grande no fim) (por exemplo, um erro dentro de um `await`), o executor imprime FALHOU e sai com código 1 em vez de ficar parado.
- `testes/roteiro_celular.md`: o que testar à mão no celular a cada APK.
- `testes/cenas/teste_mapa.tscn` é uma cena de vitrine (mapa 12x12 com construções e tropas, para conferir o `y_sort`) usada em prévias; não faz parte do jogo.
- `base/mapa_base.gd` tem um modo `--demo` (simula mouse) para gravar prévias: `godot --path . -- --demo`.
