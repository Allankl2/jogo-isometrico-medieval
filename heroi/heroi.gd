extends Node2D
## Heroi: o personagem que o jogador controla no modo "chao".
## Anda em 8 direcoes com o joystick (celular) ou WASD/setas (PC), bate nos objetos
## casa a casa (escorrega pelos eixos do mapa) e tem camera propria que anda com ele.
## O no fica no pe do heroi (y_sort). A posicao vai para Jogo.heroi so quando muda de
## casa ou quando para virado para outro lado; quem grava e o Save, no tempo dele.

## Vida chegou a 0 (na rua): o mapa mostra o desmaio e leva de volta para a base.
signal desmaiou
signal levou_dano  ## apanhou (fora da invencibilidade): o mundo fecha o painel do quartel

## Casas por segundo, medidas no chao (a Agilidade soma ate +20%: 2,04). Decisao do Allan
## na etapa 2 (antes 2,5).
@export var velocidade := 1.7
## Meia largura do pe do heroi, em casas: os 4 cantos precisam estar em casas livres.
const RAIO_PE := 0.25
const RAIO_CASA_LIVRE := 5  ## casas: ate onde procura uma casa livre ao nascer (como antes)
const ZOOM_CAMERA := 2.0  ## so inteiro (pixel art nitida); decisao do Allan (etapa 2)
## Correndo: um quadro da animacao a cada 5,44 px de chao andado (o ritmo informado por
## quem desenhou: 10 quadros por segundo a 1,7 casa/s; com a Agilidade cheia, 12).
const PX_POR_QUADRO := 5.44
const INVENCIBILIDADE := 0.5  ## s sem levar dano depois de apanhar (provisorio)
const COR_APANHOU := Color(1.0, 0.35, 0.35)
const PISCA_APANHOU := 0.15   ## s do piscar vermelho

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var camera: Camera2D = $Camera
@onready var espada: Node = $Espada  ## heroi/espada.gd: golpes e dano

const Direcoes := preload("res://heroi/direcoes.gd")
const SinalForte := preload("res://heroi/sinal_forte.gd")

var mapa: Node2D            ## base/mapa_base.gd (casas, ocupacao)
var joystick: Control       ## ui/joystick.gd (vetor de 0 a 1); pode ser null
var ativo := true           ## false no modo "torre": nao le joystick nem teclado
var pos_mapa := Vector2.ZERO  ## posicao em casas (fracionada); a casa e o arredondamento
var direcao := "direita"  ## reta: direita, baixo, cima ou esquerda (heroi/direcoes.gd)
var andando := false
var desmaiado := false      ## vida 0: nao anda, nao ataca, nao leva mais dano

var _eixos := Transform2D()  ## mapa (casas) -> mundo (pixels)
var _resto_px := 0.0       ## chao andado desde o ultimo quadro da corrida
var _invencivel := 0.0      ## s que faltam sem levar dano
var sinal_forte: Node2D     ## heroi/sinal_forte.gd: o golpe forte carregou (criado no _ready)


func _ready() -> void:
	sinal_forte = SinalForte.new()
	sinal_forte.name = "SinalForte"
	add_child(sinal_forte)


## Liga o heroi ao mapa e poe na casa salva para esta cena em Jogo.heroi (ou, sem
## posicao salva, na casa inicial do mapa), ou na livre mais perto dela.
func configurar(m: Node2D, j: Control) -> void:
	mapa = m
	joystick = j
	var origem: Vector2 = mapa.centro_da_casa(Vector2i.ZERO)
	_eixos = Transform2D(mapa.centro_da_casa(Vector2i(1, 0)) - origem,
		mapa.centro_da_casa(Vector2i(0, 1)) - origem, origem)
	var salva: Dictionary = Jogo.posicao_heroi(mapa.nome_cena())
	var casa: Vector2i = mapa.casa_inicial_heroi()
	direcao = mapa.direcao_inicial_heroi()
	if not salva.is_empty():
		casa = Vector2i(salva.casa[0], salva.casa[1])
		direcao = salva.direcao
	pos_mapa = Vector2(casa_livre_perto(casa))
	direcao = Direcoes.de_nome(direcao)
	position = mundo_de(pos_mapa)
	camera.zoom = Vector2.ONE * ZOOM_CAMERA
	_animar()


## Limites da camera do heroi (retangulo do mundo, em pixels).
func definir_area(area: Rect2) -> void:
	camera.limit_left = floori(area.position.x)
	camera.limit_top = floori(area.position.y)
	camera.limit_right = ceili(area.end.x)
	camera.limit_bottom = ceili(area.end.y)


## Liga (modo "chao") ou desliga (modo "torre") o controle do heroi.
func definir_ativo(valor: bool) -> void:
	ativo = valor
	if not ativo:
		espada.cancelar()
		passo(Vector2.ZERO, 0.0)


func _process(delta: float) -> void:
	_invencivel = maxf(_invencivel - delta, 0.0)
	if not ativo or desmaiado:
		return
	var entrada := Vector2.ZERO
	if joystick != null:
		entrada = joystick.vetor
	if entrada == Vector2.ZERO:
		entrada = Input.get_vector("heroi_esquerda", "heroi_direita", "heroi_cima", "heroi_baixo")
	passo(entrada, delta)


# ---------------------------------------------------------------- conversoes

## Posicao no mundo (pixels) de uma posicao em casas.
func mundo_de(p: Vector2) -> Vector2:
	return _eixos * p


## Casa de uma posicao em casas (a casa cujo centro esta mais perto).
func casa_de(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.y))


## Direcao na tela (joystick/teclado) -> direcao no mapa, em casas, com o mesmo
## tamanho da entrada (ate 1). Assim a velocidade e medida no chao: ir para a direita
## na tela anda o mesmo numero de casas por segundo que ir para cima.
func direcao_mapa(v_tela: Vector2) -> Vector2:
	var forca := minf(v_tela.length(), 1.0)
	if forca <= 0.0:
		return Vector2.ZERO
	# os eixos do mapa nao sao perpendiculares na tela: precisa do inverso completo
	var m := _eixos.affine_inverse().basis_xform(v_tela)
	return m.normalized() * forca


# ---------------------------------------------------------------- movimento

## true se o heroi pode pisar nessa casa: no mapa, sem objeto, sem agua nem rocha.
func pode_pisar(casa: Vector2i) -> bool:
	return mapa.pode_andar(casa)


## true se o pe inteiro (os 4 cantos) cabe em casas livres com o heroi em p.
func pode_ficar(p: Vector2) -> bool:
	return mapa.cabe(p, RAIO_PE)


## Casa livre mais perto (a de menor distancia, ate RAIO_CASA_LIVRE casas; a propria, se
## livre). Usada ao nascer, ao chegar e ao voltar do desmaio: uma construcao em cima da casa
## salva ou da casa de nascer manda o heroi para o lado. Se nada servir, devolve a propria.
func casa_livre_perto(casa: Vector2i) -> Vector2i:
	var melhor := casa
	var melhor_d := INF
	for dy in range(-RAIO_CASA_LIVRE, RAIO_CASA_LIVRE + 1):
		for dx in range(-RAIO_CASA_LIVRE, RAIO_CASA_LIVRE + 1):
			var d := Vector2(dx, dy).length()
			var c := casa + Vector2i(dx, dy)
			if d < melhor_d and pode_ficar(Vector2(c)):
				melhor = c
				melhor_d = d
	return melhor


## Velocidade de andar agora (casas/s): a base com a Agilidade do personagem (ate +20%).
func velocidade_atual() -> float:
	return velocidade * Jogo.multiplicador_velocidade()


## Anda um quadro: entrada e a direcao na tela (tamanho 0 a 1), dt em segundos.
## Se bater, tenta escorregar so por um eixo do mapa de cada vez.
func passo(entrada: Vector2, dt: float) -> void:
	var m := direcao_mapa(entrada) * velocidade_atual() * dt
	if espada.golpeando:
		m *= espada.FRACAO_VELOCIDADE  # durante o golpe anda devagar e nao vira
	var antes := pos_mapa
	var dir_antes := direcao
	if m != Vector2.ZERO:
		if not espada.golpeando:
			direcao = Direcoes.reta_de(_eixos.basis_xform(m), direcao)
		pos_mapa = mapa.deslizar(pos_mapa, m, RAIO_PE)
		position = mundo_de(pos_mapa)
	# andando = saiu do lugar de verdade: empurrando contra a agua fica parado, sem piscar
	var parou := andando and pos_mapa == antes
	andando = pos_mapa != antes
	_animar((mundo_de(pos_mapa) - mundo_de(antes)).length())
	if andando or parou or direcao != dir_antes:
		_guardar()


## Parado toca sozinho; correndo passa um quadro a cada PX_POR_QUADRO de chao andado (px),
## entao o passo acompanha a velocidade (e a Agilidade). Ao virar correndo, continua no
## mesmo numero de quadro.
func _animar(px := 0.0) -> void:
	if espada.golpeando or desmaiado:
		return  # a animacao do golpe vai ate o fim
	if not andando:
		_resto_px = 0.0
		var parado := "parado_" + direcao
		if sprite.animation != parado or not sprite.is_playing():
			sprite.play(parado)
		return
	var nome := "correndo_" + direcao
	var quadro := sprite.frame if String(sprite.animation).begins_with("correndo_") else 0
	_resto_px += px
	while _resto_px >= PX_POR_QUADRO:
		_resto_px -= PX_POR_QUADRO
		quadro = (quadro + 1) % sprite.sprite_frames.get_frame_count(nome)
	if sprite.animation != nome:
		sprite.animation = nome
	sprite.pause()
	sprite.frame = quadro


# ---------------------------------------------------------------- combate

## Pede um golpe ("estocada", "horizontal", "vertical"). false se ainda em recarga.
func atacar(golpe: String) -> bool:
	if desmaiado:
		return false
	return espada.atacar(golpe)


## Vira para a direcao reta d e pede o golpe, so se ele puder sair agora: em recarga, no
## meio de outro golpe ou desmaiado nao vira nem golpeia (a espada le a direcao no comeco
## do golpe). d vazio: golpeia para onde ja olha. false se o golpe nao saiu.
func atacar_para(golpe: String, d: String) -> bool:
	if desmaiado or not ativo or not espada.pode_atacar():
		return false
	if d != "" and d != direcao:
		direcao = d
		_guardar()
	return espada.atacar(golpe)


## Mostra ou esconde o sinal do golpe forte carregado (a entrada de ataque da rua chama).
func mostrar_carga(carregado: bool) -> void:
	sinal_forte.mostrar(carregado and not desmaiado)


## Chamado pela espada quando o golpe acaba: volta para andar/parado.
func voltar_a_andar() -> void:
	_animar()


## Leva dano de um inimigo. false se estava invencivel (logo depois de apanhar).
func receber_dano(dano: int) -> bool:
	if _invencivel > 0.0 or desmaiado or Jogo.heroi.get("vida", 0) <= 0:
		return false
	var vida := Jogo.ferir_heroi(dano)
	levou_dano.emit()
	if vida <= 0:
		desmaiar()
		return true
	_invencivel = INVENCIBILIDADE
	sprite.modulate = COR_APANHOU
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, PISCA_APANHOU)
	return true


## Vida 0: para tudo, toca "morrer" e avisa (sinal desmaiou).
func desmaiar() -> void:
	if desmaiado:
		return
	espada.cancelar()
	sinal_forte.mostrar(false)
	desmaiado = true
	andando = false
	sprite.modulate = Color.WHITE
	sprite.play("morrer_" + direcao)
	desmaiou.emit()


## true durante o tempo sem levar dano depois de apanhar.
func invencivel() -> bool:
	return _invencivel > 0.0


## Atualiza Jogo.heroi so quando a casa muda, ou ao parar virado para outro lado.
## Nunca grava: so avisa o Save (marcar_mudanca).
func _guardar() -> void:
	var casa := casa_de(pos_mapa)
	var salva: Dictionary = Jogo.posicao_heroi(mapa.nome_cena())
	var dir_salva: String = salva.get("direcao", direcao)
	var casa_salva = salva.get("casa")
	var mudou_casa: bool = casa_salva == null or Vector2i(casa_salva[0], casa_salva[1]) != casa
	if mudou_casa or (not andando and dir_salva != direcao):
		# andando, a direcao muda o tempo todo: so entra quando parar
		Jogo.guardar_posicao_heroi(mapa.nome_cena(), casa, dir_salva if andando else direcao)
