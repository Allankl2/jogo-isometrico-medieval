extends CanvasLayer
## HUD da base: recursos no topo (atualiza pelo sinal Jogo.recursos_mudaram)
## e botoes Construir / Tropas / Atacar embaixo a direita (desativados por enquanto).
## Os paineis estao no grupo "hud_bloqueia": a camera ignora toques que comecam neles.

@onready var _valores := {
	"ouro": $Raiz/Topo/Linha/Ouro/Valor,
	"madeira": $Raiz/Topo/Linha/Madeira/Valor,
	"pedra": $Raiz/Topo/Linha/Pedra/Valor,
	"comida": $Raiz/Topo/Linha/Comida/Valor,
}


@onready var _raiz: Control = $Raiz


func _ready() -> void:
	Jogo.recursos_mudaram.connect(_atualizar)
	_atualizar()
	get_viewport().size_changed.connect(_ajustar_area_segura)
	_ajustar_area_segura()


## Afasta a barra de cima e os botoes do recorte da camera / cantos arredondados
## do celular (DisplayServer.get_display_safe_area). Refeito ao girar a tela.
## No PC a "area segura" e a area sem a barra de tarefas, que nao tem a ver com a
## janela do jogo; por isso so vale no celular.
func _ajustar_area_segura() -> void:
	var m := Rect2()  # margens: position = esquerda/cima, size = direita/baixo
	if OS.has_feature("mobile"):
		var seguro := Rect2(DisplayServer.get_display_safe_area())
		var janela := Vector2(DisplayServer.window_get_size())
		var vista := get_viewport().get_visible_rect().size
		if seguro.size.x > 0 and janela.x > 0 and vista.x > 0:
			var escala := vista / janela  # pixels da tela -> coordenadas da HUD
			m.position = seguro.position * escala
			m.size = (janela - seguro.end) * escala
	_raiz.offset_left = maxf(m.position.x, 0.0)
	_raiz.offset_top = maxf(m.position.y, 0.0)
	_raiz.offset_right = -maxf(m.size.x, 0.0)
	_raiz.offset_bottom = -maxf(m.size.y, 0.0)


func _atualizar() -> void:
	for tipo in _valores:
		_valores[tipo].text = str(Jogo.recursos.get(tipo, 0))
