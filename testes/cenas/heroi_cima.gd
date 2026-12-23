extends Node2D
## Heroi da visao de cima na cena de teste (lote T2): anda em casas na grade quadrada,
## com as 4 direcoes retas da arte nova (baixo, cima, direita, esquerda). Direita no
## teclado/joystick = direita na tela = +x no mapa. No APK medidor (lote T3) anda com o
## dedo, pelo joystick da tela. O jogo de verdade nao usa este script.

const DIRECOES := ["baixo", "cima", "direita", "esquerda"]
const PE := Vector2(32, 55)    ## ponto de apoio (pe) no quadro 64x64 (arte recebida pronta)
const VELOCIDADE := 1.7        ## casas por segundo, 54,4 px/s (so na cena de teste; provisorio)
const CASA_PX := 32.0          ## pixels de lado da casa
## Correndo: 10 quadros por segundo na velocidade cheia, ou seja, um quadro a cada 5,44 px de
## chao andado de verdade (meio joystick ou escorregando na parede: mais devagar). Provisorio.
const QUADROS_POR_S_CORRENDO := 10.0  ## o ritmo informado por quem desenhou a corrida
const PX_POR_QUADRO := VELOCIDADE * CASA_PX / QUADROS_POR_S_CORRENDO
const RAIO := 0.3              ## meia largura do corpo, em casas (provisorio)
## Folga para trocar de direcao na diagonal: so troca quando um eixo passa o outro por
## mais de 25% (uns 51 graus contra 39). Assim o joystick perto dos 45 graus nao fica
## trocando de animacao a cada quadro. Provisorio.
const FOLGA_DIRECAO := 0.25

var mapa: Node2D
var pos_mapa := Vector2.ZERO   ## posicao em casas (fracionada)
var direcao := "baixo"
var atacando := false
var sprite: AnimatedSprite2D
var joystick: Control         ## joystick da tela (null = so o teclado)
var _resto_px := 0.0          ## chao andado desde o ultimo quadro da corrida


## Liga o heroi ao mapa e poe na casa.
func configurar(m: Node2D, casa: Vector2i) -> void:
	mapa = m
	sprite = get_node("Sprite")
	if not sprite.animation_finished.is_connected(_ao_terminar):
		sprite.animation_finished.connect(_ao_terminar)
	pos_mapa = Vector2(casa)
	position = mapa.mundo_de(pos_mapa)
	_animar(false)


func _process(delta: float) -> void:
	if mapa == null:
		return
	var entrada := Input.get_vector("heroi_esquerda", "heroi_direita", "heroi_cima", "heroi_baixo")
	if joystick != null and joystick.vetor != Vector2.ZERO:
		entrada = joystick.vetor
	passo(entrada, delta)


## Casa em que esta a posicao p (o medidor usa para anotar a casa do heroi).
func casa_de(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.y))


## Direcao da animacao para a entrada v (tela = mapa), partindo da direcao atual. Na
## diagonal, sem um eixo passar o outro com folga, fica a atual (se ela ainda aponta para
## o lado da entrada).
static func direcao_de(v: Vector2, atual: String) -> String:
	if v == Vector2.ZERO:
		return atual
	var horizontal := "direita" if v.x > 0.0 else "esquerda"
	var vertical := "baixo" if v.y > 0.0 else "cima"
	if absf(v.x) > absf(v.y) * (1.0 + FOLGA_DIRECAO):
		return horizontal
	if absf(v.y) > absf(v.x) * (1.0 + FOLGA_DIRECAO):
		return vertical
	if atual == horizontal or atual == vertical:
		return atual
	return horizontal if absf(v.x) >= absf(v.y) else vertical


## Anda com a entrada (tamanho ate 1) por dt segundos, com colisao: se bater, escorrega
## por um eixo so. Atualiza a direcao e a animacao.
func passo(entrada: Vector2, dt: float) -> void:
	if entrada.length() > 1.0:
		entrada = entrada.normalized()
	direcao = direcao_de(entrada, direcao)
	var m := entrada * VELOCIDADE * dt
	var antes := pos_mapa
	for tentativa in [m, Vector2(m.x, 0.0), Vector2(0.0, m.y)]:
		if tentativa != Vector2.ZERO and cabe(pos_mapa + tentativa):
			pos_mapa += tentativa
			break
	position = mapa.mundo_de(pos_mapa)
	var andou_px := (pos_mapa - antes).length() * CASA_PX
	_animar(andou_px > 0.0, andou_px)


## true se o corpo cabe em p: os 4 cantos em casas onde se pode andar.
func cabe(p: Vector2) -> bool:
	for canto in [Vector2(-RAIO, -RAIO), Vector2(RAIO, -RAIO), Vector2(-RAIO, RAIO), Vector2(RAIO, RAIO)]:
		if not mapa.pode_andar(Vector2i(roundi(p.x + canto.x), roundi(p.y + canto.y))):
			return false
	return true


## Golpe na direcao atual (a animacao de ataque roda uma vez e volta).
func atacar() -> void:
	atacando = true
	sprite.play("ataque_" + direcao)


## Parado toca sozinho; correndo passa um quadro a cada PX_POR_QUADRO de chao andado (px)
## e, ao virar correndo, continua no mesmo numero de quadro.
func _animar(andando: bool, px := 0.0) -> void:
	if atacando:
		return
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


func _ao_terminar() -> void:
	if atacando:
		atacando = false
		_animar(false)
