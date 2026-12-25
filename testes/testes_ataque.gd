extends RefCounted
## Ataque sem a bolinha (lote A1): a mira (combate/mira.gd) e a entrada de ataque da rua
## (ui/entrada_ataque.gd), com toque, mouse, joystick, HUD e toques cortados. Roda com a
## rua aberta, depois dos testes de combate.

const Mira := preload("res://combate/mira.gd")
const Golpes := preload("res://combate/golpes.gd")
const Direcoes := preload("res://heroi/direcoes.gd")
const FICHA_GOBLIN := preload("res://tropas/fichas/goblin.tres")
const OFFSET_GOBLIN := Vector2(-11, -21)  ## o do inimigos/goblin.tscn (pe do goblin)
const DIRS := ["direita", "baixo", "esquerda", "cima"]
const VETOR := {"direita": Vector2.RIGHT, "baixo": Vector2.DOWN, "esquerda": Vector2.LEFT, "cima": Vector2.UP}
## Toques no corpo do goblin que podem virar o heroi para o lado errado (fracao).
const MAX_ERRADOS_CORPO := 0.02

var r
var rua: Node
var heroi: Node2D
var entrada: Control
var pedidos := []


func rodar(executor, _jogo: Node, mapa_rua: Node) -> void:
	r = executor
	rua = mapa_rua
	heroi = rua.heroi
	entrada = rua.entrada_ataque
	_primeiro_que_acontece()
	_direcao_sem_folga()
	_corpo_do_goblin()
	var guardado: Vector2 = heroi.pos_mapa
	var dir_guardada: String = heroi.direcao
	entrada.golpe_pedido.connect(_ouvir)
	_bolinha_saiu()
	await _toque_e_joystick()
	await _mouse()
	await _forte_com_sinal()
	await _hud()
	await _cortados()
	await _joystick_sem_foco()
	await _vira_so_se_sair()
	await _no_heroi()
	entrada.golpe_pedido.disconnect(_ouvir)
	entrada.relogio_teste = -1
	_zerar()
	heroi.pos_mapa = guardado
	heroi.position = heroi.mundo_de(guardado)
	heroi.direcao = dir_guardada


func _ouvir(g: String, _ponto: Vector2) -> void:
	pedidos.append(g)


func _zerar() -> void:
	heroi.espada.cancelar()
	heroi.espada.pronto_em = 0.0
	entrada.cancelar()
	pedidos.clear()


# ---------------------------------------------------------------- regras puras

## Cenarios do QA: [nome, eventos [[ms, deslocamento]], soltar [ms, deslocamento], golpe].
func _cenarios() -> Array:
	var tremer := []
	for i in 11:
		tremer.append([i * 50, Vector2(15.0 if i % 2 else -15.0, 0.0) * (0.5 if i % 3 else 1.0)])
	return [
		["tremer 15 px por 0,5 s = forte", tremer, [500, Vector2(15, 0)], Mira.FORTE],
		["25 px em 0,2 s e soltar em 0,6 s = arco", [[100, Vector2(10, 0)], [200, Vector2(25, 0)]],
			[600, Vector2(25, 0)], Mira.ARCO],
		["0,45 s parado e depois 40 px = forte", [[100, Vector2.ZERO], [450, Vector2.ZERO],
			[500, Vector2(40, 0)]], [600, Vector2(40, 0)], Mira.FORTE],
		["toque rapido = estocada", [[50, Vector2(2, 1)]], [120, Vector2(2, 1)], Mira.ESTOCADA],
		["soltar em 0,3 s (entre 0,25 e 0,4) = estocada", [[150, Vector2(3, 0)]], [300, Vector2(3, 0)], Mira.ESTOCADA],
		["soltar em 0,39 s = estocada", [], [390, Vector2.ZERO], Mira.ESTOCADA],
		["soltar em 0,41 s = forte", [], [410, Vector2.ZERO], Mira.FORTE],
	]


## Cenarios que a regra "decidir" erra. decidir(eventos, soltar) -> golpe.
func _cenarios_errados(decidir: Callable) -> Array:
	var erros := []
	for c in _cenarios():
		var g: String = decidir.call(c[1], c[2])
		if g != c[3]:
			erros.append([c[0], g])
	return erros


func _decidir_mira(eventos: Array, soltar: Array) -> String:
	var t = Mira.Toque.new(Vector2(500, 300), 0)
	for e in eventos:
		t.atualizar(Vector2(500, 300) + e[1], e[0])
	return t.soltar(Vector2(500, 300) + soltar[1], soltar[0])


## Copia quebrada: decide so pela distancia e pelo tempo ao soltar.
func _decidir_ao_soltar(_eventos: Array, soltar: Array) -> String:
	if soltar[1].length() > Mira.ARCO_PX:
		return Mira.ARCO
	return Mira.FORTE if soltar[0] >= Mira.TEMPO_FORTE * 1000.0 else Mira.ESTOCADA


func _primeiro_que_acontece() -> void:
	var erros := _cenarios_errados(_decidir_mira)
	r.checar("arco ou forte: vale o que acontecer primeiro (tremer 15 px = forte; 25 px em 0,2 s = arco; 0,45 s parado e depois 40 px = forte; soltar antes de 0,4 s = estocada)",
		erros.is_empty(), str(erros))
	erros = _cenarios_errados(_decidir_ao_soltar)
	r.checar("copia quebrada (decide so pela distancia ao soltar): o teste REPROVA",
		not erros.is_empty(), str(erros))
	var t = Mira.Toque.new(Vector2.ZERO, 0, false)
	t.atualizar(Vector2(60, 0), 100)
	r.checar("mouse: arrastar com o esquerdo nao vira arco (estocada ao soltar cedo, forte depois de 0,4 s)",
		t.soltar(Vector2(60, 0), 200) == Mira.ESTOCADA
		and Mira.Toque.new(Vector2.ZERO, 0, false).soltar(Vector2(60, 0), 450) == Mira.FORTE)
	r.checar("os golpes da mira: estocada, arco (horizontal, ate 3 alvos) e forte (vertical, 1 alvo)",
		Golpes.GOLPES[Mira.ARCO].max_alvos == 3 and Golpes.GOLPES[Mira.FORTE].max_alvos == 1
		and Golpes.GOLPES[Mira.FORTE].dano == 12 and Golpes.GOLPES[Mira.ARCO].dano == 5
		and Golpes.GOLPES[Mira.ESTOCADA].dano == 6)


## Lados errados de pontos a 40 graus (e a 50) em volta, com o heroi olhando antes para cada
## um dos 4. direcao(v, atual) -> lado.
func _lados_errados(direcao: Callable) -> Array:
	var erros := []
	for base_ang in [0.0, 90.0, 180.0, 270.0]:
		for desvio in [-40.0, 40.0]:
			var ang := deg_to_rad(base_ang + desvio)
			var v := Vector2.RIGHT.rotated(ang) * 50.0
			var certo: String = DIRS[int(base_ang / 90.0)]
			for atual in DIRS:
				var lado: String = direcao.call(v, atual)
				if lado != certo:
					erros.append([base_ang + desvio, atual, lado])
	return erros


func _direcao_sem_folga() -> void:
	var erros := _lados_errados(func(v, _atual): return Mira.direcao_para(Vector2.ZERO, v))
	r.checar("direcao do ataque sem folga: ponto a 40 graus da o lado mais perto, olhando antes para qualquer dos 4",
		erros.is_empty(), str(erros))
	erros = _lados_errados(func(v, atual): return Direcoes.reta_de(v, atual))
	r.checar("copia quebrada (Direcoes.reta_de, com a folga de 25%): o teste REPROVA", not erros.is_empty())
	r.checar("ponto em cima do corpo: o heroi nao vira (direcao vazia)",
		Mira.direcao_para(Vector2(3, 4), Vector2(3, 4)) == "")


## Fracao dos pixels pintados do goblin (4 vizinhos, a "dist" casas) que viram o heroi
## para o lado errado, medindo de "origem_de(pe)"; e se o meio do corpo da o lado certo.
func _toques_no_goblin(dist: float, origem_de: Callable) -> Array:
	var tex: Texture2D = FICHA_GOBLIN.animacoes.get_frame_texture("parado_sudeste", 0)
	var img := tex.get_image()
	var usado := img.get_used_rect()
	var casa: float = rua.mundo_de(Vector2.RIGHT).distance_to(rua.mundo_de(Vector2.ZERO))
	var pe := Vector2(500, 500)
	var de: Vector2 = origem_de.call(pe)
	var total := 0
	var errados := 0
	var meio_errado := []
	for d: String in DIRS:
		var pe_goblin: Vector2 = pe + VETOR[d] * dist * casa
		var canto := pe_goblin + OFFSET_GOBLIN
		for y in range(usado.position.y, usado.end.y):
			for x in range(usado.position.x, usado.end.x):
				if img.get_pixel(x, y).a <= 0.0:
					continue
				total += 1
				if Mira.direcao_para(de, canto + Vector2(x, y) + Vector2(0.5, 0.5)) != d:
					errados += 1
		var meio := canto + Vector2(usado.get_center())
		if Mira.direcao_para(de, meio) != d:
			meio_errado.append(d)
	return [float(errados) / maxf(total, 1.0), meio_errado]


func _corpo_do_goblin() -> void:
	r.checar("o goblin tem a animacao parado_sudeste (para medir o corpo dele)",
		FICHA_GOBLIN.animacoes.has_animation("parado_sudeste"))
	var falhas := []
	var medidas := []
	for dist in [1.0, 0.6, 0.5]:
		var m := _toques_no_goblin(dist, func(pe): return Mira.origem(pe))
		medidas.append("%.1f%% a %s casa" % [m[0] * 100.0, dist])
		if m[0] > MAX_ERRADOS_CORPO or not m[1].is_empty():
			falhas.append([dist, m])
	r.checar("tocar no corpo de um goblin em volta do heroi (1, 0,6 e 0,5 casa) da o lado do goblin, medindo do corpo do heroi (%s errados)" % ", ".join(medidas),
		falhas.is_empty(), str(falhas))
	var pe_errado := false
	medidas.clear()
	for dist in [1.0, 0.6, 0.5]:
		var m := _toques_no_goblin(dist, func(pe): return pe)
		medidas.append("%.1f%%" % (m[0] * 100.0))
		pe_errado = pe_errado or m[0] > MAX_ERRADOS_CORPO
	r.checar("copia quebrada (direcao medida do pe: %s errados): o teste REPROVA" % ", ".join(medidas), pe_errado)


# ---------------------------------------------------------------- entrada na rua

func _bolinha_saiu() -> void:
	r.checar("a bolinha de ataque saiu do HUD e da rua",
		rua.hud.get_node_or_null("Raiz/BolinhaAtaque") == null and not "bolinha_ataque" in rua.hud
		and not ResourceLoader.exists("res://ui/bolinha_ataque.gd"))
	r.checar("a entrada de ataque esta na rua, ligada ao joystick, e pede o golpe a rua",
		entrada != null and entrada.is_visible_in_tree() and entrada.joystick == rua.joystick
		and entrada.golpe_pedido.is_connected(rua.pedir_golpe))


func _ponto_direita() -> Vector2:
	var tela: Vector2 = rua.get_viewport().get_visible_rect().size
	return Vector2(tela.x * 0.8, tela.y * 0.4)


func _toque_e_joystick() -> void:
	_zerar()
	entrada.relogio_teste = 1000
	var p := _ponto_direita()
	r._dedo(1, p, true)
	entrada.relogio_teste = 1100
	r._dedo(1, p, false)
	r.checar("toque rapido na metade direita = estocada", pedidos == [Mira.ESTOCADA], str(pedidos))
	pedidos.clear()
	# arco: deslizar mais de 20 px antes de 0,4 s sai na hora, para o lado onde encostou
	r._dedo(1, p, true)
	entrada.relogio_teste = 1200
	r._arrastar_dedo(1, p, p + Vector2(0, 30))
	r.checar("deslizar 30 px = arco na hora (antes de soltar)", pedidos == [Mira.ARCO], str(pedidos))
	r._dedo(1, p + Vector2(0, 30), false)
	r.checar("soltar depois do arco nao pede outro golpe", pedidos == [Mira.ARCO], str(pedidos))
	pedidos.clear()
	# joystick com o dedo 0 na metade esquerda; o dedo 1 ataca mesmo na metade esquerda
	var esq := Vector2(200, 500)
	r._dedo(0, esq, true)
	r._dedo(1, esq + Vector2(120, -60), true)
	r._dedo(1, esq + Vector2(120, -60), false)
	r.checar("com o joystick em uso, o segundo dedo ataca (mesmo na metade esquerda)",
		pedidos == [Mira.ESTOCADA] and rua.joystick.em_uso(), str(pedidos))
	r._dedo(0, esq, false)
	await r.process_frame
	pedidos.clear()
	# sem ninguem andando, o primeiro dedo na metade esquerda e do joystick: so o toque rapido ataca
	_zerar()
	heroi.direcao = "cima"
	var heroi_tela: Vector2 = heroi.get_global_transform_with_canvas().origin
	var esq2 := Vector2(minf(heroi_tela.x - 100.0, rua.get_viewport().get_visible_rect().size.x * 0.4), heroi_tela.y)
	r._dedo(0, esq2, true)
	r._dedo(0, esq2, false)
	r.checar("sem ninguem andando, toque rapido na metade esquerda = estocada (pelo joystick), para o lado tocado",
		heroi.espada.golpe == Mira.ESTOCADA and heroi.direcao == "esquerda",
		"%s %s" % [heroi.espada.golpe, heroi.direcao])
	_zerar()
	r._dedo(0, esq2, true)
	r._arrastar_dedo(0, esq2, esq2 + Vector2(60, 0))
	await r.process_frame
	var andou: bool = rua.joystick.vetor.length() > 0.5
	r._dedo(0, esq2 + Vector2(60, 0), false)
	r.checar("arrastar na metade esquerda continua sendo andar (sem golpe)",
		andou and pedidos.is_empty() and not heroi.espada.golpeando, str(pedidos))
	await r.process_frame
	_zerar()


func _mouse() -> void:
	_zerar()
	var p := _ponto_direita()
	entrada.relogio_teste = 5000
	r._botao(p, true)
	entrada.relogio_teste = 5390
	r._botao(p, false)
	entrada.relogio_teste = 6000
	r._botao(p, true)
	entrada.relogio_teste = 6410
	r._botao(p, false)
	r._botao(p, true, MOUSE_BUTTON_RIGHT)
	r._botao(p, false, MOUSE_BUTTON_RIGHT)
	r.checar("mouse: clique esquerdo (0,39 s) = estocada; segurar 0,41 s = forte; clique direito = arco",
		pedidos == [Mira.ESTOCADA, Mira.FORTE, Mira.ARCO], str(pedidos))
	pedidos.clear()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = p
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.pressed = true
	r.vp.push_input(e, true)
	var e2: InputEventMouseButton = e.duplicate()
	e2.pressed = false
	r.vp.push_input(e2, true)
	r.checar("o mouse que a Godot cria a partir do toque nao ataca", pedidos.is_empty(), str(pedidos))
	# copia quebrada: sem o filtro do mouse emulado, o toque vira dois golpes
	var fonte := FileAccess.get_file_as_string("res://ui/entrada_ataque.gd")
	var sem_filtro := fonte.replace(
		"elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:",
		"elif event is InputEventMouseButton:")
	var copia := _copia(sem_filtro)
	var ouvidos := []
	copia.golpe_pedido.connect(func(g, _p): ouvidos.append(g))
	r.vp.push_input(e, true)
	r.vp.push_input(e2, true)
	r.checar("copia quebrada (sem o filtro do mouse emulado): o teste REPROVA",
		sem_filtro != fonte and not ouvidos.is_empty(), str(ouvidos))
	copia.queue_free()
	await r.process_frame
	_zerar()


## Copia da entrada com a fonte dada, na rua (a de verdade fica desligada ate free).
func _copia(fonte: String) -> Control:
	var s := GDScript.new()
	s.source_code = fonte
	s.reload()
	var c: Control = s.new()
	c.joystick = rua.joystick
	entrada.ativo = false
	c.tree_exiting.connect(func(): entrada.ativo = true)
	rua.hud.get_node("Raiz").add_child(c)
	c.relogio_teste = 9000
	return c


func _forte_com_sinal() -> void:
	_zerar()
	var p := _ponto_direita()
	entrada.relogio_teste = 10000
	r._dedo(1, p, true)
	await r.process_frame
	var antes: bool = heroi.sinal_forte.visible
	entrada.relogio_teste = 10450
	await r.process_frame
	await r.process_frame
	var carregou: bool = heroi.sinal_forte.visible
	r._dedo(1, p, false)
	r.checar("segurar o dedo parado 0,4 s: o sinal do golpe forte aparece no heroi (antes nao), e soltar = forte",
		not antes and carregou and pedidos == [Mira.FORTE], "%s %s %s" % [antes, carregou, pedidos])
	r.checar("soltar esconde o sinal do golpe forte", not heroi.sinal_forte.visible)
	_zerar()


func _hud() -> void:
	_zerar()
	var botao: Control = null
	for c in rua.get_tree().get_nodes_in_group(entrada.GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_area():
			botao = c
			break
	r.checar("a rua tem um botao do HUD visivel para o teste", botao != null)
	if botao == null:
		return
	var dentro := botao.get_global_rect().get_center()
	var fora := _ponto_direita()
	entrada.relogio_teste = 20000
	r._dedo(1, dentro, true)
	r._dedo(1, dentro, false)
	r._dedo(1, dentro, true)
	entrada.relogio_teste = 20500
	r._arrastar_dedo(1, dentro, fora)
	r._dedo(1, fora, false)
	r._botao(dentro, true)
	r._botao(fora, false)
	r._botao(dentro, true, MOUSE_BUTTON_RIGHT)
	r.checar("botao do HUD nunca vira ataque (tocar, comecar no botao e soltar fora, dedo e mouse)",
		pedidos.is_empty(), "%s em %s" % [pedidos, botao.name])
	_zerar()


func _cortados() -> void:
	_zerar()
	var p := _ponto_direita()
	entrada.relogio_teste = 30000
	r._dedo(1, p, true)
	var e := InputEventScreenTouch.new()
	e.index = 1
	e.position = p
	e.canceled = true
	r.vp.push_input(e, true)
	r._dedo(1, p, true)
	r._dedo(1, p, false)
	r.checar("toque cancelado nao ataca, e o toque seguinte funciona", pedidos == [Mira.ESTOCADA], str(pedidos))
	pedidos.clear()
	var sem_foco := _perder_foco(entrada)
	r.checar("perder o foco (Alt+Tab, notificacao) segurando: nao sai golpe ao voltar, e o clique seguinte funciona",
		sem_foco == [Mira.ESTOCADA], str(sem_foco))
	var fonte := FileAccess.get_file_as_string("res://ui/entrada_ataque.gd")
	var quebrada := fonte.replace("func _notification(what: int) -> void:", "func _sem_foco(what: int) -> void:")
	var copia := _copia(quebrada)
	var ouvidos := _perder_foco(copia)
	r.checar("copia quebrada (sem o tratamento do foco): o teste REPROVA",
		quebrada != fonte and ouvidos != [Mira.ESTOCADA], str(ouvidos))
	copia.queue_free()
	await r.process_frame
	pedidos.clear()
	# desmaio desliga a entrada (rua._ao_desmaiar): o dedo apertado solta sem golpe
	r._dedo(1, p, true)
	entrada.definir_ativo(false)
	r._dedo(1, p, false)
	entrada.definir_ativo(true)
	r._dedo(1, p, true)
	r._dedo(1, p, false)
	var fonte_rua := FileAccess.get_file_as_string("res://combate/luta_no_mapa.gd")  # M5f1: o desmaio da rua mora aqui
	var desmaio := fonte_rua.substr(fonte_rua.find("func _ao_desmaiar"), 200)
	r.checar("desmaio desliga a entrada de ataque: o toque apertado solta sem golpe e, ligada de novo, o toque funciona",
		pedidos == [Mira.ESTOCADA] and "entrada_ataque.definir_ativo(false)" in desmaio, str(pedidos))
	_zerar()


## Aperta o mouse, perde o foco, espera 0,5 s, solta (o sistema manda o soltar depois) e
## da um clique rapido. Devolve os golpes pedidos pela entrada "e".
func _perder_foco(e: Control) -> Array:
	var ouvidos := []
	var ouvir := func(g, _p): ouvidos.append(g)
	e.golpe_pedido.connect(ouvir)
	var p := _ponto_direita()
	e.relogio_teste = 40000
	r._botao(p, true)
	e.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	e.relogio_teste = 40500
	e._process(0.0)
	r._botao(p, false)
	e.relogio_teste = 41000
	r._botao(p, true)
	e.relogio_teste = 41100
	r._botao(p, false)
	e.golpe_pedido.disconnect(ouvir)
	return ouvidos


## Dedo no joystick andando, perde o foco (cada um dos 3 avisos) e o "soltou" chega
## depois. Devolve, por aviso: [solto na hora, vetor zerado, sem toque rapido, o toque
## seguinte liga de novo].
func _joystick_largado(j: Control, avisos: Array) -> Array:
	var tela: Vector2 = r._tela()
	var esq := Vector2(tela.x * 0.2, tela.y * 0.6)
	var res := []
	for aviso in avisos:
		var rapidos := []
		var ouvir := func(p): rapidos.append(p)
		j.toque_rapido.connect(ouvir)
		r._dedo(0, esq, true)
		r._arrastar_dedo(0, esq, esq + Vector2(56, 0))
		var andando: bool = j.em_uso() and j.vetor.length() > 0.9
		j.notification(aviso)
		var solto: bool = andando and not j.em_uso()
		var zerado: bool = j.vetor == Vector2.ZERO
		r._dedo(0, esq + Vector2(56, 0), false)  # o sistema manda o soltar depois (ou nunca)
		r._dedo(0, esq, true)
		var de_novo: bool = j.em_uso()
		r._dedo(0, esq, false)
		j.toque_rapido.disconnect(ouvir)
		res.append([solto, zerado, rapidos.size() <= 1 and not (rapidos.size() == 1 and rapidos[0] != esq), de_novo])
	return res


func _joystick_sem_foco() -> void:
	_zerar()
	var joy: Control = rua.joystick
	var avisos := [Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
		Node.NOTIFICATION_APPLICATION_PAUSED]
	var nomes := ["foco da janela (Alt+Tab)", "foco da aplicacao (puxar a notificacao)", "app pausado"]
	var res := _joystick_largado(joy, avisos)
	for i in avisos.size():
		r.checar("joystick andando e perde o %s: solta na hora, o heroi para e o toque seguinte funciona" % nomes[i],
			res[i] == [true, true, true, true], str(res[i]))
	# andando, perde o foco e o "soltou" nunca chega: o heroi nao sai do lugar
	var tela: Vector2 = r._tela()
	var esq := Vector2(tela.x * 0.2, tela.y * 0.6)
	r._dedo(0, esq, true)
	r._arrastar_dedo(0, esq, esq + Vector2(56, 0))
	joy.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await r.process_frame
	var parado_em: Vector2 = heroi.pos_mapa
	await r._esperar(0.25)
	r.checar("perdeu o foco andando e o soltar nunca chegou: o heroi nao anda sozinho",
		heroi.pos_mapa == parado_em, "%s -> %s" % [parado_em, heroi.pos_mapa])
	r._dedo(0, esq + Vector2(56, 0), false)
	# copia quebrada: o joystick sem o tratamento do foco
	var fonte := FileAccess.get_file_as_string("res://ui/joystick.gd")
	var quebrada := fonte.replace("func _notification(what: int) -> void:", "func _sem_foco(what: int) -> void:")
	var s := GDScript.new()
	s.source_code = quebrada
	var reprova := false
	if quebrada != fonte and s.reload() == OK:
		var copia: Control = s.new()
		joy.definir_ativo(false)
		entrada.ativo = false
		rua.hud.get_node("Raiz").add_child(copia)
		var rc := _joystick_largado(copia, avisos)
		reprova = rc.all(func(x): return not x[0])
		copia.queue_free()
		joy.definir_ativo(true)
		entrada.ativo = true
		await r.process_frame
	r.checar("copia quebrada (joystick sem o tratamento do foco): segue em uso nos 3 avisos, o teste REPROVA", reprova)
	_zerar()


func _vira_so_se_sair() -> void:
	_zerar()
	heroi.direcao = "direita"
	var primeiro: bool = heroi.atacar_para(Mira.ESTOCADA, "baixo")
	var no_meio: bool = heroi.atacar_para(Mira.ESTOCADA, "cima")
	var dir_meio: String = heroi.direcao
	heroi.espada.cancelar()  # golpe acabou, recarga continua
	var na_recarga: bool = heroi.atacar_para(Mira.ESTOCADA, "esquerda")
	r.checar("o heroi so vira se o golpe sair: toque para o outro lado no meio do golpe ou na recarga nao vira",
		primeiro and not no_meio and not na_recarga and dir_meio == "baixo" and heroi.direcao == "baixo",
		"%s %s %s %s %s" % [primeiro, no_meio, na_recarga, dir_meio, heroi.direcao])
	# copia quebrada: vira antes de conferir a recarga
	var fonte := FileAccess.get_file_as_string("res://heroi/heroi.gd")
	var trecho := "\tif desmaiado or not ativo or not espada.pode_atacar():\n\t\treturn false\n\tif d != \"\" and d != direcao:\n\t\tdirecao = d\n\t\t_guardar()\n"
	var trocado := "\tif d != \"\" and d != direcao:\n\t\tdirecao = d\n\t\t_guardar()\n\tif desmaiado or not ativo or not espada.pode_atacar():\n\t\treturn false\n"
	var s := GDScript.new()
	s.source_code = fonte.replace(trecho, trocado)
	var virou := false
	if s.source_code != fonte and s.reload() == OK:
		var falso: Node2D = s.new()
		falso.espada = heroi.espada
		falso.mapa = rua
		falso.pos_mapa = heroi.pos_mapa
		falso.direcao = "baixo"
		falso.atacar_para(Mira.ESTOCADA, "esquerda")
		virou = falso.direcao != "baixo"
		falso.free()
		heroi._guardar()
	r.checar("copia quebrada (vira antes de conferir a recarga): o teste REPROVA", virou)
	_zerar()


func _no_heroi() -> void:
	# pelo toque de verdade: um ponto a direita do heroi na tela vira para a direita e golpeia
	_zerar()
	heroi.direcao = "cima"
	var h: Vector2 = heroi.get_global_transform_with_canvas().origin
	var tela: Vector2 = rua.get_viewport().get_visible_rect().size
	var ponto := Vector2(minf(h.x + 150.0, tela.x - 20.0), h.y - 10.0)
	entrada.relogio_teste = 50000
	r._dedo(1, ponto, true)
	r._dedo(1, ponto, false)
	r.checar("toque a direita do heroi: ele vira para a direita e da a estocada (sem andar ate o ponto)",
		heroi.direcao == "direita" and heroi.espada.golpe == Mira.ESTOCADA and not heroi.andando,
		"%s %s" % [heroi.direcao, heroi.espada.golpe])
	_zerar()
