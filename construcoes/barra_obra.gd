extends Node2D
## Barra de tempo da obra, em cima da arte da construcao (filha do no da construcao).
## Mostra quanto da obra ja passou e os segundos que faltam; some quando a obra termina.
## Atualiza so quando a construcao pede (1 vez por segundo, pelo Timer unico do Jogo).

const LARGURA := 48.0
const ALTURA := 7.0
const FOLGA_ACIMA := 6.0       ## px entre o topo da arte e a barra
const COR_FUNDO := Color(0.118, 0.078, 0.059, 0.85)
const COR_CHEIA := Color("f2c14e")
const COR_TEXTO := Color(1, 0.97, 0.88)
const COR_CONTORNO_TEXTO := Color(0.118, 0.078, 0.059)
const TAMANHO_TEXTO := 14
const CONTORNO_TEXTO := 4
## Acima de todo o mapa (construcoes, arvores, previa): a barra nunca some atras de nada.
const CAMADA := 40
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")

var dados: Dictionary
var ficha: DadosConstrucao
var fracao := 0.0     ## 0 = obra comecando, 1 = pronta
var faltam := 0       ## segundos


## Liga a barra a uma construcao e poe em cima do desenho ("topo": y local do topo da
## parte opaca da arte, calculado pela construcao).
func configurar(c: Dictionary, f: DadosConstrucao, topo: float) -> void:
	dados = c
	ficha = f
	z_as_relative = false
	z_index = CAMADA
	position = Vector2(0, topo - FOLGA_ACIMA - ALTURA)
	atualizar()


## Le a hora do Jogo e redesenha: a obra; no quartel pronto, o treino da vez (o
## primeiro da fila). Esconde quando nao ha nada contando.
func atualizar() -> void:
	faltam = Jogo.segundos_para_terminar(dados)
	var total := maxf(ficha.tempo_obra, 1.0)
	if faltam <= 0 and ficha.id == "quartel" and not Jogo.fila.is_empty():
		var t: Dictionary = Jogo.fila[0]
		var a := Jogo.agora()
		faltam = maxi(0, int(t.fim) - maxi(a, int(t.inicio)))
		total = maxf(int(t.fim) - int(t.inicio), 1.0)
	visible = faltam > 0
	fracao = clampf(1.0 - faltam / total, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(-LARGURA / 2.0, 0, LARGURA, ALTURA)
	draw_rect(r.grow(1.0), COR_FUNDO)
	draw_rect(Rect2(r.position, Vector2(r.size.x * fracao, r.size.y)), COR_CHEIA)
	var texto := "%d s" % faltam
	var largura := FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO).x
	var p := Vector2(-largura / 2.0, -3)
	draw_string_outline(FONTE, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO, CONTORNO_TEXTO,
		COR_CONTORNO_TEXTO)
	draw_string(FONTE, p, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO, COR_TEXTO)
