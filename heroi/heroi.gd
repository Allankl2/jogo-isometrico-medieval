extends Node2D
## Heroi: o personagem que o jogador controla no modo "chao".
## Anda em 8 direcoes com o joystick (celular) ou WASD/setas (PC), bate nos objetos
## casa a casa (escorrega pelos eixos do mapa) e tem camera propria que anda com ele.
## O no fica no pe do heroi (y_sort). A posicao vai para Jogo.heroi so quando muda de
## casa ou quando para virado para outro lado; quem grava e o Save, no tempo dele.

## Casas por segundo, medidas no chao: andar na diagonal da tela ou reto da a mesma
## velocidade no mapa. Valor provisorio (o GDD nao define).
@export var velocidade := 2.5
## Meia largura do pe do heroi, em casas: os 4 cantos precisam estar em casas livres.
const RAIO_PE := 0.25
const ZOOM_CAMERA := 3.0  ## so inteiro (pixel art nitida); provisorio
const INVENCIBILIDADE := 0.5  ## s sem levar dano depois de apanhar (provisorio)
const COR_APANHOU := Color(1.0, 0.35, 0.35)
const PISCA_APANHOU := 0.15   ## s do piscar vermelho

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var camera: Camera2D = $Camera
@onready var espada: Node = $Espada  ## heroi/espada.gd: golpes e dano

var mapa: Node2D            ## base/mapa_base.gd (casas, ocupacao)
var joystick: Control       ## ui/joystick.gd (vetor de 0 a 1); pode ser null
var ativo := true           ## false no modo "torre": nao le joystick nem teclado
var pos_mapa := Vector2.ZERO  ## posicao em casas (fracionada); a casa e o arredondamento
var direcao := "sudeste"
var andando := false

var _eixos := Transform2D()  ## mapa (casas) -> mundo (pixels)
var _invencivel := 0.0      ## s que faltam sem levar dano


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
	if not direcao in preload("res://tropas/tropa.gd").DIRECOES:
		direcao = "sudeste"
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
	if not ativo:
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
	for canto in [Vector2(-RAIO_PE, -RAIO_PE), Vector2(RAIO_PE, -RAIO_PE),
			Vector2(-RAIO_PE, RAIO_PE), Vector2(RAIO_PE, RAIO_PE)]:
		if not pode_pisar(casa_de(p + canto)):
			return false
	return true


## Casa livre mais perto (procura em aneis); se nada servir, devolve a propria.
func casa_livre_perto(casa: Vector2i) -> Vector2i:
	for r in 6:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := casa + Vector2i(dx, dy)
				if pode_ficar(Vector2(c)):
					return c
	return casa


## Anda um quadro: entrada e a direcao na tela (tamanho 0 a 1), dt em segundos.
## Se bater, tenta escorregar so por um eixo do mapa de cada vez.
func passo(entrada: Vector2, dt: float) -> void:
	var m := direcao_mapa(entrada) * velocidade * dt
	if espada.golpeando:
		m *= espada.FRACAO_VELOCIDADE  # durante o golpe anda devagar e nao vira
	var parou := andando and m == Vector2.ZERO
	andando = m != Vector2.ZERO
	if andando:
		if not espada.golpeando:
			direcao = preload("res://tropas/tropa.gd").direcao_de(_eixos.basis_xform(m))
		var novo := pos_mapa + m
		if not pode_ficar(novo):
			novo = pos_mapa + Vector2(m.x, 0.0)
			if not pode_ficar(novo):
				novo = pos_mapa + Vector2(0.0, m.y)
				if not pode_ficar(novo):
					novo = pos_mapa
		pos_mapa = novo
		position = mundo_de(pos_mapa)
	_animar()
	if andando or parou:
		_guardar()


func _animar() -> void:
	if espada.golpeando:
		return  # a animacao do golpe vai ate o fim
	var nome := "%s_%s" % ["andar" if andando else "parado", direcao]
	if sprite.animation != nome or not sprite.is_playing():
		sprite.play(nome)


# ---------------------------------------------------------------- combate

## Pede um golpe ("estocada", "horizontal", "vertical"). false se ainda em recarga.
func atacar(golpe: String) -> bool:
	return espada.atacar(golpe)


## Chamado pela espada quando o golpe acaba: volta para andar/parado.
func voltar_a_andar() -> void:
	_animar()


## Leva dano de um inimigo. false se estava invencivel (logo depois de apanhar).
func receber_dano(dano: int) -> bool:
	if _invencivel > 0.0 or Jogo.heroi.get("vida", 0) <= 0:
		return false
	Jogo.ferir_heroi(dano)
	_invencivel = INVENCIBILIDADE
	sprite.modulate = COR_APANHOU
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, PISCA_APANHOU)
	return true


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
