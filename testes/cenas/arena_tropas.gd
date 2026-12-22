extends Node2D
## Arena SO DE TESTE (lote T4): um chao aberto de TAMANHO x TAMANHO casas onde as tropas
## (tropas/tropa_luta.gd) lutam contra inimigos (goblins de verdade ou alvos de treino).
## O jogador nao chega aqui: a luta aparece no jogo so na Etapa 4 (batalha).
## Faz o papel do mapa para as tropas e os goblins: mundo_de(), centro_da_casa(), cabe(),
## deslizar(), inimigos() e tropas(). Faz tambem o papel do "bando" do goblin, sempre
## negando a vez de atacar: aqui os goblins nao atacam as tropas (decisao do plano do T4).
## Nos testes a arena fica parada (process desligado) e anda por passar(dt).

const TropaLuta := preload("res://tropas/tropa_luta.gd")
const AlvoTreino := preload("res://testes/cenas/alvo_treino.gd")
const CENA_GOBLIN := preload("res://inimigos/goblin.tscn")
const TAMANHO := 16                      ## casas de lado
const MEIA_CASA := Vector2(16, 8)        ## metade do losango da casa (TileSet do chao: 32x16)
const COR_CHAO := Color(0.25, 0.4, 0.22)
const COR_BORDA := Color(0.18, 0.3, 0.16)


## O goblin precisa de um heroi: aqui um de mentira, desmaiado e longe (nunca e atacado;
## depois de levar golpe o goblin desiste e volta, sem mudar nada no goblin).
class HeroiLonge:
	extends Node2D
	var pos_mapa := Vector2(-1000, -1000)
	var desmaiado := true


var heroi_longe := HeroiLonge.new()


func _ready() -> void:
	y_sort_enabled = true
	heroi_longe.name = "HeroiLonge"
	heroi_longe.visible = false
	add_child(heroi_longe)
	queue_redraw()


## Posicao no mundo (pixels) de uma posicao em casas (fracionada).
func mundo_de(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * MEIA_CASA.x, (p.x + p.y) * MEIA_CASA.y)


func centro_da_casa(casa: Vector2i) -> Vector2:
	return mundo_de(Vector2(casa))


func dentro(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < TAMANHO and casa.y < TAMANHO


## Um corpo de meia largura "raio" cabe em p (os 4 cantos dentro da arena).
func cabe(p: Vector2, raio: float, _sem_ponte := false) -> bool:
	for canto in [Vector2(-raio, -raio), Vector2(raio, -raio), Vector2(-raio, raio), Vector2(raio, raio)]:
		if not dentro(Vector2i(roundi(p.x + canto.x), roundi(p.y + canto.y))):
			return false
	return true


func deslizar(p: Vector2, m: Vector2, raio: float, sem_ponte := false) -> Vector2:
	for tentativa in [m, Vector2(m.x, 0.0), Vector2(0.0, m.y)]:
		if tentativa != Vector2.ZERO and cabe(p + tentativa, raio, sem_ponte):
			return p + tentativa
	return p


## Inimigos vivos desta arena (grupo "inimigos", so os filhos dela).
func inimigos() -> Array:
	return get_children().filter(func(n): return n.is_in_group("inimigos") and n.esta_vivo())


## Tropas vivas desta arena.
func tropas() -> Array:
	return get_children().filter(func(n): return n.is_in_group("tropas"))


## Todas as tropas da arena (vivas ou mortas).
func todas_as_tropas() -> Array:
	return get_children().filter(func(n): return n.has_method("esta_viva"))


func criar_tropa(tipo: String, casa: Vector2) -> Node2D:
	var t: Node2D = TropaLuta.new()
	t.name = "%s%d" % [tipo.capitalize(), get_child_count()]
	add_child(t)
	t.configurar(self, Jogo.ficha_tropa(tipo), casa)
	return t


func criar_alvo(casa: Vector2, vida: int) -> Node2D:
	var a: Node2D = AlvoTreino.new()
	a.name = "Alvo%d" % get_child_count()
	add_child(a)
	a.configurar(self, casa, vida)
	return a


func criar_goblin(casa: Vector2i) -> Node2D:
	var g: Node2D = CENA_GOBLIN.instantiate()
	add_child(g)
	g.configurar(self, heroi_longe, self, casa, 0.0)
	return g


## Anda tudo dt segundos (tropas e goblins), na ordem da arvore.
func passar(dt: float) -> void:
	for n in get_children():
		if n.has_method("esta_viva"):  # tropa (tambem as copias dos testes)
			n.passar(dt)
		elif n.has_method("pensar"):  # goblin
			n._process(dt)


# "bando" do goblin: nenhuma vez de atacar (os goblins nao atacam as tropas)
func pedir_vez(_g: Node2D) -> bool:
	return false


func soltar_vez(_g: Node2D) -> void:
	pass


func tem_vez(_g: Node2D) -> bool:
	return false


func vagas() -> int:
	return 0


func _draw() -> void:
	for y in TAMANHO:
		for x in TAMANHO:
			var c := centro_da_casa(Vector2i(x, y))
			var losango := PackedVector2Array([c + Vector2(0, -MEIA_CASA.y), c + Vector2(MEIA_CASA.x, 0),
				c + Vector2(0, MEIA_CASA.y), c + Vector2(-MEIA_CASA.x, 0)])
			draw_colored_polygon(losango, COR_CHAO)
			draw_polyline(losango + PackedVector2Array([losango[0]]), COR_BORDA)
