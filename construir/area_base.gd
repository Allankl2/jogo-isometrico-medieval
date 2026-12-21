extends Node2D
## Desenho da area da base no modo torre (por cima do chao, por baixo dos objetos):
## escurece as casas da base 24x24 que o nivel do castelo ainda nao liberou, contorna a
## area liberada e marca o patio de cada quartel (contorno claro; vermelho se nao cabe).
## Some no modo chao. Redesenha com o estado e a cada segundo (a melhoria do castelo
## termina pelo relogio).

const COR_TRAVADA := Color(0.0, 0.0, 0.0, 0.35)
const COR_BORDA := Color(0.95, 0.85, 0.55, 0.9)
const COR_PATIO := Color(0.95, 0.85, 0.55, 0.25)
const COR_PATIO_RUIM := Color(0.9, 0.2, 0.2, 0.4)
const COR_CONTORNO_PATIO := Color(0.95, 0.85, 0.55, 0.8)

var mapa: Node2D
var _lado_desenhado := -1


func configurar(m: Node2D) -> void:
	mapa = m
	Jogo.modo_camera_mudou.connect(func(_m): _atualizar())
	Jogo.estado_mudou.connect(_atualizar)
	Jogo.segundo_passou.connect(_atualizar_se_mudou)
	_atualizar()


func _atualizar() -> void:
	visible = Jogo.modo_camera == "torre"
	_lado_desenhado = mapa.lado_area()
	queue_redraw()


## A melhoria do castelo termina pelo relogio: quando a area muda, redesenha e confere de
## novo o aviso "mova o quartel" (um patio pode ter passado a caber).
func _atualizar_se_mudou() -> void:
	if mapa.lado_area() != _lado_desenhado:
		_atualizar()
		mapa.atualizar_aviso_patio()


func _losango(casa: Vector2i) -> PackedVector2Array:
	var o: Vector2 = mapa.centro_da_casa(Vector2i.ZERO)
	var ex: Vector2 = (mapa.centro_da_casa(Vector2i(1, 0)) - o) / 2.0
	var ey: Vector2 = (mapa.centro_da_casa(Vector2i(0, 1)) - o) / 2.0
	var c: Vector2 = to_local(mapa.centro_da_casa(casa))
	return PackedVector2Array([c - ex - ey, c + ex - ey, c + ex + ey, c - ex + ey])


func _draw() -> void:
	if mapa == null:
		return
	var base_ini: int = mapa.INICIO_BASE
	var base_fim: int = mapa.INICIO_BASE + mapa.TAMANHO_BASE - 1
	for y in range(base_ini, base_fim + 1):
		for x in range(base_ini, base_fim + 1):
			var casa := Vector2i(x, y)
			if not mapa.dentro_da_area(casa):
				draw_colored_polygon(_losango(casa), COR_TRAVADA)
	# contorno da area liberada
	var a: int = mapa.inicio_area()
	var b: int = mapa.fim_area()
	var cantos := [_losango(Vector2i(a, a))[0], _losango(Vector2i(b, a))[1],
		_losango(Vector2i(b, b))[2], _losango(Vector2i(a, b))[3]]
	draw_polyline(PackedVector2Array(cantos + [cantos[0]]), COR_BORDA, 1.5)
	# patios dos quarteis
	var ruins: Array = mapa.quarteis_sem_patio()
	var p: Dictionary = mapa.patios()
	for casa in p:
		var pontos := _losango(casa)
		draw_colored_polygon(pontos, COR_PATIO_RUIM if p[casa] in ruins else COR_PATIO)
		pontos.append(pontos[0])
		draw_polyline(pontos, COR_CONTORNO_PATIO, 1.0)
