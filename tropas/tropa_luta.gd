extends Node2D
## Tropa que luta sozinha (Etapa 3, lote T4). Por enquanto so na arena de teste
## (testes/cenas/arena_tropas.gd): o jogador ve a luta so na Etapa 4 (batalha).
## Maquina de estados (enum + match): parado -> andar ate o inimigo vivo mais perto que ela
## ve (Luta.VISAO) -> atacar quando esta no alcance da ficha -> morrer com vida 0.
## O golpe sai num quadro da animacao "atacar" (sinal frame_changed, Luta.QUADRO_DANO), uma
## vez por ataque, e so se o alvo ainda esta vivo: duas tropas matando o mesmo inimigo no
## mesmo quadro nao dao dano duplo. O mago acerta tambem quem esta em volta do alvo
## (Luta.RAIO_AREA_MAGO). O arqueiro so da o dano (ainda nao ha arte da flecha).
## A ficha (DadosTropa) e SO LEITURA: a vida atual fica aqui (copiada na hora de configurar).
## A animacao anda pelo passar() (nao toca sozinha), com o tempo do quadro limitado a
## Luta.PASSO_MAXIMO: um Alt+Tab nao vira varias voltas da animacao (golpes a mais).
## O mapa (a arena) da: mundo_de(), deslizar(), inimigos() e tropas().

signal morreu(tropa: Node2D)

enum Estado { PARADO, ANDAR, ATACAR, MORRER }

const Luta := preload("res://combate/luta_tropas.gd")
const Tropa := preload("res://tropas/tropa.gd")
const PE := Vector2(11, 21)   ## ponto de apoio das tropas mini (assets/LISTA.md)

var ficha: DadosTropa
var mapa: Node2D
var sprite: AnimatedSprite2D
var vida := 0
var pos_mapa := Vector2.ZERO
var estado := Estado.PARADO
var direcao := "sudeste"
var alvo: Node = null
var golpes_dados := 0          ## golpes que sairam (testes)
var _relogio := 0.0
var _proximo_ataque := 0.0
var _atacando := false
var _golpe_pendente := false   ## o golpe deste ataque ainda nao saiu
var _tempo_quadro := 0.0       ## fracao do proximo quadro da animacao
var _velocidade := 0.0         ## casas por segundo (da ficha)


## Liga ao mapa e poe na casa. A vida comeca igual a da ficha (copiada).
func configurar(m: Node2D, f: DadosTropa, casa: Vector2) -> void:
	mapa = m
	ficha = f
	vida = f.vida
	pos_mapa = casa
	_velocidade = f.velocidade
	sprite = AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.centered = false
	sprite.offset = -PE
	sprite.sprite_frames = f.animacoes
	add_child(sprite)
	sprite.frame_changed.connect(_ao_mudar_quadro)
	add_to_group("tropas")
	position = mapa.mundo_de(pos_mapa)
	_animar("parado")


func esta_viva() -> bool:
	return estado != Estado.MORRER


## Anda a tropa dt segundos (no maximo Luta.PASSO_MAXIMO de uma vez).
func passar(dt: float) -> void:
	var passo := minf(dt, Luta.PASSO_MAXIMO)
	if estado != Estado.MORRER:
		_relogio += passo
		_pensar()
		_agir(passo)
	_avancar_animacao(passo)


func _process(delta: float) -> void:
	passar(delta)


## Escolhe o alvo: fica com o atual enquanto ele esta vivo e a vista; senao, o mais perto.
func _pensar() -> void:
	var ve: bool = alvo != null and is_instance_valid(alvo) and alvo.esta_vivo() \
		and pos_mapa.distance_to(alvo.pos_mapa) <= Luta.VISAO
	if not ve:
		alvo = Luta.mais_perto(pos_mapa, mapa.inimigos(), Luta.VISAO)


func _agir(passo: float) -> void:
	if alvo == null:
		estado = Estado.PARADO
		if not _atacando:
			_animar("parado")
		return
	var d: float = pos_mapa.distance_to(alvo.pos_mapa)
	match estado:
		Estado.PARADO, Estado.ANDAR:
			if d <= ficha.alcance:
				estado = Estado.ATACAR
			else:
				estado = Estado.ANDAR
				_andar_ate(alvo.pos_mapa, _velocidade * passo, ficha.alcance * Luta.PARAR_NO_ALCANCE)
		Estado.ATACAR:
			if d > ficha.alcance + Luta.FOLGA_ALCANCE and not _atacando:
				estado = Estado.ANDAR
			elif not _atacando:
				_olhar(alvo.pos_mapa)
				if _relogio >= _proximo_ataque:
					_comecar_ataque()
				else:
					_animar("parado")


func _andar_ate(ponto: Vector2, passo: float, parar: float) -> void:
	var falta := ponto - pos_mapa
	if falta.length() <= parar:
		return
	var m := falta.normalized() * minf(passo, falta.length() - parar)
	m += _afastar_das_outras() * passo
	pos_mapa = mapa.deslizar(pos_mapa, m, Luta.RAIO_PE)
	position = mapa.mundo_de(pos_mapa)
	_olhar(pos_mapa + m)
	_animar("andar")


func _afastar_das_outras() -> Vector2:
	var f := Vector2.ZERO
	for t in mapa.tropas():
		if t == self or not t.esta_viva():
			continue
		var d: Vector2 = pos_mapa - t.pos_mapa
		if d.length() < Luta.AFASTAR_OUTRAS and d.length() > 0.001:
			f += d.normalized() * (Luta.AFASTAR_OUTRAS - d.length()) / Luta.AFASTAR_OUTRAS
	return f


func _comecar_ataque() -> void:
	_atacando = true
	_golpe_pendente = true
	_proximo_ataque = _relogio + ficha.intervalo_ataque
	_animar("atacar", true)


## Quadro do golpe: sai uma vez por ataque.
func _ao_mudar_quadro() -> void:
	if _atacando and _golpe_pendente and sprite.frame == Luta.QUADRO_DANO:
		_golpe_pendente = false
		_golpear()


## O golpe: so em alvo vivo (outra tropa pode ter matado no mesmo quadro) e ainda no alcance.
func _golpear() -> void:
	if alvo == null or not is_instance_valid(alvo) or not alvo.esta_vivo():
		return
	if pos_mapa.distance_to(alvo.pos_mapa) > ficha.alcance + Luta.FOLGA_ALCANCE:
		return
	var centro: Vector2 = alvo.pos_mapa
	if ficha.id in Luta.TIPOS_AREA:
		for e in Luta.alvos_da_area(centro, mapa.inimigos()):
			e.receber_golpe(ficha.dano, Vector2.ZERO)
	else:
		alvo.receber_golpe(ficha.dano, Vector2.ZERO)
	golpes_dados += 1


## Fim de uma volta da animacao "atacar" = fim do ataque. Se o intervalo ja passou e o
## alvo continua vivo no alcance, o proximo ataque emenda (a animacao continua).
func _ao_repetir() -> void:
	_atacando = false
	_golpe_pendente = false
	if estado == Estado.ATACAR and _relogio >= _proximo_ataque and alvo != null \
			and is_instance_valid(alvo) and alvo.esta_vivo() \
			and pos_mapa.distance_to(alvo.pos_mapa) <= ficha.alcance:
		_comecar_ataque()
	else:
		_animar("parado")


## Apanha: perde vida (a da tropa, nunca a da ficha). Com vida 0, morre. true se doeu.
func receber_dano(dano: int) -> bool:
	if estado == Estado.MORRER:
		return false
	vida = maxi(vida - dano, 0)
	if vida <= 0:
		morrer()
	return true


func morrer() -> void:
	if estado == Estado.MORRER:
		return
	estado = Estado.MORRER
	_atacando = false
	_golpe_pendente = false
	alvo = null
	remove_from_group("tropas")
	_animar("morrer", true)
	morreu.emit(self)


func _olhar(ponto: Vector2) -> void:
	var tela: Vector2 = mapa.mundo_de(ponto) - mapa.mundo_de(pos_mapa)
	if tela.length() > 0.01:
		direcao = Tropa.direcao_de(tela, direcao)


## Troca a animacao (no quadro 0). reiniciar: volta a mesma animacao para o quadro 0 sem
## perder o tempo que sobrou (o ataque seguinte emenda no anterior).
func _animar(nome: String, reiniciar := false) -> void:
	var anim := "%s_%s" % [nome, direcao]
	if sprite.animation != anim:
		sprite.animation = anim
		sprite.frame = 0
		_tempo_quadro = 0.0
	elif reiniciar:
		sprite.frame = 0


## A animacao anda pelo tempo do passar() (quadros por segundo da propria animacao).
func _avancar_animacao(passo: float) -> void:
	var escala := 1.0
	if String(sprite.animation).begins_with("andar_"):
		escala = Tropa.ritmo_andar(ficha.id, _velocidade, mapa.mundo_de(Vector2.RIGHT).distance_to(mapa.mundo_de(Vector2.ZERO)),
			sprite.sprite_frames.get_animation_speed(sprite.animation))
	_tempo_quadro += passo * sprite.sprite_frames.get_animation_speed(sprite.animation) * escala
	while _tempo_quadro >= 1.0:
		_tempo_quadro -= 1.0
		var anim := sprite.animation
		var n := sprite.sprite_frames.get_frame_count(anim)
		if sprite.frame + 1 < n:
			sprite.frame += 1
		elif sprite.sprite_frames.get_animation_loop(anim):
			sprite.frame = 0
			if String(anim).begins_with("atacar"):
				_ao_repetir()
		else:
			_tempo_quadro = 0.0
			return
