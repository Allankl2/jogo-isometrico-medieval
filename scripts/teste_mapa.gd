extends Node2D
## Cena de teste: mapa 12x12, construcoes e tropas mini com ordenacao por profundidade (y_sort).

# G grama, T terra, A agua, R rocha, P piso de pedra
const MAPA := [
	"GGGGGGGGGGRR",
	"GGGGGGGGGGGR",
	"GGGGGGGGGGGG",
	"GGGTTTTTTGGG",
	"GGGTGGGGTGGG",
	"GGGTGAAGTTTT",
	"GGGTGAAGTGGG",
	"GGGTGGGGTGGG",
	"GGGTTTTTTGGG",
	"GGGGGGGGGGGG",
	"RGGGGGGGGGPP",
	"RRGGGGGGGGPP",
]
# id da fonte no TileSet (tilesets/chao.tres)
const FONTE := {"G": 0, "T": 1, "A": 2, "R": 3, "P": 4}

# cantos do circuito dos soldados (celulas do mapa)
const PATRULHA := [Vector2i(3, 3), Vector2i(8, 3), Vector2i(8, 8), Vector2i(3, 8)]
const ESPACO_FILA := 18.0  ## distancia entre soldados da fila (~1 tile), em pixels

@onready var chao: TileMapLayer = $Chao
@onready var obj: Node2D = $Objetos
@onready var camera: Camera2D = $Camera2D


## centro de uma construcao de 2x2 tiles cuja celula de cima e `c`
func centro_2x2(c: Vector2i) -> Vector2:
	return (chao.map_to_local(c) + chao.map_to_local(c + Vector2i(1, 1))) / 2.0


func _ready() -> void:
	for y in MAPA.size():
		var linha: String = MAPA[y]
		for x in linha.length():
			chao.set_cell(Vector2i(x, y), FONTE[linha[x]], Vector2i.ZERO)

	# objetos: a posicao do no fica no "pe" do objeto, entao o y_sort funciona
	obj.get_node("Arvore1").position = chao.map_to_local(Vector2i(5, 2))
	obj.get_node("Arvore2").position = chao.map_to_local(Vector2i(6, 9))
	obj.get_node("Pedra").position = chao.map_to_local(Vector2i(9, 6))

	# construcoes (ponto de apoio = centro do pe)
	obj.get_node("Castelo").position = centro_2x2(Vector2i(1, 9))
	obj.get_node("Quartel").position = centro_2x2(Vector2i(9, 1))
	obj.get_node("Serraria").position = centro_2x2(Vector2i(9, 8))
	obj.get_node("TorreArqueiros").position = chao.map_to_local(Vector2i(1, 6))

	# 4 soldados andando em fila pelo circuito de terra
	var caminho: Array[Vector2] = []
	for c in PATRULHA:
		caminho.append(chao.map_to_local(c))
	for i in 4:
		var s = obj.get_node("Soldado%d" % (i + 1))
		s.caminho = caminho
		s.progresso = 60.0 - i * ESPACO_FILA
		s.posicionar()

	# 2 arqueiros parados na frente do quartel
	var a1 = obj.get_node("Arqueiro1")
	a1.position = chao.map_to_local(Vector2i(9, 3))
	a1.direcao = "sudoeste"
	a1.tocar()
	var a2 = obj.get_node("Arqueiro2")
	a2.position = chao.map_to_local(Vector2i(10, 3))
	a2.direcao = "sudeste"
	a2.tocar()

	# goblin atacando a serraria
	var g = obj.get_node("Goblin")
	g.position = chao.map_to_local(Vector2i(11, 8))
	g.olhar_para(obj.get_node("Serraria").position)

	var centro := (chao.map_to_local(Vector2i(0, 0)) + chao.map_to_local(Vector2i(11, 11))) / 2.0
	camera.position = centro.round()
