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


func _ready() -> void:
	Jogo.recursos_mudaram.connect(_atualizar)
	_atualizar()


func _atualizar() -> void:
	for tipo in _valores:
		_valores[tipo].text = str(Jogo.recursos.get(tipo, 0))
