extends RefCounted
## Testes do menu de pausa (lote pausa/menu, ui/menu_pausa.gd), na base dos testes:
## engrenagem (lugar, desenho, grupo hud_bloqueia, no chao e na torre, a barra de cima andando
## 72 px), abrir e fechar pela engrenagem, pelo Esc e pelo Voltar do Android, a ordem de fechar
## (loja, quartel, construir e mover antes da pausa), a arvore pausada, as medidas do menu no PC
## e no celular, mouse, setas e Enter, volumes e tela cheia por inicio/opcoes.gd e o Voltar ao
## menu (grava e despausa). Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save).

const UiCabe := preload("res://testes/ui_cabe.gd")
const Opcoes := preload("res://inicio/opcoes.gd")
const Estilo := preload("res://construir/estilo.gd")
const CAMINHO_OPCOES := "user://opcoes_teste_pausa.cfg"

# numeros pedidos, escritos a mao
const TOPOS_PC := [157.0, 237.0, 317.0, 397.0, 477.0]
const TOPOS_CELULAR := [197.0, 277.0, 357.0, 437.0]

var r
var jogo
var mapa
var save
var hud
var p     ## o menu de pausa (hud.pausa)


func rodar(runner, j, m, s) -> void:
	r = runner
	jogo = j
	mapa = m
	save = s
	hud = mapa.hud
	p = hud.pausa
	var opcoes_antes: String = Opcoes.caminho
	Opcoes.caminho = CAMINHO_OPCOES
	DirAccess.remove_absolute(CAMINHO_OPCOES)
	var modo_antes: String = jogo.modo_camera

	await _engrenagem()
	await _abrir_e_fechar()
	await _ordem_de_fechar()
	_medidas(false)
	p.eh_celular = true
	_medidas(true)
	p.eh_celular = false
	p.arrumar()
	_escolha()
	_volumes_e_tela_cheia()
	_voltar_ao_menu()

	p.fechar()
	r.root.get_tree().paused = false
	jogo.mudar_modo_camera(modo_antes)
	Opcoes.caminho = opcoes_antes
	DirAccess.remove_absolute(CAMINHO_OPCOES)
	Opcoes.aplicar(Opcoes.carregar(), true)


func _rect(c: Control) -> Rect2:
	return c.get_global_rect()


func _rel(c: Control) -> Rect2:
	return Rect2(c.get_global_rect().position - p.raiz.get_global_rect().position, c.size)


func _acao(nome: String) -> void:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	p._unhandled_input(e)


# ---------------------------------------------------------------- engrenagem

func _engrenagem() -> void:
	var e: Button = p.engrenagem
	r.checar("pausa: camada propria acima do HUD e da previa, anda com a arvore pausada",
		p.layer == p.CAMADA and p.layer > hud.layer and p.layer > 5 and p.process_mode == Node.PROCESS_MODE_ALWAYS)
	r.checar("engrenagem: toque 80x80 em (0, 0), no grupo hud_bloqueia",
		_rel(e) == Rect2(0, 0, 80, 80) and e.is_in_group("hud_bloqueia"), str(_rel(e)))
	var q: Panel = p.quadrado
	var molde := Button.new()
	Estilo.aplicar_cartao(molde)
	var normal: StyleBoxFlat = molde.get_theme_stylebox("normal")
	var apertado: StyleBoxFlat = molde.get_theme_stylebox("pressed")
	molde.free()
	var caixa: StyleBoxFlat = q.get_theme_stylebox("panel")
	r.checar("engrenagem: quadrado 48x48 em (14, 6) nas cores do cartao (Estilo.aplicar_cartao)",
		_rel(q) == Rect2(14, 6, 48, 48) and caixa.bg_color == normal.bg_color and caixa.border_color == normal.border_color,
		str(_rel(q)))
	var i: TextureRect = p.icone
	r.checar("engrenagem: icone engrenagem.png 32x32 em (22, 14), Nearest",
		_rel(i) == Rect2(22, 14, 32, 32) and i.texture.resource_path == "res://assets/ui/icones/engrenagem.png"
		and i.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, str(_rel(i)))
	var linha: Control = hud.get_node("Raiz/Topo/Linha")
	var topo: Control = hud.get_node("Raiz/Topo")
	var vistos := {}
	for modo in ["chao", "torre"]:
		jogo.mudar_modo_camera(modo)
		await r.process_frame
		var primeiro: Control = null
		for c in linha.get_children():
			if c is Control and c.visible:
				primeiro = c
				break
		vistos[modo] = [e.is_visible_in_tree(), primeiro.global_position.x - topo.global_position.x]
	r.checar("engrenagem no chao e na torre; o que fica a esquerda na barra andou 72 px (14 + 72)",
		vistos.chao == [true, 86.0] and vistos.torre == [true, 86.0], str(vistos))
	jogo.mudar_modo_camera("chao")


# ---------------------------------------------------------------- abrir e fechar

func _abrir_e_fechar() -> void:
	var arvore: SceneTree = r.root.get_tree()
	p.engrenagem.pressed.emit()
	await r.process_frame
	r.checar("engrenagem abre: menu na tela, arvore pausada, no Continuar, icone apertado",
		p.aberto() and arvore.paused and p.escolhido == "continuar"
		and p.icone.texture.resource_path == "res://assets/ui/icones/engrenagem_apertada.png")
	var agora := int(jogo.agora())
	r.checar("pausado: a hora das obras e do treino continua sendo a do sistema (Jogo.agora())",
		absi(agora - int(Time.get_unix_time_from_system())) <= 1)
	p.engrenagem.pressed.emit()
	r.checar("engrenagem fecha: despausa e o icone volta", not p.aberto() and not arvore.paused
		and p.icone.texture.resource_path == "res://assets/ui/icones/engrenagem.png")
	_acao("ui_cancel")
	var abriu_esc: bool = p.aberto() and arvore.paused
	_acao("ui_cancel")
	r.checar("Esc abre e fecha", abriu_esc and not p.aberto() and not arvore.paused)
	p.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var abriu_voltar: bool = p.aberto() and arvore.paused
	p.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	r.checar("Voltar do Android abre e fecha", abriu_voltar and not p.aberto() and not arvore.paused)
	hud.previa_aberta = true
	p.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	r.checar("com a previa de fundar, o Voltar do Android fica com ela (a pausa nao abre)", not p.aberto())
	hud.previa_aberta = false
	mapa.joystick._dedo = 3
	mapa.movedor._dedo = 3
	mapa.camera._dedos = {3: 0}
	p.definir_margens(9, 9, 9, 9)
	p.abrir()
	r.checar("a pausa solta os dedos; veu inteiro", mapa.joystick._dedo + mapa.movedor._dedo == -2
		and mapa.camera._dedos == {} and p.painel.get_node("Veu").size == p.raiz.get_viewport_rect().size)
	p.definir_margens(0, 0, 0, 0)
	p.fechar()


func _ordem_de_fechar() -> void:
	hud.loja.abrir()
	_acao("ui_cancel")
	r.checar("Esc com a loja aberta: fecha a loja, a pausa nao abre", not hud.loja.visible and not p.aberto())
	hud.painel_quartel.abrir()
	p.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	r.checar("Voltar com o painel do quartel aberto: fecha o painel, a pausa nao abre",
		not hud.painel_quartel.visible and not p.aberto())
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	mapa.posicionador.comecar("fazenda")
	var comecou: bool = mapa.posicionador.ativo
	_acao("ui_cancel")
	r.checar("Esc construindo: cancela a previa de construir, a pausa nao abre", comecou
		and not mapa.posicionador.ativo and not p.aberto())
	mapa.movedor.movendo = true   # mover (levantada sem alvo: o cancelar so solta)
	mapa.movedor.alvo = null
	p.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	r.checar("Voltar movendo: solta a construcao, a pausa nao abre", not mapa.movedor.movendo and not p.aberto())
	_acao("ui_cancel")
	r.checar("Esc com nada aberto (na torre): abre a pausa", p.aberto())
	p.fechar()
	jogo.mudar_modo_camera("chao")
	await r.process_frame


# ---------------------------------------------------------------- medidas

func _medidas(celular: bool) -> void:
	p.abrir()
	p.arrumar()
	var nome := "pausa (%s)" % ("celular" if celular else "PC")
	var veu: ColorRect = p.painel.get_node("Veu")
	var faixa: Panel = p.painel.get_node("Faixa")
	var fs: StyleBoxFlat = faixa.get_theme_stylebox("panel")
	r.checar(nome + ": veu 050407 60% na tela toda; faixa x 0 a 600, 08060B 94%, borda direita 3 px 5C402E",
		veu.color.is_equal_approx(Color(5 / 255.0, 4 / 255.0, 7 / 255.0, 0.6)) and veu.mouse_filter == Control.MOUSE_FILTER_STOP
		and _rel(veu) == Rect2(Vector2.ZERO, p.raiz.size) and _rel(faixa) == Rect2(0, 0, 600, p.raiz.size.y)
		and fs.bg_color.is_equal_approx(Color(8 / 255.0, 6 / 255.0, 11 / 255.0, 0.94)) and fs.border_width_right == 3
		and fs.border_width_left == 0 and fs.border_color == Color("5C402E"), str(_rel(faixa)))
	var t: Label = p.painel.get_node("Titulo")
	r.checar(nome + ": \"Pausa\" letra 64 em (100, 40), FFF7E0", t.text == "Pausa"
		and t.get_theme_font_size("font_size") == 64 and _rel(t).position == Vector2(100, 40)
		and t.get_theme_color("font_color") == Color("FFF7E0"))
	var riscos: Array = p.painel.get_children().filter(func(c): return c is ColorRect and c.name != "Veu")
	r.checar(nome + ": riscos 180x6 em (100, 123) C8602E e (100, 129) 5A2A20", riscos.size() == 2
		and _rel(riscos[0]) == Rect2(100, 123, 180, 6) and riscos[0].color == Color("C8602E")
		and _rel(riscos[1]) == Rect2(100, 129, 180, 6) and riscos[1].color == Color("5A2A20"))
	var itens: Array = ["continuar", "musica", "efeitos", "menu"] if celular \
		else ["continuar", "musica", "efeitos", "tela_cheia", "menu"]
	var topos: Array = TOPOS_CELULAR if celular else TOPOS_PC
	var errados := []
	for i in itens.size():
		var k: String = itens[i]
		var b: Button = p.linhas[k]
		var n: Label = p.rotulo(k)
		var letra := 44 if k in ["continuar", "menu"] else 30
		if not b.is_visible_in_tree() or _rel(b) != Rect2(32, topos[i], 560, 80) or _rel(n).position.x != 100.0 \
				or n.get_theme_font_size("font_size") != letra or n.get_theme_constant("shadow_offset_x") != 3 \
				or n.get_theme_constant("shadow_offset_y") != 3:
			errados.append("%s %s letra %d" % [k, _rel(b), n.get_theme_font_size("font_size")])
	r.checar(nome + ": linhas 560x80 em x 32 nos topos pedidos; nomes em x 100, letra 44 ou 30, sombra 3 px",
		errados.is_empty() and p.itens_visiveis() == itens and p.linhas.tela_cheia.visible != celular, str(errados))
	var f: Label = p.frase
	r.checar(nome + ": frase \"O jogo é salvo antes de sair.\" y %d, letra 18, A79DB8" % (517 if celular else 557),
		f.text == "O jogo é salvo antes de sair." and _rel(f).position.y == (517.0 if celular else 557.0)
		and f.get_theme_font_size("font_size") == 18 and f.get_theme_color("font_color") == Color("A79DB8"))
	p.escolher("efeitos")
	var lt: TextureRect = p.lanterna
	r.checar(nome + ": escolhido em E8B04A com a lanterna 48x72 em x 32, topo + 4; os outros CFC4B8",
		_rel(lt) == Rect2(32, topos[2] + 4, 48, 72) and lt.texture.atlas.resource_path == "res://assets/ui/inicial/marca_lanterna.png"
		and p.rotulo("efeitos").get_theme_color("font_color") == Color("E8B04A")
		and p.rotulo("continuar").get_theme_color("font_color") == Color("CFC4B8"), str(_rel(lt)))
	var area := Rect2(p.raiz.global_position, p.raiz.size)
	var problemas: Array = UiCabe.problemas(p.painel, area)
	problemas.append_array(UiCabe.sobrepostos(p.raiz))
	r.checar(nome + ": tudo cabe, nenhum texto sai da linha e nada por cima de outro", problemas.is_empty(), str(problemas))
	r.checar(nome + ": todo botao com 80 px ou mais", UiCabe.botoes_pequenos(p.raiz).is_empty(),
		str(UiCabe.botoes_pequenos(p.raiz)))
	p.fechar()


# ---------------------------------------------------------------- escolha

func _escolha() -> void:
	p.abrir()
	r.checar("pausa: abre sempre no Continuar", p.escolhido == "continuar")
	_acao("ui_down")
	_acao("ui_down")
	var dois: String = p.escolhido
	_acao("ui_up")
	r.checar("setas cima e baixo andam a escolha", dois == "efeitos" and p.escolhido == "musica")
	p.linhas.menu.mouse_entered.emit()
	r.checar("o mouse em cima escolhe o item", p.escolhido == "menu")
	for k in 10:
		_acao("ui_down")
	r.checar("a escolha nao passa do ultimo item", p.escolhido == "menu")
	p.escolher("continuar")
	_acao("ui_accept")
	r.checar("Enter no Continuar fecha a pausa e despausa", not p.aberto() and not r.root.get_tree().paused)
	p.abrir()
	p.linhas.continuar.pressed.emit()
	r.checar("tocar no Continuar fecha a pausa", not p.aberto())
	var f := 0
	p.animar(0)
	f = p.quadro_lanterna()
	p.animar(5 * 110)
	var cinco: int = p.quadro_lanterna()
	p.animar(6 * 110)
	r.checar("a lanterna anima: 6 quadros de 110 ms, em ciclo", f == 0 and cinco == 5 and p.quadro_lanterna() == 0
		and p.lanterna.texture.region == Rect2(0, 0, 24, 36))


# ---------------------------------------------------------------- volumes e tela cheia

func _volumes_e_tela_cheia() -> void:
	Opcoes.salvar({"musica": 0.8, "efeitos": 0.5, "tela_cheia": false})
	p.abrir()
	r.checar("pausa: abre com os volumes e a tela cheia das opcoes (inicio/opcoes.gd)",
		p.volumes.musica == 80 and p.volumes.efeitos == 50 and not p.tela_cheia
		and p.linhas.musica.get_node("Numero").text == "80")
	var b: Button = p.linhas.musica
	var topo: float = _rel(b).position.y
	var barra: Panel = b.get_node("Barra")
	var bs: StyleBoxFlat = barra.get_theme_stylebox("panel")
	r.checar("volume: barra 260x16 em x 224, topo + 32, fundo 1E140F, borda 3 px 5C402E",
		_rel(barra) == Rect2(224, topo + 32, 260, 16) and bs.bg_color == Color("1E140F") and bs.border_width_top == 3
		and bs.border_color == Color("5C402E"), str(_rel(barra)))
	p.definir_volume("musica", 47)
	var pino: ColorRect = b.get_node("Pino")
	var cheio: ColorRect = barra.get_node("Cheio")
	var num: Label = b.get_node("Numero")
	r.checar("volume: de 5 em 5; pino 20x36 FFF7E0 em x 224 + volume * 2,4; cheio F2C14E; numero letra 26 em x 502",
		p.volumes.musica == 45 and _rel(pino).position.x == 224.0 + 45 * 2.4 and pino.size == Vector2(20, 36)
		and pino.color == Color("1E140F") and cheio.color == Color("F2C14E") and cheio.size.x > 0.0
		and num.text == "45" and _rel(num).position.x == 502.0 and num.get_theme_font_size("font_size") == 26,
		str(_rel(pino)))
	var d := Opcoes.carregar()
	var musica_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Opcoes.CANAL_MUSICA))
	r.checar("volume vale na hora: gravado nas opcoes e no canal Musica", is_equal_approx(d.musica, 0.45)
		and is_equal_approx(musica_db, linear_to_db(0.45)))
	p.definir_volume("efeitos", 140)
	var maximo: int = p.volumes.efeitos
	p.definir_volume("efeitos", -20)
	r.checar("volume fica de 0 a 100; 0 deixa o canal mudo", maximo == 100 and p.volumes.efeitos == 0
		and AudioServer.is_bus_mute(AudioServer.get_bus_index(Opcoes.CANAL_EFEITOS)))
	p.escolher("musica")
	_acao("ui_right")
	var mais: int = p.volumes.musica
	_acao("ui_left")
	_acao("ui_left")
	r.checar("setas esquerda e direita mudam o volume de 5 em 5", mais == 50 and p.volumes.musica == 40)
	var toque: Control = b.get_node("Toque")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(10 + 60 * 2.4, 40)   # o meio do pino no volume 60
	toque.gui_input.emit(e)
	r.checar("toque na barra (80 de altura) leva o volume para o dedo", p.volumes.musica == 60
		and toque.size.y == 80.0 and _rel(toque).position.y == topo and p.escolhido == "musica")

	var linha: Button = p.linhas.tela_cheia
	var tl: float = _rel(linha).position.y
	var chave: Panel = linha.get_node("Chave")
	var pc: ColorRect = chave.get_node("Pino")
	var estado: Label = linha.get_node("Estado")
	var desligada: bool = estado.text == "desligada" and _rel(pc).position.x == 272.0 + 3
	p.escolher("tela_cheia")
	_acao("ui_accept")
	var cs: StyleBoxFlat = chave.get_theme_stylebox("panel")
	r.checar("tela cheia: chave 72x36 em x 272, topo + 22, pino 30x30; ligada F2C14E; texto em x 362",
		desligada and _rel(chave) == Rect2(272, tl + 22, 72, 36) and pc.size == Vector2(30, 30)
		and p.tela_cheia and cs.bg_color == Color("F2C14E") and _rel(pc).position.x == 272.0 + 72 - 3 - 30
		and estado.text == "ligada" and _rel(estado).position.x == 362.0, str(_rel(chave)))
	r.checar("tela cheia vale na hora (gravada nas opcoes)", Opcoes.carregar().tela_cheia)
	p.definir_tela_cheia(false)
	p.fechar()


# ---------------------------------------------------------------- voltar ao menu

func _voltar_ao_menu() -> void:
	var foi := []
	p.navegar = false
	p.foi_para_inicio.connect(func(): foi.append(true))
	var bloqueado: bool = save.bloqueado
	save.bloqueado = false
	p.abrir()
	jogo.marcar_mudanca()
	save.estado_carga = "sem_save"
	var antes: int = save.gravacoes
	p.escolher("menu")
	_acao("ui_accept")
	r.checar("Voltar ao menu: grava, despausa e abre a tela inicial", foi == [true] and save.estado_carga == "ok" and save.gravacoes == antes + 1
		and not p.aberto() and not r.root.get_tree().paused)
	save.bloqueado = bloqueado
	p.navegar = true
