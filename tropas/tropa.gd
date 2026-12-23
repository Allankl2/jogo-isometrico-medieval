extends AnimatedSprite2D
## Tropa mini (soldado, arqueiro, mago, goblin, esqueleto, ogro).
## As animacoes vem do SpriteFrames em tropas/animacoes/<nome>.tres
## (nomes "<animacao>_<direcao>"). O no fica no pe da tropa:
## centered = false e offset = -(pe do quadro), entao o y_sort funciona.

const Direcoes := preload("res://heroi/direcoes.gd")
const DIRECOES := ["sudeste", "sudoeste", "nordeste", "noroeste"]

@export_enum("parado", "andar", "atacar", "morrer") var estado := "parado"
@export_enum("sudeste", "sudoeste", "nordeste", "noroeste") var direcao := "sudeste"
@export var velocidade := 30.0  ## pixels por segundo, quando segue um caminho
## Escala do andar (speed_scale so na animacao "andar"): ritmo_andar() da tropa.
var escala_andar := 1.0

## Px de chao por quadro do "andar" de cada tropa: o ritmo da arte aprovada antes da etapa 2
## (a velocidade em px/s no isometrico dividida pelos 8 quadros por segundo do andar). Com a
## casa de 32 px e as velocidades novas, o andar acompanha o chao (pedido do QA, etapa 2),
## em vez do pe escorregar. Provisorio: ate medir o passo na arte.
const PX_POR_QUADRO_ANDAR := {"soldado": 3.75, "arqueiro": 3.75, "esqueleto": 3.75, "mago": 3.125,
	"ogro": 2.5, "goblin": 4.5}

var caminho: Array[Vector2] = []  ## pontos de um circuito fechado (definidos pela cena)
var progresso := 0.0              ## distancia percorrida ao longo do circuito, em pixels


func _ready() -> void:
	centered = false
	tocar()


## Arte (diagonal isometrica) para um movimento v na tela. Na grade quadrada (etapa 2) a
## tropa anda reto: a direcao reta, com a folga na diagonal (heroi/direcoes.gd), mostra a
## diagonal do mesmo eixo do mapa (direita = sudeste, baixo = sudoeste, cima = nordeste,
## esquerda = noroeste). atual: a arte de agora (perto dos 45 graus ela fica).
static func direcao_de(v: Vector2, atual := "") -> String:
	var reta: String = Direcoes.reta_de(v, Direcoes.DE_ISO.get(atual, ""))
	return Direcoes.arte(reta)


## Escala do ritmo do andar (speed_scale) para a tropa id andando a vel_casas casas/s, com
## casas de casa_px px e o andar a quadros_por_s: um quadro a cada PX_POR_QUADRO_ANDAR px.
static func ritmo_andar(id: String, vel_casas: float, casa_px: float, quadros_por_s: float) -> float:
	if quadros_por_s <= 0.0:
		return 1.0
	return vel_casas * casa_px / PX_POR_QUADRO_ANDAR.get(id, 3.75) / quadros_por_s


func olhar_para(ponto: Vector2) -> void:
	direcao = direcao_de(ponto - position, direcao)
	tocar()


func tocar() -> void:
	var nome := "%s_%s" % [estado, direcao]
	speed_scale = escala_andar if estado == "andar" else 1.0
	if animation != nome or not is_playing():
		play(nome)


func _process(delta: float) -> void:
	if caminho.size() < 2 or estado != "andar":
		return
	progresso += velocidade * delta
	posicionar()


## Coloca a tropa no ponto do circuito que fica a `progresso` pixels do inicio.
func posicionar() -> void:
	var total := 0.0
	for i in caminho.size():
		total += caminho[i].distance_to(caminho[(i + 1) % caminho.size()])
	var d := fposmod(progresso, total)
	for i in caminho.size():
		var a := caminho[i]
		var b := caminho[(i + 1) % caminho.size()]
		var trecho := a.distance_to(b)
		if d <= trecho:
			position = a.lerp(b, d / trecho)
			direcao = direcao_de(b - a, direcao)
			tocar()
			return
		d -= trecho
