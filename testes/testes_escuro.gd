extends RefCounted
## Testes do lote D2 (dia e noite: o escuro). Os numeros decididos estao escritos a mao (nao
## lidos do codigo testado). Cada regra tem uma copia quebrada que reprova:
## a) camadas: o mundo (0) < escuro (1) < acima do escuro (2) < HUD do mundo (3) < "Carregando"
##    e medidor; a tela cheia nao pega o toque; o shader so multiplica (blend_mul) e nao le a tela;
##    azul-escuro, no maximo 70%, bordas mais escuras; lugar para 12 luzes da vila, nenhuma ligada;
## b) a forca segue Jogo.escuro(): de dia a camada fica invisivel; entardecer e amanhecer pela metade;
## c) luz do heroi: raio de 6 casas (32 px cada) no zoom de agora: 384 px no zoom 2, 192 no zoom 1,
##    e na torre pelo zoom da camera dela; o centro e o heroi na tela;
## d) nao escurecem: loja, painel do quartel, aviso, tela de desmaio (no HUD) e o "Carregando";
##    a previa de fundar desenha por cima do escuro de noite (e de dia como antes);
## e) a base e a rua antigas nao tem noite (nem a camada, e o HUD fica na camada de sempre);
## f) medidor: o passeio do mundo da a volta e cruza a emenda; com ele a noite fica forcada (so a
##    tela: relogio e save iguais) e volta ao normal no fim.
## Acertos do qa (D2): a base e a rua abertas de verdade; a noite liga sozinha (sem chamar
## atualizar); as contas do shader; o posicionador por cima do HUD; onde a previa desenhou.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const Medidor := preload("res://medidor/medidor.gd")
const Passeio := preload("res://medidor/passeio.gd")
const ESCURO := "res://noite/escuro.gd"
const SHADER := "res://noite/escuro.gdshader"
const MUNDO := "res://mundo/mapa_mundo.gd"
const PREVIA := "res://fundar/previa_fundar.gd"
const MEDIDOR := "res://medidor/medidor.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const POSICIONADOR := "res://construir/posicionador.gd"
const CENAS_ANTIGAS := ["res://base/base.tscn", "res://rua/rua.tscn"]
const COPIA_PREVIA := "_copia_previa_d2_"  ## user://_copia_previa_d2_0.gd, _1...

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const CAMADA_MUNDO := 0
const CAMADA_ESCURO := 1
const CAMADA_ACIMA := 2
const CAMADA_HUD_MUNDO := 3
const CAMADA_HUD_ANTIGA := 1
const FORCA_MAXIMA := 0.7
const MIOLO := 0.45
const LUZ_MAXIMA := 0.85
## trechos das contas do shader (escritos a mao)
const CONTAS_SHADER := [
	"forca * forca_maxima *",
	"f *= 1.0 - luz * luz_maxima;",
	"return 1.0 - smoothstep(raio * miolo, raio,",
	"(1.0 - borda) + borda * vinheta",
]
const CASA_PX := 32.0
const RAIO_CASAS := 6.0
const MAXIMO_LUZES := 12
const HORA_DIA := 100.0
const HORA_ENTARDECER := 405.0  ## metade do entardecer: forca 0,5
const HORA_NOITE := 450.0
const HORA_AMANHECER := 585.0   ## metade do amanhecer: forca 0,5
const PASTA_MEDIDOR := "user://medidor_teste_d2"
const QUADROS := 3
const QUADROS_CURTO := 2

var r
var jogo: Node
var save: Node
var telas: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	telas = r.root.get_node("Telas")
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	var hora: float = jogo.hora_do_dia
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	await _antigas()
	_sair()
	for parte in [_camadas, _forca, _luz, _torre, _nao_escurecem, _previa, _medidor]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	for arq in DirAccess.get_files_at(PASTA_MEDIDOR):
		DirAccess.remove_absolute(PASTA_MEDIDOR.path_join(arq))
	DirAccess.remove_absolute(PASTA_MEDIDOR)
	for arq in DirAccess.get_files_at("user://"):
		if arq.begins_with(COPIA_PREVIA):
			DirAccess.remove_absolute("user://".path_join(arq))
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.bloqueado = false
	save.carregar()
	jogo.hora_do_dia = hora
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio
	_religar_base(da_base)


# ---------------------------------------------------------------- ajudantes

func _desligar_base() -> Array:
	var tiradas := []
	for l in jogo.modo_camera_mudou.get_connections():
		var c: Callable = l.callable
		if c.get_method() == "_aplicar_modo" and is_instance_valid(c.get_object()):
			jogo.modo_camera_mudou.disconnect(c)
			tiradas.append(l)
	return tiradas


func _religar_base(tiradas: Array) -> void:
	for l in tiradas:
		var c: Callable = l.callable
		if c.is_valid() and not jogo.modo_camera_mudou.is_connected(c):
			jogo.modo_camera_mudou.connect(c, l.flags)
			c.call(jogo.modo_camera)


func _sair() -> void:
	jogo.modo_camera = "chao"
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.relogio_do_dia_no_process = false
	telas.trocando = false
	save.bloqueado = false


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou se nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _partida_no_mundo() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.hora_do_dia = HORA_DIA


func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	r.root.add_child(m)
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)


## Um escuro do script "s" ligado no mundo "m" (para as copias de noite/escuro.gd).
func _escuro_de(s: GDScript, m: Node) -> CanvasLayer:
	var e: CanvasLayer = s.new()
	e.name = "EscuroCopia"
	m.add_child(e)
	e.configurar(m)
	return e


func _soltar_escuro(e: CanvasLayer) -> void:
	if is_instance_valid(e.acima):
		e.acima.get_parent().remove_child(e.acima)
		e.acima.free()
	e.get_parent().remove_child(e)
	e.free()


func _param(e: CanvasLayer, nome: String):
	return (e.retangulo.material as ShaderMaterial).get_shader_parameter(nome)


# ---------------------------------------------------------------- a) camadas e shader

## Problemas das camadas e do shader do escuro "e" no mundo "m".
func _erros_camadas(m: Node, e: CanvasLayer) -> Array:
	var p := []
	if e.layer != CAMADA_ESCURO or e.acima.layer != CAMADA_ACIMA or m.hud.layer != CAMADA_HUD_MUNDO:
		p.append("camadas: escuro %d, acima %d, HUD %d" % [e.layer, e.acima.layer, m.hud.layer])
	if not (CAMADA_MUNDO < e.layer and e.layer < e.acima.layer and e.acima.layer < m.hud.layer and m.hud.layer < telas.layer):
		p.append("ordem: mundo %d, escuro %d, acima %d, HUD %d, Carregando %d" % [CAMADA_MUNDO, e.layer, e.acima.layer, m.hud.layer, telas.layer])
	if not e.acima.follow_viewport_enabled:
		p.append("acima do escuro nao segue a camera")
	if e.retangulo.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		p.append("toque: a tela do escuro pega o toque")
	if e.retangulo.anchor_right != 1.0 or e.retangulo.anchor_bottom != 1.0 or e.retangulo.anchor_left != 0.0 or e.retangulo.anchor_top != 0.0:
		p.append("a tela do escuro nao e cheia")
	var mat := e.retangulo.material as ShaderMaterial
	var codigo: String = mat.shader.code if mat != null and mat.shader != null else ""
	if not "blend_mul" in codigo or "SCREEN_TEXTURE" in codigo or "hint_screen_texture" in codigo:
		p.append("shader: nao so multiplica ou le a tela")
	if not "luzes[%d]" % MAXIMO_LUZES in codigo or int(_param(e, "qtd_luzes")) != 0:
		p.append("luzes da vila: %s (lugar para 12, nenhuma ligada)" % _param(e, "qtd_luzes"))
	var cor = _param(e, "cor_noite")
	var maxima = _param(e, "forca_maxima")
	var borda = _param(e, "borda")
	if not (maxima is float) or absf(maxima - FORCA_MAXIMA) > 0.0001:
		p.append("forca maxima %s (era 0,7)" % maxima)
	if not (borda is float) or borda <= 0.0 or borda >= 1.0:
		p.append("bordas: %s (o meio tem que ficar mais claro que as bordas)" % borda)
	if not (cor is Color) or not (cor.b > cor.g and cor.g >= cor.r and cor.b < 0.6):
		p.append("cor %s (era azul-escuro)" % [cor])
	for trecho in CONTAS_SHADER:
		if not trecho in codigo:
			p.append("shader conta: falta \"%s\"" % trecho)
	var miolo = _param(e, "miolo")
	var luz_maxima = _param(e, "luz_maxima")
	if not (miolo is float) or absf(miolo - MIOLO) > 0.0001 or not (luz_maxima is float) or absf(luz_maxima - LUZ_MAXIMA) > 0.0001:
		p.append("luz do heroi: miolo %s (era 0,45), luz maxima %s (era 0,85)" % [miolo, luz_maxima])
	return p


func _camadas() -> void:
	_partida_no_mundo()
	var m := _abrir()
	await r.process_frame
	var p := _erros_camadas(m, m.camada_escuro) if m.camada_escuro != null else ["sem a camada do escuro"]
	r.checar("D2 a: o escuro fica entre o mundo e o HUD (e abaixo do \"Carregando\"), nao pega o toque, so multiplica a tela sem le-la, azul-escuro ate 70%, bordas mais escuras e lugar para 12 luzes da vila",
		p.is_empty(), str(p))
	var copias := [
		["const CAMADA_ESCURO := 1 ", "const CAMADA_ESCURO := 4 ", "camadas", "o escuro por cima do HUD"],
		["\tacima.follow_viewport_enabled = true", "\tacima.follow_viewport_enabled = false", "acima do escuro", "a camada de cima nao segue a camera"],
		["\tretangulo.mouse_filter = Control.MOUSE_FILTER_IGNORE", "\tretangulo.mouse_filter = Control.MOUSE_FILTER_STOP", "toque", "o escuro pega o toque"],
		["const FORCA_MAXIMA := 0.7", "const FORCA_MAXIMA := 0.9", "forca maxima", "escuro de 90%"],
		["const COR_NOITE := Color(0.0, 0.12, 0.38)", "const COR_NOITE := Color(0.0, 0.0, 0.0)", "cor", "escuro preto"],
		["\tmat.set_shader_parameter(\"qtd_luzes\", 0)", "\tmat.set_shader_parameter(\"qtd_luzes\", 3)", "luzes da vila", "luzes da vila ligadas"],
		["const MIOLO_LUZ := 0.45", "const MIOLO_LUZ := 0.9", "luz do heroi", "luz quase sem miolo"],
		["const LUZ_MAXIMA := 0.85", "const LUZ_MAXIMA := 1.0", "luz do heroi", "a luz tira todo o escuro"],
	]
	for c in copias:
		var s := _copia(ESCURO, c[0], c[1])
		var quebrou := false
		if s != null:
			var e := _escuro_de(s, m)
			quebrou = _erros_camadas(m, e).any(func(x): return x.begins_with(c[2]))
			_soltar_escuro(e)
		r.checar("D2 a: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	# o shader lendo a tela (uma copia do shader no escuro de verdade)
	var sh := Shader.new()
	sh.code = FileAccess.get_file_as_string(SHADER).replace("render_mode blend_mul, unshaded;",
		"render_mode unshaded;\nuniform sampler2D tela : hint_screen_texture;")
	var mat := m.camada_escuro.retangulo.material as ShaderMaterial
	var original: Shader = mat.shader
	mat.shader = sh
	var quebrou := _erros_camadas(m, m.camada_escuro).any(func(x): return x.begins_with("shader"))
	mat.shader = original
	r.checar("D2 a: copia quebrada (o shader le a tela e nao multiplica): o teste REPROVA", quebrou)
	# as contas do shader (cada copia troca um trecho e continua compilando)
	var fonte_shader := FileAccess.get_file_as_string(SHADER)
	var contas := [
		["forca * forca_maxima *", "forca *", "sem a forca maxima"],
		["f *= 1.0 - luz * luz_maxima;", "f *= 1.0 - luz;", "a luz sem o limite"],
		["return 1.0 - smoothstep(raio * miolo, raio,", "return 1.0 - smoothstep(0.0, raio,", "a luz sem miolo"],
		["(1.0 - borda) + borda * vinheta", "1.0", "sem as bordas mais escuras"],
	]
	for c in contas:
		quebrou = false
		if fonte_shader.count(c[0]) == 1:
			var shc := Shader.new()
			shc.code = fonte_shader.replace(c[0], c[1])
			mat.shader = shc
			quebrou = _erros_camadas(m, m.camada_escuro).any(func(x): return x.begins_with("shader conta"))
			mat.shader = original
		r.checar("D2 a: copia quebrada (shader %s): o teste REPROVA" % c[2], quebrou)
	_fechar(m)
	# o HUD do mundo na camada de sempre (mapa do mundo sem subir o HUD)
	var sm := CopiaMapa.copia(MUNDO, "", "", [["\thud.layer = Escuro.CAMADA_HUD\n", ""]])
	quebrou = false
	if sm != null:
		_partida_no_mundo()
		var mc := _abrir(sm)
		await r.process_frame
		quebrou = mc.camada_escuro != null and _erros_camadas(mc, mc.camada_escuro).any(func(x): return x.begins_with("camadas"))
		_fechar(mc)
	r.checar("D2 a: copia quebrada (o HUD do mundo fica na camada do escuro): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- b) forca pela hora

func _erros_forca(e: CanvasLayer) -> Array:
	var p := []
	jogo.hora_do_dia = HORA_DIA
	e.atualizar()
	if e.visible or e.ativo():
		p.append("de dia: a camada aparece")
	for t in [[HORA_ENTARDECER, 0.5, "entardecer"], [HORA_NOITE, 1.0, "noite"], [HORA_AMANHECER, 0.5, "amanhecer"]]:
		jogo.hora_do_dia = t[0]
		e.atualizar()
		var f = _param(e, "forca")
		if not e.visible or not (f is float) or absf(f - t[1]) > 0.001:
			p.append("%s: visivel %s, forca %s (era %.1f)" % [t[2], e.visible, f, t[1]])
	jogo.hora_do_dia = HORA_DIA
	e.atualizar()
	if e.visible:
		p.append("de manha de novo: a camada ficou")
	return p


func _forca() -> void:
	_partida_no_mundo()
	var m := _abrir()
	await r.process_frame
	var p := _erros_forca(m.camada_escuro)
	r.checar("D2 b: o escuro segue a hora: invisivel de dia, metade no meio do entardecer e do amanhecer, inteiro de noite",
		p.is_empty(), str(p))
	var copias := [
		["\tvisible = f > 0.0\n", "\tvisible = true\n", "de dia", "a camada fica ligada de dia"],
		["\tmat.set_shader_parameter(\"forca\", f)", "\tmat.set_shader_parameter(\"forca\", 1.0)", "entardecer", "a forca nao segue a hora"],
		["\treturn forcado if forcado >= 0.0 else Jogo.escuro()", "\treturn forcado if forcado >= 0.0 else float(Jogo.escuro() > 0.0)", "entardecer", "sem entardecer suave"],
	]
	for c in copias:
		var s := _copia(ESCURO, c[0], c[1])
		var quebrou := false
		if s != null:
			var e := _escuro_de(s, m)
			quebrou = _erros_forca(e).any(func(x): return x.begins_with(c[2]))
			_soltar_escuro(e)
		r.checar("D2 b: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	var q: Array = await _erros_sozinha(m.camada_escuro)
	r.checar("D2 b: a noite liga e desliga sozinha (2 quadros, sem chamar atualizar())", q.is_empty(), str(q))
	var ss := _copia(ESCURO, "func _process(_delta: float) -> void:\n\tatualizar()", "func _process(_delta: float) -> void:\n\tpass")
	var quebrou := false
	if ss != null:
		var e := _escuro_de(ss, m)
		quebrou = not (await _erros_sozinha(e)).is_empty()
		_soltar_escuro(e)
	r.checar("D2 b: copia quebrada (o escuro nao se atualiza sozinho): o teste REPROVA", quebrou)
	_fechar(m)


## O escuro "e" sozinho: comeca de dia; noite e 2 quadros (sem chamar atualizar()) liga; dia e 2 quadros desliga.
func _erros_sozinha(e: CanvasLayer) -> Array:
	var p := []
	jogo.hora_do_dia = HORA_DIA
	e.atualizar()
	jogo.hora_do_dia = HORA_NOITE
	for i in QUADROS_CURTO:
		await r.process_frame
	if not e.visible:
		p.append("de noite: a camada nao ligou sozinha")
	jogo.hora_do_dia = HORA_DIA
	for i in QUADROS_CURTO:
		await r.process_frame
	if e.visible:
		p.append("de dia: a camada nao desligou sozinha")
	return p


# ---------------------------------------------------------------- c) luz do heroi

## Problemas da luz do escuro "e" no mundo "m", no chao, com a camera do heroi nos zooms 2 e 1.
func _erros_luz(m: Node, e: CanvasLayer) -> Array:
	var p := []
	jogo.hora_do_dia = HORA_NOITE
	for z in [2.0, 1.0]:
		m.heroi.camera.zoom = Vector2.ONE * z
		for i in QUADROS:
			await r.process_frame
		e.atualizar()
		var esperado: float = RAIO_CASAS * CASA_PX * z
		var raio = _param(e, "raio_heroi")
		if not (raio is float) or absf(raio - esperado) > 0.5:
			p.append("raio no zoom %d: %s px (era %.0f)" % [int(z), raio, esperado])
		var na_tela: Vector2 = m.get_viewport().get_canvas_transform() * m.heroi.global_position
		var centro = _param(e, "luz_heroi")
		if not (centro is Vector2) or centro.distance_to(na_tela) > 0.5:
			p.append("centro da luz no zoom %d: %s (o heroi esta em %s)" % [int(z), centro, na_tela])
		var tam = _param(e, "tamanho")
		if not (tam is Vector2) or tam != Vector2(TELA):
			p.append("tamanho da tela %s" % [tam])
	m.heroi.camera.zoom = Vector2.ONE * 2.0
	return p


func _luz() -> void:
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var p: Array = await _erros_luz(m, m.camada_escuro)
	r.checar("D2 c: luz do heroi de 6 casas em qualquer zoom (384 px no zoom 2, 192 no zoom 1), com o centro no heroi",
		p.is_empty(), str(p))
	var copias := [
		["\treturn get_viewport().get_canvas_transform().basis_xform(Vector2(RAIO_LUZ_CASAS * lado, 0.0)).length()",
			"\treturn RAIO_LUZ_CASAS * lado", "raio no zoom 2", "o raio nao segue o zoom"],
		["const RAIO_LUZ_CASAS := 6.0", "const RAIO_LUZ_CASAS := 3.0", "raio no zoom", "luz de 3 casas"],
		["\treturn get_viewport().get_canvas_transform() * mapa.heroi.global_position",
			"\treturn mapa.heroi.global_position", "centro da luz", "a luz no lugar do mundo, nao da tela"],
	]
	for c in copias:
		var s := _copia(ESCURO, c[0], c[1])
		var quebrou := false
		if s != null:
			var e := _escuro_de(s, m)
			quebrou = (await _erros_luz(m, e)).any(func(x): return x.begins_with(c[2]))
			_soltar_escuro(e)
		r.checar("D2 c: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	_fechar(m)


func _torre() -> void:
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	var p := []
	if not m.fundar_aqui():
		p.append("nao fundou")
	else:
		await r.process_frame
		jogo.mudar_modo_camera("torre")
		for i in 120:
			await r.process_frame
			if not m.ha_trabalho() and m.camera.is_current():
				break
		for i in QUADROS:
			await r.process_frame
		jogo.hora_do_dia = HORA_NOITE
		var e: CanvasLayer = m.camada_escuro
		e.atualizar()
		var zoom: float = m.camera.zoom.x
		var esperado: float = RAIO_CASAS * CASA_PX * zoom
		var na_tela: Vector2 = m.get_viewport().get_canvas_transform() * m.heroi.global_position
		if not m.camera.is_current() or not e.visible:
			p.append("torre: camera %s, escuro visivel %s" % [m.camera.is_current(), e.visible])
		if absf(float(_param(e, "raio_heroi")) - esperado) > 0.5 or (_param(e, "luz_heroi") as Vector2).distance_to(na_tela) > 0.5:
			p.append("torre: raio %s (era %.0f no zoom %.2f), luz %s (heroi em %s)" % [_param(e, "raio_heroi"), esperado, zoom, _param(e, "luz_heroi"), na_tela])
		jogo.mudar_modo_camera("chao")
	_fechar(m)
	r.checar("D2 c: na torre tambem escurece e a luz fica no heroi, com o raio pelo zoom da camera da torre",
		p.is_empty(), str(p))


# ---------------------------------------------------------------- d) o que nao escurece

func _nao_escurecem() -> void:
	_partida_no_mundo()
	jogo.hora_do_dia = HORA_NOITE
	var m := _abrir()
	await r.process_frame
	var p := []
	var e: CanvasLayer = m.camada_escuro
	for no in [m.hud.loja, m.hud.painel_quartel]:
		if no == null or not m.hud.is_ancestor_of(no):
			p.append("%s fora do HUD" % [no])
	m._mostrar_aviso_reorganizada()
	if m.aviso_reorganizada == null or not m.hud.is_ancestor_of(m.aviso_reorganizada):
		p.append("aviso fora do HUD")
	m._ao_desmaiar()
	if m.tela_desmaio == null or not m.hud.is_ancestor_of(m.tela_desmaio):
		p.append("tela de desmaio fora do HUD")
	if not (m.hud.layer > e.layer and telas.layer > e.layer):
		p.append("HUD %d e Carregando %d nao ficam por cima do escuro %d" % [m.hud.layer, telas.layer, e.layer])
	var pp := _erros_posicionador(m, m.posicionador)
	r.checar("D2 d: os botoes do posicionador (construir e mover) ficam numa camada por cima do HUD do mundo",
		pp.is_empty(), str(pp))
	var sp := _copia(POSICIONADOR, "const CAMADA_BOTOES := 5 ", "const CAMADA_BOTOES := 2 ")
	var quebrou := false
	if sp != null:
		var pos: Node2D = sp.new()
		pos.name = "PosicionadorCopia"
		m.add_child(pos)
		pos.configurar(m)
		quebrou = not _erros_posicionador(m, pos).is_empty()
		m.remove_child(pos)
		pos.free()
	r.checar("D2 d: copia quebrada (os botoes do posicionador por baixo do HUD): o teste REPROVA", quebrou)
	_fechar(m)
	r.checar("D2 d: loja, painel do quartel, aviso e tela de desmaio ficam no HUD e o HUD e o \"Carregando\" por cima do escuro",
		p.is_empty(), str(p))


func _erros_posicionador(m: Node, pos: Node) -> Array:
	if pos == null or pos._camada == null:
		return ["sem o posicionador"]
	if pos._camada.layer <= m.hud.layer:
		return ["posicionador na camada %d, HUD na %d" % [pos._camada.layer, m.hud.layer]]
	return []


## A previa de fundar (do mapa do script "sm" ou de verdade) de dia e de noite. Problemas.
func _erros_previa(sm: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var p := []
	m.abrir_previa()
	var pv: Node2D = m.previa
	if pv == null:
		_fechar(m)
		return ["nao abriu"]
	for i in QUADROS:
		await r.process_frame
	var e: CanvasLayer = m.camada_escuro
	if pv.de_noite() or pv.get_parent() != m.objetos.get_parent() or pv.get_index() >= m.objetos.get_index():
		p.append("de dia: a previa nao esta no mundo como antes")
	if pv.desenhou_em != pv:
		p.append("desenho de dia: em %s (era a previa)" % [pv.desenhou_em])
	jogo.hora_do_dia = HORA_NOITE
	e.atualizar()
	for i in QUADROS:
		await r.process_frame
	if not pv.de_noite() or pv.desenho_acima == null or pv.desenho_acima.get_parent() != e.acima:
		p.append("de noite: a previa nao desenha por cima do escuro (de noite %s, desenho %s)" % [pv.de_noite(), pv.desenho_acima])
	if pv.desenho_acima == null or pv.desenhou_em != pv.desenho_acima:
		p.append("desenho de noite: em %s (era o desenho de cima)" % [pv.desenhou_em])
	# de noite, redesenhar a previa nao desenha embaixo do escuro
	pv.desenhou_em = null
	pv.queue_redraw()
	for i in QUADROS_CURTO:
		await r.process_frame
	if pv.desenhou_em != null:
		p.append("desenho embaixo de noite: redesenhou em %s" % [pv.desenhou_em])
	# de noite, o heroi anda 1 casa: redesenha por cima
	pv.desenhou_em = null
	_pisar(m, NASCIMENTO_2027 + Vector2i(1, 0))
	for i in QUADROS_CURTO:
		await r.process_frame
	if pv.desenho_acima == null or pv.desenhou_em != pv.desenho_acima:
		p.append("desenho ao andar de noite: em %s (era o desenho de cima)" % [pv.desenhou_em])
	jogo.hora_do_dia = HORA_DIA
	e.atualizar()
	for i in QUADROS:
		await r.process_frame
	if pv.de_noite():
		p.append("de manha: a previa ficou por cima")
	if pv.desenhou_em != pv:
		p.append("desenho de manha: em %s (era a previa)" % [pv.desenhou_em])
	var desenho: Node2D = pv.desenho_acima
	m.fechar_previa()
	await r.process_frame
	if is_instance_valid(desenho) and desenho.is_inside_tree() and not desenho.is_queued_for_deletion():
		p.append("fechou e o desenho de cima ficou")
	_fechar(m)
	return p


func _previa() -> void:
	var p: Array = await _erros_previa(null)
	r.checar("D2 d: de noite a previa de fundar desenha por cima do escuro; de dia, no mundo como antes; ao fechar, some",
		p.is_empty(), str(p))
	var copias := [
		["\treturn desenho_acima != null and escuro != null and escuro.ativo()", "\treturn false", "de noite", "a previa fica embaixo do escuro"],
		["\tfor n in [texto, confirmar, cancelar, desenho_acima]:", "\tfor n in [texto, confirmar, cancelar]:", "fechou", "o desenho de cima fica depois de fechar"],
		["func _draw() -> void:\n\tif not de_noite():\n\t\t_desenhar_em(self)", "func _draw() -> void:\n\t_desenhar_em(self)",
			"desenho embaixo de noite", "a previa de baixo tambem desenha de noite"],
		["\t\t_de_noite = n\n\t\tqueue_redraw()\n\t\tif desenho_acima != null:\n\t\t\tdesenho_acima.queue_redraw()\n", "\t\t_de_noite = n\n",
			"desenho de noite", "a troca de dia e noite nao redesenha"],
		["\tqueue_redraw()\n\tif desenho_acima != null:\n\t\tdesenho_acima.queue_redraw()\n", "\tqueue_redraw()\n",
			"desenho ao andar de noite", "andar de noite nao redesenha por cima"],
	]
	for i in copias.size():
		var c: Array = copias[i]
		var s := _copia(PREVIA, c[0], c[1])
		var quebrou := false
		if s != null:
			# o mapa abre a copia da previa no lugar da de verdade
			var sm := CopiaMapa.copia(MUNDO, "", "", [["const PreviaFundar := preload(\"res://fundar/previa_fundar.gd\")",
				"var PreviaFundar = load(\"%s\")" % _gravar_copia(s, "previa_d2_%d" % i)]])
			if sm != null:
				quebrou = (await _erros_previa(sm)).any(func(x): return x.begins_with(c[2]))
		r.checar("D2 d: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


## Grava a copia "s" em user:// (para o mapa carregar pelo caminho). Devolve o caminho.
func _gravar_copia(s: GDScript, nome: String) -> String:
	var caminho := "user://_copia_%s.gd" % nome
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	f.store_string(s.source_code)
	f.close()
	return caminho


# ---------------------------------------------------------------- e) base e rua sem noite

func _antigas() -> void:
	var p := []
	jogo.relogio_teste = T0
	jogo.mundo_grande = false
	jogo.novo_jogo()
	jogo.hora_do_dia = HORA_NOITE  # nem de noite a base e a rua escurecem
	var escuro: GDScript = load(ESCURO)
	for cena in CENAS_ANTIGAS:
		var c: Node = load(cena).instantiate()
		r.root.add_child(c)
		await r.process_frame
		var nome: String = cena.get_file()
		if c.find_children("*", "CanvasLayer", true, false).any(func(n): return n.get_script() == escuro):
			p.append("%s tem o escuro" % nome)
		if c.hud.layer != CAMADA_HUD_ANTIGA:
			p.append("HUD de %s na camada %d" % [nome, c.hud.layer])
		r.root.remove_child(c)
		c.free()
	for caminho in ["res://base/mapa_base.gd", "res://rua/mapa_rua.gd"]:
		var s: GDScript = load(caminho)
		if s.get_script_property_list().any(func(x): return x.name == "camada_escuro"):
			p.append("%s tem o escuro" % caminho.get_file())
	r.checar("D2 e: a base e a rua antigas nao tem noite (sem a camada do escuro, HUD na camada de sempre)",
		p.is_empty(), str(p))


# ---------------------------------------------------------------- f) medidor

func _erros_rota(m: Node, rota: Array) -> Array:
	var p := []
	var c := Vector2(NASCIMENTO_2027)
	if rota.is_empty() or rota[-1] != c:
		p.append("nao volta ao comeco")
	var longe := 0.0
	for k in rota:
		longe = maxf(longe, (k - c).abs().x)
		if not m.dentro_do_mapa(Vector2i(k)):
			p.append("ponto fora do mundo %s" % k)
	if longe < 10.0:
		p.append("a volta so vai %.0f casas" % longe)
	var cruzou := 0
	for i in range(1, rota.size()):
		var a: float = rota[i - 1].x
		var b: float = rota[i].x
		if absf(b - a) < 8.0 and (floori(a / 16.0) != floori(b / 16.0)):
			cruzou += 1
	if cruzou < 10:
		p.append("cruza emenda %d vezes" % cruzou)
	return p


func _medidor() -> void:
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var p := _erros_rota(m, Passeio.rota_do_mundo(m))
	r.checar("D2 f: o passeio do mundo da a volta em volta do heroi, cruza a emenda de pedaco e volta ao comeco",
		p.is_empty(), str(p))
	var sp := _copia("res://medidor/passeio.gd", "\tr.append(Vector2(c))\n\treturn r.filter(", "\treturn r.filter(")
	r.checar("D2 f: copia quebrada (o passeio do mundo nao volta ao comeco): o teste REPROVA",
		sp != null and not _erros_rota(m, sp.rota_do_mundo(m)).is_empty())
	_fechar(m)
	var q: Array = await _erros_noite_forcada(Medidor)
	r.checar("D2 f: medidor no mundo: o botao Passeio aparece; com ele a noite fica forcada de dia (so a tela: relogio e hora iguais) e volta ao normal no fim",
		q.is_empty(), str(q))
	var copias := [
		["\t\tescuro.forcado = 1.0  # passeio do mundo: noite forcada (so a tela; relogio e save iguais)", "\t\tpass", "sem noite", "o passeio nao forca a noite"],
		["\t\t_noite_forcada.forcado = -1.0\n", "\t\tpass\n", "no fim", "a noite forcada fica depois do passeio"],
	]
	for c in copias:
		var s := _copia(MEDIDOR, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_noite_forcada(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("D2 f: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


## O medidor do script "s" olhando o mundo aberto de dia: toca em Passeio e depois para.
func _erros_noite_forcada(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	DirAccess.make_dir_recursive_absolute(PASTA_MEDIDOR)
	var med: CanvasLayer = s.new()
	med.name = "MedidorD2"
	med.pasta = PASTA_MEDIDOR
	med.gerar_mundos = false
	med.cena_de_teste = m
	r.root.add_child(med)
	for i in QUADROS:
		await r.process_frame
	var p := []
	var e: CanvasLayer = m.camada_escuro
	if not med.botao.visible:
		p.append("botao: o Passeio nao aparece no mundo")
	var hora: float = jogo.hora_do_dia
	med._ao_tocar_passeio()
	e.atualizar()
	if not med.passeio.rodando or e.forcado != 1.0 or not e.visible or float(_param(e, "forca")) != 1.0:
		p.append("sem noite forcada: rodando %s, forcado %.1f, visivel %s" % [med.passeio.rodando, e.forcado, e.visible])
	if jogo.hora_do_dia != hora or jogo.fase() != "dia":
		p.append("relogio: a noite forcada mexeu na hora (%.1f)" % jogo.hora_do_dia)
	med.passeio.parar("parado")
	e.atualizar()
	if e.forcado != -1.0 or e.visible:
		p.append("no fim: forcado %.1f, visivel %s" % [e.forcado, e.visible])
	r.root.remove_child(med)
	med.free()
	_fechar(m)
	return p
