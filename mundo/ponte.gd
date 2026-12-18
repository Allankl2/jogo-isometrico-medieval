extends Node2D
## Ponte de madeira desenhada em codigo (provisoria, ate a arte definitiva): tabuas
## marrons sobre a agua, um losango por casa. Fica entre o chao e os objetos, entao o
## heroi anda por cima dela.

const COR_MADEIRA := Color("8a5a35")
const COR_TABUA := Color("6b4227")
const COR_BORDA := Color("3b2a20")
const TABUAS := 4  ## tabuas por casa

var _centros: Array = []
var _eixo_x := Vector2.ZERO
var _eixo_y := Vector2.ZERO


## Desenha a ponte nas casas com esses centros. eixo_x / eixo_y: quanto o mundo anda
## de uma casa para a vizinha em x e em y (o mapa passa os dele).
func desenhar(centros: Array, eixo_x: Vector2, eixo_y: Vector2) -> void:
	_centros = centros
	_eixo_x = eixo_x
	_eixo_y = eixo_y
	queue_redraw()


func _draw() -> void:
	for c: Vector2 in _centros:
		var p := to_local(c)
		var hx := _eixo_x / 2.0
		var hy := _eixo_y / 2.0
		var losango := PackedVector2Array([p - hx - hy, p + hx - hy, p + hx + hy, p - hx + hy])
		draw_colored_polygon(losango, COR_MADEIRA)
		# tabuas atravessadas (paralelas ao eixo y)
		for i in range(1, TABUAS):
			var t := -0.5 + float(i) / TABUAS
			draw_line(p + _eixo_x * t - hy, p + _eixo_x * t + hy, COR_TABUA, 1.0)
		losango.append(losango[0])
		draw_polyline(losango, COR_BORDA, 1.0)
