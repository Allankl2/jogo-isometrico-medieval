extends "res://mundo/pedacos.gd"
## A luta num mapa de pedacos (rua e mundo grande; lote M5f1: saiu da rua, que ficou igual):
## a entrada de ataque (toque ou clique no ponto pede o golpe), o toque rapido do joystick (a
## estocada), o bando de goblins (inimigos/gerador_goblins.gd) e o desmaio do heroi (escurece,
## mostra o aviso e cada mapa diz para onde vai: texto_desmaio e _depois_do_desmaio).
## A copa ou a pedra na frente de um goblin fica meio transparente (desenhos_cobertos).

const Mira := preload("res://combate/mira.gd")

## Desmaio (vida 0)
const TEMPO_ESCURECER := 0.8   ## s
const TEMPO_DESMAIO := 2.5     ## s ate trocar de cena
const ESCURO := 0.75           ## opacidade da tela escura

var entrada_ataque: Control  ## ui/entrada_ataque.gd: toque ou clique no ponto pede o golpe
var goblins: Node            ## inimigos/gerador_goblins.gd
var tela_desmaio: ColorRect


## Liga a luta depois de criar o heroi: a entrada de ataque no HUD, o toque rapido do joystick,
## o desmaio e o bando (seguir_heroi: o bando do mundo grande segue o heroi).
func _ligar_luta(seguir_heroi := false) -> void:
	entrada_ataque = preload("res://ui/entrada_ataque.gd").new()
	entrada_ataque.name = "EntradaAtaque"
	entrada_ataque.joystick = joystick
	hud.get_node("Raiz").add_child(entrada_ataque)
	entrada_ataque.golpe_pedido.connect(pedir_golpe)
	entrada_ataque.carga_mudou.connect(heroi.mostrar_carga)
	# sem ninguem andando, o toque rapido na metade esquerda (do joystick) e a estocada
	joystick.toque_rapido.connect(_ao_toque_rapido)
	heroi.desmaiou.connect(_ao_desmaiar)
	goblins = preload("res://inimigos/gerador_goblins.gd").new()
	goblins.name = "Goblins"
	add_child(goblins)
	goblins.seguir_heroi = seguir_heroi  # antes do configurar
	_preparar_bando(goblins)
	goblins.configurar(self, heroi)


## Antes de o bando nascer (cada mapa pode mexer nele; a rua nao mexe).
func _preparar_bando(_g: Node) -> void:
	pass


## Toque rapido do joystick: a estocada no ponto tocado.
func _ao_toque_rapido(pos_tela: Vector2) -> void:
	pedir_golpe(Mira.ESTOCADA, pos_tela)


## Heroi com vida 0: escurece, mostra o aviso (texto_desmaio) e chama _depois_do_desmaio.
func _ao_desmaiar() -> void:
	joystick.definir_ativo(false)
	entrada_ataque.definir_ativo(false)
	tela_desmaio = ColorRect.new()
	tela_desmaio.name = "TelaDesmaio"
	tela_desmaio.color = Color(0, 0, 0, 0)
	tela_desmaio.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(tela_desmaio)
	tela_desmaio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var texto := Label.new()
	texto.text = texto_desmaio()
	texto.add_theme_font_size_override("font_size", 26)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.modulate.a = 0.0
	tela_desmaio.add_child(texto)
	texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := create_tween()
	t.tween_property(tela_desmaio, "color:a", ESCURO, TEMPO_ESCURECER)
	t.tween_property(texto, "modulate:a", 1.0, 0.3)
	t.tween_interval(TEMPO_DESMAIO - TEMPO_ESCURECER - 0.3)
	t.tween_callback(_depois_do_desmaio)


## Aviso do desmaio (cada mapa diz o seu).
func texto_desmaio() -> String:
	return ""


## Fim do desmaio: cada mapa pede a cena certa ao Telas.
func _depois_do_desmaio() -> void:
	pass


## Golpe pedido num ponto da tela (entrada de ataque ou toque rapido do joystick).
func pedir_golpe(golpe: String, ponto_tela: Vector2) -> bool:
	return golpear_no_mundo(golpe, get_viewport().get_canvas_transform().affine_inverse() * ponto_tela)


## O heroi vira para o lado mais perto do ponto (mundo), medido do corpo, e golpeia. Nao
## anda ate la: longe demais, o golpe sai no vazio. false se o golpe nao saiu (recarga).
func golpear_no_mundo(golpe: String, ponto: Vector2) -> bool:
	var d := Mira.direcao_para(Mira.origem(heroi.global_position), ponto)
	return heroi.atacar_para(golpe, d)


## Alem do heroi: os goblins vivos. A copa ou a pedra na frente de um goblin fica meio
## transparente, para o jogador ver quem vem atacar; morto (ou fora da rua), volta ao normal.
func desenhos_cobertos() -> Array:
	var lista := super.desenhos_cobertos()
	if goblins != null:
		for g in goblins.todos_vivos():
			if g.is_visible_in_tree():
				lista.append(g.sprite)
	return lista
