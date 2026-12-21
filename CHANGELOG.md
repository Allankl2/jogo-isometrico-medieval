# Histórico de versões

Cada APK de teste leva a versão daqui. Ao gerar um APK novo para testar no celular, suba a versão, anote o que mudou e aumente o `version/code` da predefinição Android em `export_presets.cfg`. A versão em si fica só em `config/version` no `project.godot`: o `version/name` da predefinição está vazio de propósito, para o APK usar a do projeto.

Versão no formato `MAIOR.MENOR.CORREÇÃO`: MENOR sobe a cada etapa do GDD; CORREÇÃO sobe em ajustes e correções dentro da etapa.

## [Sem versão ainda]

- Botões da base com área de toque de 80 px: Construir, Tropas e Atacar (ícone em 2x), Subir e Descer, Fechar da loja e do painel do quartel, X da fila, Melhorar, Construir/Cancelar da prévia e o botão do balão; testado em 1280x720 e 1600x720 (nada cortado, nada por cima). Voltar do Android na tela de status faz o mesmo que o botão Voltar (volta ao início, sem fechar o jogo). Teste novo pelo caminho de verdade Novo jogo > Apagar > Voltar: o save fica igual e não aparece save.anterior.json (814 testes).
- Arte dos 4 estágios das construções (castelo, quartel, serraria, fazenda, pedreira, mina e muralha) juntada e registrada no assets/LISTA.md, ainda sem usar no jogo.
- Área de toque mínima de 80 px de altura em todo botão da tela inicial e da tela de status (inclusive + e −, 64x80); a tela de status continua cabendo em 720 de altura; o teste confere 80 px, nada cortado e nenhum botão por cima de outro, em 1280x720 e 1600x720 (754 testes).
- Ajustes da tela inicial e da tela de status (pedido do Allan): botão Voltar no mesmo canto em toda tela e painel; o Apagar do Novo jogo só apaga o save no Seguir da tela de status (Voltar deixa o save antigo intacto); Seguir trava depois do primeiro toque; Voltar do Android que fecha o jogo grava antes; margem interna nos botões e nada cortado em 1280x720 e 1600x720 (testado); "Tela cheia" virou um botão liga/desliga; com painel aberto o menu não responde (744 testes).
- Tela inicial (fogueira, Hollowstone): Continuar (só com save; save antigo passa uma vez pela tela de status), Novo jogo (pergunta antes de apagar e guarda save.anterior.json), Opções (volumes e tela cheia no PC, em opcoes.cfg), Sair (só no PC), Voltar do Android fecha o painel ou o jogo, versão no canto; música pronta em silêncio; nome exibido Hollowstone (a pasta do save não muda). Save recusado não é mais gravado por cima até o Novo jogo, e a cópia leva data e hora no nome. A vida enche ao terminar a criação (713 testes).
- P3 (tela de status "Status A"): 12 brasas, 6 status de 1 a 6 com − e +, painel com o que cada status faz, Recomeçar e Seguir só com as 12 brasas usadas; cabe em 1280x720 e 1600x720; ainda fora do caminho do jogo (entra no P4) (681 testes).
- P2 (status no jogo, sem tela ainda): 6 status de 1 a 6 e 12 pontos; Força +6% de dano por ponto (até +30%), Vigor +6 de vida (100 a 130), Agilidade +4% de velocidade e −4% de recarga (até 20%); com tudo em 1 o herói fica igual; ao carregar, a vida vai até o máximo com o Vigor; save versão 6 (657 testes).
- P1 (herói novo): o herói passa a usar a arte do garoto da abertura (as mesmas 32 animações, mesmo pé e mesma área de acerto: a luta não muda) e o HUD mostra o retrato novo 48x48; os avisos de ataque e de "mova o quartel" desceram, porque a barra de cima ficou mais alta (634 testes).
- P0 (criação de personagem): juntados na main o GDD com o começo do jogo e a criação de personagem (6 status, 12 pontos) e a arte do herói novo (garoto da abertura: 32 tiras e retrato 48x48), registrada no assets/LISTA.md; o herói novo ainda não aparece no jogo (P1).
- Testes: erro de script dentro de um teste agora conta como FALHOU e o total mostra quantos testes rodaram (nenhuma falha escondida apareceu). Quartel: a trava do X liga sempre que um item sai da fila (também quando um treino termina com o painel aberto); treino já terminado não pode mais ser cancelado (626 testes).
- Pátio 3x3 do quartel: a casa que sobra passa para a direita (decisão do Allan); quartel de save antigo cujo pátio deixa de caber mostra o aviso "mova o quartel", sem sumir nada (622 testes).
- Correção: quando a melhoria do castelo termina sozinha pelo relógio, o aviso "mova o quartel" agora se atualiza junto com a área; testes do QA: hora voltada não encolhe a área, quartel sem espaço para o pátio não cobra (619 testes).
- Quartel continua treinando durante a melhoria (decisão do Allan), com as tropas e os limites do nível atual; melhorar não precisa mais da fila vazia; custo de melhorar o quartel fica 60 madeira + 40 pedra, 20 s; testes do QA: dois toques em Melhorar, quartel sem passar o castelo, fechar no meio da melhoria com fila, mover o quartel com fila (613 testes).
- Lote T1 (treinar no quartel): painel do quartel (tocar no quartel ou botão Tropas) com cartões das tropas, fila de treino pela hora do sistema (anda com o jogo fechado; hora voltando não quebra), cancelar devolve tudo uma vez só, exército (a fila conta no limite); quartel nível 1/2/3 libera soldado/arqueiro/mago com fila 3/4/5 e exército 4/7/10; melhorar o quartel (não passa o castelo; precisa de pátio 4x4 no nível 3); save versão 5 (602 testes).
- Área e pátio (antes das tropas): a área de construir cresce com o castelo (nível 1 = 14x14, 2 = 18x18, 3 e 4 = 24x24), com a parte travada escura na torre; castelo ganha o nível 4; construção fora da área (save antigo) continua; árvore ou pedra da semente não fica em cima de construção; o quartel tem um pátio 3x3 na frente da porta (4x4 no nível 3), conferido ao posicionar e mover, e o jogo avisa para mover um quartel antigo sem espaço (554 testes).
- Limpar terreno rende 15 (madeira por árvore, pedra por pedra), decidido pelo Allan; deixa de ser provisório.
- Ajustes do QA no C4: toque cortado pelo sistema (ex.: barra de notificações) ou o app perder o foco no meio do arrasto de mover agora cancela (a construção volta, nada grava); nível do castelo no topo do HUD, só na base (526 testes).
- Lote C4 (limpar terreno e melhorar o castelo): na torre, tocar numa árvore ou pedra mostra o balão "Limpar" (de graça, +10 madeira ou +10 pedra, provisório); o que foi limpo fica salvo e não volta ao abrir (issue #8); tocar no castelo mostra o nível e "Melhorar" (200 ouro, 30 s): o castelo fica em obra e o nível novo libera pedreira, mina e torre de arqueiros; save versão 4 (521 testes).
- Correção (PC): na torre, um clique da rodinha do mouse aproximava um pouco e a câmera voltava sozinha (o encaixe arredondava para o zoom de antes); agora cada clique vai para o próximo zoom inteiro (1x ↔ 2x), em volta do ponteiro.
- Correção: coletar não joga mais fora a parte da produção já feita (até 9 s por coleta); o resto continua contando.
- Testes do QA: mover obra em andamento, produção guardada, soltar em parte do lugar antigo, mover e fechar, descer no meio do arrasto; produção com o jogo fechado e com a hora do PC voltada (494 testes).
- Lote C3 (mover construção): na torre, segurar 0,4 s em cima de uma construção levanta ela; arrastar mostra verde/vermelho (pode cair por cima da própria área antiga) e o mapa não se mexe; soltar no verde muda de lugar e grava, no vermelho volta; castelo agora também não se move (`movivel = false`); descer da torre com ela levantada faz voltar (473 testes).
- Lote C2 (produção e coleta): construção cheia mostra o ícone do recurso em cima; tocar nela coleta o que tiver guardado, no chão e na torre, com "+N recurso" subindo, e grava na hora; o save também grava quando o app perde o foco; prévia de construir com o meio da área embaixo do dedo; barra da obra com texto maior (fonte do jogo) e por cima de tudo; descer da torre cancela só a prévia, a obra paga continua (457 testes).
- Correção: botão de ataque da rua afastado do canto da tela (100 px da direita e 80 px de baixo), por causa do canto curvo do celular.
- Lote C1 (construir): botão Construir abre a loja (cartões com arte, nome e custo; travado pelo nível do castelo, pelo limite por base ou por falta de recurso); prévia com losangos verdes/vermelhos e botões Construir/Cancelar; a área inteira precisa caber (dentro da base, livre, fora do caminho e do lugar do herói); obra com barra de tempo pela hora do sistema; fichas da pedreira e da mina de ouro e arte da fazenda, pedreira e mina (pé em x 64, y 104); quartel limitado a 1 por base (provisório) (435 testes).
- Bug #9: torre de comando 1 casa mais longe do castelo (35, 32), para o desenho não encostar; praça de pedra maior desse lado; save versão 3 muda a torre de lugar nas partidas antigas.

## 0.3.1 — 19/12/2026 — Golpe pelo sentido do arrasto

- Golpe pelo sentido do arrasto: o golpe sai para o lado em que o dedo foi (direita, esquerda, cima, baixo), com 2 golpes novos (horizontal invertido e vertical subindo, mesmos números) e a arte deles (16 PNG recebidos prontos).
- Testes: dois que falhavam às vezes (toque rápido e goblin sumindo) corrigidos (381 testes).
- Documentos alinhados com o código; o script das tropas não grava mais por cima do goblin novo.
- APK de teste 0.3.1 (código 3).

## 0.3.0 — 18/12/2026 — Rua e combate

- Arte: golpes do herói (horizontal e vertical), rastros dos golpes e tiles/natureza da rua.
- Lote R1 (rua e combate): o terreno de fora sai; a base 24x24 ganha divisa e um fosso de água de 2 casas em volta, com uma ponte de madeira (desenhada em código) perto da torre; atravessar a ponte leva para a rua (cena nova, 48x48, só chão por enquanto) e volta; autoload `Telas` troca de cena com "Carregando…" e grava antes; partida salva na rua abre na rua; `Jogo` guarda cena atual, saque e vida e posição do herói em cada cena; save versão 2 (converte o da versão 1); fosso e rocha não aceitam construção; joystick com contorno escuro; testes com vigia de 180 s (262 testes).
- Lote R2 (rua e combate): rua 48x48 com nível de corrupção por casa (distância da ponte + ruído suave: terra seca → transição → roxo), tiles, caminho, lagoas, 70 árvores e 25 pedras com a arte de cada nível; HUD da rua com selo do saque e vida do herói; seta "Ponte para a base" na borda quando a ponte sai da tela (282 testes).
- Lote R3 (rua e combate): bolinha de ataque (toque = estocada, arrastar de lado = horizontal, para cima/baixo = vertical); 3 golpes com dano no quadro da animação, área, máximo de alvos e recarga; a luz da espada (rastro) protege: quem entra nela leva o golpe e é empurrado; número de dano, pausa de impacto e tremida no vertical; vida do herói com piscar vermelho e 0,5 s sem levar dano; teste do joystick que falhava às vezes corrigido (323 testes).
- Lote R4 (rua e combate): goblins com estados (parado/vagando, perseguir a 5 casas, atacar a 1 casa com dano no quadro 2, voltar a 9 casas, morrer), no máximo 2 atacando juntos, piscar branco e empurrão com colisão; ficha do goblin com vida 30 e velocidade 36; bando de 3 a 5 na corrupção, renascendo em 120 s, máximo 5; moedas (5 de ouro cada) para o saque com "+N ouro", somem em 60 s; desmaio do herói (tela escura, perde o saque, volta para a base com vida cheia); colisão do herói e do goblin no mesmo lugar (`mapa_iso.cabe/deslizar`); teste que não compila agora aparece como FALHOU (377 testes).
- Ponte com 2 casas de largura (2x2) na base e na rua; na rua o começo do caminho também tem 2 casas.
- Arte: goblin novo (17 PNG de `assets/tropas_mini/goblin`, mesmos tamanhos).
- APK de teste 0.3.0 (código 2).

## 0.2.0 — 17/12/2026 — Etapa 2A: herói, torre e salvamento (sem APK publicado)

- Pastas reorganizadas por funcionalidade (`base/`, `tropas/`, `ui/`, `testes/cenas/`).
- Documentação: README, CLAUDE.md, arquitetura, este histórico; `assets/LISTA.md` como fonte única da arte.
- Lote 1 (fundação da Etapa 2): fichas de dados `DadosConstrucao` e `DadosTropa`; fichas de 5 construções e 6 tropas com os números do GDD e campos provisórios marcados; teste de que as fichas são só leitura (81 testes).
- Arte do herói (corpo a corpo, 4 direções) e GDD com herói, torre de comando e área de fora.
- Lote A (Etapa 2A): terreno 64x64 com a base 24x24 no meio, divisa de terra, caminhos em cruz, árvores e pedras fora da base, torre de comando 1 casa afastada do castelo, na casa (34, 32) (ficha `torre_comando`); fichas ganham `construivel`, `movivel` e `maximo_por_base` (95 testes).
- Lote B (Etapa 2A): estado da partida no `Jogo` (construções, herói, modo da câmera, contador de batalhas) em dados simples; jogo novo com castelo e torre; tempo real pela hora do sistema (obra, produção, coleta) com correção do relógio voltando; `recursos_mudaram` só com mudança; um único Timer de 1 s; mapa monta as construções a partir do estado (119 testes).
- Lote C (Etapa 2A): salvamento em `user://save.json` (autoload `Save`) com versão, gravação segura (.tmp + renomear), gravação agrupada (10 s, pausa, fechar, Voltar do Android, `salvar_agora`), validação com volta para jogo novo se o arquivo estiver ruim (135 testes).
- Lote D1 (Etapa 2A): herói andando em 8 direções (joystick flutuante na metade esquerda e WASD/setas), 2.5 casas/s medidas no chão, colisão por casa com escorregar (objetos, água, rocha, borda do mundo), animação nas 4 diagonais; câmera própria do herói (2x, suave); modos de câmera "chão" e "torre" trocados por sinal; toque rápido no joystick vira toque no mundo; posição do herói no `Jogo` sem gravar na hora (207 testes).
- Lote D2 (Etapa 2A): botão "Subir na torre" a até 1,5 casa da torre; modo torre esconde o herói e desliga o joystick, câmera da torre começa no centro da base em 1x (pinça de 1x a 2x); botões Descer e Construir ("Em breve"); troca de modo grava na hora; HUD novo (retrato e vida do herói, selo "Torre de comando", aviso de ataque embaixo dos recursos); contador de desempenho (F3 ou 3 dedos, só na versão de teste); roteiro do celular da Etapa 2A (239 testes).
- Câmera do herói mais perto: zoom 3x (era 2x).

## 0.1.0 — 17/12/2026 — Etapa 1: base navegável

- Mapa isométrico 24x24 com castelo, 15 árvores, 6 pedras e grade de ocupação.
- Câmera: arrastar, pinça, rodinha, teclado, limites e zoom inteiro (2x, 3x, 4x).
- Toque seleciona a casa certa, inclusive tocando na copa da árvore.
- Recursos (autoload `Jogo`) e HUD com botões só de ícone, respeitando o recorte da câmera do celular.
- Testes automáticos (60).
- Primeiro APK de teste para Android.
