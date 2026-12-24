extends "res://mundo/mapa_iso.gd"
## Base do jogador: 24x24 casas com uma borda de 3 (divisa de terra + fosso de agua de 2
## casas) que ninguem atravessa. O caminho da direita-baixo na tela termina numa ponte
## sobre o fosso: chegar ao fim dela leva para a rua (autoload Telas).
## Coloca castelo, torre de comando, arvores e pedras, e responde ao toque com o destaque.
##
## Vila com origem (lote M5a): a vila pode ficar em qualquer lugar do mundo. As constantes de
## posicao abaixo (CENTRO_BASE, CANTO_CASTELO, CASA_TORRE_COMANDO, INICIO_BASE, a ponte...)
## sao as da VILA PADRAO, com o centro em CENTRO_PADRAO (32, 32): os saves antigos e os
## testes usam elas. O mapa le o centro dele de Jogo.centro_vila ao abrir (centro_vila) e
## todas as posicoes saem dele pelas funcoes (canto_castelo(), casa_torre_comando(),
## canto_area(), casas_da_ponte()...): no_centro(casa_da_vila_padrao) desloca uma casa.
## Com o centro padrao tudo fica exatamente como antes.

const NOME_CENA := "base"
const INICIO_BASE := 20     ## primeira casa (x e y) da base (mantida: saves antigos usam)
const TAMANHO_BASE := 24    ## casas de lado da base
const CENTRO_BASE := INICIO_BASE + TAMANHO_BASE / 2  ## 32: o meio da base
## Centro da vila padrao (a base de sempre). Jogo.centro_vila comeca nele.
const CENTRO_PADRAO := Vector2i(CENTRO_BASE, CENTRO_BASE)
## Canto do castelo 4x4 (lote C2 das construcoes): ocupa 30..33, no meio do caminho em cruz.
const CANTO_CASTELO := Vector2i(CENTRO_BASE - 2, CENTRO_BASE - 2)
## Canto do castelo 2x2 de antes do save v10 (31..32).
const CANTO_CASTELO_ANTIGO := Vector2i(CENTRO_BASE - 1, CENTRO_BASE - 1)
const BORDA := 3            ## casas fora da base: 1 de divisa + 2 de fosso
const LARGURA_FOSSO := 2
const PRIMEIRA_CASA := INICIO_BASE - BORDA                      ## 17
const ULTIMA_CASA := INICIO_BASE + TAMANHO_BASE - 1 + BORDA     ## 46
# ids das fontes no TileSet (base/chao.tres)
const GRAMA := 0
const TERRA := 1
const AGUA := 2
const ROCHA := 3
const PISO := 4

const QTD_ARVORES := 15
const QTD_PEDRAS := 6
const CENA_CONSTRUCAO := preload("res://construcoes/construcao.tscn")
## Casa da torre de comando: 2 casas afastada da face de baixo a direita do castelo
## (com 1 casa o desenho dela ainda encostava no castelo, issue #9), no piso de pedra.
const CASA_TORRE_COMANDO := Vector2i(CENTRO_BASE + 3, CENTRO_BASE)
## Casa antiga da torre (save versao 2 ou mais velho), para o Save mudar de lugar.
const CASA_TORRE_COMANDO_ANTIGA := Vector2i(CENTRO_BASE + 2, CENTRO_BASE)
## Onde o heroi nasce numa partida nova: na diagonal da torre de comando (perto dela, com
## "Subir na torre"). A casa logo abaixo da torre ficava atras da arvore da casa (37, 34).
const CASA_INICIAL_HEROI := CASA_TORRE_COMANDO + Vector2i(-1, 1)
## Praca de piso de pedra em volta do castelo: de CENTRO_BASE - 3 ate CENTRO_BASE + estes
## valores (vai ate a coluna da torre de comando).
const PISO_FIM_X := 3
const PISO_FIM_Y := 2
## Distancia (em casas, do pe do heroi ao centro da torre) em que aparece "Subir na
## torre". Valor provisorio (o GDD nao define).
const DISTANCIA_SUBIR_TORRE := 1.5
## Ponte: na linha do caminho de cima da cruz (a de baixo passa pela torre), saindo
## pela direita-baixo da tela, atravessando as 2 casas do fosso.
const LINHA_PONTE := CENTRO_BASE - 1
## Ponte 2x2: 2 casas de largura (linhas 31 e 32, as mesmas do caminho) por 2 de fosso.
const LARGURA_PONTE := 2
const CASAS_PONTE: Array[Vector2i] = [
	Vector2i(ULTIMA_CASA - 1, LINHA_PONTE), Vector2i(ULTIMA_CASA, LINHA_PONTE),
	Vector2i(ULTIMA_CASA - 1, LINHA_PONTE + 1), Vector2i(ULTIMA_CASA, LINHA_PONTE + 1)]
## Fim da ponte (as 2 casas da ponta): vai para a rua.
const CASAS_SAIDA_PONTE: Array[Vector2i] = [Vector2i(ULTIMA_CASA, LINHA_PONTE), Vector2i(ULTIMA_CASA, LINHA_PONTE + 1)]
const CASA_SAIDA_PONTE := Vector2i(ULTIMA_CASA, LINHA_PONTE)
## Onde o heroi aparece ao voltar da rua: na divisa, na ponta da ponte, virado para dentro.
const CASA_CHEGADA_PONTE := Vector2i(INICIO_BASE + TAMANHO_BASE, LINHA_PONTE)
const DIRECAO_CHEGADA_PONTE := "esquerda"
## Arvores e pedras da base: 2 variacoes de cada (Mapa.variacao_objeto pela SEMENTE_BASE e a casa).
const TEX_ARVORE: Array[Texture2D] = [preload("res://assets/natureza/topdown/arvore/arvore_1.png"), preload("res://assets/natureza/topdown/arvore/arvore_2.png")]
const TEX_PEDRA: Array[Texture2D] = [preload("res://assets/natureza/topdown/pedra/pedra_1.png"), preload("res://assets/natureza/topdown/pedra/pedra_2.png")]
const SEMENTE_BASE := 2026  ## mesma base toda vez
const Posicionador := preload("res://construir/posicionador.gd")
const Movedor := preload("res://construir/movedor.gd")
const Reorganizar := preload("res://base/reorganizar_base.gd")
const BalaoAcao := preload("res://construir/balao_acao.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")
const NATUREZA := ["Árvore", "Pedra"]
const TEXTO_LIMPAR := "Limpar (+%d %s)"
const TEXTO_MELHORAR := "Melhorar (%s, %d s)"
const TEXTO_CASTELO := "Castelo nível %d"
const TAMANHO_TEXTO_GANHO := 12
const COR_TEXTO_GANHO := Color(1, 0.97, 0.88)
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
## Motivos de a area nao servir para construir (o posicionador mostra vermelho).
const MOTIVO_FORA := "fora da base"
const MOTIVO_OCUPADA := "casa ocupada"
const MOTIVO_CAMINHO := "caminho"
const MOTIVO_RESERVADA := "lugar do herói"
const MOTIVO_PATIO := "pátio do quartel"
const MOTIVO_SEM_PATIO := "sem espaço para o pátio"
## Lado (em casas) da area da base por nivel do castelo, centrada no castelo (decisao do
## Allan, 20/12/2026). A area so cresce; o nivel 4 muda so o visual.
const LADO_AREA_POR_NIVEL := {1: 14, 2: 18, 3: 24, 4: 24}
## Patio na frente do quartel (a porta fica na face de y maior): lado por nivel do
## quartel (decisao do Allan). As tropas ficam nele (Etapa 3).
const TIPOS_COM_PATIO := ["quartel"]
const LADO_PATIO_POR_NIVEL := {1: 3, 2: 3, 3: 4}
const TEXTO_AVISO_PATIO := "O quartel precisa de espaço livre na frente para o pátio: mova-o"
const TEXTO_AVISO_REORGANIZADA := "Sua base foi reorganizada para as construções novas"
const Y_AVISO_PATIO := 104.0  ## embaixo da barra de cima e do aviso de ataque
const Y_AVISO_REORGANIZADA := 140.0  ## embaixo do aviso do patio
const ALTURA_AVISO := 26.0
## s que o aviso de base reorganizada fica na tela (provisorio: o GDD nao define)
const TEMPO_AVISO_REORGANIZADA := 6.0
const AreaBase := preload("res://construir/area_base.gd")
const TropasPatio := preload("res://tropas/tropas_patio.gd")
## Melhoria do quartel sem espaco para o patio do nivel novo (4x4 no nivel 3): bloqueada.
const MOTIVO_MOVER_QUARTEL := "Sem espaço para o pátio: mova o quartel"
## o patio do nivel novo so esta bloqueado por arvore ou pedra (da para limpar)
const MOTIVO_LIMPAR_QUARTEL := "Limpe a frente do quartel ou mova-o"
## Muro (lote C4): construcao 1x1 de Jogo.construcoes, desenhada por muralha/muro.gd (a peca
## sai dos muros vizinhos). Pronto na hora, remove devolvendo o custo, e nunca fecha a vila.
const TIPO_MURO := "muro"
const Muro := preload("res://muralha/muro.gd")
## A construcao nova, movida ou guardada que volta (qualquer tipo, nao so o muro) tiraria o
## ultimo caminho ate a entrada (o fim da ponte) do heroi, da torre de comando, de uma tropa ou
## do patio de um quartel, ou o patio dela nasceria sem caminho: nao entra (a previa e o
## movedor pintam de vermelho).
const MOTIVO_FECHA_PASSAGEM := "Assim fecha a passagem"
const TEXTO_REMOVER := "Remover (+%s)"
const VIZINHOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

## Centro desta vila (lote M5a), lido de Jogo.centro_vila no comeco do _ready e fixo depois:
## cada mapa aberto fica com o proprio centro. Padrao: CENTRO_PADRAO.
## Ao mudar, guarda prontas a primeira e a ultima casa do mapa e o inicio da base:
## dentro_do_mapa() e dentro_da_base() rodam em cada casa e nao refazem a conta.
var centro_vila := CENTRO_PADRAO:
	set(c):
		centro_vila = c
		_primeira = no_centro_em(Vector2i.ONE * PRIMEIRA_CASA, c)
		_ultima = no_centro_em(Vector2i.ONE * ULTIMA_CASA, c)
		_inicio = no_centro_em(Vector2i.ONE * INICIO_BASE, c)
var _primeira := Vector2i.ONE * PRIMEIRA_CASA  ## primeira_casa() desta vila
var _ultima := Vector2i.ONE * ULTIMA_CASA      ## ultima_casa() desta vila
var _inicio := Vector2i.ONE * INICIO_BASE      ## inicio_base() desta vila
var castelo: Node2D  ## no do castelo, montado a partir de Jogo.construcoes
@onready var selecao: Sprite2D = $Selecao
@onready var selecao_frente: Sprite2D = $SelecaoFrente  ## contorno por cima do objeto (50%)
@onready var balao: Label = $Balao
@onready var camera: Camera2D = $Camera  ## camera livre do modo "torre"

var posicionador: Node2D  ## construir/posicionador.gd: previa verde/vermelha antes de construir
var reorganizou := false  ## true se, ao abrir, a base mudou construcoes de lugar ou guardou (lote C1)
var movedor: Node2D  ## construir/movedor.gd: segurar e arrastar uma construcao (modo torre)
var balao_acao: PanelContainer  ## construir/balao_acao.gd: Limpar (arvore/pedra) e Melhorar (castelo)
var area_base: Node2D  ## construir/area_base.gd: area travada escura e patios (modo torre)
var aviso_patio: Label  ## "mova o quartel" quando um quartel nao tem espaco para o patio
## "sua base foi reorganizada": uma vez, quando a abertura mudou construcoes de lugar (ou guardou)
var aviso_reorganizada: Label
var _tween_aviso: Tween
var _sem_foco := false  ## o jogo esta fora da janela/pausado: o tempo do aviso nao conta
var limpou_patios := false  ## esta abertura tirou a natureza dos patios (save convertido)
var tropas_patio: Node  ## tropas/tropas_patio.gd: o exercito parado no patio do quartel (T2)

var _tween_balao: Tween
var _perto_torre := false
var muros := {}  ## casa -> no do muro (lote C4): para achar os vizinhos sem varrer o mapa
var _estagio_muros := 0  ## estagio que os muros mostram (troca quando o castelo sobe de nivel)


func _ready() -> void:
	centro_vila = Jogo.centro_vila  # antes de tudo: as posicoes saem dele
	if Telas.abrir_cena_salva(NOME_CENA):
		return  # a partida salva esta em outra cena: o Telas troca
	_rng.seed = SEMENTE_BASE
	_gerar_chao()
	# ordem fixa para as arvores nascerem sempre nos mesmos lugares (semente fixa):
	# construcoes fixas (castelo, torre de comando) -> arvores e pedras -> as demais
	_montar_construcoes(true)
	_espalhar(TEX_ARVORE, -PE_ARVORE, "Árvore", QTD_ARVORES)
	_espalhar(TEX_PEDRA, -PE_PEDRA, "Pedra", QTD_PEDRAS)
	_tirar_removidos()  # antes das demais construcoes: elas podem estar onde havia arvore
	_montar_construcoes(false)
	_montar_ponte(casas_da_ponte(), casas_de_saida_ponte(), "rua")

	selecao.hide()
	selecao_frente.hide()
	balao.hide()
	camera.definir_area(_area_do_mundo())
	camera.position = _meio_do_castelo()
	camera.toque_no_mundo.connect(_ao_tocar)

	_criar_heroi()
	posicionador = Posicionador.new()
	posicionador.name = "Posicionador"
	add_child(posicionador)
	posicionador.configurar(self)
	posicionador.confirmou.connect(construir)
	posicionador.devolveu.connect(por_de_volta)
	hud.construcao_escolhida.connect(posicionador.comecar)
	hud.guardada_escolhida.connect(posicionador.comecar_guardada)
	movedor = Movedor.new()
	movedor.name = "Movedor"
	add_child(movedor)
	movedor.configurar(self)
	area_base = AreaBase.new()
	area_base.name = "AreaBase"
	add_child(area_base)
	move_child(area_base, objetos.get_index())  # por cima do chao, por baixo das construcoes
	area_base.configurar(self)
	aviso_patio = Label.new()
	aviso_patio.name = "AvisoPatio"
	aviso_patio.text = TEXTO_AVISO_PATIO
	aviso_patio.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	aviso_patio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixa_no_topo(aviso_patio, Y_AVISO_PATIO)
	hud.get_node("Raiz").add_child(aviso_patio)
	if Jogo.avisar_reorganizada:
		_mostrar_aviso_reorganizada()
	tropas_patio = TropasPatio.new()
	tropas_patio.name = "TropasPatio"
	add_child(tropas_patio)
	tropas_patio.configurar(self)
	Jogo.estado_mudou.connect(atualizar_aviso_patio)
	Jogo.segundo_passou.connect(conferir_estagio_muros)
	conferir_estagio_muros()
	atualizar_aviso_patio()
	balao_acao = BalaoAcao.new()
	balao_acao.name = "BalaoAcao"
	hud.get_node("Raiz").add_child(balao_acao)
	hud.construcao_escolhida.connect(func(_t): balao_acao.esconder())
	hud.guardada_escolhida.connect(func(_id): balao_acao.esconder())
	hud.painel_quartel.checar_patio = motivo_patio_melhoria_quartel
	hud.painel_quartel.pediu_melhorar.connect(melhorar_quartel)
	hud.configurar_cena(NOME_CENA)
	joystick.toque_rapido.connect(func(pos_tela: Vector2): _ao_tocar(camera.tela_para_mundo(pos_tela)))
	Jogo.modo_camera_mudou.connect(_aplicar_modo)
	_aplicar_modo(Jogo.modo_camera)
	_perto_torre = perto_da_torre()
	hud.mostrar_subir(_perto_torre)

	if reorganizou or limpou_patios:
		Save.salvar_agora()  # uma vez, depois de a base inteira estar montada

	if "--demo" in OS.get_cmdline_user_args():
		_demo()


func _process(delta: float) -> void:
	super._process(delta)
	if heroi == null:
		return
	var perto := perto_da_torre()
	if perto != _perto_torre:
		_perto_torre = perto
		hud.mostrar_subir(perto)


# ---------------------------------------------------------------- funcoes publicas

func nome_cena() -> String:
	return NOME_CENA


# ---------------------------------------------------------------- vila com origem (M5a)

## Casa da vila com o centro "centro" que corresponde a "casa_padrao" da vila padrao
## (centro CENTRO_PADRAO). Sem cena: o Jogo usa para a partida nova e o desmaio.
static func no_centro_em(casa_padrao: Vector2i, centro: Vector2i) -> Vector2i:
	return casa_padrao + centro - CENTRO_PADRAO


## Quanto esta vila esta deslocada da vila padrao (ZERO no centro padrao).
func deslocamento() -> Vector2i:
	return centro_vila - CENTRO_PADRAO


## A casa desta vila que corresponde a "casa_padrao" da vila padrao.
func no_centro(casa_padrao: Vector2i) -> Vector2i:
	return casa_padrao + deslocamento()


## Canto do castelo 4x4 desta vila.
func canto_castelo() -> Vector2i:
	return no_centro(CANTO_CASTELO)


## Casa da torre de comando desta vila.
func casa_torre_comando() -> Vector2i:
	return no_centro(CASA_TORRE_COMANDO)


## Primeira casa (menor x e y) da base 24x24 desta vila.
func inicio_base() -> Vector2i:
	return _inicio


## Primeira e ultima casa do mapa (a base mais a borda de divisa e fosso).
func primeira_casa() -> Vector2i:
	return _primeira


func ultima_casa() -> Vector2i:
	return _ultima


## Casas da ponte, as 2 da ponta (levam para a rua) e a chegada (onde o heroi aparece
## voltando da rua; e a entrada da regra da muralha).
func casas_da_ponte() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for c in CASAS_PONTE:
		lista.append(no_centro(c))
	return lista


func casas_de_saida_ponte() -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for c in CASAS_SAIDA_PONTE:
		lista.append(no_centro(c))
	return lista


func casa_chegada_ponte() -> Vector2i:
	return no_centro(CASA_CHEGADA_PONTE)


# ---------------------------------------------------------------- area e chao

## true se a casa faz parte do mapa: a base mais a borda (divisa e fosso).
func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= _primeira.x and casa.y >= _primeira.y \
		and casa.x <= _ultima.x and casa.y <= _ultima.y


## Lado da area da base agora (pelo nivel do castelo em uso).
func lado_area() -> int:
	return LADO_AREA_POR_NIVEL.get(Jogo.nivel_castelo(), TAMANHO_BASE)


## Primeira casa (menor x e y) da area da base agora, centrada no castelo.
func canto_area() -> Vector2i:
	return centro_vila - Vector2i.ONE * (lado_area() / 2)


## Ultima casa (maior x e y) da area da base agora.
func ultima_da_area() -> Vector2i:
	return canto_area() + Vector2i.ONE * (lado_area() - 1)


## x da primeira e da ultima casa da area (os testes antigos usam o mesmo numero para x e
## y, o que so vale na vila padrao). Para casas use canto_area() e ultima_da_area().
func inicio_area() -> int:
	return canto_area().x


func fim_area() -> int:
	return inicio_area() + lado_area() - 1


## true se a casa esta na area da base liberada pelo nivel do castelo (onde se constroi).
## Construcao que ja existe fora dela (save antigo) continua onde esta.
func dentro_da_area(casa: Vector2i) -> bool:
	var a := canto_area()
	var b := ultima_da_area()
	return casa.x >= a.x and casa.y >= a.y and casa.x <= b.x and casa.y <= b.y


## true se a casa esta na base do jogador (24x24, a maior area; o chao e os objetos sao
## gerados nela). Para construir vale dentro_da_area().
func dentro_da_base(casa: Vector2i) -> bool:
	return casa.x >= _inicio.x and casa.y >= _inicio.y \
		and casa.x < _inicio.x + TAMANHO_BASE and casa.y < _inicio.y + TAMANHO_BASE


## true se a casa e da divisa: o anel de terra logo fora da base.
func na_divisa(casa: Vector2i) -> bool:
	var a := inicio_base() - Vector2i.ONE
	var b := inicio_base() + Vector2i.ONE * TAMANHO_BASE
	return casa.x >= a.x and casa.x <= b.x and casa.y >= a.y and casa.y <= b.y \
		and (casa.x == a.x or casa.x == b.x or casa.y == a.y or casa.y == b.y)


## true se a casa e do fosso: as 2 casas de agua em volta da divisa.
func no_fosso(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and not dentro_da_base(casa) and not na_divisa(casa)


## true se a casa e dos caminhos de terra em cruz que passam pelo meio da base.
func no_caminho(casa: Vector2i) -> bool:
	var c := centro_vila
	return dentro_da_base(casa) and (casa.x == c.x - 1 or casa.x == c.x \
		or casa.y == c.y - 1 or casa.y == c.y)


## true se o heroi esta a ate DISTANCIA_SUBIR_TORRE casas da torre de comando.
func perto_da_torre() -> bool:
	return heroi.pos_mapa.distance_to(Vector2(casa_torre_comando())) <= DISTANCIA_SUBIR_TORRE


func casa_inicial_heroi() -> Vector2i:
	return no_centro(CASA_INICIAL_HEROI)


## Casas que uma construcao de "tamanho" ocupa com o canto (menor x e y) em "canto".
## Pe de uma construcao (lote C2): o meio da borda de BAIXO da area, em pixels do mundo.
## O no da construcao, a previa e o mover ficam nele; o y_sort ordena por ele.
func pe_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return _ponto_da_area(canto, Vector2((tamanho.x - 1) / 2.0, tamanho.y - 0.5))


## Meio da area, em pixels do mundo (a camera da torre olha para o meio do castelo).
func centro_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return _ponto_da_area(canto, Vector2(tamanho - Vector2i.ONE) / 2.0)


## Canto (menor x e y) da area de tamanho "tamanho" cujo pe fica mais perto de "pe" (o
## contrario de pe_da_area: segurar e soltar parado volta a mesma casa).
func canto_pelo_pe(pe: Vector2, tamanho: Vector2i) -> Vector2i:
	return casa_da_posicao(pe - (pe_da_area(Vector2i.ZERO, tamanho) - centro_da_casa(Vector2i.ZERO)))


func _ponto_da_area(canto: Vector2i, casas: Vector2) -> Vector2:
	var o := centro_da_casa(canto)
	var ex := centro_da_casa(canto + Vector2i(1, 0)) - o
	var ey := centro_da_casa(canto + Vector2i(0, 1)) - o
	return o + ex * casas.x + ey * casas.y


func casas_da_area(canto: Vector2i, tamanho: Vector2i) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	for dx in tamanho.x:
		for dy in tamanho.y:
			casas.append(canto + Vector2i(dx, dy))
	return casas


## Por que essa casa nao serve para construir ("" = serve): precisa estar dentro da base,
## livre (sem agua, rocha, arvore, pedra, construcao ou obra), fora do caminho de terra
## e fora do lugar do heroi (onde ele esta e onde ele nasce).
## ignorar: no que esta sendo movido (as casas dele contam como livres).
func motivo_casa_nao_serve(casa: Vector2i, ignorar: Node = null) -> String:
	if not dentro_da_area(casa):
		return MOTIVO_FORA
	var livre := esta_livre(casa)
	if not livre and ignorar != null and ocupacao.get(casa) == ignorar:
		livre = not _chao_bloqueia_objeto(chao.get_cell_source_id(casa))
	if not livre:
		return MOTIVO_OCUPADA
	if no_caminho(casa):
		return MOTIVO_CAMINHO
	if casa == casa_inicial_heroi() or (heroi != null and casa in casas_do_heroi()):
		return MOTIVO_RESERVADA
	if patios(ignorar).has(casa):
		return MOTIVO_PATIO
	return ""


## Por que a construcao "tipo" nao cabe com o canto em "canto" ("" = cabe): a area
## inteira precisa servir, nao so a casa tocada; o quartel precisa tambem do patio na
## frente. ignorar: no que esta sendo movido. nivel: nivel da construcao (tamanho do patio).
func motivo_nao_cabe(tipo: String, canto: Vector2i, ignorar: Node = null, nivel := 1) -> String:
	for casa in casas_da_area(canto, Jogo.ficha(tipo).tamanho):
		var m := motivo_casa_nao_serve(casa, ignorar)
		if m != "":
			return m
	for casa in casas_patio(tipo, canto, nivel):
		if motivo_casa_patio(casa, ignorar) != "":
			return MOTIVO_SEM_PATIO
	if fecharia_passagem(tipo, canto, ignorar, nivel):
		return MOTIVO_FECHA_PASSAGEM
	return ""


# ---------------------------------------------------------------- muro (lote C4)

## Casas de onde se chega andando ate a entrada da base (a casa da divisa na ponta da ponte),
## pelos 4 vizinhos e pela regra de andar do heroi (pode_andar). fechadas: casas da construcao
## que ainda nao existe (casa -> true). ignorar: a que esta sendo movida (as casas dela abrem).
## Casa -> true.
func alcancaveis(fechadas := {}, ignorar: Node = null) -> Dictionary:
	var vistos := {}
	var inicio := casa_chegada_ponte()
	if fechadas.has(inicio) or not _passa(inicio, ignorar):
		return vistos
	vistos[inicio] = true
	var fila: Array[Vector2i] = [inicio]
	var i := 0
	while i < fila.size():
		var atual := fila[i]
		i += 1
		for v in VIZINHOS:
			var k := atual + v
			if not vistos.has(k) and not fechadas.has(k) and _passa(k, ignorar):
				vistos[k] = true
				fila.append(k)
	return vistos


## pode_andar, mas as casas da construcao "ignorar" (a que esta sendo movida) contam como chao.
func _passa(casa: Vector2i, ignorar: Node) -> bool:
	if ignorar != null and ocupacao.get(casa) == ignorar:
		return not _chao_bloqueia_passo(chao.get_cell_source_id(casa))
	return pode_andar(casa)


## Conta rapida: as casas de passar em volta da area se ligam entre si sem entrar nela? Entao
## a area nao corta caminho nenhum, e nao precisa da busca no mapa todo.
func _volta_ligada(fechadas: Dictionary, canto: Vector2i, tam: Vector2i, ignorar: Node) -> bool:
	var volta := {}
	for y in range(canto.y - 1, canto.y + tam.y + 1):
		for x in range(canto.x - 1, canto.x + tam.x + 1):
			var k := Vector2i(x, y)
			if not fechadas.has(k) and _passa(k, ignorar):
				volta[k] = true
	if volta.is_empty():
		return false
	var fila: Array[Vector2i] = [volta.keys()[0]]
	var vistos := {fila[0]: true}
	while not fila.is_empty():
		var atual: Vector2i = fila.pop_back()
		for v in VIZINHOS:
			var k := atual + v
			if volta.has(k) and not vistos.has(k):
				vistos[k] = true
				fila.append(k)
	return vistos.size() == volta.size()


## O que precisa continuar com caminho ate a entrada, em grupos de casas (basta uma casa de
## cada grupo): o heroi, a torre de comando (as 4 casas do lado, para subir), cada tropa do
## patio e o patio de cada quartel (menos o de "ignorar", o quartel sendo movido).
func alvos_da_passagem(ignorar: Node = null) -> Array:
	var grupos := []
	if heroi != null:
		grupos.append([heroi.casa_de(heroi.pos_mapa)])
	var torre := []
	for v in VIZINHOS:
		torre.append(casa_torre_comando() + v)
	grupos.append(torre)
	if tropas_patio != null:
		for t in tropas_patio.tropas():
			grupos.append([casa_da_posicao(t.global_position)])
	var por_quartel := {}
	var p := patios(ignorar)
	for k in p:
		if not por_quartel.has(p[k]):
			por_quartel[p[k]] = []
		por_quartel[p[k]].append(k)
	for n in por_quartel:
		grupos.append(por_quartel[n])
	return grupos


## A regra de nao fechar a vila, sem cena: algum grupo que chegava na entrada (antes) deixa de
## chegar (depois)? Grupo que ja estava sem caminho antes nao conta (o muro nao tirou nada).
static func perde_passagem(antes: Dictionary, depois: Dictionary, grupos: Array) -> bool:
	for g in grupos:
		if g.any(func(k): return antes.has(k)) and not g.any(func(k): return depois.has(k)):
			return true
	return false


## true se a construcao "tipo" com o canto em "canto" tiraria o ultimo caminho ate a entrada de
## algum alvo, ou se o patio dela (quartel) nasceria sem caminho. Tropa embaixo dela nao conta
## (ela sai para a casa livre mais perto). ignorar: a construcao sendo movida. nivel: o do patio.
func fecharia_passagem(tipo: String, canto: Vector2i, ignorar: Node = null, nivel := 1) -> bool:
	var tam: Vector2i = Jogo.ficha(tipo).tamanho
	var fechadas := {}
	for k in casas_da_area(canto, tam):
		fechadas[k] = true
	var patio := casas_patio(tipo, canto, nivel)
	if patio.is_empty() and _volta_ligada(fechadas, canto, tam, ignorar):
		return false
	var depois := alcancaveis(fechadas, ignorar)
	if not patio.is_empty() and not patio.any(func(k): return depois.has(k)):
		return true
	var grupos := []
	for g in alvos_da_passagem(ignorar):
		var fora: Array = g.filter(func(k): return not fechadas.has(k))
		if not fora.is_empty():
			grupos.append(fora)
	grupos = grupos.filter(func(g): return not g.any(func(k): return depois.has(k)))
	if grupos.is_empty():
		return false  # todos continuam chegando: nem precisa da busca de antes
	return perde_passagem(alcancaveis(), depois, grupos)


## Remove uma construcao removivel (o muro, modo torre): devolve o custo inteiro, tira do
## mapa, arruma os muros do lado, mostra "+5 pedra" e grava na hora. Devolve o total que voltou.
func remover_construcao(n: Node2D) -> int:
	if n == null or not is_instance_valid(n) or not ("dados" in n) or n.ficha == null or not n.ficha.removivel:
		return 0
	var casa: Vector2i = n.dados_casa()
	var devolvido: Dictionary = Jogo.remover_construcao(n.dados)
	if devolvido.is_empty():
		return 0
	if muros.get(casa) == n:
		muros.erase(casa)
	_tirar_objeto(n)
	_atualizar_muros_perto(casa)
	atualizar_aviso_patio()
	_mostrar_ganho(centro_da_casa(casa) + Vector2(0, -20), "+" + _texto_custo(devolvido))
	Save.salvar_agora()
	var total := 0
	for k in devolvido:
		total += int(devolvido[k])
	return total


## "5 pedra" (ou "5 pedra, 2 madeira").
static func _texto_custo(custo: Dictionary) -> String:
	return ", ".join(custo.keys().map(func(k): return "%d %s" % [custo[k], k]))


## Mostra de novo a peca dos muros na casa e nas 4 do lado (um muro entrou ou saiu ali).
func _atualizar_muros_perto(casa: Vector2i) -> void:
	_mostrar_muro_em(casa)
	for v in VIZINHOS:
		_mostrar_muro_em(casa + v)


func _mostrar_muro_em(casa: Vector2i) -> void:
	var n = muros.get(casa)
	if n == null or not is_instance_valid(n):
		return
	n.mostrar(muros.has(casa + Vector2i.UP), muros.has(casa + Vector2i.DOWN),
		muros.has(casa + Vector2i.LEFT), muros.has(casa + Vector2i.RIGHT), Jogo.estagio_desenho(n.dados))


## Chamado no tique de 1 s: se o nivel do castelo mudou (a melhoria terminou, ate com o jogo
## fechado), todos os muros trocam de estagio. Sem mudanca, nao mexe em nenhum.
func conferir_estagio_muros() -> void:
	var e := Jogo.estagio_desenho({}, TIPO_MURO)
	if e == _estagio_muros:
		return
	_estagio_muros = e
	for casa in muros:
		_mostrar_muro_em(casa)


## Casas do patio de uma construcao (so o quartel tem): na frente da face da porta (y
## maior), centrado nela; quando nao da para centrar (3x3 num quartel de 2 casas), a casa
## que sobra fica a DIREITA, x maior (decisao do Allan, 21/12/2026). Vazio para os outros.
func casas_patio(tipo: String, canto: Vector2i, nivel := 1) -> Array[Vector2i]:
	if not tipo in TIPOS_COM_PATIO:
		return []
	var lado: int = LADO_PATIO_POR_NIVEL.get(nivel, LADO_PATIO_POR_NIVEL[1])
	var tam: Vector2i = Jogo.ficha(tipo).tamanho
	var sobra_esquerda: int = (lado - tam.x) / 2  # divisao inteira: a sobra impar vai para a direita
	return casas_da_area(canto + Vector2i(-sobra_esquerda, tam.y), Vector2i(lado, lado))


## Por que a casa nao serve para patio ("" = serve): dentro da area, sem construcao, arvore,
## pedra ou agua, fora do patio de outro quartel. Caminho e o lugar do heroi servem (e chao
## de andar). ignorar: o quartel sendo movido (as casas dele contam como livres).
func motivo_casa_patio(casa: Vector2i, ignorar: Node = null) -> String:
	if not dentro_da_area(casa):
		return MOTIVO_FORA
	if _chao_bloqueia_objeto(chao.get_cell_source_id(casa)):
		return MOTIVO_OCUPADA
	var dono = ocupacao.get(casa)
	if dono != null and dono != ignorar:
		return MOTIVO_OCUPADA
	if patios(ignorar).has(casa):
		return MOTIVO_PATIO
	return ""


## Nivel do patio que o quartel reserva no mapa: o da entrada ("nivel"), que durante a
## melhoria ja e o nivel novo. Assim o 4x4 do nivel 3 fica reservado nos 20 s da obra (ninguem
## constroi nem move nada para la), mesmo com as tropas ainda no 3x3 do nivel em uso.
static func nivel_do_patio(dados: Dictionary) -> int:
	return int(dados.get("nivel", 1))


## Casa -> no do quartel dono, para os patios dos quarteis no mapa (menos "ignorar").
func patios(ignorar: Node = null) -> Dictionary:
	var d := {}
	for n in objetos.get_children():
		if n == ignorar or not ("dados" in n) or n.ficha == null or not n.ficha.id in TIPOS_COM_PATIO:
			continue
		for casa in casas_patio(n.ficha.id, Vector2i(n.dados.casa[0], n.dados.casa[1]), nivel_do_patio(n.dados)):
			d[casa] = n
	return d


## Quarteis cujo patio nao cabe onde estao (save antigo, ou algo mudou): o jogo avisa
## para mover.
func quarteis_sem_patio() -> Array:
	var lista := []
	for n in objetos.get_children():
		if not ("dados" in n) or n.ficha == null or not n.ficha.id in TIPOS_COM_PATIO:
			continue
		var canto := Vector2i(n.dados.casa[0], n.dados.casa[1])
		for casa in casas_patio(n.ficha.id, canto, nivel_do_patio(n.dados)):
			if motivo_casa_patio(casa, n) != "":
				lista.append(n)
				break
	return lista


## Mostra ou esconde o aviso "mova o quartel" e arruma as tropas do patio.
func atualizar_aviso_patio() -> void:
	if aviso_patio:
		var sem := quarteis_sem_patio()
		aviso_patio.visible = not sem.is_empty()
		var so_natureza := true
		for n in sem:
			so_natureza = so_natureza and bloqueio_do_patio(n.ficha.id, Vector2i(n.dados.casa[0], n.dados.casa[1]), nivel_do_patio(n.dados), n) == "natureza"
		aviso_patio.text = MOTIVO_LIMPAR_QUARTEL if not sem.is_empty() and so_natureza else TEXTO_AVISO_PATIO
	if tropas_patio:
		tropas_patio.atualizar()
	if area_base:
		area_base.queue_redraw()


## Casas que o pe do heroi toca agora (os 4 cantos do pe).
func casas_do_heroi() -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	var r: float = heroi.RAIO_PE
	for canto in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var c := Vector2i(roundi(heroi.pos_mapa.x + canto.x), roundi(heroi.pos_mapa.y + canto.y))
		if not c in casas:
			casas.append(c)
	return casas


## Constroi de verdade: confere a area e a compra, cobra, cria a obra, poe no mapa e
## grava na hora (construir e mudanca importante). Devolve true se construiu.
func construir(tipo: String, canto: Vector2i) -> bool:
	if motivo_nao_cabe(tipo, canto) != "":
		return false
	var c: Dictionary = Jogo.construir(tipo, canto)
	if c.is_empty():
		return false
	colocar_construcao(c)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Poe de volta no mapa uma construcao guardada (loja), de graca e com o mesmo id_unico:
## confere a area e o patio do nivel dela (quartel nivel 3 = 4x4), poe no mapa e grava na
## hora. Devolve true se pos (um segundo Confirmar nao poe outra: ela ja nao esta guardada).
func por_de_volta(id: int, canto: Vector2i) -> bool:
	var c: Dictionary = Jogo.construcao_por_id(id)
	if c.is_empty() or not Jogo.esta_guardada(c):
		return false
	if motivo_nao_cabe(c.tipo, canto, null, nivel_do_patio(c)) != "":
		return false
	Jogo.devolver_construcao(c, canto)
	colocar_construcao(c)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Muda uma construcao de lugar (modo torre, segurar e arrastar): confere a area (as
## casas dela mesma contam como livres), atualiza o Jogo, a ocupacao e o desenho, e grava
## na hora. Devolve true se mudou.
func mover_construcao(n: Node2D, canto: Vector2i) -> bool:
	var c: Dictionary = n.dados
	var f: DadosConstrucao = n.ficha
	if not f.movivel or motivo_nao_cabe(c.tipo, canto, n, int(c.get("nivel", 1))) != "":
		return false
	if Vector2i(c.casa[0], c.casa[1]) == canto:
		return false
	for k in casas_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho):
		if ocupacao.get(k) == n:
			ocupacao.erase(k)
	Jogo.mover_construcao(c, canto)
	for k in casas_da_area(canto, f.tamanho):
		ocupacao[k] = n
	n.posicionar(self)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Limpar terreno (modo torre): tira a arvore ou pedra do mapa, soma o que ela rende
## (Jogo.RENDE_LIMPAR), mostra "+N recurso" e grava na hora. Devolve quanto rendeu.
func limpar(obj: Node2D) -> int:
	if obj == null or not obj.get_meta("nome", "") in NATUREZA:
		return 0
	var casa: Vector2i = obj.get_meta("casa")
	var qtd := Jogo.limpar_terreno(casa, obj.get_meta("nome"))
	if qtd <= 0:
		return 0
	_tirar_objeto(obj)
	atualizar_aviso_patio()  # a pedra ou arvore da frente do quartel: o aviso some na hora
	var recurso: String = Jogo.RENDE_LIMPAR[obj.get_meta("nome")][0]
	_mostrar_ganho(centro_da_casa(casa) + Vector2(0, -20), "+%d %s" % [qtd, recurso])
	Save.salvar_agora()
	return qtd


## Melhorar o castelo (modo torre): cobra, o castelo entra em obra com a barra e o nivel
## novo vale quando ela termina. Grava na hora. Devolve true se comecou.
func melhorar_castelo() -> bool:
	if not Jogo.melhorar_castelo():
		return false
	castelo._atualizar()
	Save.salvar_agora()
	return true


## O patio do proximo nivel do quartel cabe onde ele esta? "" = cabe; senao o motivo.
func motivo_patio_melhoria_quartel() -> String:
	var q: Dictionary = Jogo.quartel()
	if q.is_empty():
		return ""
	var n := _no_do_quartel()
	var proximo := Jogo.nivel_quartel() + 1
	if proximo > Jogo.NIVEL_MAXIMO_QUARTEL:
		return ""
	match bloqueio_do_patio("quartel", Vector2i(q.casa[0], q.casa[1]), proximo, n):
		"natureza":
			return MOTIVO_LIMPAR_QUARTEL
		"outro":
			return MOTIVO_MOVER_QUARTEL
	return ""


## O que bloqueia o patio (tipo, canto, nivel; o proprio quartel n nao conta): "" nada,
## "natureza" so arvore ou pedra (da para limpar), "outro" construcao, agua, caminho, borda.
func bloqueio_do_patio(tipo: String, canto: Vector2i, nivel: int, n: Node = null) -> String:
	var so_natureza := true
	var bloqueado := false
	for casa in casas_patio(tipo, canto, nivel):
		if motivo_casa_patio(casa, n) != "":
			bloqueado = true
			var dono = ocupacao.get(casa)
			so_natureza = so_natureza and dono != null and dono.get_meta("nome", "") in NATUREZA
	if not bloqueado:
		return ""
	return "natureza" if so_natureza else "outro"


## Melhorar o quartel (painel do quartel): confere o patio do nivel novo, cobra, o quartel
## entra em obra e grava na hora. Devolve true se comecou.
func melhorar_quartel() -> bool:
	if motivo_patio_melhoria_quartel() != "" or not Jogo.melhorar_quartel():
		return false
	var n := _no_do_quartel()
	if n:
		n._atualizar()
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


func _no_do_quartel() -> Node2D:
	for n in objetos.get_children():
		if "ficha" in n and n.ficha != null and n.ficha.id == "quartel":
			return n
	return null


## Tira um objeto (arvore, pedra) do mapa e da ocupacao.
func _tirar_objeto(obj: Node2D) -> void:
	for k in ocupacao.keys():
		if ocupacao[k] == obj:
			ocupacao.erase(k)
	selecao_frente.hide()
	if obj.get_parent():
		obj.get_parent().remove_child(obj)
	obj.queue_free()


## Save convertido de antes da v10: tira as arvores e pedras dos patios dos quarteis (no
## nivel de cada um, ja no lugar novo) como se o jogador as tivesse limpado (sem render), e
## isso fica salvo (Jogo.removidos). So uma vez: Jogo.limpar_patios volta para false.
func _limpar_patios() -> void:
	var tirou := false
	for c in Jogo.construcoes:
		if c.tipo != "quartel" or Jogo.esta_guardada(c):
			continue
		for k in casas_patio(c.tipo, Vector2i(c.casa[0], c.casa[1]), nivel_do_patio(c)):
			var obj = ocupacao.get(k)
			if obj and obj.get_meta("nome", "") in NATUREZA:
				if not tirou and not reorganizou:
					Save.copiar_antes_de_reorganizar()  # so a natureza muda: a copia tambem
				tirou = true
				if not [k.x, k.y] in Jogo.removidos:
					Jogo.removidos.append([k.x, k.y])
				_tirar_objeto(obj)
	Jogo.limpar_patios = false
	limpou_patios = true


## Aviso de uma vez embaixo dos outros avisos do topo; some sozinho depois de um tempo.
func _mostrar_aviso_reorganizada() -> void:
	aviso_reorganizada = Label.new()
	aviso_reorganizada.name = "AvisoReorganizada"
	aviso_reorganizada.text = TEXTO_AVISO_REORGANIZADA
	aviso_reorganizada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_reorganizada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixa_no_topo(aviso_reorganizada, Y_AVISO_REORGANIZADA)
	hud.get_node("Raiz").add_child(aviso_reorganizada)
	# some enquanto a loja ou o painel do quartel esta aberto (o tempo para junto)
	for p in [hud.loja, hud.painel_quartel]:
		if p != null:
			p.visibility_changed.connect(_atualizar_aviso_reorganizada)
	var t := aviso_reorganizada.create_tween()
	t.tween_interval(TEMPO_AVISO_REORGANIZADA)
	t.tween_property(aviso_reorganizada, "modulate:a", 0.0, 0.5)
	t.tween_callback(_aviso_reorganizada_visto)
	_tween_aviso = t
	_sem_foco = _janela_sem_foco()  # abriu ja fora da janela (Alt+Tab no Carregando)
	_atualizar_aviso_reorganizada()


## true se a janela do PC esta sem foco agora. No celular e sem janela (testes) o foco so
## muda pelas notificacoes, entao comeca com foco.
func _janela_sem_foco() -> bool:
	return sem_foco_ao_abrir(OS.has_feature("mobile"), DisplayServer.get_name() == "headless",
		get_window().has_focus())


## A regra do foco ao abrir, sem ler nada do sistema: so no PC com janela e sem foco o aviso
## comeca parado.
static func sem_foco_ao_abrir(celular: bool, sem_janela: bool, tem_foco: bool) -> bool:
	if celular or sem_janela:
		return false
	return not tem_foco


## O aviso de reorganizada aparece so sem a loja e o painel do quartel abertos; escondido,
## o tempo dele nao conta (o jogador ainda nao viu). Fora da janela (ou app pausado) ele
## fica na tela, mas o tempo para e continua de onde estava quando o foco volta.
func _atualizar_aviso_reorganizada() -> void:
	if aviso_reorganizada == null or not Jogo.avisar_reorganizada:
		return
	var pode: bool = not hud.painel_aberto()
	aviso_reorganizada.visible = pode
	if _tween_aviso != null and _tween_aviso.is_valid():
		if pode and not _sem_foco:
			_tween_aviso.play()
		else:
			_tween_aviso.pause()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED]:
		_sem_foco = true
		_atualizar_aviso_reorganizada()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN,
			NOTIFICATION_APPLICATION_RESUMED]:
		_sem_foco = false
		_atualizar_aviso_reorganizada()


## Faixa da largura da tela com o texto no meio, a y px do topo (fica centrada em qualquer
## largura de tela).
func _faixa_no_topo(l: Label, y: float) -> void:
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.offset_bottom = y + ALTURA_AVISO


## O aviso apareceu inteiro: some e nao volta (grava junto com a proxima gravacao).
func _aviso_reorganizada_visto() -> void:
	aviso_reorganizada.hide()
	Jogo.avisar_reorganizada = false
	Jogo.marcar_mudanca()


## Tira do mapa as arvores e pedras que o jogador ja limpou (Jogo.removidos).
func _tirar_removidos() -> void:
	for k in Jogo.removidos:
		var obj = ocupacao.get(Vector2i(k[0], k[1]))
		if obj and obj.get_meta("nome", "") in NATUREZA:
			_tirar_objeto(obj)


## "+N recurso" subindo, na fonte do jogo (limpar).
func _mostrar_ganho(pos_mundo: Vector2, texto: String) -> void:
	var n := NumeroDano.mostrar(objetos, pos_mundo, 0, COR_TEXTO_GANHO)
	n.text = texto
	n.name = "TextoGanho"
	n.add_theme_font_override("font", FONTE)
	n.add_theme_font_size_override("font_size", TAMANHO_TEXTO_GANHO)
	n.position = pos_mundo - n.get_minimum_size() / 2.0


## Balao do castelo: nivel e o botao Melhorar (com o motivo quando nao da).
func _mostrar_balao_castelo() -> void:
	var f: DadosConstrucao = Jogo.ficha("castelo")
	var custo := ", ".join(f.custo.keys().map(func(k): return "%d %s" % [f.custo[k], k]))
	balao_acao.mostrar(TEXTO_CASTELO % Jogo.nivel_castelo(), TEXTO_MELHORAR % [custo, f.tempo_obra],
		Jogo.motivo_nao_melhorar(), castelo.global_position + Vector2(0, castelo.topo), melhorar_castelo)


## Cria o no de uma entrada de Jogo.construcoes e marca as casas dela na ocupacao.
func colocar_construcao(c: Dictionary) -> Node2D:
	var f: DadosConstrucao = Jogo.ficha(c.tipo)
	var casas := casas_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho)
	for k in casas:
		# a base gera arvores e pedras pela semente: a construcao do jogador ganha da natureza
		var o = ocupacao.get(k)
		if o != null and o.get_meta("nome", "") in NATUREZA:
			_tirar_objeto(o)
	if casas.any(func(k): return ocupacao.has(k) or not dentro_do_mapa(k)):
		push_warning("Construcao %s em %s sobre casa ocupada ou fora do mapa" % [c.tipo, c.casa])
	var n: Node2D = Muro.new() if c.tipo == TIPO_MURO else CENA_CONSTRUCAO.instantiate()
	n.configurar(c, f, self)
	objetos.add_child(n)
	for k in casas:
		ocupacao[k] = n
	if c.tipo == "castelo":
		castelo = n
	if c.tipo == TIPO_MURO:
		muros[casas[0]] = n
		_atualizar_muros_perto(casas[0])
	return n


## Agua e rocha: nada se constroi nem se coloca.
func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte == AGUA or fonte == ROCHA


## true se o chao da casa e agua ou rocha (nada se constroi ali).
func chao_bloqueia(casa: Vector2i) -> bool:
	return _chao_bloqueia_objeto(chao.get_cell_source_id(casa))


## Heroi na base: alem da casa livre mais perto (heroi.casa_livre_perto), ele precisa ter
## caminho ate a torre de comando. Numa base lotada (ou reorganizada) a casa salva pode
## ficar num bolso sem saida: ai ele vai para a casa com caminho mais perto.
func _criar_heroi() -> void:
	super._criar_heroi()
	_heroi_com_caminho()


## Se o heroi ficou num bolso sem caminho ate a torre (ao abrir, ou ao descer da torre depois
## de construir em volta dele, como atras do castelo), vai para a casa com caminho mais perto.
func _heroi_com_caminho() -> void:
	var casa: Vector2i = heroi.casa_de(heroi.pos_mapa)
	var certa := casa_com_caminho_ate_torre(casa)
	if certa != casa:
		heroi.pos_mapa = Vector2(certa)
		heroi.position = heroi.mundo_de(heroi.pos_mapa)
		Jogo.guardar_posicao_heroi(NOME_CENA, certa, heroi.direcao)


## A propria casa, se dela se anda ate a torre de comando (4 vizinhos, casas de andar);
## senao a casa com caminho ate a torre mais perto dela (empate: y e x menores). Sem
## nenhuma casa com caminho: a propria casa.
func casa_com_caminho_ate_torre(casa: Vector2i) -> Vector2i:
	var vizinhos: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	var vistos := {}
	var fila: Array[Vector2i] = []
	for v in vizinhos:
		var k := casa_torre_comando() + v
		if pode_andar(k) and not vistos.has(k):
			vistos[k] = true
			fila.append(k)
	var i := 0
	while i < fila.size():
		var atual := fila[i]
		i += 1
		for v in vizinhos:
			var k := atual + v
			if not vistos.has(k) and dentro_do_mapa(k) and pode_andar(k):
				vistos[k] = true
				fila.append(k)
	if vistos.has(casa) or vistos.is_empty():
		return casa
	var melhor := casa
	var melhor_d := INF
	for k: Vector2i in vistos:
		var d := Vector2(k - casa).length_squared()
		if d < melhor_d or (is_equal_approx(d, melhor_d) and (k.y < melhor.y or (k.y == melhor.y and k.x < melhor.x))):
			melhor = k
			melhor_d = d
	return melhor


# ---------------------------------------------------------------- geracao

func _gerar_chao() -> void:
	var c := centro_vila
	var ini := inicio_base()
	for y in range(primeira_casa().y, ultima_casa().y + 1):
		for x in range(primeira_casa().x, ultima_casa().x + 1):
			var casa := Vector2i(x, y)
			var bx := x - ini.x  # coordenadas dentro da base
			var by := y - ini.y
			var tipo := GRAMA
			if no_fosso(casa):
				tipo = AGUA  # a ponte e desenhada por cima
			# praca de piso de pedra em volta do castelo
			elif x >= c.x - 3 and x <= c.x + PISO_FIM_X and y >= c.y - 3 and y <= c.y + PISO_FIM_Y:
				tipo = PISO
			# caminhos em cruz e o anel da divisa
			elif no_caminho(casa) or na_divisa(casa):
				tipo = TERRA
			# lagoa no canto de baixo/esquerda da base
			elif dentro_da_base(casa) and pow(bx - 5.0, 2) / 9.0 + pow(by - 18.5, 2) / 6.0 <= 1.0:
				tipo = AGUA
			pintar_chao(casa, tipo)


## Cria os nos das construcoes de Jogo.construcoes. fixas = true: so as que nao se
## constroem (castelo, torre de comando); false: as demais.
## Antes das demais, confere a regra da reorganizacao (base/reorganizar_base.gd) toda vez:
## se algo se sobrepoe, copia o save (so na primeira vez), muda de lugar ou guarda, e a
## base grava uma vez no fim do _ready. Tudo no lugar: nao muda nada nem grava.
## As guardadas nao vao para o mapa.
func _montar_construcoes(fixas: bool) -> void:
	if not fixas:
		var plano := Reorganizar.planejar(self, Jogo.construcoes)
		if not plano.is_empty():
			Save.copiar_antes_de_reorganizar()
			Reorganizar.aplicar(plano)
			reorganizou = true
			Jogo.avisar_reorganizada = true  # grava na mesma gravacao do fim do _ready
		if Jogo.limpar_patios:
			_limpar_patios()
	for c in Jogo.construcoes:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		if f == null or f.construivel == fixas or Jogo.esta_guardada(c):
			continue
		colocar_construcao(c)


## Espalha objetos em grama livre da base, mais concentrados nas bordas dela.
func _espalhar(texs: Array[Texture2D], offset: Vector2, nome: String, qtd: int) -> void:
	var meio := Vector2(TAMANHO_BASE - 1, TAMANHO_BASE - 1) / 2.0
	var ini := inicio_base()
	var colocados := 0
	var tentativas := 0
	while colocados < qtd and tentativas < 20000:
		tentativas += 1
		var casa := Vector2i(ini.x + _rng.randi_range(0, TAMANHO_BASE - 1),
			ini.y + _rng.randi_range(0, TAMANHO_BASE - 1))
		if not esta_livre(casa) or chao.get_cell_source_id(casa) != GRAMA or _tem_vizinho(casa):
			continue
		# distancia ao centro da base (0 no meio, ~1 na borda): mais longe, mais chance
		var d := maxf(absf(casa.x - ini.x - meio.x), absf(casa.y - ini.y - meio.y)) / meio.x
		if d < 0.35 or _rng.randf() > d * d:
			continue
		colocados += 1
		var tex: Texture2D = texs[variacao_objeto(SEMENTE_BASE, casa, texs.size())]
		_criar_objeto(tex, offset, nome, casa, "%s%d" % [nome.replace("Á", "A"), colocados])


## Modo "chao": camera do heroi, joystick e WASD andam com ele; camera da torre presa
## (so toques). Modo "torre": heroi escondido e parado, joystick desligado, camera
## livre comecando no centro da base com o zoom inicial.
func _aplicar_modo(modo: String) -> void:
	var no_chao := modo == "chao"
	balao_acao.esconder()
	if no_chao:
		posicionador.cancelar()  # construir e mover so na torre
		movedor.cancelar()
	camera.definir_livre(not no_chao)
	if no_chao:
		_heroi_com_caminho()  # construiu em volta dele na torre: nao fica preso
	heroi.definir_ativo(no_chao)
	heroi.visible = no_chao
	joystick.definir_ativo(no_chao)
	if no_chao:
		heroi.camera.make_current()
		heroi.camera.reset_smoothing()
	else:
		camera.recomecar(_meio_do_castelo())
		camera.make_current()


# ---------------------------------------------------------------- ver o que fica atras (C3)

## Alem do heroi: as tropas do patio (nas duas visoes) e, no modo torre, a previa de
## construir e a construcao levantada. Quem esta na frente delas fica meio transparente.
func desenhos_cobertos() -> Array:
	var lista := super.desenhos_cobertos()
	if tropas_patio != null:
		for t in tropas_patio.tropas():
			if t.is_visible_in_tree():
				lista.append(t)
	if Jogo.modo_camera == "torre":
		if posicionador != null and posicionador.ativo:
			lista.append(posicionador._previa)
		if movedor != null and movedor.movendo and is_instance_valid(movedor.alvo):
			lista.append(movedor.alvo)
	return lista


## A construcao levantada fica com o alfa de levantada (ou menor, se tambem cobre algo).
func alfas_extras(alfas: Dictionary) -> void:
	if movedor != null and movedor.movendo and is_instance_valid(movedor.alvo):
		alfas[movedor.alvo] = minf(alfas.get(movedor.alvo, 1.0), movedor.ALFA_LEVANTADA)
		_clareados.erase(movedor.alvo)  # levantada nao guarda memoria: solta, volta na hora


## Construcao com fileiras_bloqueiam_passo na ficha (o castelo): so as fileiras da frente
## barram o passo; as de tras (telhado) deixam o heroi passar por tras do desenho.
func bloqueia_passo(dono: Node, casa: Vector2i) -> bool:
	if not ("ficha" in dono) or dono.ficha == null or dono.ficha.fileiras_bloqueiam_passo <= 0:
		return true
	var canto := Vector2i(dono.dados.casa[0], dono.dados.casa[1])
	return casa.y >= canto.y + dono.ficha.tamanho.y - dono.ficha.fileiras_bloqueiam_passo


## Meio da area do castelo: a camera da torre comeca olhando para ele (o no fica no pe,
## na borda de baixo; olhar para o pe subiria a base meia altura do castelo na tela).
func _meio_do_castelo() -> Vector2:
	return centro_da_area(castelo.dados_casa(), castelo.ficha.tamanho)


# ---------------------------------------------------------------- toque

func _ao_tocar(pos_mundo: Vector2) -> void:
	if hud.painel_aberto():
		return  # com a loja ou o painel do quartel aberto, tocar fora dele nao faz nada
	if posicionador.ativo:
		posicionador.mover_para_ponto(pos_mundo)  # o chao, mesmo sob um objeto
		return
	balao_acao.esconder()
	var casa := casa_tocada(pos_mundo)
	if not dentro_do_mapa(casa):
		selecao.hide()
		selecao_frente.hide()
		return
	selecao.position = centro_da_casa(casa)
	selecao.show()
	var obj: Node = ocupacao.get(casa)
	selecao_frente.position = selecao.position
	selecao_frente.visible = obj != null
	var na_torre := Jogo.modo_camera == "torre"
	if obj and obj.get_meta("nome", "") in NATUREZA:
		var nome: String = obj.get_meta("nome")
		if na_torre:  # limpar terreno: so na torre, como construir
			var r: Array = Jogo.RENDE_LIMPAR[nome]
			balao_acao.mostrar(nome, TEXTO_LIMPAR % [r[1], r[0]], "", obj.position + Vector2(0, -44),
				limpar.bind(obj))
		else:
			_mostrar_balao(nome, obj.position + Vector2(0, -44))
	elif obj and "ficha" in obj and obj.ficha != null and obj.ficha.removivel:
		var ponto: Vector2 = obj.global_position + Vector2(0, obj.topo)
		if na_torre:  # remover: so na torre, como construir
			balao_acao.mostrar(obj.ficha.nome, TEXTO_REMOVER % _texto_custo(obj.ficha.custo), "", ponto,
				remover_construcao.bind(obj))
		else:
			_mostrar_balao(obj.ficha.nome, ponto)
	elif obj and obj == castelo and na_torre:
		_mostrar_balao_castelo()
	elif obj and "ficha" in obj and obj.ficha != null and obj.ficha.id == "quartel":
		hud.painel_quartel.abrir()  # treinar vale nas duas visoes, como coletar
	elif obj and obj.has_method("coletar"):
		obj.coletar()  # coletar vale nas duas visoes (chao e torre)


## Balaozinho temporario (so teste; a coleta vem na etapa 2).
func _mostrar_balao(texto: String, pos_mundo: Vector2) -> void:
	balao.text = texto
	balao.reset_size()
	balao.position = (pos_mundo - Vector2(balao.size.x * balao.scale.x / 2.0, balao.size.y * balao.scale.y)).round()
	balao.modulate.a = 1.0
	balao.show()
	if _tween_balao:
		_tween_balao.kill()
	_tween_balao = create_tween()
	_tween_balao.tween_interval(1.4)
	_tween_balao.tween_property(balao, "modulate:a", 0.0, 0.3)
	_tween_balao.tween_callback(balao.hide)


# ---------------------------------------------------------------- demo (gravacao)
# Rode com: godot --path . -- --demo   (simula mouse: rodinha, arrasto e cliques)

var _ponteiro: Line2D


func _demo() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	_ponteiro = Line2D.new()
	_ponteiro.width = 2.0
	_ponteiro.default_color = Color(1, 1, 1, 0.9)
	for i in 17:
		_ponteiro.add_point(Vector2.from_angle(TAU * i / 16.0) * 9.0)
	camada.add_child(_ponteiro)

	var tela := get_viewport_rect().size
	var centro := tela / 2.0
	_ponteiro.position = centro
	await _esperar(0.3)
	for i in 6:  # zoom com a rodinha
		_rodinha(true, centro + Vector2(80, 30))
		await _esperar(0.06)
	await _esperar(0.2)
	await _arrastar(centro, centro + Vector2(-300, -160), 0.8)
	await _esperar(0.2)
	await _clicar_em(_mais_perto_da_tela("Árvore"))
	await _esperar(1.0)
	for i in 8:
		_rodinha(false, centro)
		await _esperar(0.05)
	await _arrastar(centro + Vector2(-100, 0), centro + Vector2(250, 60), 0.7)
	await _esperar(0.2)
	await _clicar_em(_mais_perto_da_tela("Pedra"))


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _rodinha(aproximar: bool, pos: Vector2) -> void:
	_ponteiro.position = pos
	for apertado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if aproximar else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = apertado
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)


func _botao(pos: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apertado
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)


func _arrastar(de: Vector2, ate: Vector2, dur: float) -> void:
	_ponteiro.position = de
	_botao(de, true)
	var passos := int(dur * 30.0)
	var antes := de
	for i in passos:
		var p := de.lerp(ate, float(i + 1) / passos)
		var e := InputEventMouseMotion.new()
		e.position = p
		e.global_position = p
		e.relative = p - antes
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		_ponteiro.position = p
		antes = p
		await get_tree().process_frame
	_botao(ate, false)


func _clicar_em(pos_tela: Vector2) -> void:
	_ponteiro.position = pos_tela
	await _esperar(0.25)
	_botao(pos_tela, true)
	_ponteiro.scale = Vector2(0.6, 0.6)
	await _esperar(0.08)
	_botao(pos_tela, false)
	_ponteiro.scale = Vector2.ONE


## Posicao na tela do objeto com esse nome mais perto do centro da tela.
func _mais_perto_da_tela(nome: String) -> Vector2:
	var tela := get_viewport_rect().size
	var melhor := tela / 2.0
	var melhor_d := INF
	for casa in ocupacao:
		var obj: Node2D = ocupacao[casa]
		if obj.get_meta("nome", "") != nome:
			continue
		var p := get_viewport().get_canvas_transform() * centro_da_casa(casa)
		var d := p.distance_to(tela / 2.0)
		if d < melhor_d:
			melhor_d = d
			melhor = p
	return melhor
