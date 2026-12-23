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


func olhar_para(ponto: Vector2) -> void:
	direcao = direcao_de(ponto - position, direcao)
	tocar()


func tocar() -> void:
	var nome := "%s_%s" % [estado, direcao]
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
