# Roteiro de teste no celular — Etapa 2A (herói, torre e salvamento)

Marque com [x] o que funcionou. Se algo falhar, anote o modelo do celular e o que aconteceu.

Celular: ____________________   Android: ______   Data: ___/___/______   Versão: ______

## Tela inicial
- [ ] **Abre na tela inicial**: fogueira, título Hollowstone, versão no canto; o nome do app no celular é Hollowstone.
- [ ] **Continuar** (com partida salva) leva para onde a partida estava; um save antigo passa uma vez pela tela de status.
- [ ] **Novo jogo** com partida salva pergunta antes de apagar; Cancelar não mexe em nada; Apagar começa do zero pela tela de status.
- [ ] **Tela de status**: as 12 brasas, + e −, Seguir só com tudo usado; depois vai para a base com a vida cheia.
- [ ] **Opções**: os volumes ficam guardados (ainda sem som); no celular não aparece Tela cheia.
- [ ] **Voltar** do Android: com um painel aberto, fecha o painel; sem painel, fecha o jogo. Não há Sair no celular.

## Herói e joystick (modo chão)
- [ ] **Jogo abre com o herói** ao lado da torre de comando, no meio da tela.
- [ ] **Joystick aparece onde o dedo encosta** na metade esquerda e some ao soltar.
- [ ] **Andar nas 8 direções**: o herói anda para onde o dedo aponta, com a animação certa (de frente, de costas, para os lados).
- [ ] **Mesma velocidade no chão**: andar para a direita ou para cima parece igualmente rápido no mapa (não "voa" numa direção).
- [ ] **Dedo pouco afastado do centro = parado** (zona morta); dedo na borda = velocidade máxima.
- [ ] **Bate nas coisas**: não atravessa castelo, torre, árvores, pedras, lagoa nem as rochas da borda do mundo; encostado numa parede e empurrando na diagonal, escorrega pela parede.
- [ ] **Câmera segue o herói** suave, sem tremer, e para nas bordas do mundo.
- [ ] **Toque rápido na esquerda** (sem arrastar) seleciona a casa tocada, como na direita.
- [ ] **Segundo dedo** na direita enquanto anda: toque seleciona a casa, sem parar o herói.
- [ ] **Arrastar na direita** no modo chão não mexe a câmera.

## Torre de comando
- [ ] **"Subir na torre" aparece** só com o herói perto da torre (uma casa e meia) e some ao se afastar.
- [ ] **Subir**: o herói some, o joystick não aparece mais, a câmera vai para o centro da base afastada (1x) e aparece o selo "Torre de comando".
- [ ] **Pinça suave na torre**: aproximar e afastar com dois dedos; ao soltar, o zoom desliza para perto (2x) ou longe (1x), sem tranco.
- [ ] **Arrastar com 1 dedo na torre**: o mapa segue o dedo; nas bordas para e não treme.
- [ ] **Construir** abre a loja: serraria, fazenda e quartel liberados; pedreira, mina e torre de arqueiros com "Castelo nível 2".
- [ ] **Prévia**: escolher na loja mostra a construção meio transparente com o meio embaixo do dedo; verde onde pode, vermelho onde não pode (caminho, árvore, borda da base).
- [ ] **Construir** cobra uma vez só (tocar duas vezes rápido) e aparece a obra com a barra de tempo legível, por cima de tudo.
- [ ] **Descer com a prévia aberta**: a prévia some e nada é cobrado; uma obra já paga continua lá.
- [ ] **Mover**: segurar o dedo parado em cima de uma construção levanta ela; arrastar mostra verde/vermelho e o mapa não se mexe; soltar no verde muda de lugar, no vermelho volta. Castelo e torre de comando não levantam. Um toque rápido continua coletando.
- [ ] **Área da base** (torre): com o castelo nível 1 só dá para construir no quadrado do meio (14x14, contorno dourado); o resto fica escuro. Melhorar o castelo abre o anel seguinte.
- [ ] **Pátio do quartel**: a prévia do quartel mostra o pátio na frente da porta; árvore no pátio deixa vermelho.
- [ ] **Mover e puxar a barra de notificações** no meio do arrasto: a construção volta para onde estava.
- [ ] **Nível do castelo** aparece no topo, na base (não na rua), e muda quando a melhoria termina.
- [ ] **Limpar terreno** (torre): tocar numa árvore ou pedra mostra "Limpar (+15 madeira/pedra)"; limpar some com ela, soma o recurso e a casa fica livre. Fechar e abrir: ela não volta.
- [ ] **Melhorar castelo** (torre): tocar no castelo mostra o nível e "Melhorar (200 ouro, 30 s)"; o castelo fica em obra com a barra; ao terminar, a loja libera pedreira, mina e torre de arqueiros.
- [ ] **Quartel**: tocar no quartel (ou no botão Tropas) abre o painel; treinar um soldado cobra a comida e a barra aparece em cima do quartel; fechar o jogo e voltar depois: o soldado está pronto. Tocar duas vezes rápido no X cancela um só e devolve a comida.
- [ ] **Coletar**: depois de pronta, a construção enche com o tempo (ícone do recurso em cima quando cheia); tocar nela coleta, mostra "+N recurso" e soma no topo, no chão e na torre.
- [ ] **Descer**: volta o herói no mesmo lugar, com a câmera dele e o joystick.
- [ ] **Subir de novo**: a câmera da torre volta ao centro, afastada, mesmo que antes estivesse em outro lugar.

## Toque
- [ ] **Tocar na copa da árvore** seleciona a casa da árvore e mostra o balão "Árvore"; na pedra, "Pedra".
- [ ] **Tocar no chão vazio**: o losango aparece exatamente na casa tocada (no chão e na torre, perto e longe).
- [ ] **Arrastar e pinça não selecionam** nada.

## HUD
- [ ] **Tocar nos botões e na barra de cima não seleciona o chão** nem liga o joystick (Subir, Descer, Construir, Tropas, Atacar).
- [ ] **Botões fáceis de acertar** com o dedo; "Subir na torre" e "Descer" legíveis.
- [ ] **Retrato e barra de vida verde** no chão; selo "Torre de comando" na torre.
- [ ] **Recorte da câmera**: com o entalhe de qualquer lado, nada do HUD fica escondido.
- [ ] **Números legíveis**: ouro 500, madeira 200, pedra 100, comida 50.

## Salvamento
- [ ] **Fechar e abrir**: andar com o herói, esperar uns 15 s, fechar o app pela lista de apps e abrir de novo: herói na mesma casa.
- [ ] **Fechar logo depois de andar**: andar, apertar o botão Voltar do Android (fecha o jogo) e abrir: herói onde parou.
- [ ] **Fechar na torre**: subir na torre, fechar e abrir: abre na torre.
- [ ] **Minimizar e voltar**: o jogo continua no mesmo lugar, sem tela preta.

## Reorganizar e guardadas (lote C1)
- [ ] **Save que já existe** abre com as construções no mesmo lugar (nada some, nada muda de nível, a fila do quartel continua).
- [ ] Se alguma construção ficou **guardada**, o cartão dela na loja aparece aceso com "Guardada, grátis"; pôr de volta não cobra nada e a produção que ela juntou dá para coletar.
- [ ] A loja com guardadas cabe na tela do Redmi.

## Construções novas (lote C2)
- [ ] **Save que já existe** (do C1) abre: castelo 4x4 no meio, nada em cima de nada, nenhuma construção sumiu (contar), o herói anda até a torre e os soldados estão no pátio.
- [ ] **Aviso de reorganizada**: ao abrir o save antigo aparece uma vez "Sua base foi reorganizada para as construções novas", sem cobrir a barra, e some sozinho; ao abrir de novo não aparece.
- [ ] **Pátio do quartel** no save antigo: sem árvore nem pedra dentro e sem o aviso de mover.
- [ ] **Desenho**: todas no estágio do castelo e o quartel no dele; melhorar o castelo e esperar a obra: todas trocam juntas, e a barra e o ícone ficam em cima do desenho novo.
- [ ] **Fechar durante a obra do castelo** e abrir depois que ela terminou: já abre com o desenho novo.
- [ ] **Pé**: andar com o herói na frente e atrás de cada construção: ele some atrás e aparece na frente no lugar certo.
- [ ] **Torre**: a área do castelo nível 2 aparece inteira na tela ao subir.
- [ ] **Mover** uma construção na torre: segurar e soltar parado não muda a casa; a prévia de construir fica no mesmo ponto da construção pronta.
- [ ] **Nível 1**: cabem o quartel com o pátio e mais 10 construções 3x3?
- [ ] **Sensação**: as construções novas ficam boas no Redmi? Anotar: ______

## Ver o que fica atrás (lote C3)
- [ ] **Tropas atrás de uma construção alta** (fazenda, castelo, torre): a construção fica meio transparente e dá para ver as tropas.
- [ ] **Prévia ou construção levantada atrás de uma alta** (modo torre): a da frente fica meio transparente; ao soltar, cancelar ou descer da torre, tudo volta ao normal.
- [ ] **Nada some sem querer** jogando com a base cheia.
- [ ] **Tocar numa árvore** escondida atrás do castelo ainda seleciona a árvore.
- [ ] **Quartel guardado**: o painel mostra o tempo do treino parado.
- [ ] **FPS** com a base cheia e o exército cheio: ______

## Ponte e rua (lote R1)
- [ ] **Fosso em volta da base**: não dá para sair andando pela água, só pela ponte (perto da torre, embaixo à direita).
- [ ] **Atravessar a ponte**: aparece "Carregando…" rapidinho e o herói surge na rua logo depois da ponte, de costas para ela.
- [ ] **Voltar pela ponte**: herói na base, na frente da ponte, virado para dentro.
- [ ] **Na rua não aparecem** Subir, Tropas e Atacar.
- [ ] **Fechar na rua** (Voltar do Android) e abrir: abre na rua.
- [ ] **Andar na ponte 2x2** sem cair na água pelos lados e sem enroscar na entrada.
- [ ] **Joystick** com contorno escuro na bolinha, visível no chão claro.
- [ ] **Rua muda de cor** indo para longe da ponte: terra seca, transição e roxo, com a borda irregular.
- [ ] **Selo "Saque: 0"** no topo, na rua.
- [ ] **Seta "Ponte para a base"** aparece na borda quando a ponte sai da tela, apontando certo, e some quando ela volta.

## Combate (lote R3)
- [ ] **Sem bolinha** (lote A1): não há mais botão de ataque na rua; o herói ataca para o ponto tocado.
- [ ] **Toque rápido** em qualquer lugar da metade direita faz a estocada, com o herói virando para o lado mais perto do toque (direita, esquerda, cima ou baixo). Ele não anda até lá.
- [ ] **Segurar o dedo parado** uns 0,4 s: aparece a faísca dourada em cima do herói; soltar faz o golpe forte. Soltar antes faz a estocada. O 0,4 s está bom?
- [ ] **Deslizar o dedo** a partir do lado que quer acertar faz o arco na hora. É natural, ou sai arco sem querer quando se quer o forte?
- [ ] **Tocar no goblin** perto do herói vira para o lado dele, nas 4 direções.
- [ ] **Andar e atacar juntos**: joystick com o polegar esquerdo e golpes com o direito em qualquer lugar, sem um atrapalhar o outro. Sem andar, toque rápido na metade esquerda também dá a estocada; arrastar ali anda.
- [ ] **Botões da tela** nunca viram ataque, nem começando no botão e soltando fora.
- [ ] **Notificação ou trocar de app** segurando o dedo: ao voltar não sai golpe sozinho, e o toque seguinte funciona.
- [ ] **Rastro da espada** aparece em todos os golpes de arrasto, atrás do herói quando ele está de costas.
- [ ] **Golpe forte** treme um pouco a tela; os outros não. O arco recarrega mais devagar que a estocada (0,70 s): ele ainda ganha sempre?
- [ ] **Sensação**: o golpe parece forte? A recarga parece justa? Anotar: ______

## Goblins (lote R4)
- [ ] **Goblins na parte roxa**, 3 a 5, passeando; vêm atrás do herói quando ele chega perto.
- [ ] **No máximo 2 batem ao mesmo tempo**; os outros ficam em volta esperando.
- [ ] **Goblin pisca em branco** e vai um pouco para trás ao levar golpe; morre depois de alguns golpes.
- [ ] **Moedas** caem do goblin morto; passar por cima dá "+N ouro" e aumenta o selo do saque.
- [ ] **Voltar pela ponte** com saque: o ouro do topo aumenta e o saque zera.
- [ ] **Desmaiar** (deixar os goblins baterem): tela escura, "Você desmaiou… o saque se perdeu", volta para a base ao lado da torre com vida cheia.
- [ ] **Dificuldade**: a luta está justa? Muito fácil ou difícil? Anotar: ______
- [ ] **FPS na rua com 5 goblins** (3 dedos): ______

## Desempenho
- [ ] **Encostar 3 dedos** mostra o contador (FPS, ms, nós); 3 dedos de novo esconde.
- [ ] **FPS perto de 60** andando com o herói e na torre: anotar ______ (chão) e ______ (torre, afastada).

## Sistema
- [ ] **Virar o celular 180°**: o jogo gira junto, HUD fora do recorte.
- [ ] **Não vira para retrato**.
- [ ] **Pixel nítido, sem tremer** com a câmera parada e andando.

## Observações
_______________________________________________________________
_______________________________________________________________
