extends Node2D
## Desenho provisorio da fogueira, feito em codigo (lote F2), so enquanto a arte nao entra
## (commit 3 troca pela arte e apaga este arquivo). Pedras em roda, lenha e uma chama que pisca,
## no meio do 2x2 (1 casa acima do pe). So desenho: nao mexe em regra nem em tempo de jogo.

const MEIO := Vector2(0, -32)        ## meio do 2x2, a partir do pe (1 casa de 32 px acima)
const RAIO_PEDRAS := 20.0
const QTD_PEDRAS := 9
const COR_PEDRA := Color(0.45, 0.43, 0.42)
const COR_LENHA := Color(0.42, 0.26, 0.13)
const COR_FOGO := Color(1.0, 0.55, 0.12)
const COR_MIOLO := Color(1.0, 0.88, 0.35)
const PISCA_S := 0.11                ## troca a chama a cada 110 ms, como a arte

var _tempo := 0.0
var _quadro := -1


func _process(delta: float) -> void:
	_tempo += delta
	var q := int(_tempo / PISCA_S) % 6
	if q != _quadro:
		_quadro = q
		queue_redraw()


func _draw() -> void:
	for i in QTD_PEDRAS:
		var a := TAU * i / QTD_PEDRAS
		draw_circle(MEIO + Vector2(cos(a), sin(a) * 0.6) * RAIO_PEDRAS, 5.0, COR_PEDRA)
	draw_line(MEIO + Vector2(-12, 6), MEIO + Vector2(12, -2), COR_LENHA, 5.0)
	draw_line(MEIO + Vector2(-12, -2), MEIO + Vector2(12, 6), COR_LENHA, 5.0)
	var alto := 22.0 + 4.0 * float(_quadro % 3)
	var lado := 9.0 + float(_quadro % 2)
	draw_colored_polygon(PackedVector2Array([MEIO + Vector2(-lado, 2), MEIO + Vector2(0, -alto), MEIO + Vector2(lado, 2)]), COR_FOGO)
	draw_colored_polygon(PackedVector2Array([MEIO + Vector2(-lado * 0.5, 2), MEIO + Vector2(0, -alto * 0.6), MEIO + Vector2(lado * 0.5, 2)]), COR_MIOLO)
