extends Node2D
## Cena de teste da visao de cima (lote T1): grade quadrada de casas de 32x32 pixels, com
## o chao novo de cima (assets/tiles/topdown/, arte recebida pronta; testes/cenas/chao_cima.tres). As casas sao as mesmas do
## jogo isometrico, so que +x vai para a direita na tela e +y para baixo. O heroi novo
## (lote T2) anda nela com o teclado (setas/WASD) e, no APK medidor (lote T3), com o dedo:
## joystick na metade esquerda da tela e toque rapido fora dele para o golpe. O jogo de
## verdade nao usa esta cena.

const LADO := 24           ## casas de lado do mapa de teste
const TAMANHO_CASA := 32   ## pixels de lado de cada casa
## Fontes do TileSet de cada chao (variacoes do mesmo chao, escolhidas pela casa).
const GRAMA := [0, 1, 2, 3]
const TERRA := [10, 11, 12, 13, 14]
const AGUA := [20, 21, 22]
## Chao que nao deixa andar.
const BLOQUEIA := AGUA

# G grama, T terra, A agua (24x24)
const MAPA := [
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGTTTTTTTTTTTTTTTTTTTTGG",
	"GGTGGGGGGGGGGGGGGGGGGTGG",
	"GGTGGGGGGGGGGGGGGGGGGTGG",
	"GGTGGGAAAAGGGGGGGGGGGTGG",
	"GGTGGGAAAAGGGGGGGGGGGTGG",
	"GGTGGGAAAAGGGGGGGGGGGTGG",
	"GGTGGGGGGGGGGGGGGGGGGTGG",
	"GGTGGGGGGGGGGGGGGGGGGTGG",
	"GGTGGGGGGGGGGTTTTTTTTTGG",
	"GGTGGGGGGGGGGTGGGGGGGGGG",
	"GGTGGGGGGGGGGTGGGGGGGGGG",
	"GGTTTTTTTTTTTTGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGAAAAAA",
	"GGGGGGGGGGGGGGGGGGAAAAAA",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"AAAAGGGGGGGGGGGGGGGGGGGG",
	"AAAAGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
	"GGGGGGGGGGGGGGGGGGGGGGGG",
]
const FONTE := {"G": GRAMA, "T": TERRA, "A": AGUA}
const CASA_INICIAL_HEROI := Vector2i(11, 16)

@onready var chao: TileMapLayer = $Chao
var heroi: Node2D


func _ready() -> void:
	for y in LADO:
		for x in LADO:
			chao.set_cell(Vector2i(x, y), variacao(FONTE[MAPA[y][x]], Vector2i(x, y)), Vector2i.ZERO)
	heroi = get_node_or_null("Heroi")
	if heroi != null:
		heroi.configurar(self, CASA_INICIAL_HEROI)
		heroi.joystick = get_node_or_null("Toque/Joystick")


## Nome da cena para o medidor e o Telas.
func nome_cena() -> String:
	return "cima"


## Toque que o joystick nao pegou (fora dele): golpe.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and heroi != null:
		heroi.atacar()


func _process(_delta: float) -> void:
	var camera := get_node_or_null("Camera2D")
	if heroi != null and camera != null:
		camera.position = heroi.position


## Posicao no mundo (pixels) de uma posicao em casas (fracionada).
func mundo_de(p: Vector2) -> Vector2:
	return centro_da_casa(Vector2i.ZERO) + p * TAMANHO_CASA


## Fonte de uma das variacoes do chao para a casa: sempre a mesma para a mesma casa,
## misturada para nao formar listras.
static func variacao(fontes: Array, casa: Vector2i) -> int:
	return fontes[posmod(casa.x * 7 + casa.y * 13 + (casa.x * casa.y) % 5, fontes.size())]


## true se a casa esta dentro do mapa de teste.
func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < LADO and casa.y < LADO


## Casa que contem esse ponto do mundo (pixels).
func casa_da_posicao(pos_mundo: Vector2) -> Vector2i:
	return chao.local_to_map(chao.to_local(pos_mundo))


## Centro da casa no mundo (pixels).
func centro_da_casa(casa: Vector2i) -> Vector2:
	return chao.to_global(chao.map_to_local(casa))


## true se da para pisar na casa: dentro do mapa e chao que deixa passar (agua nao).
func pode_andar(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and not chao.get_cell_source_id(casa) in BLOQUEIA
