extends Node
## Lote D5: os goblins da noite, so no mundo grande (filho do mapa do mundo).
## - Noites 1 e 2 tranquilas. Da noite 3 em diante, uma rolagem por noite: 30%, mais 10% por
##   noite, ate 70% (noite 7 em diante). Se vier, o bando nasce num segundo sorteado na primeira
##   metade da noite (SEGUNDO_MINIMO a SEGUNDO_MAXIMO da hora do dia). A rolagem e o segundo
##   saem da semente do mundo e do numero da noite (sorteio_da_noite): reabrir o save nao muda.
## - QTD goblins a mais, pelo bando de sempre (gerador_goblins.nascer(casa, true)), com contagem
##   propria: fora do maximo de 5, do tamanho_bando e do renascer_em. Valem a vez de atacar (2)
##   e as moedas.
## - Nascem a DISTANCIA_MINIMA a DISTANCIA_MAXIMA casas do heroi, na area montada, em terra livre
##   (qualquer nivel de corrupcao), fora da tela (a_vista), fora do 26x26 da vila
##   (nascer_proibido) e com linha reta sem agua ate o heroi (o goblin anda reto). Sem lugar:
##   tenta de novo a cada INTERVALO_TENTAR s ate o amanhecer.
## - Vao atras do heroi e nao desistem pela distancia (goblin.da_noite). Quem sai da area
##   montada some. No amanhecer somem os vivos (devolvem a vez de atacar); nao voltam na mesma
##   noite.
## - Na torre o bando fica parado (gerador.definir_parados) e nao nasce ninguem: espera o heroi
##   descer. O amanhecer tira os vivos mesmo na torre (este no nao para).
## - Jogo.noite_resolvida recebe o numero da noite quando a rolagem da nao ou quando o bando
##   nasce (o mapa resolve tambem no desmaio de noite), e grava na hora.
## Os numeros sao provisorios (o GDD nao define).

const CHANCE_PRIMEIRA := 0.3          ## provisorio: chance na noite PRIMEIRA_NOITE
const CHANCE_A_MAIS := 0.1            ## provisorio: a mais a cada noite
const CHANCE_MAXIMA := 0.7            ## provisorio: teto (noite 7 em diante)
const PRIMEIRA_NOITE := 3             ## provisorio: noites 1 e 2 tranquilas
const QTD := 3                        ## provisorio: goblins da noite
const SEGUNDO_MINIMO := 420           ## provisorio: comeco da noite (Jogo.DURACAO_DIA_CLARO)
const SEGUNDO_MAXIMO := 510           ## provisorio: fim da primeira metade da noite
const DISTANCIA_MINIMA := 14.0        ## provisorio: casas do heroi
const DISTANCIA_MAXIMA := 22.0        ## provisorio: casas do heroi
const INTERVALO_TENTAR := 2.0         ## provisorio: s de jogo entre tentativas sem lugar
const TENTATIVAS_CASA := 300          ## casas sorteadas por tentativa
const PASSO_LINHA := 0.25             ## casas entre os pontos conferidos na linha reta
const RAIO_PE := 0.25                 ## o pe do goblin (goblin.RAIO_PE)
const DISTANCIA_ENTRE := 3.0          ## casas entre os goblins da noite ao nascer

var mapa: Node2D                      ## mundo/mapa_mundo.gd
var bando: Node                       ## inimigos/gerador_goblins.gd
var noite := 0                        ## a noite que este no esta cuidando (0 = nenhuma)
var vem := false                      ## a rolagem desta noite deu sim
var segundo := 0                      ## a hora do dia em que o bando nasce
var nascidos := 0                     ## quantos nasceram nesta noite (nao voltam)
var _proxima := 0.0                   ## hora do dia da proxima tentativa
var _com_vivos := false               ## nasceu alguem e ainda nao sumiram todos (evita olhar a toa)
var _rng := RandomNumberGenerator.new()


func configurar(m: Node2D, b: Node) -> void:
	mapa = m
	bando = b


func _process(_delta: float) -> void:
	conferir()


## Chance da noite "n" (0 a 1): 0 antes da PRIMEIRA_NOITE, depois sobe ate CHANCE_MAXIMA.
static func chance_da_noite(n: int) -> float:
	if n < PRIMEIRA_NOITE:
		return 0.0
	return minf(CHANCE_PRIMEIRA + CHANCE_A_MAIS * (n - PRIMEIRA_NOITE), CHANCE_MAXIMA)


## A rolagem da noite "n" com a semente do mundo: {"vem": bool, "segundo": int}. Sempre igual
## para a mesma semente e noite.
static func sorteio_da_noite(semente: int, n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([semente, n, "bando_noite"])
	var sim := rng.randf() < chance_da_noite(n)
	return {"vem": sim, "segundo": rng.randi_range(SEGUNDO_MINIMO, SEGUNDO_MAXIMO)}


## Uma vez por quadro: amanhecer e dia tiram os da noite; de noite rola, faz nascer na hora e
## tira quem saiu da area montada.
func conferir() -> void:
	if mapa == null or bando == null:
		return
	if Jogo.fase() != Jogo.FASE_NOITE:
		if _com_vivos:
			sumir_todos()
		if Jogo.numero_da_noite() == 0:
			noite = 0
		return
	var n := Jogo.numero_da_noite()
	if n != noite:
		_comecar_noite(n)
	if _com_vivos:
		_tirar_de_fora()
	if not vem or nascidos >= QTD or Jogo.hora_do_dia < _proxima:
		return
	if nascidos == 0 and Jogo.noite_resolvida >= n:
		return  # ja resolvida (o bando ja nasceu ou o heroi desmaiou): nao repete
	if bando.parados or mapa.heroi == null or mapa.heroi.desmaiado:
		return  # na torre (ou no desmaio) espera
	tentar_nascer()


func _comecar_noite(n: int) -> void:
	noite = n
	nascidos = 0
	var s := sorteio_da_noite(Jogo.semente_mundo, n)
	vem = s.vem
	segundo = s.segundo
	_proxima = float(segundo)
	_rng.seed = hash([Jogo.semente_mundo, n, "casas"])
	if not vem and Jogo.noite_resolvida < n:
		resolver(n)  # a rolagem deu nao


## Faz nascer o que falta (ate QTD); o primeiro que nasce resolve a noite. Sem lugar para todos,
## tenta de novo daqui a INTERVALO_TENTAR s.
func tentar_nascer() -> void:
	while nascidos < QTD:
		var casa := casa_para_nascer()
		if casa.x < 0 or bando.nascer(casa, true) == null:
			break
		nascidos += 1
		_com_vivos = true
	if nascidos > 0 and Jogo.noite_resolvida < noite:
		resolver(noite)
	if nascidos < QTD:
		_proxima = Jogo.hora_do_dia + INTERVALO_TENTAR


## Marca a noite "n" como resolvida e grava na hora.
func resolver(n: int) -> void:
	Jogo.resolver_noite(n)
	Save.salvar_agora()


## Casa boa para um goblin da noite, ou (-1, -1).
func casa_para_nascer() -> Vector2i:
	var h: Vector2 = mapa.heroi.pos_mapa
	var area: Rect2i = mapa.area_montada()
	var outros: Array = bando.vivos_da_noite()
	for i in TENTATIVAS_CASA:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(DISTANCIA_MINIMA, DISTANCIA_MAXIMA)
		var p := h + Vector2.RIGHT.rotated(ang) * dist
		var c := Vector2i(roundi(p.x), roundi(p.y))
		if serve(c) and not outros.any(func(g): return Vector2(c).distance_to(g.pos_mapa) < DISTANCIA_ENTRE):
			return c
	return Vector2i(-1, -1)


## Se a casa "c" serve para um goblin da noite nascer agora (sem olhar os outros goblins).
func serve(c: Vector2i) -> bool:
	var h: Vector2 = mapa.heroi.pos_mapa
	var d := Vector2(c).distance_to(h)
	if d < DISTANCIA_MINIMA or d > DISTANCIA_MAXIMA:
		return false
	if not mapa.area_montada().has_point(c) or not mapa.cabe(Vector2(c), RAIO_PE, true):
		return false
	if mapa.a_vista(c) or mapa.nascer_proibido(c):
		return false
	return linha_sem_agua(Vector2(c), h)


## A linha reta de "de" ate "para" (casas) nao passa por agua (nem fora do mundo).
func linha_sem_agua(de: Vector2, para: Vector2) -> bool:
	var passos := maxi(ceili(de.distance_to(para) / PASSO_LINHA), 1)
	for i in passos + 1:
		var p := de.lerp(para, float(i) / passos)
		if mapa.chao_bloqueia(Vector2i(roundi(p.x), roundi(p.y))):
			return false
	return true


## Tira os da noite que sairam da area montada.
func _tirar_de_fora() -> void:
	var area: Rect2i = mapa.area_montada()
	for g in bando.vivos_da_noite():
		if not area.has_point(Vector2i(roundi(g.pos_mapa.x), roundi(g.pos_mapa.y))):
			bando.tirar(g)


## Tira todos os da noite vivos (amanhecer): devolvem a vez de atacar.
func sumir_todos() -> void:
	for g in bando.vivos_da_noite():
		bando.tirar(g)
	_com_vivos = false
