# GDD — Jogo isométrico pixel art (nome provisório)

> Cópia do GDD oficial (Claude Docs): https://claude.ai/artifact/MX6QPpJKLKDiWNs7aNfqek
> Atualizada em 27/12/2026. Não edite aqui: as mudanças são feitas no documento oficial e copiadas para cá.

## Visão geral

Jogo 2D isométrico em pixel art no estilo Social Wars: o jogador anda pela base com o seu herói, constrói, junta recursos, treina tropas e ataca acampamentos de monstros lutando junto com elas. De tempos em tempos, a própria base é atacada. Foco no celular deitado (Android), com versão para PC, e joga sem internet.

**Frase do jogo:** erga sua fortaleza, monte seu exército e limpe o reino dos monstros.

**Pilares** (toda decisão de design passa por eles):

1. **Base que cresce:** cada construção nova muda a cara da base e libera algo novo.
2. **Batalha com herói:** o jogador solta as tropas, que lutam sozinhas, e entra na luta controlando o herói.
3. **Sempre tem motivo para voltar:** construir e treinar levam tempo real; o jogador volta para coletar e atacar de novo.
4. **Feito do zero:** mundo, personagens e história são nossos, sem copiar outro jogo.

**Referência de estilo:** Social Wars (Facebook) e Clash of Clans, no tema fantasia medieval mágica.

**Público:** quem joga casual no celular e curte construir base e estratégia leve.

**Nome:** em aberto. Tema: fantasia medieval mágica, com goblins, esqueletos e outras criaturas.

## Loop de jogo

O jogador alterna entre cuidar da base e atacar acampamentos. No protótipo, uma volta completa leva de 3 a 5 minutos.

**Loop:** Coletar → Construir → Treinar → Atacar acampamento → (saque: ouro, madeira e pedra) → volta a Coletar.
A cada 2 batalhas: Monstros atacam a base → as defesas lutam sozinhas.

O saque das batalhas paga as construções novas, que liberam tropas mais fortes. A cada 2 batalhas, uma onda de monstros ataca a base, e as defesas lutam sozinhas.

## Mundo e mapa

O jogo tem três lugares: a base do jogador, o mapa do reino e o acampamento inimigo onde acontece a batalha.

- **Base:** Até 26/12/2026; hoje o jogo é o mundo de 192 x 192, visto de cima. Grade isométrica de 24 x 24 tiles. Começa com o castelo no centro e árvores e pedras em volta, que o jogador limpa para ter espaço (e ganha madeira e pedra com isso).
- **Fora da base:** Até 26/12/2026; hoje o jogo é o mundo de 192 x 192, visto de cima. É a rua, a área de luta. A base é cercada por um fosso de água; o herói sai atravessando a ponte (troca de cena) e enfrenta monstros. Começa com 3 a 5 goblins, que renascem com o tempo e soltam ouro ao morrer. O chão muda com a distância da ponte: perto é terra seca com árvores secas, depois vem uma faixa de transição e, mais longe, a corrupção roxa (estilo Terraria). Dentro da base continua a grama verde.
- **Mapa do reino:** tela simples com 5 acampamentos em ordem de dificuldade. Toca num acampamento para atacar.
- **Acampamento:** mapa de batalha com as construções e defesas dos monstros. O jogador vence se destruir o totem central em até 3 minutos.
- **Tile:** 32 x 16 pixels no chão (proporção 2:1, padrão do isométrico em pixel art).
- **Chão:** grama e terra (constrói), água e rocha (não constrói, bloqueia caminho).

## Construções, tropas e inimigos

O jogador controla um herói próprio, na base e na batalha; tropas e defesas lutam sozinhas. Lista mínima do protótipo; nomes, custos e tempos são ponto de partida para testar.

| Tipo | Nome provisório | O que faz | Custo | Tempo |
| --- | --- | --- | --- | --- |
| Construção | Fogueira | Começo da vila; dá luz à noite; vira o castelo no mesmo lugar | grátis (ao fundar) | na hora |
| Construção | Castelo nível 1 | Nasce da fogueira, no mesmo lugar | 60 madeira + 30 pedra | 30 s (provisório) |
| Construção | Castelo | Coração da base; o nível dele libera construções e tropas | 200 ouro por nível | 30 s |
| Construção | Tocha | Dá luz à noite; não barra o caminho. Limite: 2 na fogueira; 4, 6, 8 e 10 no castelo 1 a 4 (provisório) | 5 madeira | na hora |
| Construção | Serraria | Produz madeira com o tempo | 50 ouro | 10 s |
| Construção | Fazenda | Produz comida para treinar tropas | 30 madeira | 10 s |
| Construção | Pedreira | Produz pedra | 50 ouro + 20 madeira | 10 s |
| Construção | Mina de ouro | Produz ouro | 40 madeira + 20 pedra | 15 s |
| Construção | Quartel | Treina as tropas | 60 madeira + 40 pedra | 20 s |
| Construção | Torre de arqueiros | Defende a base sozinha | 40 madeira + 40 pedra | 20 s |
| Construção | Muro | Segura e desvia os inimigos | 5 pedra | na hora |
| Tropa | Soldado | Corpo a corpo e resistente; ataca o que estiver mais perto | 10 comida | 5 s |
| Tropa | Arqueiro | Ataca de longe, pouca vida | 15 comida | 8 s |
| Tropa | Mago | Dano em área, lento para treinar | 30 comida + 10 ouro | 15 s |
| Inimigo | Esqueleto | Fraco, vem em grupo | — | — |
| Inimigo | Goblin | Rápido, vai atrás dos recursos | — | — |
| Inimigo | Ogro | Muita vida, quebra muro | — | — |

No jogo final os tempos sobem para minutos e horas, para o jogador voltar ao longo do dia.

**Visual das tropas:** estilo mini chibi (cabeção, contorno escuro, poucas cores), quadros de 24x24 px (ogro 32x32). Cada uma tem parado (2 quadros), andar (4), atacar (3) e morrer (4), nas 4 direções. São desenhadas em código por `tools/tropas_mini.py`; o soldado grande antigo foi aposentado.

**Herói e torre de comando** (decidido em 17/12/2026):

- **Herói:** personagem novo e próprio, no estilo mini chibi (24x24): cabelo castanho, tiara dourada, túnica azul, capa vermelha e espada de punho dourado. Arte aprovada em 17/12/2026, em assets/tropas\_mini/heroi. Anda pela base com joystick virtual flutuante e a câmera segue ele.
- **Torre de comando:** fica no centro da base, onde a tela abre, a uma casa do castelo, com o visual da torre de arqueiros. Quando o herói sobe nela, a câmera se afasta e fica livre (arrastar e pinça). É o modo construção. Em isométrico 2D o ângulo não muda: a visão de cima é a câmera mais longe.
- **Construir e mover:** só na visão da torre. **Coletar:** nas duas visões.
- **Batalha:** o herói entra na luta e o jogador controla ele com o mesmo joystick.
- **Classe:** no começo o herói luta corpo a corpo. Depois entram as classes à distância e magia, e o jogador escolhe a classe do herói.
- **Derrota:** se o herói cair, a batalha acaba. Ela também acaba quando um lado é destruído: o acampamento (vitória) ou as tropas do jogador (derrota).
- **Vida:** por enquanto, o herói volta com a vida cheia depois de cada batalha. Curandeiro, poção e curandeiros da base ficam para depois.
- **Aldeões:** moram na base e não vão para a batalha. O que fazem na base ainda está em aberto.
- **Combate na rua:** a bolinha de ataque fica à direita, e o gesto decide o golpe, sempre para onde o herói está virado. Arrastar na horizontal faz um arco largo que acerta até 3 inimigos com dano menor. Arrastar na vertical faz um golpe de cima para baixo em um alvo, com mais dano e alcance. Um toque rápido faz uma estocada curta (o golpe básico). No PC a bolinha também aparece: o gesto é feito com o mouse sobre ela (segurar o botão e arrastar), e um clique rápido faz a estocada. Se o herói morrer na rua, acorda na base com a vida cheia e perde o ouro pego naquela saída.

## Recursos e progressão

Quatro recursos: **ouro**, **madeira**, **pedra** e **comida**. As construções de produção enchem com o tempo e o jogador toca nelas para coletar. O saque das batalhas é a outra fonte, e a maior.

**Progressão no protótipo:**

1. Castelo nível 1: serraria, fazenda e quartel com soldados. Acampamentos 1 e 2 (esqueletos).
2. Castelo nível 2: pedreira, mina, torre e arqueiros. Acampamentos 3 e 4 (goblins).
3. Castelo nível 3: mago. Acampamento 5, o forte do ogro. Vencer ele é "zerar" o protótipo.

**Ataques à base:** a cada 2 batalhas, uma onda de monstros ataca a base. Se o castelo cair, o jogador perde parte dos recursos guardados, mas não perde o jogo.

**Salvar:** o progresso fica salvo no aparelho, sem conta nem login.

## Controles e interface

O jogo é pensado para o toque com o celular deitado (paisagem); o PC é versão secundária.

| Ação | Celular | PC |
| --- | --- | --- |
| Construir | Na torre: botão Construir → escolhe → toca no tile → confirma | Mesmo fluxo com clique |
| Mover construção | Segura e arrasta | Clica e arrasta |
| Coletar recurso | Toca na construção cheia | Clica nela |
| Treinar tropas | Toca no quartel → escolhe a tropa | Clica no quartel |
| Atacar | Botão Atacar → escolhe o acampamento | Mesmo fluxo com clique |
| Soltar tropas | Escolhe a tropa na barra e toca na borda do mapa | Clica na borda |
| Mover a câmera | Na torre: arrasta com um dedo. No chão, a câmera segue o herói | Arrasta com o mouse |
| Zoom | Pinça com dois dedos | Rodinha do mouse |

**Herói:** joystick flutuante, que aparece onde o dedo encosta no lado esquerdo da tela e some ao soltar (no PC, WASD ou setas). Para entrar no modo construção, o herói anda até a torre de comando e o jogador toca nela.

**Tela da base (HUD):**

- Topo: ouro, madeira, pedra e comida; nível do castelo no canto.
- Embaixo à direita: botões só com ícone, sem fundo — martelo (Construir), espadas cruzadas (Tropas) e bandeira (Atacar) —, com área de toque mínima de 48x48 px.
- Construção em obra ou tropa em treino mostra uma barra de tempo em cima.
- Ao posicionar, o tile mostra verde (pode) ou vermelho (não pode).

**Tela de batalha:** barra de tropas embaixo, joystick do herói à esquerda, vida do herói, cronômetro de 3 minutos e porcentagem destruída em cima.

**Telas do protótipo:** menu inicial, base, loja de construções, quartel, mapa do reino, batalha, resultado da batalha e pausa.

## Arte e som

Pixel art isométrica com paleta limitada, luz de cima à esquerda e contorno escuro, para tudo combinar e ficar leve no celular.

| Peça | Tamanho | Como é feita |
| --- | --- | --- |
| Tiles de chão (grama, terra, água, rocha, piso de pedra) | 32x32, topo do losango 32x16 | PixelLab |
| Árvore e pedra grande | 64x64 | PixelLab |
| Construções de 1 casa (torre de arqueiros, muro) | 64x96 e 64x64 | Código: `tools/construcoes.py` e `tools/torre_arqueiros.py` |
| Construções de 2x2 casas (castelo, quartel, serraria) | 128x128 a 128x150 | Código: `tools/construcoes.py` |
| Tropas e monstros | 24x24 (ogro 32x32) | Código: `tools/tropas_mini.py` |
| Ícones do HUD | 32x32 | Código: `tools/ui_icones.py` e `tools/ui_icones_botoes.py` |

- **Cores:** tropas do jogador em azul; monstros em verde, roxo e osso. Telhados do castelo e da torre em azul; quartel em vermelho.
- **Fonte:** Pixelify Sans (licença OFL).
- **Na tela:** filtro Nearest e zoom só em números inteiros (2x, 3x, 4x), para o pixel não tremer.
- **Ainda faltam:** fazenda, pedreira, mina de ouro e o acampamento goblin (cabana, torre de vigia, totem).
- **Som:** uma música para a base e uma para a batalha, mais efeitos curtos (construir, coletar, golpe, flecha, monstro, alerta de ataque).

## Escopo do protótipo

O protótipo está pronto quando dá para começar do zero, subir o castelo até o nível 3 e vencer o forte do ogro no celular, e saber se o jogo é divertido.

**Entra:**

- [ ] Base 24 x 24 com construir, mover, limpar terreno e coletar
- [ ] 8 construções com tempos curtos de obra
- [ ] Quartel com 3 tropas
- [ ] Mapa do reino com 5 acampamentos
- [ ] Batalha: soltar tropas, herói controlado, tropas e defesas lutando sozinhas, vitória e derrota
- [ ] Ataques de monstros à base
- [ ] HUD, menus e progresso salvo no aparelho
- [ ] Música da base, música de batalha e efeitos básicos

**Fica para depois:** atacar bases de outros jogadores (online), contas, ranking, clãs, loja com dinheiro real e história.

## Ferramentas

O jogo é feito na **Godot 4.7** em GDScript, no projeto `C:\Users\Allan\Desktop\project\game`, com o **Claude Code** programando e o Claude daqui cuidando de arte, telas e revisão.

| Etapa | Ferramenta | Onde fica |
| --- | --- | --- |
| Documento do jogo | Este GDD | Cópia em `game/docs/GDD.md`, sempre atualizada |
| Telas (mockup) | Claude Design | [Telas do jogo](https://claude.ai/artifact/UDdkuMVhvCHZTDTG2ugxgx) |
| Tiles e natureza | PixelLab (gerações grátis) | `game/assets/tiles` e `game/assets/natureza` |
| Construções, tropas e ícones | Scripts Python feitos pelo Claude | `game/tools` |
| Engine | Godot 4.7 (GDScript) | `game/` |
| Testes automáticos | Script próprio, sem plugin | `game/testes/rodar_testes.gd` |
| Lista de arte | Situação de cada peça | `game/assets/LISTA.md` |
| Celular | APK de teste de Android (OpenJDK 17 + Android SDK) | `game/builds/android` |

**Publicação:** com foco no celular, o caminho é exportar como app Android (APK) e testar direto no aparelho. Para gerar app de iPhone a Godot exige um Mac; fica para depois.

## Ideias novas (debate de 19/12/2026)

> **Já vale no jogo (27/12/2026):** o mundo de 192 x 192 com mar em volta, fundar com contorno e confirmação, a vila de 14/18/24 e os 4 estágios (marcados como "Decidido" abaixo), o começo pela fogueira, bater em árvore e pedra, a tocha e o dia e noite. O resto ainda não está sendo feito. As ideias estão divididas em duas partes:
> - **Dá para fazer (partes simples):** evolução das construções, começo com o rei, fosso e o porteiro numa versão simples.
> - **Para depois (partes complexas):** personagens com começos diferentes, acampamentos de goblins, traidores e a parte política.

### Parte 1: dá para fazer (partes simples)

#### Evolução das construções
- Todas as construções evoluem aos poucos, de palha/madeira até a versão final, incluindo as muralhas (começa com estaca e vai evoluindo) e o castelo central.
- O castelo/base começa pequeno (uma cabaninha) e vai ocupando mais espaço no mapa conforme cresce.
- Decidido: 4 estágios (palha e estaca, madeira, pedra, fortificado), com o castelo limitando o estágio das outras construções.
- Decidido: a área da vila cresce com o nível do castelo: 14 x 14 no nível 1, 18 x 18 no nível 2 e 24 x 24 nos níveis 3 e 4, em volta do centro da vila.

#### Começo do jogo (modo rei)
- Decidido: o mapa é um mundo de 192 x 192 casas, com mar em volta (nos 4 lados).
- O personagem começa sozinho no mapa como sobrevivente (ainda não é rei), anda livre e escolhe onde fundar a vila. Ver "Começo do jogo: história, floresta e dia e noite" abaixo.
- Pode fundar em qualquer lugar, menos na água, no mar, na corrupção forte ou colado na borda do mapa. Vai ter pontos bons marcados e dicas de onde é melhor.
- Fundar perto de uma cabana de goblins é permitido, mas os goblins atacam o tempo todo.
- Fundar colado na borda do mapa não é permitido: a vila precisa de espaço em volta para crescer.
- Decidido: antes de fundar, o chão mostra o contorno do tamanho da vila, e o jogador confirma.

#### Fosso
- Construção feita depois de fundar a vila, em volta dela.
- Acompanha sozinho a borda da vila quando ela cresce.
- O custo é gente: as pessoas da vila trabalham para fazer o fosso.

#### Pessoas e porteiro (versão simples)
- As pessoas chegam sozinhas e o rei também pode recrutar.
- O jogo terá uma parte dentro da base (muito focada em história) e uma parte fora da base.
- Agora: o primeiro porteiro é o próprio rei, que recebe as pessoas na porta da vila (no começo não tem mais ninguém).
- Para depois: um villager pode virar porteiro, junto com a parte dos villagers.
- Quem chega conta de onde vem, o que faz e pede para entrar. O rei aceita ou recusa (referência: Papers, Please).
- A pessoa pode ser do mal ou espiã de outra vila.
- O rei tem status de RPG (estilo D&D), como lábia e percepção, que ajudam a perceber mentiras e detalhes (ex.: um brasão escondido).

### Parte 2: para depois (partes complexas)

#### Personagens com começos diferentes
- Ideia de escolher o personagem: o rei funda a vila do zero; outro personagem (ex.: cavaleiro) já começa numa vila meio construída por outra pessoa.
- Ideia de rolar um dado para definir o começo (em debate).

#### Goblins e acampamentos
- Inspiração no Civilization: acampamentos inimigos que atacam, mais fracos no começo.
- Cabana destruída some e não reaparece, a não ser que algum goblin fuja e funde outra.

#### Traidores e política
- O traidor pode agir na hora, de um dia para o outro, ou ficar escondido e agir politicamente.
- Vai ter uma parte política dentro da vila: o rei pode ser derrubado, perder o trono, ser traído ou executado.
- Finais possíveis por dentro da vila, além de morrer em batalha fora.

### Começo do jogo: história, floresta e dia e noite (debate de 20/12/2026)

#### História de introdução
- Existem outros reinos além do nosso. O personagem vem de outro reino, de família pobre.
- O pai e a mãe dele foram condenados. A punição era deles, mas ele foi levado junto: largado numa floresta perigosa, sem arma e sem nada.
- Todo mundo sabe que quem é largado lá quase sempre morre, porque a floresta é cheia de bichos.
- A introdução são 4 ou 5 telas paradas em pixel art, uma frase em cada, uns 30 segundos, com botão de pular. Termina em tela preta, ele abre os olhos e o jogo começa.

#### Acordar na floresta
- Ele acorda num lugar aleatório do mapa.
- O mundo vai ter vários biomas, cada um com algo próprio para coletar. Por enquanto fica só o bioma padrão.
- Agora ele só consegue: andar, bater com a mão e fundar a vila.
- Para depois: itens espalhados pelo mapa, coletar comida e outros recursos.
- O jogador pode ficar só explorando e não fundar a vila. O jogo vai mostrar que a força vem de estar em grupo, não sozinho. Evoluir sozinho fica para depois.

#### Virar rei
- Ninguém coroa ele: ele vira rei ao fundar a vila. Antes disso a tela mostra "sobrevivente"; quando ele funda, passa a mostrar "rei".
- Decidido: a vila nasce só com a fogueira. Depois ela vira o castelo nível 1, no mesmo lugar.
- Decidido: o Novo jogo começa com 50 de comida e o resto zerado.
- Decidido: o herói bate em árvore e pedra para juntar madeira e pedra. Com 3 batidas ela cai (provisório).
- Para depois: o jogador poder escolher virar rei ou não (mexe no porteiro, no castelo e no exército, e fica junto com a parte política).

#### Bichos e goblins no começo
- Nos primeiros dias nenhum bicho ataca primeiro: só revida se o jogador bater nele. Se ele sair no soco com um bicho gigante (ex.: um dinossauro) e morrer, a culpa é dele.
- A princípio os goblins também não atacam. Vai ter outros monstros.

#### Dia e noite
- Ciclo de dia e noite entra agora. Estações (frio, calor, inverno) ficam para depois.
- Pegada de Don't Starve: a noite escurece e dá medo.
- Decidido: um dia tem 10 minutos: 7 de dia e 3 de noite, com 30 s de entardecer e 30 s de amanhecer (provisório). O relógio só anda com o jogo aberto e fora de menu.
- Decidido: à noite só a fogueira, o castelo e a tocha iluminam a vila. O herói tem luz própria.
- Decidido: a tela mostra o selo "Dia N", com sol ou lua.
- Decidido: as noites 1 e 2 são tranquilas. Da 3ª em diante, uma rolagem por noite: 30%, mais 10% por noite, até 70% (provisório). Se vier, são 3 goblins atrás do herói (provisório). Eles somem ao amanhecer e não atacam construções.
- Para depois: a sorte (que diminui a chance da noite), as estações e o sono. Também a ficha do personagem com status que ele upa e dados mais completos.

### Criação de personagem: status (debate de 20/12/2026)

#### Ordem no começo do jogo
- Primeiro a tela de status, depois o vídeo da história, e o nome é escolhido quando ele abre os olhos.

#### Status
- 6 status: Força, Vigor, Agilidade, Inteligência, Percepção e Lábia.
- Todo status começa em 1 e vai até 6. O jogador distribui 12 pontos (as 12 brasas da tela), com no máximo 5 em cada status (1 de base + até 5 brasas).
- Pontos por escolha, sem dado (o dado fica para os começos diferentes).

| Status | O que faz |
|---|---|
| Força | Dano da espada |
| Vigor | Vida máxima |
| Agilidade | Velocidade de andar e recarga do golpe |
| Inteligência | Força da magia e quantidade de mana (para quem quer ser mago) |
| Percepção | No porteiro, notar detalhes e mentiras (ex.: brasão escondido); na floresta, ver bicho de longe à noite |
| Lábia | No porteiro, arrancar a verdade de quem chega e convencer gente a entrar na vila |

#### Dá para fazer agora
- A tela de status antes da história, com os 6 status e os 12 pontos.
- Força, Vigor e Agilidade já fazem efeito, porque o herói já tem dano, vida e velocidade. Números provisórios, por brasa acima de 1 (com tudo em 1, o herói fica como hoje):
  - Força: +6% de dano da espada (até +30%).
  - Vigor: +6 de vida máxima (de 100 a 130).
  - Agilidade: +4% de velocidade de andar e −4% de recarga do golpe (até 20%).
- Inteligência, Percepção e Lábia aparecem na tela, mas só fazem efeito quando existirem a magia do herói e o porteiro.

#### Para depois
- Magia do herói (botão de magia, mana, recarga).
- Subir status com o tempo.

## Decisões em aberto e próximos passos

**Decisões tomadas (16/12/2026):**

- Engine: Godot 4.7
- Tema: fantasia medieval mágica (goblins, esqueletos e outras criaturas)
- Tela: celular deitado (paisagem), foco no celular
- Estilo: construção de base e ataque, na pegada do Social Wars
- Combate: contra acampamentos do próprio jogo; atacar outros jogadores fica para depois
- Batalha: o jogador solta as tropas, que lutam sozinhas, e controla o herói (17/12/2026)
- Tempo real: obras e treinos levam tempo, curto no protótipo
- A base também é atacada por monstros de tempos em tempos
- Herói próprio controlado com joystick virtual flutuante, na base e na batalha; a câmera segue o herói (17/12/2026)
- Subir na torre de comando = modo construção (câmera afastada e livre); construir só lá, coletar nas duas visões (17/12/2026)
- Torre de comando no centro da base, onde a tela abre, com o visual da torre de arqueiros (17/12/2026)
- Herói corpo a corpo no começo; classes à distância e magia depois, escolhidas pelo jogador (17/12/2026)
- A batalha acaba se o herói cair ou quando um lado é destruído: acampamento (vitória) ou tropas do jogador (derrota) (17/12/2026)
- Por enquanto o herói volta com a vida cheia depois de cada batalha; curandeiro e poção ficam para depois (17/12/2026)
- Aldeões moram na base e não vão para a batalha (17/12/2026)
- A rua (fora da base) é a área de luta, separada da base por um fosso de água; sai pela ponte, com troca de cena; o combate é testado antes do construir (17/12/2026)
- Na rua: bolinha de ataque com gesto (horizontal = arco em vários; vertical = golpe forte em um; toque = estocada), na direção em que o herói está virado; 3 a 5 goblins que renascem e soltam ouro; morrer na rua = volta à base com vida cheia e perde o saque daquela saída (17/12/2026)
- Bioma da rua: terra seca perto da ponte, transição e corrupção roxa longe; arte gerada em código a partir dos tiles atuais (tools/corrupcao.py) (17/12/2026)
- Tropas no estilo mini chibi (24x24), desenhadas em código, original e inspirado na Minifantasy (17/12/2026)
- Construções desenhadas em código, no mesmo estilo da torre de arqueiros (16/12/2026)
- Botões de ação do HUD só com ícone, sem fundo (17/12/2026)
- Zoom da câmera só em números inteiros, para a pixel art não tremer (17/12/2026)

**Ordem de trabalho:**

1. ~~Arte do chão, natureza, construções principais e tropas~~ — pronta.
2. ~~Etapa 1: câmera, mapa da base, toque na casa certa, recursos e HUD~~ — pronta, com testes automáticos.
3. APK de teste no celular e roteiro de teste manual (`game/testes/roteiro_celular.md`) — em andamento.
4. Etapa 2A: herói com joystick e câmera seguindo, torre de comando, terreno de 64x64 com a base no meio, estado da partida e salvamento — pronta, com 239 testes automáticos; falta o teste no celular. Etapa 2B: construir na torre (loja, posicionar, obra com tempo, produção e coleta, limpar terreno).
5. Agora: rua e combate (fosso e ponte com troca de cena, bolinha de ataque com gesto, goblins, ouro). A Etapa 2B (construir) vem depois.
6. Etapa 3: tropas (quartel, comportamento, caminho).
7. Etapa 4: batalha (mapa do reino, soltar tropas, herói na luta, totem, saque). Aqui o jogo já é jogável.
8. Etapa 5: ataques à base, níveis do castelo, salvar, menus, sons e APK final.
9. Arte que falta: fazenda, pedreira, mina e acampamento goblin, em paralelo.
