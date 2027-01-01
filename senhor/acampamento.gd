extends Node
## Lote L1: o acampamento do senhor da floresta no mundo grande (GDD rev 287). O estado e do Jogo
## (Jogo.senhor, no save); aqui so os desenhos e o que acontece na tela. O mapa do mundo cria
## este no no _ready, logo depois de montar a vila (as casas do acampamento ficam sem arvore).
## - Lugar: em volta do ponto de nascer (o heroi acorda ao lado do senhor), a fogueira 2x2 e o
##   senhor numa casa (LUGARES, o primeiro que cabe em terra; nada na casa do heroi). Sempre o
##   mesmo lugar para o mesmo mundo: nao vai para o save.
## - A fogueira do acampamento nao e a da vila: nao e construcao do Jogo, nao tem botao Construir
##   e nao ilumina a noite (a luz da noite e so da vila).
## - Perto do senhor (DISTANCIA_FALA) aparece a fala dele (senhor/falas.gd), trocando a cada
##   SEGUNDOS_POR_FALA; ela fica por cima do escuro da noite.
## - Fim dos 3 dias (Jogo.conferir_senhor, no relogio e a cada segundo): "+ Machado velho" em cima
##   do heroi e a despedida. Na despedida e "partindo" (fundou antes), o senhor e a fogueira somem
##   na primeira vez que o senhor sai da tela; partindo, fica o bilhete no lugar dele. Pisar perto
##   do bilhete le (o texto aparece) e da o machado velho.
## - Fundar a vila em cima do acampamento: ele some na hora e o bilhete e lido ali mesmo (a vila
##   cobre o lugar do bilhete).
## Arte provisoria: o senhor e o desenho do heroi tingido (COR_SENHOR) e a fogueira e a da vila; o
## bilhete e desenhado em codigo (senhor/bilhete.gd). Ver assets/LISTA.md.
## Numeros provisorios (o GDD nao define): as constantes marcadas.

const Falas := preload("res://senhor/falas.gd")
const Bilhete := preload("res://senhor/bilhete.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Escuro := preload("res://noite/escuro.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const ANIM_SENHOR := preload("res://heroi/heroi_cima.tres")  ## provisorio: o desenho do heroi
const ANIMACAO_SENHOR := "parado_baixo"
const PE_SENHOR := Vector2(32, 55)          ## pe do desenho do heroi (como no heroi.tscn)
const COR_SENHOR := Color(0.72, 0.62, 0.48) ## provisorio: tinge o heroi ate ter a arte do senhor
const TAMANHO_FOGUEIRA := Vector2i(2, 2)
## [canto da fogueira, casa do senhor], em casas a partir do ponto de nascer (provisorio).
const LUGARES := [
	[Vector2i(-1, -3), Vector2i(-2, 0)], [Vector2i(-1, 2), Vector2i(2, 0)],
	[Vector2i(-1, -3), Vector2i(2, 0)], [Vector2i(-1, 2), Vector2i(-2, 0)],
]
const DISTANCIA_FALA := 3.0       ## casas do heroi ao senhor para a fala aparecer (provisorio)
const DISTANCIA_BILHETE := 1.0    ## casas do heroi ao bilhete para ler (provisorio)
const SEGUNDOS_POR_FALA := 4      ## a fala troca a cada N segundos (provisorio)
const SEGUNDOS_BILHETE := 8.0     ## tempo do texto do bilhete na tela (provisorio)
const MARGEM_TELA := 48.0         ## px alem da borda: so "saiu da tela" depois disto
const ALTURA_FALA := -64.0        ## px do mundo acima do pe do senhor
const ALTURA_GANHO := -40.0       ## px acima do pe do heroi ("+ Machado velho")
const LARGURA_FALA := 300.0       ## px da tela
const TAMANHO_LETRA := 14
const QUADROS_SEM_CONFERIR := 2   ## ao abrir, a camera ainda nao chegou: nao confere a tela

var mapa: Node2D                  ## mundo/mapa_mundo.gd
var nascimento := Vector2i.ZERO
var lugar: Array = []             ## [canto da fogueira, casa do senhor] no mundo ([] = nao coube)
var fogueira: Sprite2D = null
var senhor: AnimatedSprite2D = null
var bilhete: Node2D = null
var camada: CanvasLayer = null    ## por cima do escuro: a fala e o texto do bilhete
var fala: Label = null
var texto_bilhete: Label = null
var indice_fala := 0
var sumiu_na_tela := 0            ## quantas vezes o senhor sumiu (os testes contam)
var _segundos := 0
var _estado := ""
var _tempo_quadro := 0.0
var _quadros := 0


## Liga ao mapa "m" com o ponto de nascer "casa_nascer" e poe o que o estado do Jogo pede.
func configurar(m: Node2D, casa_nascer: Vector2i) -> void:
	mapa = m
	nascimento = casa_nascer
	lugar = escolher_lugar(m, casa_nascer)
	_estado = Jogo.estado_senhor()
	refazer()
	Jogo.estado_mudou.connect(_ao_mudar_estado)
	Jogo.segundo_passou.connect(_a_cada_segundo)


## O primeiro de LUGARES em que a fogueira e o senhor ficam em terra (fora da agua e do mar) e fora
## da casa de nascer; [] se nenhum cabe.
static func escolher_lugar(m: Node, casa_nascer: Vector2i) -> Array:
	for l in LUGARES:
		var canto: Vector2i = casa_nascer + l[0]
		var casa_senhor: Vector2i = casa_nascer + l[1]
		if casas_de(canto, casa_senhor).all(func(k): return k != casa_nascer and not m.chao_bloqueia(k)):
			return [canto, casa_senhor]
	return []


## As casas da fogueira (2x2 a partir de "canto") e a do senhor.
static func casas_de(canto: Vector2i, casa_senhor: Vector2i) -> Array[Vector2i]:
	var l: Array[Vector2i] = []
	for y in TAMANHO_FOGUEIRA.y:
		for x in TAMANHO_FOGUEIRA.x:
			l.append(canto + Vector2i(x, y))
	l.append(casa_senhor)
	return l


## As casas do acampamento ([] se nao coube).
func casas() -> Array[Vector2i]:
	if lugar.is_empty():
		var vazia: Array[Vector2i] = []
		return vazia
	return casas_de(lugar[0], lugar[1])


## Poe ou tira o acampamento e o bilhete pelo estado do Jogo.
func refazer() -> void:
	var no_acampamento: bool = Jogo.senhor_no_acampamento() and not lugar.is_empty()
	if no_acampamento and senhor == null:
		_por_acampamento()
	elif not no_acampamento and senhor != null:
		_tirar_acampamento()
	var com_bilhete: bool = Jogo.estado_senhor() == Jogo.SENHOR_BILHETE and not lugar.is_empty()
	if com_bilhete and bilhete == null:
		_por_bilhete()
	elif not com_bilhete and bilhete != null:
		bilhete.queue_free()
		bilhete = null
	marcar_casas()
	_ligar_process()


## So processa com algo na tela (o senhor, o bilhete ou o texto do bilhete): sem senhor, nada.
func _ligar_process() -> void:
	set_process(senhor != null or bilhete != null or (texto_bilhete != null and texto_bilhete.visible))


## As casas do acampamento ficam sem arvore nem pedra e barram o passo (o mapa chama de novo
## depois de montar a vila, que refaz o sem_objeto).
func marcar_casas() -> void:
	if senhor == null:
		return
	var l := casas()
	for i in l.size():
		var k: Vector2i = l[i]
		var o = mapa.ocupacao.get(k)
		if o is Sprite2D and o.get_meta("nome", "") in mapa.NATUREZA:
			mapa._tirar_objeto(o)
		mapa.sem_objeto[k] = true
		mapa.ocupacao[k] = senhor if i == l.size() - 1 else fogueira


func _por_acampamento() -> void:
	var f: DadosConstrucao = Jogo.ficha(Jogo.TIPO_FOGUEIRA)
	fogueira = Sprite2D.new()
	fogueira.name = "FogueiraSenhor"
	fogueira.texture = f.textura
	fogueira.hframes = maxi(1, f.quadros)
	fogueira.centered = false
	fogueira.offset = -f.ponto_apoio
	fogueira.position = mapa.pe_da_area(lugar[0], TAMANHO_FOGUEIRA)
	mapa.objetos.add_child(fogueira)
	senhor = AnimatedSprite2D.new()
	senhor.name = "Senhor"
	senhor.sprite_frames = ANIM_SENHOR
	senhor.centered = false
	senhor.offset = -PE_SENHOR
	senhor.modulate = COR_SENHOR
	senhor.position = mapa.mundo_de(Vector2(lugar[1]))
	mapa.objetos.add_child(senhor)
	senhor.play(ANIMACAO_SENHOR)
	_criar_camada()


func _tirar_acampamento() -> void:
	for k in casas():
		if mapa.ocupacao.get(k) in [senhor, fogueira]:
			mapa.ocupacao.erase(k)
	for n in [fogueira, senhor]:
		if n != null and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	fogueira = null
	senhor = null
	if fala != null:
		fala.hide()


func _por_bilhete() -> void:
	bilhete = Bilhete.new()
	bilhete.name = "BilheteSenhor"
	bilhete.casa = lugar[1]
	mapa.sem_objeto[lugar[1]] = true
	bilhete.position = mapa.mundo_de(Vector2(lugar[1]))
	mapa.objetos.add_child(bilhete)
	_criar_camada()


## A camada por cima do escuro com a fala e o texto do bilhete (criada uma vez, quando precisa).
func _criar_camada() -> void:
	if camada != null:
		return
	camada = CanvasLayer.new()
	camada.name = "FalaSenhor"
	camada.layer = Escuro.CAMADA_ACIMA_DO_ESCURO
	add_child(camada)
	fala = _rotulo("Fala")
	texto_bilhete = _rotulo("TextoBilhete")


func _rotulo(nome: String) -> Label:
	var l := Label.new()
	l.name = nome
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = LARGURA_FALA
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", TAMANHO_LETRA)
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.1, 0.08, 0.06, 0.85)
	fundo.set_corner_radius_all(4)
	fundo.set_content_margin_all(8)
	l.add_theme_stylebox_override("normal", fundo)
	l.hide()
	camada.add_child(l)
	return l


func _process(delta: float) -> void:
	_quadros += 1
	if fogueira != null and fogueira.hframes > 1:
		var f: DadosConstrucao = Jogo.ficha(Jogo.TIPO_FOGUEIRA)
		_tempo_quadro += delta
		fogueira.frame = int(_tempo_quadro * 1000.0 / float(maxi(1, f.ms_quadro))) % fogueira.hframes
	if mapa == null or mapa.heroi == null:
		return
	if senhor != null:
		_atualizar_fala()
		if Jogo.estado_senhor() in [Jogo.SENHOR_DESPEDIDA, Jogo.SENHOR_PARTINDO] \
				and _quadros > QUADROS_SEM_CONFERIR and not na_tela(senhor.global_position):
			sumir()
	if bilhete != null and mapa.heroi.pos_mapa.distance_to(Vector2(bilhete.casa)) <= DISTANCIA_BILHETE:
		ler_bilhete()
	if texto_bilhete != null and texto_bilhete.visible:
		_por_acima(texto_bilhete, mapa.heroi.global_position + Vector2(0, ALTURA_FALA))


## true se o ponto "p" (do mundo) esta na tela, com MARGEM_TELA de folga.
func na_tela(p: Vector2) -> bool:
	var vp := mapa.get_viewport()
	return Rect2(Vector2.ZERO, vp.get_visible_rect().size).grow(MARGEM_TELA).has_point(vp.get_canvas_transform() * p)


func _atualizar_fala() -> void:
	var lista := Falas.falas(Jogo.estado_senhor(), Jogo.dia_com_senhor())
	var perto: bool = mapa.heroi.pos_mapa.distance_to(Vector2(lugar[1])) <= DISTANCIA_FALA
	fala.visible = perto and not lista.is_empty()
	if fala.visible:
		fala.text = lista[indice_fala % lista.size()]
		_por_acima(fala, senhor.global_position + Vector2(0, ALTURA_FALA))


## Poe o rotulo "l" centrado logo acima do ponto "p" do mundo, em px da tela.
func _por_acima(l: Label, p: Vector2) -> void:
	l.size = Vector2(LARGURA_FALA, 0)
	l.reset_size()
	var na := mapa.get_viewport().get_canvas_transform() * p
	l.position = Vector2(na.x - l.size.x / 2.0, maxf(na.y - l.size.y, 68.0))


## O senhor sai de vez (fora da tela): some com a fogueira; partindo, fica o bilhete. Grava.
func sumir() -> void:
	sumiu_na_tela += 1
	_tirar_acampamento()
	Jogo.senhor_saiu_da_tela()
	refazer()
	Save.salvar_agora()


## Le o bilhete: o texto aparece e o machado velho vai para a mochila. Grava.
func ler_bilhete() -> void:
	if not Jogo.ler_bilhete():
		return
	_mostrar_bilhete()
	refazer()
	Save.salvar_agora()


func _mostrar_bilhete() -> void:
	_criar_camada()
	texto_bilhete.text = Falas.BILHETE
	texto_bilhete.modulate.a = 1.0
	texto_bilhete.show()
	var t := texto_bilhete.create_tween()
	t.tween_interval(SEGUNDOS_BILHETE)
	t.tween_property(texto_bilhete, "modulate:a", 0.0, 0.5)
	t.tween_callback(texto_bilhete.hide)
	t.tween_callback(_ligar_process)
	_por_acima(texto_bilhete, mapa.heroi.global_position + Vector2(0, ALTURA_FALA))
	set_process(true)
	mapa._mostrar_ganho(mapa.heroi.position + Vector2(0, ALTURA_GANHO), Falas.GANHOU_MACHADO)


## Depois de fundar com o centro em "centro" (o mapa ja montou a vila): acampamento dentro da
## area da vila some na hora e o bilhete e lido ali; fora dela, as casas voltam a ser dele.
func depois_de_fundar(centro: Vector2i) -> void:
	if senhor == null:
		return
	var area := Fundacao.area(centro)
	if not casas().any(func(k): return area.has_point(k)):
		marcar_casas()
		return
	_tirar_acampamento()
	Jogo.senhor_saiu_da_tela()
	if Jogo.ler_bilhete():
		_mostrar_bilhete()
	refazer()


func _ao_mudar_estado() -> void:
	var e := Jogo.estado_senhor()
	if e == _estado:
		return
	var antes := _estado
	_estado = e
	indice_fala = 0
	_segundos = 0
	if e == Jogo.SENHOR_DESPEDIDA and antes == Jogo.SENHOR_GUIANDO and mapa != null and mapa.heroi != null:
		mapa._mostrar_ganho(mapa.heroi.position + Vector2(0, ALTURA_GANHO), Falas.GANHOU_MACHADO)
		Save.salvar_agora.call_deferred()  # ganhar o machado e mudanca importante


func _a_cada_segundo() -> void:
	Jogo.conferir_senhor()
	_segundos += 1
	if _segundos >= SEGUNDOS_POR_FALA:
		_segundos = 0
		indice_fala += 1
