extends Node2D
## Sinal de que o golpe forte carregou (decisao do Allan, 23/12/2026; formato provisorio,
## desenhado em codigo, sem arte): uma faisca dourada de 4 pontas acima da cabeca do
## heroi, com contorno escuro, que pulsa de leve enquanto o dedo segura. Some ao soltar.

const ALTURA := -50.0           ## px acima do pe (o heroi de cima tem uns 40 px de corpo)
const RAIO := 6.0               ## px: ponta da faisca
const RAIO_MEIO := 2.0          ## px: cintura da faisca
const COR := Color("f2c14e")    ## o dourado do HUD
const COR_CONTORNO := Color(0.118, 0.078, 0.059, 0.9)
const PULSO := 0.25             ## s por meia batida do pulso


func _ready() -> void:
	position = Vector2(0.0, ALTURA)
	z_index = 1
	hide()


## Mostra ou esconde (a entrada de ataque chama pelo heroi).
func mostrar(valor: bool) -> void:
	visible = valor
	if valor:
		scale = Vector2.ONE
		var t := create_tween().set_loops()
		t.tween_property(self, "scale", Vector2.ONE * 1.25, PULSO)
		t.tween_property(self, "scale", Vector2.ONE, PULSO)
		set_meta("pulso", t)
	elif has_meta("pulso"):
		var t: Tween = get_meta("pulso")
		if t.is_valid():
			t.kill()
		remove_meta("pulso")
		scale = Vector2.ONE


func _draw() -> void:
	var pontos := PackedVector2Array()
	for i in 8:
		var raio := RAIO if i % 2 == 0 else RAIO_MEIO
		pontos.append(Vector2.UP.rotated(i * PI / 4.0) * raio)
	var contorno := PackedVector2Array()
	for p in pontos:
		contorno.append(p * 1.5)
	draw_colored_polygon(contorno, COR_CONTORNO)
	draw_colored_polygon(pontos, COR)
