extends Node2D
## Lote L1: o bilhete que o senhor da floresta deixa no chao quando vai embora sem entregar o
## machado. Arte do desenho-do-game (lote L1b): 32x32, pe em (16, 32). Ver assets/LISTA.md.
## Quem poe, tira e le e o senhor/acampamento.gd.

const TEXTURA := preload("res://assets/construcoes/topdown/acampamento/bilhete.png")
const PE := Vector2(16, 32)

var casa := Vector2i.ZERO  ## casa do mundo onde ele esta


func _draw() -> void:
	draw_texture(TEXTURA, -PE)
