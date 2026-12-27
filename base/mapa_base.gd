extends "res://construcoes/mapa_vila.gd"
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
## Lote M5f2: as regras de construir (area, onde cabe, patio, nao fechar a vila, construir,
## mover, limpar, melhorar, muro, tropas e as ferramentas do modo torre) moram na camada
## construcoes/mapa_vila.gd, que o mundo grande tambem usa. Aqui ficam o chao, a ponte, a
## natureza pela semente, a reorganizacao do save e os ganchos da base.

const NOME_CENA := "base"
const INICIO_BASE := 20     ## primeira casa (x e y) da base (mantida: saves antigos usam)
const TAMANHO_BASE := 24    ## casas de lado da base
const CENTRO_BASE := INICIO_BASE + TAMANHO_BASE / 2  ## 32: o meio da base
## Centro da vila padrao (a base de sempre). Jogo.centro_vila comeca nele.
const CENTRO_PADRAO := Vector2i(CENTRO_BASE, CENTRO_BASE)
## Canto do castelo 4x4 (lote C2 das construcoes): ocupa 30..33, no meio do caminho em cruz.
const CANTO_CASTELO := Vector2i(CENTRO_BASE - 2, CENTRO_BASE - 2)
## Canto da fogueira 2x2 (lote F2 da vila nova): o 2x2 do meio do 4x4 do castelo (31..32). A
## fogueira nasce ao fundar e vira o castelo 1 no mesmo lugar.
const CANTO_FOGUEIRA := CANTO_CASTELO + Vector2i(1, 1)
## Lote F2: onde o heroi fica ao fundar, na frente da fogueira (1 casa abaixo do 2x2, a 1 casa
## dela: o botao "Construir" ja aparece).
const CASA_FRENTE_FOGUEIRA := CANTO_FOGUEIRA + Vector2i(1, 2)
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
## torre". Valor provisorio (o GDD nao define). Mora em construcoes/vila_no_mapa.gd (M5f1).
const DISTANCIA_SUBIR_TORRE := VilaNoMapa.DISTANCIA_SUBIR_TORRE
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
const Reorganizar := preload("res://base/reorganizar_base.gd")
const TEXTO_AVISO_REORGANIZADA := "Sua base foi reorganizada para as construções novas"
const Y_AVISO_REORGANIZADA := 140.0  ## embaixo do aviso do patio
## s que o aviso de base reorganizada fica na tela (provisorio: o GDD nao define)
const TEMPO_AVISO_REORGANIZADA := 6.0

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
@onready var selecao: Sprite2D = $Selecao
@onready var selecao_frente: Sprite2D = $SelecaoFrente  ## contorno por cima do objeto (50%)
@onready var balao: Label = $Balao
@onready var camera: Camera2D = $Camera  ## camera livre do modo "torre"

var reorganizou := false  ## true se, ao abrir, a base mudou construcoes de lugar ou guardou (lote C1)
## "sua base foi reorganizada": uma vez, quando a abertura mudou construcoes de lugar (ou guardou)
var aviso_reorganizada: Label
var _tween_aviso: Tween
var _sem_foco := false  ## o jogo esta fora da janela/pausado: o tempo do aviso nao conta
var limpou_patios := false  ## esta abertura tirou a natureza dos patios (save convertido)

var _tween_balao: Tween
var _perto_torre := false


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
	_criar_ferramentas_da_vila()  # previa, mover, area e aviso do patio (mapa_vila)
	if Jogo.avisar_reorganizada:
		_mostrar_aviso_reorganizada()
	_criar_tropas_do_patio()
	Jogo.segundo_passou.connect(conferir_estagio_muros)
	conferir_estagio_muros()
	atualizar_aviso_patio()
	_criar_balao_acao()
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


## x da primeira e da ultima casa da area (os testes antigos usam o mesmo numero para x e
## y, o que so vale na vila padrao). Para casas use canto_area() e ultima_da_area().
func inicio_area() -> int:
	return canto_area().x


func fim_area() -> int:
	return inicio_area() + lado_area() - 1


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
	return VilaNoMapa.perto_da_torre(heroi, casa_torre_comando())


func casa_inicial_heroi() -> Vector2i:
	return no_centro(CASA_INICIAL_HEROI)


# ---------------------------------------------------------------- ganchos da camada da vila (M5f2)

func centro_da_vila() -> Vector2i:
	return centro_vila


## A busca da regra de nao fechar a vila sai da chegada da ponte (a casa da divisa na ponta dela).
func entrada_da_vila() -> Vector2i:
	return casa_chegada_ponte()


## Tira o objeto (mapa_vila) e esconde o contorno da selecao, que estava em cima dele.
func _tirar_objeto(obj: Node2D) -> void:
	selecao_frente.hide()
	super(obj)


# ---------------------------------------------------------------- patio e natureza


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


## Agua e rocha: nada se constroi nem se coloca.
func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte == AGUA or fonte == ROCHA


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
	if na_torre and _acao_na_torre(obj):
		pass  # limpar, remover e melhorar o castelo: so na torre, como construir (mapa_vila)
	elif obj and obj.get_meta("nome", "") in NATUREZA:
		_mostrar_balao(obj.get_meta("nome"), obj.position + Vector2(0, -44))
	elif obj and "ficha" in obj and obj.ficha != null and obj.ficha.removivel:
		_mostrar_balao(obj.ficha.nome, obj.global_position + Vector2(0, obj.topo))
	else:
		VilaNoMapa.tocar_construcao(obj, hud)  # quartel abre o painel; o resto coleta (chao e torre)


## Balaozinho temporario (so teste; a coleta vem na etapa 2).
func _mostrar_balao(texto: String, pos_mundo: Vector2) -> void:
	_tween_balao = VilaNoMapa.mostrar_balao(balao, texto, pos_mundo, _tween_balao)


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
