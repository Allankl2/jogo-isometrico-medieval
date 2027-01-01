extends RefCounted
## Testes do lote D3 (dia e noite: a luz da vila). Os numeros decididos estao escritos a mao (nao
## lidos do codigo testado). Cada regra tem uma copia quebrada que reprova:
## a) a forca da borda do escuro e 0,15 (ficou sem teste no D2);
## b) sem vila, nenhuma luz (nem com construcao no save) alem da fogueira do acampamento do senhor
##    (lote L1b: 4 casas, na base do fogo; sem o acampamento, nenhuma); fundar acende o castelo na
##    hora (lote F3: a torre fica escura);
## c) quem da luz (lote F3): o castelo (6 casas, no meio da area), tambem na primeira obra e em
##    melhoria, e a tocha (4 casas, na base do fogo); a torre, o muro, as outras construcoes e a
##    guardada nao; so entram as que alcancam a tela (tambem a de centro fora da tela, se o circulo
##    entra);
## d) castelo e 10 tochas (o maximo do jogo) = 11 luzes, todas no shader; limite de 12: o castelo
##    primeiro, depois as mais perto do meio da tela;
## e) a vila muda e a luz muda na hora (construir, mover, guardar, recolocar); a lista so e refeita
##    quando a vila muda (andar nao refaz) e de dia nada disso roda;
## f) camera e zoom: centro e raio pela camera de agora, no chao (zoom 2 e 1) e na torre com a
##    camera andando, e de novo logo antes de desenhar (RenderingServer.frame_pre_draw);
## g) de noite os losangos de construir e mover e o balao do nome ficam por cima do escuro; de dia
##    como antes; na base, sem noite, tudo como antes.
## Acertos do qa (D3): na primeira noite o desenho de cima nasce e desenha sozinho (a copia que nao
## redesenha na troca so aparece de manha); h) de noite cancelar, levantar, levar e soltar redesenham
## por cima; i) (lote F3) a melhoria do castelo que termina sobe o fogo das tochas sem ninguem avisar
## (o estagio muda), e depois a lista nao e refeita a toa; j) heroi longe da vila: a lista vazia
## chega ao shader.
## Lote F3: as luzes de antes (torre e construcoes prontas, castelo com 7 casas, a obra que acende ao
## terminar) viraram as do F3; as construcoes que davam luz nos testes viraram tochas.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const ESCURO := "res://noite/escuro.gd"
const LUZES := "res://noite/luzes_vila.gd"
const POSICIONADOR := "res://construir/posicionador.gd"
const MOVEDOR := "res://construir/movedor.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENA_BASE := "res://base/base.tscn"

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const BORDA := 0.15
const CASA_PX := 32.0
const RAIO_CASTELO := 6.0   ## lote F3 (era 7)
const RAIO_TOCHA := 4.0
const RAIO_ACAMPAMENTO := 4.0                  ## lote L1b: a fogueira do senhor
const FOGO_ACAMPAMENTO := Vector2(0, -24)      ## base do fogo (32, 80) menos o pe (32, 104) da fogueira do senhor
const PE_TOCHA := Vector2(32, 88)
const FOGO_TOCHA_Y := [42, 40, 38, 38]  ## base do fogo da tocha no quadro, por estagio (x 32)
const MAXIMO := 12
const HORA_DIA := 100.0
const HORA_NOITE := 450.0
const QUADROS := 3
const QUADROS_CURTO := 2
const TOLERANCIA := 0.5
const TEMPO_MELHORIA := 10  ## fim da melhoria do castelo no teste i)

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
	for parte in [_borda, _sem_vila, _quem_da_luz, _limite, _mudancas, _camera, _previas, _base, _mexer, _obras, _longe]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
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
	m.heroi.camera.reset_smoothing()


## Mundo do script "s" com a vila fundada no nascimento, o heroi em "casa" e o zoom "zoom". null se nao fundou.
func _vila(s: GDScript = null, casa := NASCIMENTO_2027, zoom := 1.0) -> Node:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	if not m.fundar_aqui():
		_fechar(m)
		return null
	_pisar(m, casa)
	m.heroi.camera.zoom = Vector2.ONE * zoom
	for i in QUADROS:
		await r.process_frame
	m.heroi.camera.reset_smoothing()
	await r.process_frame
	return m


func _param(e: CanvasLayer, nome: String):
	return (e.retangulo.material as ShaderMaterial).get_shader_parameter(nome)


## De noite, com a lista do shader zerada, e a conta feita agora.
func _de_noite(e: CanvasLayer) -> void:
	jogo.hora_do_dia = HORA_NOITE
	e._luzes_postas = []
	e.definir_luzes([])
	e.atualizar()


## As luzes da vila no shader agora: [[centro, raio], ...].
func _luzes(e: CanvasLayer) -> Array:
	var q := int(_param(e, "qtd_luzes"))
	var l := []
	if q <= 0:
		return l
	var cs: PackedVector2Array = _param(e, "luzes")
	var rs: PackedFloat32Array = _param(e, "raios")
	for i in q:
		l.append([cs[i], rs[i]])
	return l


## A luz que a construcao "c" tem que dar agora: [centro na tela, raio em px], pela camera de agora.
## Lote F3: o castelo no meio da area; a tocha na base do fogo (pelo estagio de agora). As outras
## nao dao luz: aqui elas ficam no meio da area com 6 casas, como em raio_casas (so para ver que nao entraram).
func _esperada(m: Node, c: Dictionary) -> Array:
	var f: DadosConstrucao = jogo.ficha(c.tipo)
	var ct: Transform2D = m.get_viewport().get_canvas_transform()
	var canto := Vector2i(c.casa[0], c.casa[1])
	var no_mapa: Vector2 = m.centro_da_area(canto, f.tamanho)
	if c.tipo == "tocha":
		var e: int = clampi(jogo.estagio_desenho(c), 1, 4)
		no_mapa = m.pe_da_area(canto, f.tamanho) + Vector2(0, FOGO_TOCHA_Y[e - 1] - PE_TOCHA.y)
	var raio := (RAIO_TOCHA if c.tipo == "tocha" else RAIO_CASTELO) * CASA_PX * ct.get_scale().x
	return [ct * m.to_global(no_mapa), raio]


## true se ha luz na lista no centro da luz certa de "c", mesmo com outro raio.
func _no_lugar(m: Node, lista: Array, c: Dictionary) -> bool:
	var certa := _esperada(m, c)
	return lista.any(func(l): return l[0].distance_to(certa[0]) <= TOLERANCIA)


func _tem(lista: Array, luz: Array) -> bool:
	return lista.any(func(l): return l[0].distance_to(luz[0]) <= TOLERANCIA and absf(l[1] - luz[1]) <= TOLERANCIA)


func _iguais(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i][0].distance_to(b[i][0]) > TOLERANCIA or absf(a[i][1] - b[i][1]) > TOLERANCIA:
			return false
	return true


## Troca as luzes da vila do escuro "e" por uma instancia do script "s". Devolve a de antes.
func _trocar_luzes(e: CanvasLayer, s: GDScript) -> Node:
	var velho: Node = e.luzes_vila
	var lv: Node = s.new()
	lv.name = "LuzesCopia"
	lv.mapa = e.mapa
	e.add_child(lv)
	e.luzes_vila = lv
	return velho


func _voltar_luzes(e: CanvasLayer, velho: Node) -> void:
	var lv: Node = e.luzes_vila
	e.luzes_vila = velho
	e.remove_child(lv)
	lv.free()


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


func _construcao(tipo: String, casa: Vector2i, pronta := true) -> Dictionary:
	return jogo.adicionar_construcao(tipo, casa, pronta)


# ---------------------------------------------------------------- a) a borda do escuro

func _borda() -> void:
	_partida_no_mundo()
	var m := _abrir()
	await r.process_frame
	var b = _param(m.camada_escuro, "borda")
	r.checar("D3 a: a borda do escuro tem forca 0,15 (o meio fica em 85%)",
		b is float and absf(b - BORDA) < 0.0001, str(b))
	var s := _copia(ESCURO, "const BORDA := 0.15 ", "const BORDA := 0.3 ")
	var quebrou := false
	if s != null:
		var e := _escuro_de(s, m)
		var bc = _param(e, "borda")
		quebrou = not (bc is float and absf(bc - BORDA) < 0.0001)
		_soltar_escuro(e)
	r.checar("D3 a: copia quebrada (borda de 0,3): o teste REPROVA", quebrou)
	_fechar(m)


# ---------------------------------------------------------------- b) sem vila

## A luz da fogueira do acampamento do senhor (lote L1b): [centro na tela, raio em px].
func _luz_acampamento(m: Node) -> Array:
	var ct: Transform2D = m.get_viewport().get_canvas_transform()
	var f: Node2D = m.acampamento.fogueira
	return [ct * m.to_global(f.position + FOGO_ACAMPAMENTO), RAIO_ACAMPAMENTO * CASA_PX * ct.get_scale().x]


## Sem vila (com um castelo no save, que nao conta) so a luz do acampamento do senhor (lote L1b);
## depois que o senhor vai, nenhuma; fundar acende castelo e torre na hora.
func _erros_sem_vila(s: GDScript) -> Array:
	_partida_no_mundo()
	jogo.comecar_acampamento()  # lote L1b: o senhor guia e a fogueira dele esta acesa
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var e: CanvasLayer = m.camada_escuro
	var velho: Node = _trocar_luzes(e, s) if s != null else null
	var p := []
	_construcao("castelo", NASCIMENTO_2027)
	_de_noite(e)
	var com_senhor := _luzes(e)
	if m.acampamento.fogueira == null or com_senhor.size() != 1 or not _tem(com_senhor, _luz_acampamento(m)):
		p.append("sem vila: %d luzes (so a do acampamento)" % com_senhor.size())
	jogo.senhor = {"estado": "foi", "desde_dia": 1}  # o senhor foi embora: o acampamento some
	m.acampamento.refazer()
	jogo.estado_mudou.emit()
	_de_noite(e)
	if not _luzes(e).is_empty():
		p.append("sem vila: %d luzes sem o acampamento" % _luzes(e).size())
	jogo.construcoes = []
	jogo.hora_do_dia = HORA_DIA
	if not m.fundar_aqui():
		p.append("nao fundou")
	else:
		jogo.hora_do_dia = HORA_NOITE
		e.atualizar()  # no mesmo quadro
		var l := _luzes(e)
		var castelo: Dictionary = jogo.castelo()
		if not _tem(l, _esperada(m, castelo)):
			p.append("fundar: sem a luz do castelo na hora")
		var torre: Dictionary = jogo.construcoes.filter(func(x): return x.tipo == "torre_comando")[0]
		if _tem(l, _esperada(m, torre)) or l.size() != 1:
			p.append("torre: a torre de comando deu luz (%d luzes, era so o castelo)" % l.size())
	if velho != null:
		_voltar_luzes(e, velho)
	_fechar(m)
	return p


func _sem_vila() -> void:
	var p: Array = await _erros_sem_vila(null)
	r.checar("D3 b: sem vila nenhuma luz (nem com construcao no save) alem da fogueira do senhor (L1b); fundar acende o castelo na hora e a torre fica escura (lote F3)",
		p.is_empty(), str(p))
	var s := _copia(LUZES, "\tif not Jogo.vila_fundada() or mapa == null:\n\t\treturn\n", "\tif mapa == null:\n\t\treturn\n")
	var quebrou := false
	if s != null:
		quebrou = (await _erros_sem_vila(s)).any(func(x): return x.begins_with("sem vila"))
	r.checar("D3 b: copia quebrada (luz sem vila): o teste REPROVA", quebrou)
	for c in [["\t\tfontes.append([mapa.to_global(acampamento.centro_da_luz()), RAIO_ACAMPAMENTO_CASAS, true])\n", "\t\tpass\n", "sem a luz do acampamento"],
			["const RAIO_ACAMPAMENTO_CASAS := 4.0", "const RAIO_ACAMPAMENTO_CASAS := 6.0", "acampamento com raio 6"]]:
		var sa := _copia(LUZES, c[0], c[1])
		quebrou = false
		if sa != null:
			quebrou = (await _erros_sem_vila(sa)).any(func(x): return x.begins_with("sem vila"))
		r.checar("L1b copia quebrada (%s): o teste REPROVA" % c[2], quebrou)
	var st := _copia(LUZES, "const TIPOS_COM_LUZ := [\"fogueira\", \"castelo\", \"tocha\"]", "const TIPOS_COM_LUZ := [\"fogueira\", \"castelo\", \"tocha\", \"torre_comando\"]")
	quebrou = false
	if st != null:
		quebrou = (await _erros_sem_vila(st)).any(func(x): return x.begins_with("torre"))
	r.checar("F3 copia quebrada (a torre de comando da luz): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- c) quem da luz

## Lote F3: vila com muro, serraria pronta, serraria na obra, tocha pronta, tocha guardada, o castelo
## na primeira obra e depois em melhoria, e duas tochas longe (uma alcanca a tela com o circulo, a
## outra nao). Problemas, com o prefixo da regra.
func _erros_quem(s: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro
	var velho: Node = _trocar_luzes(e, s) if s != null else null
	var h := NASCIMENTO_2027
	var muro := _construcao("muro", h + Vector2i(-8, -5))
	var obra := _construcao("serraria", h + Vector2i(5, -5), false)
	var serraria := _construcao("serraria", h + Vector2i(-8, 3))
	var guardada := _construcao("tocha", h + Vector2i(-6, -3))
	jogo.guardar_construcao(guardada)
	var tocha := _construcao("tocha", h + Vector2i(5, 3))
	var beirada := _construcao("tocha", h + Vector2i(-1, 13))  ## centro fora da tela, circulo dentro
	var longe := _construcao("tocha", h + Vector2i(-1, 20))    ## nem o circulo alcanca
	var castelo: Dictionary = jogo.castelo()
	castelo.fim_obra = jogo.agora() + 30  # a primeira obra (o castelo 1 nos 30 s de virar)
	jogo.marcar_mudanca()
	_de_noite(e)
	var p := []
	var l := _luzes(e)
	if not _tem(l, _esperada(m, castelo)):
		p.append(("raio: o castelo com outro raio" if _no_lugar(m, l, castelo) else "obra do castelo: o castelo na primeira obra sem luz (6 casas)"))
	if not _tem(l, _esperada(m, tocha)):
		p.append(("raio: a tocha com outro raio" if _no_lugar(m, l, tocha) else "centro: a tocha sem luz na base do fogo"))
	var torre: Dictionary = jogo.construcoes.filter(func(x): return x.tipo == "torre_comando")[0]
	for c in [torre, serraria, obra]:
		if _tem(l, _esperada(m, c)):
			p.append("outras: %s deu luz" % c.tipo)
	if _tem(l, _esperada(m, muro)):
		p.append("muro: o muro deu luz")
	if _tem(l, _esperada(m, guardada)):
		p.append("guardada: a guardada deu luz")
	if not _tem(l, _esperada(m, beirada)):
		p.append("beirada: a luz que entra na tela pela beirada ficou de fora")
	if _tem(l, _esperada(m, longe)):
		p.append("fora da tela: a luz que nao alcanca a tela entrou")
	if l.size() != 3:
		p.append("contagem: %d luzes (eram 3: o castelo, a tocha e a da beirada)" % l.size())
	# a melhoria do castelo tambem ilumina
	castelo["nivel"] = 2
	jogo.marcar_mudanca()
	e.atualizar()
	if not _tem(_luzes(e), _esperada(m, castelo)):
		p.append("melhoria: o castelo em melhoria sem luz")
	if velho != null:
		_voltar_luzes(e, velho)
	_fechar(m)
	return p


func _quem_da_luz() -> void:
	var p: Array = await _erros_quem(null)
	r.checar("D3 c (lote F3): o castelo (6 casas, no meio) da luz tambem na obra e na melhoria, a tocha (4 casas, na base do fogo) tambem; a torre, o muro, as outras e a guardada nao; so entra o que alcanca a tela",
		p.is_empty(), str(p))
	var copias := [
		["const TIPOS_COM_LUZ := [\"fogueira\", \"castelo\", \"tocha\"]", "const TIPOS_COM_LUZ := [\"fogueira\", \"castelo\", \"tocha\", \"serraria\", \"torre_comando\", \"muro\"]", "outras", "a torre e as outras dao luz"],
		["\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c)", "\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ", "guardada", "a guardada da luz"],
		["\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c)", "\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c) and Jogo.obra_pronta(c)", "obra do castelo", "o castelo na obra apaga"],
		["\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c)", "\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c) and (Jogo.obra_pronta(c) or int(c.get(\"nivel\", 1)) == 1)", "melhoria", "em melhoria apaga"],
		["const RAIO_FOGO_CASAS := 6.0 ", "const RAIO_FOGO_CASAS := 7.0 ", "raio", "o castelo com 7 casas"],
		["const RAIO_TOCHA_CASAS := 4.0 ", "const RAIO_TOCHA_CASAS := 5.0 ", "raio", "a tocha com 5 casas"],
		["const FOGO_TOCHA_Y: Array[int] = [42, 40, 38, 38]", "const FOGO_TOCHA_Y: Array[int] = [88, 88, 88, 88]", "centro", "a luz da tocha no pe"],
		["\treturn p.clamp(area.position, area.end).distance_to(p) <= raio", "\treturn true", "fora da tela", "entra luz fora da tela"],
		["\treturn p.clamp(area.position, area.end).distance_to(p) <= raio", "\treturn area.has_point(p)", "beirada", "so o centro na tela conta"],
	]
	for c in copias:
		var s := _copia(LUZES, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_quem(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("D3 c: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- d) limite de 12

## Lote F3: primeiro 10 tochas (o maximo do castelo 4) e o castelo: as 11 luzes. Depois 15 tochas
## perto do heroi, o castelo longe dele (ainda na tela): as 12 luzes sao o castelo e as 11 tochas
## mais perto do meio da tela, nessa ordem.
func _erros_limite(s_luzes: GDScript, s_escuro: GDScript) -> Array:
	var h := NASCIMENTO_2027 + Vector2i(16, 0)  # o castelo mais longe do meio que as tochas
	var m: Node = await _vila(null, h)
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro if s_escuro == null else _escuro_de(s_escuro, m)
	var velho: Node = _trocar_luzes(e, s_luzes) if s_luzes != null else null
	var p := []
	var tochas := []
	for dx in [-6, -4, -2, 0, 2, 4, 6, 8, 10, 12]:
		tochas.append(_construcao("tocha", h + Vector2i(dx, -4)))
	_de_noite(e)
	var castelo := _esperada(m, jogo.castelo())
	var l := _luzes(e)
	if l.size() != 11 or not _tem(l, castelo) or not tochas.all(func(c): return _tem(l, _esperada(m, c))):
		p.append("onze: com o castelo e 10 tochas, %d luzes no shader (eram as 11)" % l.size())
	for dx in [-6, -3, 0, 3, 6]:
		tochas.append(_construcao("tocha", h + Vector2i(dx, 3)))
	e.atualizar()
	# a conta escrita aqui: o castelo primeiro, depois por distancia do meio da tela
	var meio := Vector2(TELA) / 2.0
	var outras: Array = tochas.map(func(c): return _esperada(m, c))
	outras.sort_custom(func(a, b): return a[0].distance_to(meio) < b[0].distance_to(meio))
	var certa: Array = ([castelo] + outras).slice(0, MAXIMO)
	l = _luzes(e)
	if l.size() != MAXIMO:
		p.append("limite: %d luzes (eram 12)" % l.size())
	if not _tem(l, castelo):
		p.append("primeiro: o castelo ficou de fora")
	if not _iguais(l, certa):
		p.append("ordem: as luzes nao sao o castelo e as 11 tochas mais perto do meio")
	for fora in outras.slice(MAXIMO - 1):
		if _tem(l, fora):
			p.append("ordem: entrou uma das mais longe")
			break
	if velho != null:
		_voltar_luzes(e, velho)
	if s_escuro != null:
		_soltar_escuro(e)
	_fechar(m)
	return p


func _limite() -> void:
	var p: Array = await _erros_limite(null, null)
	r.checar("D3 d (lote F3): o castelo e 10 tochas sao 11 luzes, todas no shader; ate 12 luzes: o castelo primeiro, depois as mais perto do meio da tela",
		p.is_empty(), str(p))
	var copias := [
		[LUZES, "a[0].distance_squared_to(meio) < b[0].distance_squared_to(meio)", "a[0].distance_squared_to(meio) > b[0].distance_squared_to(meio)", "ordem", "as mais longe primeiro"],
		[LUZES, "\t\tif fo[2]:\n\t\t\tprimeiro.append([p, raio])\n\t\telse:\n\t\t\tresto.append([p, raio])", "\t\tresto.append([p, raio])", "primeiro", "o castelo sem preferencia"],
		[ESCURO, "const MAXIMO_LUZES := 12 ", "const MAXIMO_LUZES := 8 ", "limite", "so 8 luzes"],
		[ESCURO, "const MAXIMO_LUZES := 12 ", "const MAXIMO_LUZES := 10 ", "onze", "so 10 luzes: o maximo do jogo nao cabe"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == LUZES:
				q = await _erros_limite(s, null)
			else:
				q = await _erros_limite(null, s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("D3 d: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- e) a vila muda

func _erros_mudancas(s_luzes: GDScript, s_escuro: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro if s_escuro == null else _escuro_de(s_escuro, m)
	var velho: Node = _trocar_luzes(e, s_luzes) if s_luzes != null else null
	var h := NASCIMENTO_2027
	var p := []
	_de_noite(e)
	var c := _construcao("tocha", h + Vector2i(5, 3))
	e.atualizar()  # no mesmo quadro
	if not _tem(_luzes(e), _esperada(m, c)):
		p.append("construir: a construcao nova nao acendeu na hora")
	var antes := _esperada(m, c)
	jogo.mover_construcao(c, h + Vector2i(-7, 3))
	e.atualizar()
	if not _tem(_luzes(e), _esperada(m, c)) or _tem(_luzes(e), antes):
		p.append("mover: a luz nao foi junto")
	jogo.guardar_construcao(c)
	e.atualizar()
	if _tem(_luzes(e), _esperada(m, c)):
		p.append("guardar: a guardada continuou acesa")
	jogo.devolver_construcao(c, h + Vector2i(5, 3))
	e.atualizar()
	if not _tem(_luzes(e), _esperada(m, c)):
		p.append("recolocar: a recolocada nao acendeu")
	# andar nao refaz a lista (so a escolha das 12)
	var lv: Node = e.luzes_vila
	var n0: int = lv.refeitas
	for k in 3:
		_pisar(m, h + Vector2i(k + 1, 6))
		jogo.guardar_posicao_heroi("mundo", h + Vector2i(k + 1, 6), "baixo")  # estado_mudou
		for i in QUADROS_CURTO:
			await r.process_frame
	e.atualizar()
	if lv.refeitas != n0:
		p.append("refeita: a lista foi refeita %d vezes sem a vila mudar" % (lv.refeitas - n0))
	# de dia nada disso roda
	jogo.hora_do_dia = HORA_DIA
	e.atualizar()
	var outra := _construcao("tocha", h + Vector2i(-7, -5))
	for i in QUADROS:
		await r.process_frame
	e.atualizar()
	if lv.refeitas != n0:
		p.append("de dia: a lista foi refeita de dia")
	jogo.hora_do_dia = HORA_NOITE
	e.atualizar()
	if lv.refeitas != n0 + 1 or not _tem(_luzes(e), _esperada(m, outra)):
		p.append("de noite de novo: refeita %d vez(es), a nova acesa %s" % [lv.refeitas - n0, _tem(_luzes(e), _esperada(m, outra))])
	if velho != null:
		_voltar_luzes(e, velho)
	if s_escuro != null:
		_soltar_escuro(e)
	_fechar(m)
	return p


func _mudancas() -> void:
	var p: Array = await _erros_mudancas(null, null)
	r.checar("D3 e: construir, mover, guardar e recolocar mudam a luz na hora; andar nao refaz a lista; de dia nada roda",
		p.is_empty(), str(p))
	var copias := [
		[LUZES, "\t\ta.append([int(c.id_unico), int(c.casa[0]), int(c.casa[1]), tem_luz(c)])", "\t\ta.append([int(c.id_unico), tem_luz(c)])", "mover", "mover nao muda a lista"],
		[LUZES, "\tif a != _assinatura or obra_terminou:", "\tif true:", "refeita", "a lista refeita a cada estado_mudou"],
		[LUZES, "\tJogo.estado_mudou.connect(_ao_mudar_estado)", "\tpass", "construir", "a vila muda e a luz nao"],
		[ESCURO, "\tvisible = f > 0.0\n\tif not visible:\n\t\treturn\n", "\tvisible = f > 0.0\n", "de dia", "as luzes contam de dia"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == LUZES:
				q = await _erros_mudancas(s, null)
			else:
				q = await _erros_mudancas(null, s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("D3 e: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- f) camera e zoom

## O castelo (lote F3: a torre nao da mais luz) no lugar e no raio da camera de agora (zoom 2 e 1 no chao; torre com a camera
## andando, so pelo frame_pre_draw). Problemas.
func _erros_camera(s_luzes: GDScript, s_escuro: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro if s_escuro == null else _escuro_de(s_escuro, m)
	var velho: Node = _trocar_luzes(e, s_luzes) if s_luzes != null else null
	var fixas: Array = jogo.construcoes.filter(func(x): return x.tipo == "castelo")  # lote F3: a torre nao da luz
	var p := []
	for z in [2.0, 1.0]:
		m.heroi.camera.zoom = Vector2.ONE * z
		for i in QUADROS:
			await r.process_frame
		_de_noite(e)
		var l := _luzes(e)
		if not fixas.all(func(c): return _tem(l, _esperada(m, c))):
			p.append("zoom %d: luz fora do lugar ou do raio (%s)" % [int(z), l])
	# na torre, com a camera andando: so o frame_pre_draw (sem chamar atualizar)
	jogo.mudar_modo_camera("torre")
	for i in 120:
		await r.process_frame
		if not m.ha_trabalho() and m.camera.is_current():
			break
	m.camera.position += Vector2(64, 32)
	for i in QUADROS:
		await r.process_frame
	_de_noite(e)
	e._luzes_postas = [[Vector2(-1, -1), 1.0]]
	e.definir_luzes(e._luzes_postas)
	var mat := e.retangulo.material as ShaderMaterial
	mat.set_shader_parameter("raio_heroi", -1.0)
	RenderingServer.frame_pre_draw.emit()
	var l := _luzes(e)
	if not m.camera.is_current() or not fixas.all(func(c): return _tem(l, _esperada(m, c))):
		p.append("antes de desenhar: na torre as luzes nao foram para o lugar da camera (%s)" % [l])
	if float(_param(e, "raio_heroi")) < 0.0:
		p.append("antes de desenhar: a luz do heroi nao foi recalculada")
	jogo.mudar_modo_camera("chao")
	if velho != null:
		_voltar_luzes(e, velho)
	if s_escuro != null:
		_soltar_escuro(e)
	_fechar(m)
	return p


func _camera() -> void:
	var p: Array = await _erros_camera(null, null)
	r.checar("D3 f: luzes da vila pela camera de agora (chao no zoom 2 e 1, torre com a camera andando) e de novo logo antes de desenhar",
		p.is_empty(), str(p))
	var copias := [
		[ESCURO, "\treturn get_viewport().get_canvas_transform().basis_xform(casa).length()", "\treturn casa.x", "zoom 2", "o raio nao segue o zoom"],
		[LUZES, "\t\tvar p: Vector2 = ct * fo[0]", "\t\tvar p: Vector2 = fo[0]", "zoom", "a luz no lugar do mundo, nao da tela"],
		[ESCURO, "\tRenderingServer.frame_pre_draw.connect(_antes_de_desenhar)", "\tpass", "antes de desenhar", "sem a conta antes de desenhar"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == LUZES:
				q = await _erros_camera(s, null)
			else:
				q = await _erros_camera(null, s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("D3 f: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- g) previa e balao de noite

## Onde "no" (posicionador ou movedor ja mostrando os losangos) desenha de dia, de noite, ao
## redesenhar so ele de noite, ao mexer de noite (mexer) e de manha. Problemas com o "rotulo".
func _erros_desenho(e: CanvasLayer, no: Node2D, mexer: Callable, rotulo: String) -> Array:
	var p := []
	jogo.hora_do_dia = HORA_DIA
	for i in QUADROS:
		await r.process_frame
	if no.desenhou_em != no:
		p.append("%s de dia: desenhou em %s" % [rotulo, no.desenhou_em])
	jogo.hora_do_dia = HORA_NOITE
	for i in QUADROS:
		await r.process_frame
	if no.desenho_acima == null or no.desenho_acima.get_parent() != e.acima or no.desenhou_em != no.desenho_acima:
		p.append("%s de noite: desenhou em %s (era por cima do escuro)" % [rotulo, no.desenhou_em])
	no.desenhou_em = null
	no.queue_redraw()
	for i in QUADROS_CURTO:
		await r.process_frame
	if no.desenhou_em != null:
		p.append("%s embaixo de noite: redesenhou em %s" % [rotulo, no.desenhou_em])
	no.desenhou_em = null
	mexer.call()
	for i in QUADROS_CURTO:
		await r.process_frame
	if no.desenho_acima == null or no.desenhou_em != no.desenho_acima:
		p.append("%s ao mexer de noite: desenhou em %s" % [rotulo, no.desenhou_em])
	jogo.hora_do_dia = HORA_DIA
	for i in QUADROS:
		await r.process_frame
	if no.desenhou_em != no:
		p.append("%s de manha: desenhou em %s" % [rotulo, no.desenhou_em])
	return p


## O balao do nome de dia (no mapa), de noite (por cima do escuro, no mesmo lugar) e de manha (de volta).
func _erros_balao(m: Node, e: CanvasLayer) -> Array:
	var p := []
	var b: Label = m.balao
	jogo.hora_do_dia = HORA_DIA
	for i in QUADROS:
		await r.process_frame
	var indice := b.get_index()
	var lugar := b.position
	if b.get_parent() != m:
		p.append("balao de dia: fora do mapa")
	jogo.hora_do_dia = HORA_NOITE
	for i in QUADROS:
		await r.process_frame
	if b.get_parent() != e.acima or not b.position.is_equal_approx(lugar):
		p.append("balao de noite: em %s, posicao %s (era por cima do escuro, em %s)" % [b.get_parent(), b.position, lugar])
	jogo.hora_do_dia = HORA_DIA
	for i in QUADROS:
		await r.process_frame
	if b.get_parent() != m or b.get_index() != indice:
		p.append("balao de manha: em %s, lugar %d (era o mapa, lugar %d)" % [b.get_parent(), b.get_index(), indice])
	return p


## Mundo do script "sm" (ou o de verdade) fundado, na torre.
func _vila_na_torre(sm: GDScript = null) -> Node:
	var m: Node = await _vila(sm)
	if m == null:
		return null
	jogo.mudar_modo_camera("torre")
	for i in 120:
		await r.process_frame
		if not m.ha_trabalho() and m.camera.is_current():
			break
	return m


## Posicionador e movedor dos scripts "sp" e "sv" (ou os do mapa), e o balao. Problemas.
func _erros_previas(sp: GDScript, sv: GDScript, sm: GDScript) -> Array:
	var m: Node = await _vila_na_torre(sm)
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro
	var p := []
	if sm != null:
		p = await _erros_balao(m, e)
		jogo.mudar_modo_camera("chao")
		_fechar(m)
		return p
	var pos: Node2D = m.posicionador
	if sp != null:
		pos = sp.new()
		pos.name = "PosicionadorCopia"
		m.add_child(pos)
		pos.configurar(m)
	pos.comecar("serraria")
	p += await _erros_desenho(e, pos, func(): pos.mover_para(pos.canto + Vector2i(1, 0)), "posicionador")
	pos.cancelar()
	if sp != null:
		m.remove_child(pos)
		pos.free()
	var mv: Node2D = m.movedor
	if sv != null:
		mv = sv.new()
		mv.name = "MovedorCopia"
		m.add_child(mv)
		mv.configurar(m)
	mv.alvo = m.castelo
	mv.canto = m.castelo.dados_casa()
	mv.movendo = true
	mv._redesenhar()
	p += await _erros_desenho(e, mv, func():
		mv.canto += Vector2i(1, 0)
		mv._redesenhar(), "movedor")
	mv.movendo = false
	mv.alvo = null
	mv._redesenhar()
	if sv != null:
		m.remove_child(mv)
		mv.free()
	p += await _erros_balao(m, e)
	jogo.mudar_modo_camera("chao")
	_fechar(m)
	return p


func _previas() -> void:
	var p: Array = await _erros_previas(null, null, null)
	r.checar("D3 g: de noite os losangos de construir e mover e o balao do nome ficam por cima do escuro; de dia como antes",
		p.is_empty(), str(p))
	var copias := [
		[POSICIONADOR, "func _draw() -> void:\n\tif not _de_noite:\n\t\t_desenhar_em(self)", "func _draw() -> void:\n\t_desenhar_em(self)", "posicionador embaixo", "a previa de construir tambem desenha embaixo de noite"],
		[POSICIONADOR, "\t\tmapa.camada_escuro.acima.add_child(desenho_acima)\n\t_redesenhar()", "\t\tmapa.camada_escuro.acima.add_child(desenho_acima)", "posicionador de manha", "a troca de dia e noite nao redesenha"],
		[POSICIONADOR, "func _process(_delta: float) -> void:\n\t_conferir_noite()", "func _process(_delta: float) -> void:\n\tpass", "posicionador de noite", "a previa de construir nao ve a noite"],
		[MOVEDOR, "func _draw() -> void:\n\tif not _de_noite:\n\t\t_desenhar_em(self)", "func _draw() -> void:\n\t_desenhar_em(self)", "movedor embaixo", "o mover tambem desenha embaixo de noite"],
		[MOVEDOR, "\t_conferir_noite()  # lote D3", "\tpass  #", "movedor de noite", "o mover nao ve a noite"],
		[MUNDO, "\tconferir_balao_noite()\n", "", "balao de noite", "o balao fica embaixo do escuro"],
		[MUNDO, "\t\tbalao.reparent(self, false)\n\t\tmove_child(balao, _indice_balao)\n", "\t\tpass\n", "balao de manha", "o balao nao volta de dia"],
	]
	for c in copias:
		var s: GDScript = null
		if c[0] == MUNDO:
			s = CopiaMapa.copia(MUNDO, c[1], c[2])
		else:
			s = _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == POSICIONADOR:
				q = await _erros_previas(s, null, null)
			elif c[0] == MOVEDOR:
				q = await _erros_previas(null, s, null)
			else:
				q = await _erros_previas(null, null, s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("D3 g: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- na base, sem noite

func _base() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = false
	jogo.novo_jogo()
	jogo.hora_do_dia = HORA_NOITE
	var b: Node = load(CENA_BASE).instantiate()
	r.root.add_child(b)
	await r.process_frame
	var pos: Node2D = b.posicionador
	pos.comecar("serraria")
	for i in QUADROS:
		await r.process_frame
	var ok: bool = pos.desenhou_em == pos and pos.desenho_acima == null and b.balao.get_parent() == b
	pos.cancelar()
	r.root.remove_child(b)
	b.free()
	r.checar("D3 g: na base (sem noite) a previa de construir e o balao ficam como antes, mesmo na hora da noite", ok)


# ---------------------------------------------------------------- h) mexer de noite (acertos do qa)

## Conta quantas vezes "no" desenha enquanto "fazer" roda e 2 quadros passam.
func _contar_desenho(no: CanvasItem, fazer: Callable) -> int:
	if no == null:
		return 0
	var conta := [0]
	var f := func(): conta[0] += 1
	no.draw.connect(f)
	fazer.call()
	for i in QUADROS_CURTO:
		await r.process_frame
	no.draw.disconnect(f)
	return conta[0]


## Vila na torre, de noite, com uma serraria construida pelo posicionador. Cancelar a previa de
## construir e levantar, levar, cancelar e soltar no movedor redesenham por cima do escuro.
func _erros_mexer(sp: GDScript, sv: GDScript) -> Array:
	var m: Node = await _vila_na_torre()
	if m == null:
		return ["nao fundou"]
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 99999}
	jogo.hora_do_dia = HORA_NOITE
	for i in QUADROS:
		await r.process_frame
	var p := []
	# uma serraria construida de verdade, para ter o que mover
	var real: Node2D = m.posicionador
	real.comecar("serraria")
	var livre := Vector2i(-1, -1)
	var c0: Vector2i = m.canto_area()
	for y in m.lado_area():
		for x in m.lado_area():
			if livre.x < 0 and m.motivo_nao_cabe("serraria", c0 + Vector2i(x, y)) == "":
				livre = c0 + Vector2i(x, y)
	var antes: int = jogo.construcoes.size()
	if livre.x >= 0:
		real.mover_para(livre)
		real._ao_confirmar()
	if jogo.construcoes.size() != antes + 1:
		jogo.mudar_modo_camera("chao")
		_fechar(m)
		return ["nao construiu a serraria"]
	var n: Node2D = m.construcoes_nos.get(jogo.construcoes[-1].id_unico)
	await r.process_frame
	# a previa de construir: cancelar redesenha o de cima (que apaga os losangos)
	var pos: Node2D = real
	if sp != null:
		pos = sp.new()
		pos.name = "PosicionadorCopia"
		m.add_child(pos)
		pos.configurar(m)
	for i in QUADROS:
		await r.process_frame
	pos.comecar("serraria")
	for i in QUADROS_CURTO:
		await r.process_frame
	if await _contar_desenho(pos.desenho_acima, pos.cancelar) < 1:
		p.append("cancelar construir: o desenho de cima nao redesenhou")
	if sp != null:
		m.remove_child(pos)
		pos.free()
	# o movedor
	var mv: Node2D = m.movedor
	if sv != null:
		mv = sv.new()
		mv.name = "MovedorCopia"
		m.add_child(mv)
		mv.configurar(m)
	for i in QUADROS:
		await r.process_frame
	for fim in ["cancelar mover", "soltar"]:
		mv.alvo = n
		mv._inicio_tela = m.get_viewport().get_canvas_transform() * n.global_position
		mv._dedo = 0
		mv.desenhou_em = null
		mv._levantar()
		for i in QUADROS_CURTO:
			await r.process_frame
		if mv.desenho_acima == null or mv.desenhou_em != mv.desenho_acima:
			p.append("levantar: desenhou em %s (era por cima do escuro)" % [mv.desenhou_em])
		mv.desenhou_em = null
		mv._levar_para(n.position + Vector2(64, 64))
		for i in QUADROS_CURTO:
			await r.process_frame
		if mv.desenho_acima == null or mv.desenhou_em != mv.desenho_acima:
			p.append("levar: desenhou em %s (era por cima do escuro)" % [mv.desenhou_em])
		var parar: Callable = mv.cancelar if fim == "cancelar mover" else mv._soltar
		if await _contar_desenho(mv.desenho_acima, parar) < 1:
			p.append("%s: o desenho de cima nao redesenhou" % fim)
	if sv != null:
		m.remove_child(mv)
		mv.free()
	jogo.mudar_modo_camera("chao")
	_fechar(m)
	return p


func _mexer() -> void:
	var p: Array = await _erros_mexer(null, null)
	r.checar("D3 h: de noite, cancelar a previa de construir e levantar, levar, cancelar e soltar no mover redesenham por cima do escuro",
		p.is_empty(), str(p))
	var copias := [
		[POSICIONADOR, "volta ao normal na hora\n\t_redesenhar()", "volta ao normal na hora\n\tqueue_redraw()", "cancelar construir", "cancelar a previa nao apaga em cima"],
		[MOVEDOR, "volta na hora\n\t_redesenhar()", "volta na hora\n\tqueue_redraw()", "cancelar mover", "cancelar o mover nao apaga em cima"],
		[MOVEDOR, "\tmapa.atualizar_na_frente()\n\t_redesenhar()\n\tif mudou:", "\tmapa.atualizar_na_frente()\n\tqueue_redraw()\n\tif mudou:", "soltar", "soltar nao apaga em cima"],
		[MOVEDOR, "mexe no modulate.a)\n\t_redesenhar()", "mexe no modulate.a)\n\tqueue_redraw()", "levantar", "levantar nao desenha em cima"],
		[MOVEDOR, "\talvo.position = mapa.pe_da_area(canto, tam)\n\t_redesenhar()", "\talvo.position = mapa.pe_da_area(canto, tam)\n\tqueue_redraw()", "levar", "levar nao desenha em cima"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == POSICIONADOR:
				q = await _erros_mexer(s, null)
			else:
				q = await _erros_mexer(null, s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("D3 h: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- i) duas obras (acertos do qa)

## Lote F3: o castelo em melhoria para o nivel 2 (fim em T0+10) e uma tocha (o fogo do estagio 1),
## sem estado_mudou depois: em T0+11 a luz da tocha ja esta no fogo do estagio 2; outro atualizar()
## nao refaz a lista.
func _erros_obras(s: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro
	var velho: Node = _trocar_luzes(e, s) if s != null else null
	var h := NASCIMENTO_2027
	var tocha := _construcao("tocha", h + Vector2i(5, 3))
	var castelo: Dictionary = jogo.castelo()
	castelo["nivel"] = 2
	castelo.fim_obra = T0 + TEMPO_MELHORIA
	jogo.marcar_mudanca()
	_de_noite(e)
	var p := []
	var antes := _esperada(m, tocha)
	if jogo.estagio_desenho(tocha) != 1 or not _tem(_luzes(e), antes):
		p.append("comeco: na melhoria a tocha sem a luz do estagio 1")
	jogo.relogio_teste = T0 + TEMPO_MELHORIA + 1  # sem estado_mudou: so a hora do fim avisa
	e.atualizar()
	if not _tem(_luzes(e), _esperada(m, tocha)) or _tem(_luzes(e), antes):
		p.append("terminou: a melhoria terminou e o fogo da tocha nao subiu para o estagio 2")
	var n0: int = e.luzes_vila.refeitas
	e.atualizar()
	if e.luzes_vila.refeitas != n0:
		p.append("refeita: com a melhoria pronta a lista foi refeita de novo")
	if velho != null:
		_voltar_luzes(e, velho)
	_fechar(m)
	return p


func _obras() -> void:
	var p: Array = await _erros_obras(null)
	r.checar("D3 i (lote F3): a melhoria do castelo que termina sobe o fogo das tochas sem aviso da vila, e depois a lista nao e refeita a toa",
		p.is_empty(), str(p))
	var copias := [
		["\tvar obra_terminou := _proxima_obra >= 0 and Jogo.agora() >= _proxima_obra", "\tvar obra_terminou := false", "terminou", "o fim da obra nao avisa"],
		["\t_proxima_obra = -1\n", "", "refeita", "a hora da obra nao zera ao refazer"],
	]
	for c in copias:
		var s := _copia(LUZES, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_obras(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("D3 i: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- j) longe da vila (acertos do qa)

## De noite perto da vila ha luzes; o heroi vai a 45 casas: depois de atualizar(), nenhuma no shader.
func _erros_longe(s: GDScript) -> Array:
	var m: Node = await _vila()
	if m == null:
		return ["nao fundou"]
	var e: CanvasLayer = m.camada_escuro if s == null else _escuro_de(s, m)
	var p := []
	_de_noite(e)
	if _luzes(e).is_empty():
		p.append("perto: sem luz perto da vila (teste invalido)")
	_pisar(m, NASCIMENTO_2027 + Vector2i(45, 0))
	for i in QUADROS:
		await r.process_frame
	m.heroi.camera.reset_smoothing()
	await r.process_frame
	e.atualizar()
	if not _luzes(e).is_empty():
		p.append("longe: %d luzes da vila no shader a 45 casas" % _luzes(e).size())
	if s != null:
		_soltar_escuro(e)
	_fechar(m)
	return p


func _longe() -> void:
	var p: Array = await _erros_longe(null)
	r.checar("D3 j: com o heroi a 45 casas da vila, de noite, nenhuma luz da vila fica no shader",
		p.is_empty(), str(p))
	var s := _copia(ESCURO, "\tif lista != _luzes_postas:", "\tif lista != _luzes_postas and not lista.is_empty():")
	var quebrou := false
	if s != null:
		quebrou = (await _erros_longe(s)).any(func(x): return x.begins_with("longe"))
	r.checar("D3 j: copia quebrada (a lista vazia nao chega ao shader): o teste REPROVA", quebrou)
