extends Label
## Numero de dano que sobe e some (no mundo, acima do alvo). Se apaga sozinho.

const SUBIDA := 14.0   ## px no mundo
const DURACAO := 0.6   ## s


## Cria o numero em "pos" (mundo) dentro de "pai" e anima.
static func mostrar(pai: Node, pos: Vector2, valor: int, cor := Color.WHITE) -> Label:
	var n := Label.new()
	n.set_script(load("res://combate/numero_dano.gd"))
	n.text = str(valor)
	n.add_theme_font_size_override("font_size", 8)
	n.add_theme_color_override("font_color", cor)
	n.add_theme_color_override("font_outline_color", Color(0.118, 0.078, 0.059))
	n.add_theme_constant_override("outline_size", 3)
	n.z_index = 50
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(n)
	n.position = pos - n.get_minimum_size() / 2.0
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "position:y", n.position.y - SUBIDA, DURACAO).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "modulate:a", 0.0, DURACAO).set_delay(DURACAO * 0.4)
	t.chain().tween_callback(n.queue_free)
	return n
