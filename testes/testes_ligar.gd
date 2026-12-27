extends RefCounted
## Testes do lote M5h2 (a chave do mundo grande ligada de vez). Cada regra tem uma copia
## quebrada que reprova:
## a) um Jogo novo nasce com a chave ligada;
## c) aviso "Sua base foi reorganizada" no mundo: so com a marca; a loja, o painel do quartel,
##    perder o foco e pausar param o tempo dele, e a volta segue de onde parou; no fim a marca
##    apaga e ha mudanca para gravar; gravado, nao aparece de novo;
## d) texto do aviso: 1 linha, ou 2 com alguma construcao guardada (a loja, de graca);
## e) save de antes da v11 com a copia de antes do mundo que falha (sem espaco): carregar() liga
##    Save.falta_copia_do_mundo, salvar() grava a v11 e desliga, a gravacao seguinte nao cria a
##    copia (seria da v11);
## f) a mesma marca com espaco de novo: a copia sai igual ao v10, byte a byte, e o save.json
##    vira a v11;
## g) tela de nome sem a copia do save anterior: o aviso inteiro na cor de aviso; escrevendo
##    de novo, a cor da dica volta.
## (O b, levar() ligando a marca, esta em testes_vila_antiga.gd, com os saves de la.)
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const JOGO := "res://autoload/jogo.gd"
const SAVE := "res://autoload/save.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const TELA_NOME := "res://personagem/tela_nome.gd"
const CENA_NOME := "res://personagem/tela_nome.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const TELAS_TESTE := [Vector2i(1280, 720), Vector2i(1600, 720)]
const T0 := 1_800_000_000
const QUADROS_PARADO := 5
const V11 := 13  ## a versao que o save do mundo grava (v13 desde o lote F2; o nome ficou do M5h2)
const FIM_SEM_COPIA := "Libere espaço no celular e tente de novo."
## A tela de nome sem o Telas de verdade: o Comecar "nao deu" por falta da copia do jogo antigo.
const SEM_TELAS := ["\tif navegar and not Telas.comecou(n):\n", "\tif not _comecou_no_teste(n):\n"]
const FUNCAO_SEM_TELAS := "\n\n## So no teste: o Telas nao comecou (a copia do jogo antigo nao saiu).\nfunc _comecou_no_teste(_n: String) -> bool:\n\tTelas.sem_copia_anterior = true\n\treturn false\n"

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
	jogo.relogio_teste = T0
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	for parte in [_chave_ligada, _texto_do_aviso, _copia_que_falha, _copia_que_volta]:
		parte.call()
		_sair()
	for parte in [_aviso_no_mundo, _tela_de_nome]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	_apagar_antes()
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.bloqueado = false
	save.carregar()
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
	jogo.avisar_reorganizada = false
	jogo.relogio_teste = T0
	save.bloqueado = false
	telas.sem_copia_anterior = false


func _apagar_antes() -> void:
	var c: String = save.caminho_antes_do_mundo()
	DirAccess.remove_absolute(c.get_basename() + ".tmp")
	DirAccess.remove_absolute(c)


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou se nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Versao gravada no save.json (0 se nao leu).
func _versao_no_disco() -> int:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return int(d.get("versao", 0)) if d is Dictionary else 0


# ---------------------------------------------------------------- a) a chave nasce ligada

func _chave_ligada() -> void:
	var j: Node = load(JOGO).new()
	var ligada: bool = j.mundo_grande
	j.free()
	r.checar("M5h2 a: um Jogo novo nasce com a chave do mundo grande ligada", ligada)
	var s := _copia(JOGO, "const MUNDO_GRANDE := true", "const MUNDO_GRANDE := false")
	var quebrou := false
	if s != null:
		var c: Node = s.new()
		quebrou = not c.mundo_grande
		c.free()
	r.checar("M5h2 a: copia quebrada (a chave nasce desligada): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- d) texto do aviso

## Problemas do texto do aviso pelo script "s" (o mapa do mundo de verdade ou uma copia).
func _erros_texto(s: GDScript) -> Array:
	var p := []
	var um: String = s.texto_aviso_reorganizada([{"tipo": "fazenda", "guardada": false}, {"tipo": "muro"}])
	if um != s.TEXTO_AVISO_REORGANIZADA or um.split("\n").size() != 1:
		p.append("sem guardada: \"%s\" (tem que ser 1 linha)" % um)
	var dois: String = s.texto_aviso_reorganizada([{"tipo": "muro"}, {"tipo": "fazenda", "guardada": true}])
	if dois != "%s\n%s" % [s.TEXTO_AVISO_REORGANIZADA, s.TEXTO_AVISO_NA_LOJA] or dois.split("\n").size() != 2:
		p.append("com guardada: \"%s\" (tem que ser 2 linhas, com a loja)" % dois)
	return p


func _texto_do_aviso() -> void:
	var p := _erros_texto(load(MUNDO))
	r.checar("M5h2 d: texto do aviso: \"Sua base foi reorganizada\" (1 linha); com alguma guardada, 2 linhas com a loja de graca",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia(MUNDO, "", "", [["\t\t\treturn \"%s\\n%s\" % [TEXTO_AVISO_REORGANIZADA, TEXTO_AVISO_NA_LOJA]",
		"\t\t\treturn TEXTO_AVISO_REORGANIZADA"]])
	r.checar("M5h2 d: copia quebrada (com guardada, sem a linha da loja): o teste REPROVA",
		s != null and _erros_texto(s).any(func(x): return x.begins_with("com guardada")))


# ---------------------------------------------------------------- e) e f) copia de antes do mundo

## Copia do Save cuja copia de arquivo sai cortada (aparelho sem espaco) enquanto "cortar" for
## true, com a troca "de" -> "para" a mais. null se nao montou.
func _save_corte(de := "", para := "") -> GDScript:
	var fonte := FileAccess.get_file_as_string(SAVE)
	var copia := "\tvar err := pasta.copy(caminho, tmp)\n"
	if fonte.count(copia) != 1 or (de != "" and fonte.count(de) != 1):
		return null
	fonte = fonte.replace(copia, copia + "\tif cortar:\n\t\tvar corte := FileAccess.open(tmp, FileAccess.WRITE)\n\t\tcorte.store_string(\"{\")\n\t\tcorte.close()\n")
	if de != "":
		fonte = fonte.replace(de, para)
	fonte += "\n\nvar cortar := true  ## so no teste: a copia de arquivo sai cortada\n"
	var s := GDScript.new()
	s.source_code = fonte
	return s if s.reload() == OK else null


## Save v10 (chave desligada) no disco, sem a copia de antes do mundo. Devolve os bytes.
func _v10() -> PackedByteArray:
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	_apagar_antes()
	save.salvar()
	return FileAccess.get_file_as_bytes(save.caminho)


## O v10 aberto com a chave ligada por uma copia do Save que corta a copia de arquivo; a
## primeira gravacao ainda corta, a seguinte ja tem espaco. Problemas.
func _erros_falha(s: GDScript) -> Array:
	_v10()
	jogo.mundo_grande = true
	var c: Node = s.new()
	c.caminho = save.caminho
	var p := []
	if not c.carregar() or not c.falta_copia_do_mundo or FileAccess.file_exists(save.caminho_antes_do_mundo()):
		p.append("carregar nao ligou a marca (falta %s)" % c.falta_copia_do_mundo)
	var gravou: bool = c.salvar()
	if not gravou or c.falta_copia_do_mundo or _versao_no_disco() != V11:
		p.append("salvar nao gravou a versao do mundo desligando a marca (gravou %s, falta %s, versao %d)" % [gravou, c.falta_copia_do_mundo, _versao_no_disco()])
	c.cortar = false
	c.salvar()
	if FileAccess.file_exists(save.caminho_antes_do_mundo()):
		p.append("a gravacao seguinte criou a copia de antes do mundo (da v11)")
	c.free()
	_apagar_antes()
	return p


func _copia_que_falha() -> void:
	var s := _save_corte()
	var p := _erros_falha(s) if s != null else ["nao montou"]
	r.checar("M5h2 e: v10 com a copia de antes do mundo que falha: carregar() liga a marca, salvar() grava a versao do mundo e desliga, a gravacao seguinte nao cria a copia",
		p.is_empty(), str(p))
	var copias := [
		["\t\tfalta_copia_do_mundo = not FileAccess.file_exists(caminho_antes_do_mundo())  # M5h2: tenta de novo ao gravar\n", "",
			"carregar", "carregar() nao liga a marca"],
		["\tfalta_copia_do_mundo = false  # gravou (com ou sem a copia): o save.json ja e outro\n", "",
			"a gravacao seguinte", "gravar nao desliga a marca"],
	]
	for c in copias:
		var q := _save_corte(c[0], c[1])
		r.checar("M5h2 e: copia quebrada (%s): o teste REPROVA" % c[3],
			q != null and _erros_falha(q).any(func(x): return x.begins_with(c[2])))


## A marca ligada (a copia falhou ao abrir) e espaco na gravacao. Problemas.
func _erros_volta(s: GDScript) -> Array:
	var v10 := _v10()
	jogo.mundo_grande = true
	var c: Node = s.new()
	c.caminho = save.caminho
	c.carregar()
	var p := []
	if not c.falta_copia_do_mundo:
		p.append("cenario errado (sem a marca)")
	c.cortar = false
	c.salvar()
	if FileAccess.get_file_as_bytes(save.caminho_antes_do_mundo()) != v10:
		p.append("a copia de antes do mundo nao e o v10 (existe: %s)" % FileAccess.file_exists(save.caminho_antes_do_mundo()))
	if _versao_no_disco() != V11:
		p.append("o save.json nao e a versao do mundo (%d)" % _versao_no_disco())
	c.free()
	_apagar_antes()
	return p


func _copia_que_volta() -> void:
	var s := _save_corte()
	var p := _erros_volta(s) if s != null else ["nao montou"]
	r.checar("M5h2 f: v10 com a marca e espaco na gravacao: a copia de antes do mundo sai igual ao v10 (byte a byte) e o save.json vira a versao do mundo",
		p.is_empty(), str(p))
	var q := _save_corte("\tif falta_copia_do_mundo and copiar_antes_do_mundo():\n\t\tfalta_copia_do_mundo = false  # saiu agora, antes de a v11 gravar por cima\n", "")
	r.checar("M5h2 f: copia quebrada (gravar nao tenta a copia de novo): o teste REPROVA",
		q != null and _erros_volta(q).any(func(x): return x.begins_with("a copia de antes")))


# ---------------------------------------------------------------- c) aviso no mundo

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


## Abre o mundo (ou a copia), funda a vila no nascimento de 2027 e fecha. false se nao fundou.
func _fundar(s: GDScript) -> bool:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	var m := _abrir(s)
	m.heroi.pos_mapa = Vector2(NASCIMENTO_2027)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(NASCIMENTO_2027, -1)
	var fundou: bool = m.fundar_aqui()
	await r.process_frame
	_fechar(m)
	return fundou


## Tempo que o aviso ja contou (segundos).
func _contou(m: Node) -> float:
	return m._tween_aviso.get_total_elapsed_time()


## O aviso de vila arrumada pelo script "s" do mundo (o de verdade ou uma copia). Problemas.
func _erros_aviso(s: GDScript) -> Array:
	if not await _fundar(s):
		return ["nao fundou"]
	var p := []
	var m := _abrir(s)
	await r.process_frame
	if m.aviso_reorganizada != null:
		p.append("aviso sem a marca")
	_fechar(m)
	jogo.avisar_reorganizada = true
	m = _abrir(s)
	await r.process_frame
	var av: Label = m.aviso_reorganizada
	if av == null or not av.visible or av.text != m.TEXTO_AVISO_REORGANIZADA:
		p.append("sem o aviso com a marca")
		_fechar(m)
		return p
	# a loja e o painel do quartel escondem o aviso e param o tempo; fechando, segue de onde parou
	for painel in ["loja", "painel_quartel"]:
		await r.process_frame
		m.hud.get(painel).abrir()
		var parou := _contou(m)
		for i in QUADROS_PARADO:
			await r.process_frame
		if av.visible or m._tween_aviso.is_running() or _contou(m) != parou or not jogo.avisar_reorganizada:
			p.append("%s aberto: o aviso nao parou (visivel %s, contou %.2f -> %.2f)" % [painel, av.visible, parou, _contou(m)])
		m.hud.get(painel).fechar()
		for i in QUADROS_PARADO:
			await r.process_frame
		if not av.visible or not m._tween_aviso.is_running() or _contou(m) <= parou:
			p.append("%s fechado: o aviso nao seguiu (contou %.2f -> %.2f)" % [painel, parou, _contou(m)])
	# fora da janela ou pausado: o tempo para; na volta segue
	for par in [[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN, "FOCUS_OUT"],
			[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED, "PAUSED"]]:
		m.notification(par[0])
		var parou := _contou(m)
		for i in QUADROS_PARADO:
			await r.process_frame
		if m._tween_aviso.is_running() or _contou(m) != parou or not jogo.avisar_reorganizada:
			p.append("%s: o tempo do aviso nao parou (contou %.2f -> %.2f)" % [par[2], parou, _contou(m)])
		m.notification(par[1])
		for i in QUADROS_PARADO:
			await r.process_frame
		if not m._tween_aviso.is_running() or _contou(m) <= parou:
			p.append("%s: na volta o tempo nao seguiu (contou %.2f -> %.2f)" % [par[2], parou, _contou(m)])
	# apareceu inteiro: some, a marca apaga e ha mudanca para gravar
	save.salvar()
	m._tween_aviso.custom_step(m.TEMPO_AVISO_REORGANIZADA + 1.0)
	if av.visible or jogo.avisar_reorganizada or not save.tem_mudanca():
		p.append("no fim: visivel %s, marca %s, mudanca %s" % [av.visible, jogo.avisar_reorganizada, save.tem_mudanca()])
	_fechar(m)
	# gravado: abrindo de novo, nao repete
	save.salvar()
	var disco = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	save.carregar()
	m = _abrir(s)
	await r.process_frame
	if m.aviso_reorganizada != null or not (disco is Dictionary) or disco.get("avisar_reorganizada") != false:
		p.append("repetiu (aviso %s, no disco %s)" % [m.aviso_reorganizada != null, disco.get("avisar_reorganizada") if disco is Dictionary else null])
	_fechar(m)
	return p


func _aviso_no_mundo() -> void:
	var p: Array = await _erros_aviso(load(MUNDO))
	r.checar("M5h2 c: aviso da vila arrumada no mundo: so com a marca; loja, quartel, FOCUS_OUT e PAUSED param o tempo e a volta segue; no fim a marca apaga com mudanca para gravar; gravado, nao repete",
		p.is_empty(), str(p))
	var copias := [
		["\tif Jogo.avisar_reorganizada and Jogo.vila_fundada():\n\t\t_mostrar_aviso_reorganizada()",
			"\tif Jogo.vila_fundada():\n\t\t_mostrar_aviso_reorganizada()", "aviso sem a marca", "aviso sem a marca"],
		["\t\t\t_tween_aviso.pause()", "\t\t\tpass", "loja aberto", "o tempo nao para"],
		["func _notification(what: int) -> void:", "func _sem_foco_no_teste(what: int) -> void:", "FOCUS_OUT", "perder o foco nao para"],
		["\tJogo.avisar_reorganizada = false\n\tJogo.marcar_mudanca()\n", "\tJogo.avisar_reorganizada = false\n", "no fim", "apaga a marca sem mudanca para gravar"],
		["\tJogo.avisar_reorganizada = false\n\tJogo.marcar_mudanca()\n", "\tJogo.marcar_mudanca()\n", "repetiu", "a marca nao apaga"],
	]
	for c in copias:
		var s := CopiaMapa.copia(MUNDO, "", "", [[c[0], c[1]]])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_aviso(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("M5h2 c: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- g) tela de nome

## Tela de nome pelo Telas que "nao comecou" (sem a copia do jogo antigo), com a troca "de" ->
## "para" a mais. null se nao montou.
func _tela_nome(de := "", para := "") -> GDScript:
	var fonte := FileAccess.get_file_as_string(TELA_NOME)
	if fonte.count(SEM_TELAS[0]) != 1 or (de != "" and fonte.count(de) != 1):
		return null
	fonte = fonte.replace(SEM_TELAS[0], SEM_TELAS[1])
	if de != "":
		fonte = fonte.replace(de, para)
	var s := GDScript.new()
	s.source_code = fonte + FUNCAO_SEM_TELAS
	return s if s.reload() == OK else null


## Comecar sem a copia na tela "s", na tela de tamanho "tam": o aviso inteiro em COR_AVISO;
## escrevendo de novo, COR_TEXTO_2. Problemas.
func _erros_tela_nome(s: GDScript, tam: Vector2i) -> Array:
	r.root.size = tam
	r.root.content_scale_size = TELA
	var t: Control = load(CENA_NOME).instantiate()
	t.set_script(s)
	t.navegar = false
	r.root.add_child(t)
	await r.process_frame
	t.escrever("Ana")
	t.apertar()  # Confirmar
	t.apertar()  # Comecar: nao deu
	await r.process_frame
	await r.process_frame
	var p := []
	var d: Label = t.dica
	var tela := Rect2(Vector2.ZERO, t.get_viewport().get_visible_rect().size)
	if d.text != t.TEXTO_SEM_COPIA or not d.text.ends_with(FIM_SEM_COPIA):
		p.append("texto \"%s\"" % d.text)
	if d.get_theme_color("font_color") != t.COR_AVISO:
		p.append("cor do aviso %s (a de aviso e %s)" % [d.get_theme_color("font_color"), t.COR_AVISO])
	if not t.painel.get_global_rect().grow(0.5).encloses(d.get_global_rect()) or not tela.grow(0.5).encloses(t.painel.get_global_rect()) \
			or d.get_minimum_size().x > d.size.x + 0.5:
		p.append("aviso cortado (dica %s, painel %s, tela %s)" % [d.get_global_rect(), t.painel.get_global_rect(), tela])
	t.escrever("Bia")
	if d.get_theme_color("font_color") != t.COR_TEXTO_2:
		p.append("depois de escrever, cor %s (a da dica e %s)" % [d.get_theme_color("font_color"), t.COR_TEXTO_2])
	r.root.remove_child(t)
	t.free()
	telas.sem_copia_anterior = false
	return p


func _tela_de_nome() -> void:
	var s := _tela_nome()
	for tam in TELAS_TESTE:
		var p: Array = (await _erros_tela_nome(s, tam)) if s != null else ["nao montou"]
		r.checar("M5h2 g: tela de nome sem a copia do save anterior (tela %dx%d): o aviso inteiro, na cor de aviso, terminando com \"%s\"; escrevendo de novo, a cor da dica volta"
			% [tam.x, tam.y, FIM_SEM_COPIA], p.is_empty(), str(p))
	var copias := [
		["\t\t\tdica.add_theme_color_override(\"font_color\", COR_AVISO)  # M5h2: aviso, nao a cor da dica\n", "",
			"cor do aviso", "o aviso na cor da dica"],
		["\tdica.add_theme_color_override(\"font_color\", COR_TEXTO_2)  # a dica de sempre (o aviso sai)\n", "",
			"depois de escrever", "a dica fica na cor de aviso"],
	]
	for c in copias:
		var q := _tela_nome(c[0], c[1])
		var quebrou := false
		if q != null:
			quebrou = (await _erros_tela_nome(q, TELA)).any(func(x): return x.begins_with(c[2]))
		r.checar("M5h2 g: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
