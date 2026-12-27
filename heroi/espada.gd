extends Node
## Espada do heroi: faz os golpes (estocada, horizontal, vertical), acha quem a area
## acerta e aplica dano e empurrao, com os efeitos de impacto.
##
## A "luz da espada" protege: enquanto o rastro esta na tela (quadros 2 a 4 do golpe),
## todo inimigo que esta ou entra na area leva o golpe (uma vez por golpe) e e empurrado.
## Na estocada (sem rastro) a area so machuca no quadro 2.
##
## Inimigo = no no grupo "inimigos" com: pos_mapa (Vector2, casas), esta_vivo() -> bool
## e receber_golpe(dano: int, empurrao: Vector2) (empurrao em casas, no mapa).
##
## Lote F1: no ultimo quadro de dano, se o golpe nao acertou inimigo, o mapa que sabe bater na
## natureza (so o mundo grande: bater_na_natureza) conta 1 batida na arvore ou pedra mais perto
## dentro da area. Uma vez por golpe.

signal golpe_comecou(golpe: String)
signal acertou(alvo: Node, dano: int)

const Direcoes := preload("res://heroi/direcoes.gd")
const Golpes := preload("res://combate/golpes.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")

const EMPURRAO := 0.3             ## casas que o inimigo anda para tras (provisorio)
const FRACAO_VELOCIDADE := 0.3    ## o heroi anda a 30% durante o golpe
const PAUSA_IMPACTO := 0.05       ## s de "hitstop" (tempo do jogo quase parado)
const ESCALA_PAUSA := 0.05        ## Engine.time_scale durante a pausa
const TREMIDA_PX := 2.0           ## tremida da camera no golpe vertical (px do mundo)
const TREMIDA_S := 0.12
const PE_RASTRO := Vector2(24, 40)  ## pe do heroi no quadro do rastro (assets/LISTA.md)
## A luz da espada (rastro) ainda nao tem arte de cima: fica escondida (decisao do Allan,
## etapa 2). O dano nao muda: ele sai da area do golpe nos quadros de dano.
const RASTRO_LIGADO := false

@onready var heroi: Node2D = get_parent()
@onready var sprite: AnimatedSprite2D = $"../Sprite"
@onready var camera: Camera2D = $"../Camera"
@onready var rastro: Sprite2D = $"../Rastro"

var golpe := ""          ## golpe em andamento ("" = nenhum)
var golpeando := false
var relogio := 0.0       ## s de jogo desde o comeco (a recarga conta por aqui)
var pronto_em := 0.0     ## relogio em que pode atacar de novo
var _frente := Vector2.RIGHT
var _atingidos: Array = []
var _bateu := false      ## lote F1: este golpe ja contou a batida na natureza
var _quadro := -1
var _texturas_rastro := {}


func _ready() -> void:
	rastro.hide()
	rastro.centered = false
	rastro.offset = -PE_RASTRO
	rastro.hframes = 3
	sprite.frame_changed.connect(_ao_mudar_quadro)
	sprite.animation_finished.connect(_terminar)
	sprite.animation_looped.connect(_ao_repetir)


func _process(delta: float) -> void:
	relogio += delta
	if golpeando and _quadro in Golpes.GOLPES[golpe].quadros_dano:
		_acertar()  # a luz da espada pega quem entra na area


## Dano do golpe com a Forca do personagem (arredondado): 1,00 a 1,30 vezes o da tabela.
func dano_de(nome: String) -> int:
	return roundi(Golpes.GOLPES[nome].dano * Jogo.multiplicador_dano())


## Recarga do golpe com a Agilidade do personagem: 1,00 a 0,80 vezes a da tabela.
func recarga_de(nome: String) -> float:
	return Golpes.GOLPES[nome].recarga * Jogo.multiplicador_recarga()


## true se a recarga acabou e nao ha golpe em andamento.
func pode_atacar() -> bool:
	return not golpeando and relogio >= pronto_em


## Comeca um golpe na direcao em que o heroi olha. Devolve false se nao pode agora.
func atacar(nome: String) -> bool:
	if not Golpes.GOLPES.has(nome) or not pode_atacar() or not heroi.ativo:
		return false
	var g: Dictionary = Golpes.GOLPES[nome]
	golpe = nome
	golpeando = true
	pronto_em = relogio + recarga_de(nome)
	_frente = Golpes.FRENTE.get(heroi.direcao, Vector2.RIGHT)
	_atingidos.clear()
	_bateu = false
	_quadro = -1
	sprite.play(animacao_de(nome, heroi.direcao))
	sprite.frame = 0
	_preparar_rastro(g.rastro)
	processar_quadro(0)
	golpe_comecou.emit(nome)
	return true


## O que acontece em cada quadro do golpe: dano na janela e quadro do rastro.
## Publico para os testes poderem andar quadro a quadro.
func processar_quadro(quadro: int) -> void:
	if not golpeando:
		return
	_quadro = quadro
	var g: Dictionary = Golpes.GOLPES[golpe]
	if g.rastro != "" and RASTRO_LIGADO:
		rastro.visible = quadro >= 1 and quadro <= 3
		if rastro.visible:
			rastro.frame = quadro - 1
	if quadro in g.quadros_dano:
		_acertar()
		if quadro == g.quadros_dano.max() and not _bateu and _atingidos.is_empty():
			_bater_natureza()


## Lote F1: o golpe nao acertou inimigo; o mapa do mundo grande conta a batida na natureza.
func _bater_natureza() -> void:
	_bateu = true
	var m: Node = heroi.mapa
	if m != null and m.has_method("bater_na_natureza"):
		m.bater_na_natureza(golpe, heroi.pos_mapa, _frente)


## Interrompe o golpe (ex.: o heroi desmaiou ou saiu do modo chao).
func cancelar() -> void:
	_terminar()


func _ao_mudar_quadro() -> void:
	if golpeando:
		processar_quadro(sprite.frame)


func _ao_repetir() -> void:
	if golpeando:
		_terminar()  # estocada: a animacao "atacar" repete; um ciclo e um golpe


func _terminar() -> void:
	if not golpeando:
		return
	golpeando = false
	golpe = ""
	_quadro = -1
	rastro.hide()
	heroi.voltar_a_andar()


## Animacao do golpe na direcao reta d: a tira "ataque_<direcao>" do heroi de cima.
static func animacao_de(nome: String, d: String) -> String:
	return "%s_%s" % [Golpes.GOLPES[nome].animacao, d]


## Arquivo do rastro (luz da espada) do golpe tipo, com o heroi olhando para a direcao reta d.
static func caminho_rastro(tipo: String, d: String) -> String:
	return "res://assets/efeitos/rastro_%s_%s.png" % [tipo, Direcoes.arte(d)]


func _preparar_rastro(tipo: String) -> void:
	rastro.hide()
	if tipo == "" or not RASTRO_LIGADO:
		return
	var caminho := caminho_rastro(tipo, heroi.direcao)
	if not _texturas_rastro.has(caminho):
		_texturas_rastro[caminho] = load(caminho)
	rastro.texture = _texturas_rastro[caminho]
	# de costas (olhando para cima) o rastro fica atras do heroi
	var atras: bool = heroi.direcao == "cima"
	heroi.move_child(rastro, 0 if atras else heroi.get_child_count() - 1)


## Inimigos vivos que a area acerta agora e que ainda nao levaram este golpe.
func _acertar() -> void:
	var g: Dictionary = Golpes.GOLPES[golpe]
	var vagas: int = g.max_alvos - _atingidos.size()
	if vagas <= 0:
		return
	var candidatos := []
	var posicoes := []
	for n in heroi.get_tree().get_nodes_in_group("inimigos"):
		if n in _atingidos or not n.esta_vivo():
			continue
		candidatos.append(n)
		posicoes.append(n.pos_mapa)
	if candidatos.is_empty():
		return
	var escolhidos := Golpes.escolher_alvos(golpe, heroi.pos_mapa, _frente, posicoes, vagas)
	for i in escolhidos:
		var alvo: Node = candidatos[i]
		_atingidos.append(alvo)
		var para_tras: Vector2 = (alvo.pos_mapa - heroi.pos_mapa)
		para_tras = (para_tras.normalized() if para_tras.length() > 0.01 else _frente) * EMPURRAO
		var dano := dano_de(golpe)
		alvo.receber_golpe(dano, para_tras)
		if alvo is Node2D and heroi.mapa != null:
			NumeroDano.mostrar(heroi.mapa, alvo.global_position + Vector2(0, -22), dano)
		acertou.emit(alvo, dano)
	if not escolhidos.is_empty():
		_pausa_impacto()
		if golpe == Golpes.VERTICAL:
			_tremer_camera()


func _pausa_impacto() -> void:
	if Engine.time_scale < 1.0:
		return  # ja esta numa pausa
	Engine.time_scale = ESCALA_PAUSA
	# o timer ignora o time_scale (ultimo parametro) para durar 50 ms de verdade
	heroi.get_tree().create_timer(PAUSA_IMPACTO, true, false, true).timeout.connect(
		func(): Engine.time_scale = 1.0)


func _tremer_camera() -> void:
	var cam: Camera2D = camera
	var t := cam.create_tween().set_ignore_time_scale(true)
	for i in 4:
		t.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * TREMIDA_PX,
			TREMIDA_S / 5.0)
	t.tween_property(cam, "offset", Vector2.ZERO, TREMIDA_S / 5.0)
