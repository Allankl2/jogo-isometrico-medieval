extends Node2D
## Goblin da rua. Maquina de estados simples (enum + match):
## parado/vagando perto de onde nasceu -> perseguir (heroi a ate 5 casas) -> atacar
## (a 1 casa, se o bando deixar: no maximo 2 atacam juntos) -> voltar (heroi a mais de
## 9 casas) -> morrer (some depois de 1 s). Procura o heroi a cada 0,2 s, em horarios
## alternados entre os goblins. Anda direto, com a colisao do mapa (escorrega).
## Numeros da ficha tropas/fichas/goblin.tres (so leitura: a vida e copiada).
## E inimigo da espada: grupo "inimigos", pos_mapa, esta_vivo(), receber_golpe().
## Lote D5: o goblin da noite (da_noite) persegue o heroi desde que nasce e nao desiste pela
## distancia.

signal morreu(goblin: Node2D)

enum Estado { PARADO, VAGANDO, PERSEGUIR, ATACAR, VOLTAR, MORRER }

const FICHA := preload("res://tropas/fichas/goblin.tres")
const Tropa := preload("res://tropas/tropa.gd")
const DISTANCIA_VER := 5.0       ## casas: comeca a perseguir
const DISTANCIA_DESISTIR := 9.0  ## casas: volta para casa
const DISTANCIA_ESPERA := 1.8    ## sem vez de atacar, espera em volta a essa distancia
const FOLGA_ALCANCE := 0.3       ## o golpe ainda pega se o heroi se afastou um pouco
const RAIO_VAGAR := 3            ## casas em volta do ponto onde nasceu
const FRACAO_VAGAR := 0.5        ## vagando anda a metade da velocidade
const ESPERA_MIN := 1.0          ## s parado antes de vagar
const ESPERA_MAX := 3.0
const INTERVALO_BUSCA := 0.2     ## s entre olhadas para o heroi
const TEMPO_SUMIR := 1.0         ## s depois de morrer
const RAIO_PE := 0.25
const AFASTAR_OUTROS := 0.6      ## casas: goblins nao ficam um em cima do outro
const COR_GOLPE := Color(3.0, 3.0, 3.0)  ## pisca em branco ao levar golpe
const PISCA_GOLPE := 0.12
const QUADRO_DANO := 1           ## quadro 2 da animacao "atacar"

@onready var sprite: AnimatedSprite2D = $Sprite

var mapa: Node2D
var heroi: Node2D
var bando: Node                  ## inimigos/gerador_goblins.gd (vez de atacar)
var da_noite := false            ## lote D5: goblin da noite (contagem propria no bando)
var estado := Estado.PARADO
var pos_mapa := Vector2.ZERO
var origem := Vector2.ZERO
var direcao := "sudoeste"
var vida := 0
var velocidade := 0.0            ## casas por segundo (da ficha)
var _busca := 0.0
var _espera := 0.0
var _destino := Vector2.ZERO
var _atacando := false
var _proximo_ataque := 0.0
var _relogio := 0.0


## Liga ao mapa e ao heroi e poe na casa. atraso_busca: alterna os horarios de busca.
func configurar(m: Node2D, h: Node2D, b: Node, casa: Vector2i, atraso_busca: float) -> void:
	mapa = m
	heroi = h
	bando = b
	pos_mapa = Vector2(casa)
	origem = pos_mapa
	vida = FICHA.vida
	velocidade = FICHA.velocidade
	_busca = atraso_busca
	_espera = randf_range(ESPERA_MIN, ESPERA_MAX)
	position = mapa.mundo_de(pos_mapa)
	if da_noite:
		estado = Estado.PERSEGUIR  # vai atras do heroi desde que nasce
	add_to_group("inimigos")


func _ready() -> void:
	sprite.sprite_frames = FICHA.animacoes
	sprite.frame_changed.connect(_ao_mudar_quadro)
	sprite.animation_looped.connect(_ao_repetir)
	_animar("parado")


func esta_vivo() -> bool:
	return estado != Estado.MORRER


func _process(delta: float) -> void:
	if estado == Estado.MORRER or mapa == null:
		return
	_relogio += delta
	_busca -= delta
	if _busca <= 0.0:
		_busca += INTERVALO_BUSCA
		pensar()
	_agir(delta)


## Decide o estado olhando o heroi (no maximo a cada 0,2 s). Publico para os testes.
func pensar() -> void:
	if estado == Estado.MORRER:
		return
	var d := _distancia_heroi()
	var alcance: float = FICHA.alcance
	match estado:
		Estado.PARADO, Estado.VAGANDO:
			if d <= DISTANCIA_VER or (da_noite and d < INF):
				estado = Estado.PERSEGUIR
		Estado.PERSEGUIR:
			if d > DISTANCIA_DESISTIR and not da_noite:
				_voltar()
			elif d <= alcance + 0.1 and bando.pedir_vez(self):
				estado = Estado.ATACAR
		Estado.ATACAR:
			if d > alcance + FOLGA_ALCANCE + 0.2:
				bando.soltar_vez(self)
				estado = Estado.PERSEGUIR
		Estado.VOLTAR:
			if d <= DISTANCIA_VER:
				estado = Estado.PERSEGUIR
			elif pos_mapa.distance_to(origem) < 0.3:
				estado = Estado.PARADO
				_espera = randf_range(ESPERA_MIN, ESPERA_MAX)


func _agir(delta: float) -> void:
	match estado:
		Estado.PARADO:
			_animar("parado")
			_espera -= delta
			if _espera <= 0.0:
				_escolher_passeio()
		Estado.VAGANDO:
			if _andar_ate(_destino, velocidade * FRACAO_VAGAR * delta, 0.1):
				estado = Estado.PARADO
				_espera = randf_range(ESPERA_MIN, ESPERA_MAX)
		Estado.PERSEGUIR:
			var parar: float = FICHA.alcance * 0.9 if bando.tem_vez(self) or bando.vagas() > 0 else DISTANCIA_ESPERA
			if _andar_ate(heroi.pos_mapa, velocidade * delta, parar):
				_olhar(heroi.pos_mapa)
				_animar("parado")
		Estado.ATACAR:
			_olhar(heroi.pos_mapa)
			if not _atacando and _relogio >= _proximo_ataque and _heroi_de_pe():
				_atacando = true
				_proximo_ataque = _relogio + FICHA.intervalo_ataque
				_animar("atacar", true)
			elif not _atacando:
				_animar("parado")
		Estado.VOLTAR:
			_andar_ate(origem, velocidade * delta, 0.1)


## Anda em direcao a "alvo" ate ficar a "parar" casas. true se ja chegou.
func _andar_ate(alvo: Vector2, passo: float, parar: float) -> bool:
	var falta := alvo - pos_mapa
	if falta.length() <= parar:
		return true
	var m := falta.normalized() * minf(passo, falta.length() - parar)
	m += _afastar_dos_outros() * passo
	var novo: Vector2 = mapa.deslizar(pos_mapa, m, RAIO_PE, true)
	if novo == pos_mapa:
		if estado == Estado.VAGANDO:
			return true  # bateu: desiste do passeio
	pos_mapa = novo
	position = mapa.mundo_de(pos_mapa)
	_olhar(pos_mapa + m)
	_animar("andar")
	return false


func _afastar_dos_outros() -> Vector2:
	var f := Vector2.ZERO
	for g in get_tree().get_nodes_in_group("inimigos"):
		if g == self:
			continue
		var d: Vector2 = pos_mapa - g.pos_mapa
		if d.length() < AFASTAR_OUTROS and d.length() > 0.001:
			f += d.normalized() * (AFASTAR_OUTROS - d.length()) / AFASTAR_OUTROS
	return f


func _escolher_passeio() -> void:
	for i in 8:
		var c := Vector2(roundi(origem.x) + randi_range(-RAIO_VAGAR, RAIO_VAGAR),
			roundi(origem.y) + randi_range(-RAIO_VAGAR, RAIO_VAGAR))
		if mapa.cabe(c, RAIO_PE, true):
			_destino = c
			estado = Estado.VAGANDO
			return
	_espera = ESPERA_MIN


func _voltar() -> void:
	bando.soltar_vez(self)
	_atacando = false
	estado = Estado.VOLTAR


func _distancia_heroi() -> float:
	if heroi == null or not _heroi_de_pe():
		return INF
	return pos_mapa.distance_to(heroi.pos_mapa)


func _heroi_de_pe() -> bool:
	return heroi != null and not heroi.desmaiado


func _olhar(ponto: Vector2) -> void:
	var tela: Vector2 = mapa.mundo_de(ponto) - mapa.mundo_de(pos_mapa)
	if tela.length() > 0.01:
		direcao = preload("res://tropas/tropa.gd").direcao_de(tela, direcao)


func _animar(nome: String, reiniciar := false) -> void:
	var anim := "%s_%s" % [nome, direcao]
	sprite.speed_scale = 1.0
	if nome == "andar":
		var vel: float = velocidade * (FRACAO_VAGAR if estado == Estado.VAGANDO else 1.0)
		sprite.speed_scale = Tropa.ritmo_andar("goblin", vel, mapa.mundo_de(Vector2.RIGHT).distance_to(mapa.mundo_de(Vector2.ZERO)),
			sprite.sprite_frames.get_animation_speed(anim))
	if reiniciar or sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)
		if reiniciar:
			sprite.frame = 0


## Dano no quadro 2 do ataque, se o heroi ainda esta perto. Publico para os testes.
func _ao_mudar_quadro() -> void:
	if _atacando and sprite.frame == QUADRO_DANO:
		golpear_heroi()


## Tenta ferir o heroi (quadro de dano do ataque). true se acertou.
func golpear_heroi() -> bool:
	if estado != Estado.ATACAR or not _heroi_de_pe() or (bando != null and bando.parados):
		return false
	if pos_mapa.distance_to(heroi.pos_mapa) > FICHA.alcance + FOLGA_ALCANCE:
		return false
	return heroi.receber_dano(FICHA.dano)


func _ao_repetir() -> void:
	if _atacando:
		_atacando = false  # um ataque = uma volta da animacao
		_animar("parado")


## A espada acertou: perde vida, pisca em branco, e empurrado (com colisao) e passa a
## perseguir. Com vida 0, morre.
func receber_golpe(dano: int, empurrao: Vector2) -> void:
	if estado == Estado.MORRER:
		return
	vida = maxi(vida - dano, 0)
	sprite.modulate = COR_GOLPE
	create_tween().tween_property(sprite, "modulate", Color.WHITE, PISCA_GOLPE)
	pos_mapa = mapa.deslizar(pos_mapa, empurrao, RAIO_PE, true)
	position = mapa.mundo_de(pos_mapa)
	if vida <= 0:
		morrer()
	elif estado != Estado.ATACAR:
		estado = Estado.PERSEGUIR


func morrer() -> void:
	if estado == Estado.MORRER:
		return
	estado = Estado.MORRER
	_atacando = false
	bando.soltar_vez(self)
	remove_from_group("inimigos")
	_animar("morrer", true)
	morreu.emit(self)
	get_tree().create_timer(TEMPO_SUMIR).timeout.connect(queue_free)
