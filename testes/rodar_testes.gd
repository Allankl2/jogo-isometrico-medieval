extends SceneTree
## Testes automaticos da etapa 1 (sem plugin).
## Rodar:  godot --headless --path . -s res://testes/rodar_testes.gd
## Sai com codigo 1 se algum teste falhar.
## Todo erro durante a rodada conta como FALHOU: erro de script (que para a funcao em
## silencio), push_error e erro da Godot causado pelo jogo (no nao encontrado, sinal ligado
## duas vezes...), venha ele de um teste ou do proprio jogo. Um Logger pega cada erro, e ele
## aparece como FALHOU no fim da secao em que aconteceu. Avisos (push_warning) nao contam.
## O total mostra quantos testes rodaram.

const CAMINHO_SAVE_TESTE := "user://save_teste.json"
const VilaPronta := preload("res://testes/vila_pronta.gd")
const GRAMA := 0
const TERRA := 1
const AGUA := 2
const PISO := 4

var _ok := 0
var _falhas := 0
var _erros: ContadorErros


## Recebe os erros da Godot; guarda todos, menos os avisos. Pode ser chamado de
## outras threads (carregamento em segundo plano), por isso o Mutex.
class ContadorErros extends Logger:
	var _lista := []
	var _trava := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var tipo := "erro de script" if error_type == ERROR_TYPE_SCRIPT else "erro"
		_trava.lock()
		_lista.append("%s: %s (%s:%d)" % [tipo, rationale if rationale != "" else code, file, line])
		_trava.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	## Devolve os erros guardados desde a ultima vez e limpa a lista.
	func pegar() -> Array:
		_trava.lock()
		var l := _lista.duplicate()
		_lista.clear()
		_trava.unlock()
		return l
var mapa
var cam
var jogo
var vp: Viewport


const LIMITE_SEGUNDOS := 240.0  ## vigia: se os testes travarem, falha em vez de ficar parado
const PAUSA_QUADRO_MS := 2       ## pausa em cada quadro (ver _initialize)

var _inicio_ms := 0              ## Time.get_ticks_msec() no comeco (o vigia conta o tempo real)
var _vigia_disparou := false


func _initialize() -> void:
	_erros = ContadorErros.new()
	OS.add_logger(_erros)
	_inicio_ms = Time.get_ticks_msec()
	# Com --fixed-fps 60 o Godot nao dorme entre os quadros (a suite fica bem mais rapida). Mas o
	# mundo grande e gerado em paralelo (em outra thread) e, sem esta pausa, os quadros passam
	# depressa demais para ele: 5 a 9 testes falham. Sem o --fixed-fps a pausa quase nao pesa.
	process_frame.connect(func(): OS.delay_msec(PAUSA_QUADRO_MS))
	# o vigia conta pelo relogio real: com o --fixed-fps um create_timer contaria tempo de jogo
	process_frame.connect(_vigiar)
	_rodar()


## A cada quadro: passou de LIMITE_SEGUNDOS reais desde o comeco, falha e termina (como antes).
func _vigiar() -> void:
	if _vigia_disparou or (Time.get_ticks_msec() - _inicio_ms) / 1000.0 <= LIMITE_SEGUNDOS:
		return
	_vigia_disparou = true
	checar("os testes passaram de %d s (travou?)" % LIMITE_SEGUNDOS, false)
	_fim()


## Fim: conta os erros de script que sobraram e imprime o total.
func _fim() -> void:
	_contar_erros_de_script()
	print("\n=== TOTAL: %d OK, %d FALHOU (%d testes rodaram) ===" % [_ok, _falhas, _ok + _falhas])
	quit(1 if _falhas > 0 else 0)


## Cabecalho de uma secao. Antes, os erros de script da secao anterior viram FALHOU.
func _titulo(nome: String) -> void:
	_contar_erros_de_script()
	print("\n=== %s ===" % nome)


## Cada erro guardado pelo Logger vira um FALHOU (de script: o teste parou no meio).
func _contar_erros_de_script() -> void:
	if _erros == null:
		return
	for e in _erros.pegar():
		checar("erro durante a rodada (do jogo ou de um teste)", false, e)


func _rodar() -> void:
	# os testes nunca mexem no save de verdade: arquivo proprio e jogo novo
	var save: Node = root.get_node("Save")
	save.caminho = CAMINHO_SAVE_TESTE
	for arq in [CAMINHO_SAVE_TESTE, "user://save_teste.tmp", "user://save_teste.anterior.json"]:
		DirAccess.remove_absolute(arq)
	for arq in DirAccess.get_files_at("user://"):
		if arq.begins_with("save_teste.corrompido"):
			DirAccess.remove_absolute("user://" + arq)
	root.get_node("Jogo").mundo_grande = false  # M5h2: os testes da base e da rua antigas, sem o mundo
	# D1: o relogio do dia nao anda sozinho nos testes (a hora do dia mudaria entre gravar e abrir);
	# quem testa o relogio liga e desliga
	root.get_node("Jogo").relogio_do_dia_no_process = false
	root.get_node("Jogo").novo_jogo()
	mapa = load("res://base/base.tscn").instantiate()
	root.add_child(mapa)
	current_scene = mapa
	await process_frame
	await process_frame
	vp = root
	cam = mapa.get_node("Camera")
	jogo = root.get_node_or_null("Jogo")

	_titulo("SCRIPTS DE TESTE")
	_conferir_scripts()
	_titulo("REGRA DOS TESTES DE TEMPO")
	_script_de_teste("testes_regra_tempo").new().rodar(self)
	_titulo("RECURSOS")
	_testes_recursos()
	_titulo("FICHAS")
	_script_de_teste("testes_fichas").new().rodar(self, jogo)
	_titulo("ESTADO E TEMPO REAL")
	_script_de_teste("testes_estado").new().rodar(self, jogo, mapa)
	_titulo("SALVAMENTO")
	_script_de_teste("testes_save").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MAPA")
	_testes_mapa()
	_titulo("CAMERA")
	jogo.mudar_modo_camera("torre")  # testes da camera livre (a do heroi fica em HEROI)
	checar("modo torre: camera da torre e a atual", cam.is_current() and cam.livre)
	await _testes_camera()
	_titulo("EXTRAS (correcoes)")
	await _testes_extras()
	_titulo("HEROI, JOYSTICK E MODO DA CAMERA")
	await _script_de_teste("testes_heroi").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("HEROI NOVO (lote P1)")
	_script_de_teste("testes_heroi_novo").new().rodar(self, mapa)
	_titulo("PERSONAGEM E STATUS (lote P2)")
	_script_de_teste("testes_personagem").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("TELA DE STATUS (lote P3)")
	await _script_de_teste("testes_tela_status").new().rodar(self, jogo)
	_titulo("FONTE DO JOGO SEM LIGADURAS (Confirmar)")
	_script_de_teste("testes_fonte").new().rodar(self)
	_titulo("HUD, TORRE E DESEMPENHO")
	await _script_de_teste("testes_hud").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("MENU DE PAUSA (lote pausa/menu)")
	await _script_de_teste("testes_pausa").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("CONSTRUIR (loja, posicionar, obra)")
	await _script_de_teste("testes_construir").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("AREA DA BASE E PATIO DO QUARTEL")
	await _script_de_teste("testes_area").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("REORGANIZAR A BASE E CONSTRUCOES GUARDADAS (lote C1)")
	await _script_de_teste("testes_reorganizar").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("CONSTRUCOES C2 (arte nova, areas novas, pe na borda de baixo)")
	await _script_de_teste("testes_c2").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("CONSTRUCOES C3 (ver o que fica atras)")
	await _script_de_teste("testes_c3").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("ARVORES E PEDRAS NOVAS (lote 3)")
	await _script_de_teste("testes_natureza").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("COLISAO DO CASTELO (so a frente barra o passo)")
	await _script_de_teste("testes_colisao").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("MURALHA (lote C4)")
	await _script_de_teste("testes_muralha").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("VILA COM ORIGEM (lote M5a): a base com o centro em outro lugar")
	await _script_de_teste("testes_vila_origem").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("SAVE V11 ATRAS DA CHAVE DO MUNDO GRANDE (lote M5c)")
	await _script_de_teste("testes_save_v11").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("QUARTEL E TREINO (lote T1)")
	_base_antiga()
	await _script_de_teste("testes_quartel").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("TROPAS NO PATIO (lote T2)")
	_base_antiga()
	await _script_de_teste("testes_tropas_patio").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("CAMINHO DAS TROPAS (lote T3)")
	_base_antiga()
	await _script_de_teste("testes_caminho").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("GRADE QUADRADA NA BASE (lote 3 da etapa 2)")
	_base_antiga()
	await _script_de_teste("testes_grade_quadrada").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("GERADOR DO MUNDO POR SEMENTE (lote M1)")
	_script_de_teste("testes_gerador_mundo").new().rodar(self)
	_titulo("MUNDO GRANDE: GERADOR E FUNDACAO (lote M5b)")
	_script_de_teste("testes_mundo_grande").new().rodar(self)
	_titulo("VISAO DE CIMA: CENA DE TESTE EM GRADE QUADRADA (lote T1)")
	_script_de_teste("testes_visao_cima").new().rodar(self)
	_titulo("VISAO DE CIMA: HEROI NOVO NA CENA DE TESTE (lote T2)")
	await _script_de_teste("testes_visao_cima").new().rodar_heroi(self)
	_titulo("VISAO DE CIMA: CENA DE CIMA NO APK MEDIDOR (T3 da visao de cima)")
	await _script_de_teste("testes_visao_cima").new().rodar_apk(self)
	_titulo("LUTA DAS TROPAS NA ARENA (lote T4)")
	_base_antiga()
	await _script_de_teste("testes_luta_tropas").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("CRIACAO: ABERTURA E TELA DE NOME (lote P4)")
	_base_antiga()
	await _script_de_teste("testes_criacao").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("TELA INICIAL")
	_base_antiga()
	await _script_de_teste("testes_tela_inicial").new().rodar(self, jogo, mapa, root.get_node("Save"))
	_titulo("PONTE E RUA (troca de cena de verdade; por ultimo)")
	_base_antiga()
	await _testes_ponte()
	_titulo("NOVO JOGO > APAGAR > VOLTAR (troca de cena de verdade)")
	_base_antiga()
	await _testes_criacao_de_verdade()
	_titulo("CRIACAO INTEIRA: STATUS > ABERTURA > NOME > BASE (troca de cena de verdade, lote P4)")
	_base_antiga()
	await _testes_p4_de_verdade()
	_titulo("CASA DE NASCER OCUPADA POR UMA CONSTRUCAO (troca de cena de verdade)")
	_base_antiga()
	await _testes_casa_ocupada()
	_titulo("MUNDO GRANDE: FUNDAR A VILA (lote M5e)")
	VilaPronta.ligar(jogo)  # lote F2: os testes de antes da fogueira fundam com o castelo e a torre
	await _script_de_teste("testes_fundar").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: A VILA NO MUNDO (lote M5f1: cruz, construcoes, toque, torre, zoom 1)")
	await _script_de_teste("testes_vila_mundo").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: CONSTRUIR NA VILA DO MUNDO (lote M5f2: regras da base, portao, janela, reabrir)")
	await _script_de_teste("testes_construir_mundo").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: TRILHA, SAQUE, DESMAIO E GOBLINS COM A VILA (lote M5g)")
	await _script_de_teste("testes_trilha_saque").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: A VILA ANTIGA VAI PARA O MUNDO (lote M5h1; troca de cena de verdade)")
	await _script_de_teste("testes_vila_antiga").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: A CHAVE LIGADA (lote M5h2: aviso da vila arrumada, copia de antes do mundo, tela de nome)")
	await _script_de_teste("testes_ligar").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("DIA E NOITE: RELOGIO DO DIA E SAVE V12 (lote D1)")
	await _script_de_teste("testes_relogio_dia").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("DIA E NOITE: O ESCURO DA NOITE E A LUZ DO HEROI (lote D2)")
	await _script_de_teste("testes_escuro").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("DIA E NOITE: A LUZ DA VILA (lote D3)")
	await _script_de_teste("testes_luz_vila").new().rodar(self, jogo, root.get_node("Save"))
	VilaPronta.desligar(jogo)
	_titulo("O NOVO COMECO: O HEROI BATE EM ARVORE E PEDRA (lote F1)")
	await _script_de_teste("testes_bater").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("A VILA COMECA PELA FOGUEIRA: DADOS E SAVE (lote F2)")
	_script_de_teste("testes_fogueira").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("A VILA COMECA PELA FOGUEIRA: NO MAPA (lote F2)")
	await _script_de_teste("testes_fogueira_mapa").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("A TOCHA (lote F3)")
	await _script_de_teste("testes_tocha").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("DIA E NOITE: OS GOBLINS DA NOITE (lote D5)")
	await _script_de_teste("testes_bando_noite").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("SENHOR DA FLORESTA: A MOCHILA E O SAVE (lote L1)")
	_script_de_teste("testes_mochila").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("SENHOR DA FLORESTA: O ACAMPAMENTO E O BILHETE (lote L1)")
	await _script_de_teste("testes_senhor").new().rodar(self, jogo, root.get_node("Save"))
	_titulo("MUNDO GRANDE: CENA DO MUNDO SEM VILA (lote M5d; troca de cena de verdade, por ultimo)")
	await _script_de_teste("testes_mundo_cena").new().rodar(self, jogo, root.get_node("Save"))

	_fim()


## Todo testes/testes_*.gd precisa compilar: um erro de digitacao num deles nao pode
## fazer os testes dele sumirem em silencio (e o total sair "0 FALHOU").
func _conferir_scripts() -> void:
	# o proprio contador: um erro de script de proposito tem que ser pego (e nao conta)
	_erros.pegar()
	var quebrado := GDScript.new()
	quebrado.source_code = "extends RefCounted\nfunc f():\n\tvar a = null\n\treturn a.x\n"
	quebrado.reload()
	quebrado.new().f()
	var pegos: Array = _erros.pegar()
	checar("o executor pega erro de script dentro de um teste (vira FALHOU)", pegos.size() == 1, str(pegos))
	# erros do proprio jogo (nao de script): no que nao existe num autoload e push_error
	root.get_node("Jogo").get_node("NaoExiste")
	push_error("erro de proposito (autoteste do executor)")
	pegos = _erros.pegar()
	checar("o executor pega erro do jogo (no nao encontrado e push_error) e nao so de script",
		pegos.size() == 2, str(pegos))
	push_warning("aviso de proposito (autoteste do executor)")
	pegos = _erros.pegar()
	checar("aviso (push_warning) nao conta como erro", pegos.is_empty(), str(pegos))
	for arq in DirAccess.get_files_at("res://testes"):
		if arq.begins_with("testes_") and arq.ends_with(".gd"):
			var s: GDScript = load("res://testes/" + arq)
			checar("compila: " + arq, s != null and s.can_instantiate())


## Lote M5h2: a chave do mundo grande nasce ligada. Os testes da base e da rua antigas
## desligam ela por conta propria antes de rodar (os do mundo ligam e desligam a deles).
func _base_antiga() -> void:
	jogo.mundo_grande = false


## Script de teste carregado na hora (e nao preload): se nao compilar, so ele falha.
func _script_de_teste(nome: String) -> GDScript:
	return load("res://testes/%s.gd" % nome)


func checar(nome: String, cond: bool, motivo := "") -> void:
	if cond:
		_ok += 1
		print("  OK      ", nome)
	else:
		_falhas += 1
		print("  FALHOU  ", nome, "  -> ", motivo)


# ======================================================================= RECURSOS

func _testes_recursos() -> void:
	if jogo == null:
		checar("autoload Jogo existe", false, "nao achei /root/Jogo")
		return
	var original: Dictionary = jogo.recursos.duplicate()
	var sinais := [0]
	var contar := func(): sinais[0] += 1
	jogo.recursos_mudaram.connect(contar)

	jogo.recursos = {"ouro": 100, "madeira": 50, "pedra": 0, "comida": 10}
	checar("tem() com saldo suficiente", jogo.tem({"ouro": 100, "madeira": 50}))
	checar("tem() com saldo insuficiente", not jogo.tem({"ouro": 101}))
	checar("tem() com recurso que nao existe", not jogo.tem({"diamante": 1}))

	sinais[0] = 0
	var deu: bool = jogo.gastar({"ouro": 30, "madeira": 10})
	checar("gastar() com saldo desconta", deu and jogo.recursos.ouro == 70 and jogo.recursos.madeira == 40,
		"deu=%s recursos=%s" % [deu, jogo.recursos])
	checar("gastar() emite recursos_mudaram", sinais[0] == 1, "emitiu %d vezes" % sinais[0])

	var antes: Dictionary = jogo.recursos.duplicate()
	deu = jogo.gastar({"ouro": 10, "madeira": 999})
	checar("gastar() sem saldo devolve false e nao muda nada", not deu and jogo.recursos == antes,
		"deu=%s recursos=%s" % [deu, jogo.recursos])

	sinais[0] = 0
	jogo.adicionar("ouro", 5)
	checar("adicionar() soma", jogo.recursos.ouro == 75, "ouro=%s" % jogo.recursos.ouro)
	checar("adicionar() emite recursos_mudaram", sinais[0] == 1, "emitiu %d vezes" % sinais[0])

	jogo.adicionar("comida", -50)
	jogo.adicionar("pedra", -1)
	checar("adicionar() negativo nunca deixa abaixo de 0",
		jogo.recursos.comida == 0 and jogo.recursos.pedra == 0,
		"comida=%s pedra=%s" % [jogo.recursos.comida, jogo.recursos.pedra])

	jogo.recursos_mudaram.disconnect(contar)
	jogo.recursos = original
	jogo.recursos_mudaram.emit()


# ======================================================================= MAPA

func _testes_mapa() -> void:
	var a: int = mapa.PRIMEIRA_CASA
	var b: int = mapa.ULTIMA_CASA
	checar("base 24x24 na casa 20, com borda de 3 casas (17..46)", mapa.TAMANHO_BASE == 24
		and mapa.INICIO_BASE == 20 and a == 17 and b == 46, "%d..%d" % [a, b])
	var chao: TileMapLayer = mapa.get_node("Chao")
	checar("TileMap pinta so a base e a borda (30x30)", chao.get_used_rect() == Rect2i(a, a, b - a + 1, b - a + 1),
		str(chao.get_used_rect()))

	# ida e volta casa -> centro -> casa
	var erradas := []
	for y in range(a, b + 1):
		for x in range(a, b + 1):
			var c := Vector2i(x, y)
			if mapa.casa_da_posicao(mapa.centro_da_casa(c)) != c:
				erradas.append(c)
	checar("casa_da_posicao(centro_da_casa(c)) == c em todas as casas", erradas.is_empty(),
		"%d erradas, ex.: %s" % [erradas.size(), erradas.slice(0, 5)])

	# pontos dentro do losango (ate 6 px na horizontal e 3 px na vertical)
	erradas = []
	for y in range(a, b + 1):
		for x in range(a, b + 1):
			var c := Vector2i(x, y)
			var centro: Vector2 = mapa.centro_da_casa(c)
			for dx in range(-6, 7):
				for dy in range(-3, 4):
					if mapa.casa_da_posicao(centro + Vector2(dx, dy)) != c:
						erradas.append([c, Vector2(dx, dy)])
	checar("pontos a ate 6x3 px do centro caem na mesma casa", erradas.is_empty(),
		"%d pontos errados, ex.: %s" % [erradas.size(), erradas.slice(0, 3)])

	# bordas
	var casos := {
		Vector2i(16, 30): false, Vector2i(17, 30): true, Vector2i(46, 30): true, Vector2i(47, 30): false,
		Vector2i(30, 16): false, Vector2i(30, 17): true, Vector2i(30, 46): true, Vector2i(30, 47): false,
		Vector2i(17, 17): true, Vector2i(46, 46): true, Vector2i(0, 0): false, Vector2i(63, 63): false,
	}
	var errados := []
	for c in casos:
		if mapa.dentro_do_mapa(c) != casos[c]:
			errados.append(c)
	checar("dentro_do_mapa nas bordas (16, 17, 46, 47)", errados.is_empty(), "errado em %s" % [errados])

	casos = {
		Vector2i(19, 30): false, Vector2i(20, 30): true, Vector2i(43, 30): true, Vector2i(44, 30): false,
		Vector2i(30, 19): false, Vector2i(30, 20): true, Vector2i(30, 43): true, Vector2i(30, 44): false,
		Vector2i(20, 20): true, Vector2i(43, 43): true, Vector2i(19, 19): false, Vector2i(0, 0): false,
	}
	errados = []
	for c in casos:
		if mapa.dentro_da_base(c) != casos[c]:
			errados.append(c)
	checar("dentro_da_base nas bordas (19, 20, 43, 44)", errados.is_empty(), "errado em %s" % [errados])

	# divisa, fosso e caminhos
	var divisa := []
	var fosso := []
	var problemas := []
	var fosso_errado := []
	for y in range(a, b + 1):
		for x in range(a, b + 1):
			var c := Vector2i(x, y)
			var fonte := chao.get_cell_source_id(c)
			if mapa.na_divisa(c):
				divisa.append(c)
				if fonte != TERRA or mapa.ocupacao.has(c):
					problemas.append(c)
			elif mapa.no_fosso(c):
				fosso.append(c)
				if fonte != AGUA or mapa.esta_livre(c) or mapa.ocupacao.has(c):
					fosso_errado.append(c)
			elif mapa.no_caminho(c) and fonte != PISO and (fonte != TERRA or mapa.ocupacao.has(c)):
				problemas.append(c)
	checar("divisa e um anel de 100 casas fora da base", divisa.size() == 100
		and divisa.all(func(c): return not mapa.dentro_da_base(c)), "%d casas" % divisa.size())
	checar("fosso e um anel de 224 casas de agua, nada livre", fosso.size() == 224 and fosso_errado.is_empty(),
		"%d casas, erradas %s" % [fosso.size(), fosso_errado.slice(0, 5)])
	checar("divisa e caminhos sao terra (ou piso) e sem obstaculo", problemas.is_empty(),
		"%d problemas, ex.: %s" % [problemas.size(), problemas.slice(0, 5)])
	var fim_caminho := Vector2i(mapa.INICIO_BASE + mapa.TAMANHO_BASE - 1, mapa.LINHA_PONTE)
	checar("o caminho chega na divisa bem na frente da ponte", mapa.no_caminho(fim_caminho)
		and mapa.na_divisa(mapa.CASA_CHEGADA_PONTE) and mapa.CASA_CHEGADA_PONTE == fim_caminho + Vector2i(1, 0))

	# ponte
	checar("ponte 2x2 atravessando o fosso, alinhada com o caminho; a ponta leva para a rua",
		mapa.CASAS_PONTE.size() == 4 and mapa.CASAS_PONTE.all(func(c): return mapa.no_fosso(c) and mapa.pode_andar(c))
		and mapa.casas_saida == [Vector2i(b, mapa.LINHA_PONTE), Vector2i(b, mapa.LINHA_PONTE + 1)]
		and mapa.no_caminho(Vector2i(b - 3, mapa.LINHA_PONTE + 1)) and mapa.destino_saida == "rua")
	checar("ponte desenhada a direita da torre na tela, na altura dela (grade quadrada)",
		mapa.centro_da_casa(mapa.CASA_SAIDA_PONTE).x > mapa.centro_da_casa(mapa.CASA_TORRE_COMANDO).x
		and absf(mapa.centro_da_casa(mapa.CASA_SAIDA_PONTE).y - mapa.centro_da_casa(mapa.CASA_TORRE_COMANDO).y) <= 64.0
		and mapa.get_node("Ponte")._centros.size() == 4)
	# a unica saida da base e a ponte: inundacao a partir da torre, andando so por onde o heroi pisa
	var visto := {mapa.casa_inicial_heroi(): true}
	var fila := [mapa.casa_inicial_heroi()]
	var sai_por := []
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		if not mapa.dentro_da_base(c) and not mapa.na_divisa(c):
			sai_por.append(c)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = c + d
			if not visto.has(v) and mapa.pode_andar(v):
				visto[v] = true
				fila.append(v)
	sai_por.sort()
	var ponte_ordenada: Array = mapa.CASAS_PONTE.duplicate()
	ponte_ordenada.sort()
	checar("andando, a unica saida da base e a ponte", sai_por == ponte_ordenada, str(sai_por))

	# esta_livre: agua
	var agua_livre := []
	var qtd_agua := 0
	for c in chao.get_used_cells():
		if chao.get_cell_source_id(c) == AGUA:
			qtd_agua += 1
			if mapa.esta_livre(c):
				agua_livre.append(c)
	checar("esta_livre falso na agua (%d casas)" % qtd_agua, qtd_agua > 224 and agua_livre.is_empty(),
		"livres: %s" % [agua_livre])

	# esta_livre: castelo
	var castelo: Node = mapa.get_node("Objetos/Castelo")
	var casas_castelo := []
	for c in mapa.ocupacao:
		if mapa.ocupacao[c] == castelo:
			casas_castelo.append(c)
	var castelo_livre := casas_castelo.filter(func(c): return mapa.esta_livre(c))
	checar("esta_livre falso nas 16 casas do castelo (4x4)", casas_castelo.size() == 16 and castelo_livre.is_empty(),
		"casas do castelo=%s livres=%s" % [casas_castelo, castelo_livre])
	casas_castelo.sort()
	checar("castelo 4x4 no centro da base (30..33 x 30..33)",
		casas_castelo == mapa.casas_da_area(Vector2i(30, 30), Vector2i(4, 4)), str(casas_castelo))

	# torre de comando 2 casas afastada da face de baixo a direita do castelo (issue #9)
	var torre: Node = mapa.get_node_or_null("Objetos/TorreComando")
	var casa_torre: Vector2i = mapa.CASA_TORRE_COMANDO
	checar("torre de comando na casa (35, 32), ocupada e nao livre", torre != null and casa_torre == Vector2i(35, 32)
		and mapa.ocupacao.get(casa_torre) == torre and not mapa.esta_livre(casa_torre),
		"torre=%s casa=%s" % [torre, casa_torre])
	checar("torre de comando separada do castelo 4x4 por 1 casa livre, no piso",
		mapa.esta_livre(casa_torre - Vector2i(1, 0))
		and mapa.get_node("Chao").get_cell_source_id(casa_torre) == PISO
		and mapa.get_node("Chao").get_cell_source_id(casa_torre - Vector2i(1, 0)) == PISO
		and casas_castelo.has(casa_torre - Vector2i(2, 0)))
	checar("torre de comando desenhada no meio da borda de baixo da casa com o pe certo", torre != null
		and torre.position.is_equal_approx(mapa.centro_da_casa(casa_torre) + Vector2(0, 16)) and torre.offset == -Vector2(32, 128)
		and not torre.centered, "pos=%s offset=%s" % [torre.position if torre else null, torre.offset if torre else null])

	# arvores e pedras
	var arvores := []
	var pedras := []
	for n in mapa.get_node("Objetos").get_children():
		match n.get_meta("nome", ""):
			"Árvore": arvores.append(n)
			"Pedra": pedras.append(n)
	var na_base := func(lista: Array): return lista.filter(func(o): return mapa.dentro_da_base(o.get_meta("casa"))).size()
	checar("exatamente 15 arvores e 6 pedras na base", na_base.call(arvores) == 15 and na_base.call(pedras) == 6,
		"%d arvores, %d pedras" % [na_base.call(arvores), na_base.call(pedras)])
	checar("nenhuma arvore ou pedra fora da base", arvores.size() == 15 and pedras.size() == 6,
		"%d arvores, %d pedras" % [arvores.size(), pedras.size()])

	var casas_obj := {}
	var repetidos := []
	var fora_da_grama := []
	var ocupacao_errada := []
	var livres := []
	for o in arvores + pedras:
		var c: Vector2i = mapa.casa_da_posicao(o.global_position)
		if casas_obj.has(c):
			repetidos.append(c)
		casas_obj[c] = o
		if chao.get_cell_source_id(c) != GRAMA:
			fora_da_grama.append([o.name, c, chao.get_cell_source_id(c)])
		if mapa.ocupacao.get(c) != o:
			ocupacao_errada.append(o.name)
		if mapa.esta_livre(c):
			livres.append(o.name)
	checar("esta_livre falso em casas com arvore ou pedra", livres.is_empty(), "livres: %s" % [livres])
	checar("nenhuma arvore/pedra em terra, agua, piso ou rocha", fora_da_grama.is_empty(), str(fora_da_grama))
	checar("nenhum objeto repetido na mesma casa", repetidos.is_empty(), "repetidas: %s" % [repetidos])
	checar("grade de ocupacao aponta para o objeto certo", ocupacao_errada.is_empty(), str(ocupacao_errada))

	# ninguem encostado (8 vizinhas)
	var encostados := []
	var lista := casas_obj.keys()
	for i in lista.size():
		for j in range(i + 1, lista.size()):
			var o1: Vector2i = lista[i]
			var o2: Vector2i = lista[j]
			if maxi(absi(o1.x - o2.x), absi(o1.y - o2.y)) <= 1:
				encostados.append([o1, o2])
	checar("nenhuma arvore/pedra encostada em outra (8 vizinhas)", encostados.is_empty(),
		"%d pares, ex.: %s" % [encostados.size(), encostados.slice(0, 4)])


# ======================================================================= CAMERA

func _tela() -> Vector2:
	return vp.get_visible_rect().size


func _botao(pos: Vector2, apertado: bool, botao := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = botao
	e.pressed = apertado
	e.position = pos
	e.global_position = pos
	if botao == MOUSE_BUTTON_LEFT and apertado:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(e, true)


func _mover_mouse(de: Vector2, ate: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = ate
	e.global_position = ate
	e.relative = ate - de
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(e, true)


func _clique(pos: Vector2, andar: float) -> void:
	_botao(pos, true)
	var fim := pos + Vector2(andar, 0)
	if andar > 0:
		_mover_mouse(pos, fim)
	_botao(fim, false)
	await process_frame


func _rodinha(aproximar: bool, pos: Vector2) -> void:
	var b := MOUSE_BUTTON_WHEEL_UP if aproximar else MOUSE_BUTTON_WHEEL_DOWN
	_botao(pos, true, b)
	_botao(pos, false, b)


func _dedo(indice: int, pos: Vector2, apertado: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = indice
	e.position = pos
	e.pressed = apertado
	vp.push_input(e, true)


func _arrastar_dedo(indice: int, de: Vector2, ate: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = indice
	e.position = ate
	e.relative = ate - de
	e.screen_relative = ate - de
	vp.push_input(e, true)


## Rodinha como o touchpad do Windows manda: passo quebrado (fator) e, na pinca, com Ctrl.
func _rodinha_touchpad(botao: MouseButton, fator: float, ctrl: bool, pos: Vector2) -> void:
	for apertado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = botao
		e.pressed = apertado
		e.factor = fator
		e.ctrl_pressed = ctrl
		e.position = pos
		e.global_position = pos
		vp.push_input(e, true)


func _pan(delta: Vector2, pos: Vector2) -> void:
	var e := InputEventPanGesture.new()
	e.delta = delta
	e.position = pos
	vp.push_input(e, true)


## Lote C (5): zoom e arrasto pelo touchpad do PC.
func _testes_touchpad(centro: Vector2, meio_mapa: Vector2) -> void:
	# pinca do touchpad (rodinha com Ctrl, passos pequenos): zoom suave, inteiro no fim
	cam.zoom = Vector2(1, 1)
	cam.position = meio_mapa
	cam._prender()
	var zs := []
	for i in 3:
		_rodinha_touchpad(MOUSE_BUTTON_WHEEL_UP, 0.5, true, centro)
		zs.append(cam.zoom.x)
	checar("touchpad: pinca para abrir aproxima aos poucos (zoom quebrado no meio do gesto)",
		zs[0] > 1.0 and zs[1] > zs[0] and zs[2] > zs[1] and zs[2] < 2.0, str(zs))
	await _esperar(0.5)
	checar("touchpad: depois da pinca o zoom fica inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)
	cam.zoom = Vector2(2, 2)
	for i in 12:
		_rodinha_touchpad(MOUSE_BUTTON_WHEEL_DOWN, 0.5, true, centro)
	await _esperar(0.5)
	checar("touchpad: pinca para fechar afasta ate o zoom 1", is_equal_approx(cam.zoom.x, 1.0), "zoom=%s" % cam.zoom.x)

	# a pinca mantem parado o ponto embaixo do ponteiro
	cam.zoom = Vector2(1, 1)
	cam.position = meio_mapa
	cam._prender()
	var ponteiro := centro + Vector2(80, 40)
	var w0: Vector2 = cam.tela_para_mundo(ponteiro)
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_UP, 1.0, true, ponteiro)
	cam.force_update_scroll()
	var w1: Vector2 = cam.tela_para_mundo(ponteiro)
	checar("touchpad: a pinca aproxima em volta do ponteiro", w0.distance_to(w1) < 0.6, "%s -> %s" % [w0, w1])
	await _esperar(0.5)

	# dois dedos no touchpad (rodinha sem Ctrl, passo quebrado): arrasta o mapa, sem zoom
	cam.zoom = Vector2(2, 2)
	cam.position = meio_mapa
	cam._prender()
	var p0: Vector2 = cam.position
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_DOWN, 0.5, false, centro)
	var p1: Vector2 = cam.position
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_RIGHT, 0.5, false, centro)
	var p2: Vector2 = cam.position
	checar("touchpad: dois dedos para baixo e para o lado arrastam o mapa e nao mudam o zoom",
		p1.y > p0.y and is_equal_approx(p1.x, p0.x) and p2.x > p1.x and cam.zoom == Vector2(2, 2),
		"%s -> %s -> %s zoom %s" % [p0, p1, p2, cam.zoom])
	_pan(Vector2(-1, 0), centro)
	checar("touchpad: PanGesture (macOS/Linux) tambem arrasta", cam.position.x < p2.x, "%s -> %s" % [p2, cam.position])
	await _esperar(0.3)

	# a rodinha de um mouse comum (passo inteiro, sem Ctrl) continua indo de zoom inteiro em zoom inteiro
	cam.zoom = Vector2(1, 1)
	cam.position = meio_mapa
	cam._prender()
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_UP, 1.0, false, centro)
	await _esperar(0.4)
	checar("mouse comum: um clique da rodinha vai para o zoom 2 (como antes)", is_equal_approx(cam.zoom.x, 2.0),
		"zoom=%s" % cam.zoom.x)

	# camera presa (modo chao) ou com a construcao levantada: touchpad nao mexe
	cam.zoom = Vector2(1, 1)
	cam.position = meio_mapa
	cam._prender()
	var antes: Vector2 = cam.position
	cam.definir_livre(false)
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_UP, 0.5, true, centro)
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_DOWN, 0.5, false, centro)
	_pan(Vector2(1, 1), centro)
	cam.definir_livre(true)
	cam.tomar_gestos(true)
	_rodinha_touchpad(MOUSE_BUTTON_WHEEL_UP, 0.5, true, centro)
	_pan(Vector2(1, 1), centro)
	cam.tomar_gestos(false)
	checar("touchpad: camera presa ou gesto tomado (mover construcao) nao mexe no mapa nem no zoom",
		cam.position == antes and cam.zoom == Vector2(1, 1), "%s -> %s zoom %s" % [antes, cam.position, cam.zoom])
	await _esperar(0.3)


func _magnify(fator: float, pos: Vector2) -> void:
	var e := InputEventMagnifyGesture.new()
	e.factor = fator
	e.position = pos
	vp.push_input(e, true)


func _esperar(s: float) -> void:
	await create_timer(s).timeout


func _zoom_inteiro() -> bool:
	var z: float = cam.zoom.x
	return is_equal_approx(z, roundf(z)) and roundf(z) >= cam.ZOOM_MIN and roundf(z) <= cam.ZOOM_MAX


func _testes_camera() -> void:
	var tela := _tela()
	var centro := tela / 2.0
	var meio_mapa: Vector2 = mapa.centro_da_casa(Vector2i(mapa.CENTRO_BASE, mapa.CENTRO_BASE))

	# limites
	var fora := []
	for z in [1.0, 1.5, 2.0]:
		for p in [Vector2(99999, 99999), Vector2(-99999, -99999)]:
			cam.zoom = Vector2(z, z)
			cam.position = p
			cam._prender()
			var meia: Vector2 = tela / 2.0 / z
			var vis := Rect2(cam.position - meia, meia * 2.0)
			var lim := Rect2(cam.limit_left, cam.limit_top,
				cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)
			if not lim.grow(0.5).encloses(vis):
				fora.append("zoom %s pos %s -> visivel %s limites %s" % [z, p, vis, lim])
	checar("camera em (+-99999) fica com a area visivel dentro dos limites", fora.is_empty(), str(fora.slice(0, 2)))

	# rodinha: limites de zoom
	cam.zoom = Vector2(1.5, 1.5)
	cam.position = meio_mapa
	var maior := 0.0
	for i in 50:
		_rodinha(true, centro)
		maior = maxf(maior, cam.zoom.x)
	checar("50 cliques de rodinha para dentro: zoom nao passa de %s" % cam.ZOOM_MAX, maior <= cam.ZOOM_MAX + 0.0001, "chegou a %s" % maior)
	await _esperar(0.5)
	checar("depois da rodinha (aproximar) o zoom fica inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)
	var menor := 99.0
	for i in 50:
		_rodinha(false, centro)
		menor = minf(menor, cam.zoom.x)
	checar("50 cliques de rodinha para fora: zoom nao fica abaixo de %s" % cam.ZOOM_MIN, menor >= cam.ZOOM_MIN - 0.0001, "chegou a %s" % menor)
	await _esperar(0.5)
	checar("depois da rodinha (afastar) o zoom fica inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)

	# poucos cliques de rodinha (valor quebrado no meio) -> inteiro no fim
	cam.zoom = Vector2(1.5, 1.5)
	_rodinha(true, centro + Vector2(100, 40))
	_rodinha(true, centro + Vector2(100, 40))
	await _esperar(0.5)
	checar("2 cliques de rodinha terminam num zoom inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)

	# pinca (magnify do sistema) -> inteiro no fim
	cam.zoom = Vector2(1.5, 1.5)
	for i in 3:
		_magnify(0.93, centro)
	await _esperar(0.5)
	checar("pinca (MagnifyGesture) termina num zoom inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)

	# pinca manual (2 dedos) -> inteiro ao soltar
	cam.zoom = Vector2(1.5, 1.5)
	var a := centro - Vector2(60, 0)
	var b := centro + Vector2(60, 0)
	_dedo(0, a, true)
	_dedo(1, b, true)
	_arrastar_dedo(1, b, b + Vector2(40, 0))
	_dedo(1, b + Vector2(40, 0), false)
	_dedo(0, a, false)
	await _esperar(0.5)
	checar("pinca manual (2 dedos) termina num zoom inteiro", _zoom_inteiro(), "zoom=%s" % cam.zoom.x)

	# pinca: nao aplicar manual e magnify na mesma sequencia
	cam.zoom = Vector2(1.5, 1.5)
	cam.position = meio_mapa
	_dedo(0, a, true)
	_dedo(1, b, true)
	_magnify(1.1, centro)
	await _esperar(0.4)  # o sistema parou de mandar magnify, mas os dedos continuam na tela
	var z1: float = cam.zoom.x
	_arrastar_dedo(1, b, b + Vector2(60, 0))  # a pinca manual daria x1.5
	var z2: float = cam.zoom.x
	_dedo(1, b + Vector2(60, 0), false)
	_dedo(0, a, false)
	checar("pinca: manual e MagnifyGesture nunca na mesma sequencia", is_equal_approx(z1, z2),
		"zoom antes do arrasto %s, depois %s" % [z1, z2])
	await _esperar(0.5)

	# arrastando o mapa com um dedo, um segundo dedo encosta parado e sai: o mapa nao pula
	cam.zoom = Vector2(2, 2)
	cam.position = meio_mapa
	cam._prender()
	await process_frame
	_dedo(0, centro, true)
	var p0: Vector2 = cam.position
	_arrastar_dedo(0, centro, centro + Vector2(-2, 0))
	var passo: Vector2 = cam.position - p0
	_dedo(1, centro + Vector2(150, 80), true)
	_dedo(1, centro + Vector2(150, 80), false)
	var p1: Vector2 = cam.position
	_arrastar_dedo(0, centro + Vector2(-2, 0), centro + Vector2(-4, 0))
	checar("arrastando o mapa, um segundo dedo que encosta e sai nao faz o mapa pular (nem muda o zoom)",
		passo.x > 0.0 and p1.is_equal_approx(p0 + passo) and (cam.position - p1).is_equal_approx(passo)
		and cam.zoom == Vector2(2, 2), "passo %s, depois %s, zoom %s" % [passo, cam.position - p1, cam.zoom])
	_dedo(0, centro + Vector2(-4, 0), false)
	await _esperar(0.3)

	await _testes_touchpad(centro, meio_mapa)

	# tela -> mundo e mundo -> tela
	var erros := []
	for z in [1.0, 2.0]:
		for p in [meio_mapa, meio_mapa + Vector2(90, 40), meio_mapa - Vector2(120, 30)]:
			cam.zoom = Vector2(z, z)
			cam.position = p
			cam._prender()
			cam.force_update_scroll()
			var centro_cam: Vector2 = cam.get_screen_center_position()
			for s in [Vector2(10, 10), centro, Vector2(tela.x - 20, tela.y - 30), Vector2(333, 222)]:
				var w: Vector2 = cam.tela_para_mundo(s)
				var volta: Vector2 = vp.get_canvas_transform() * w
				var esperado: Vector2 = (w - centro_cam) * z + tela / 2.0
				if volta.distance_to(s) > 0.01 or esperado.distance_to(s) > 0.51:
					erros.append("z %s cam %s tela %s -> mundo %s -> %s" % [z, p, s, w, volta])
	checar("tela_para_mundo e o inverso de mundo->tela (3 zooms x 3 posicoes)", erros.is_empty(), str(erros.slice(0, 2)))

	# toque x arrasto com o mouse
	cam.zoom = Vector2(1.5, 1.5)
	cam.position = meio_mapa
	cam._prender()
	var toques := []
	var guardar := func(pw): toques.append(pw)
	cam.toque_no_mundo.connect(guardar)
	await _clique(centro, 5)
	checar("clique movendo 5 px emite toque_no_mundo", toques.size() == 1, "emitiu %d" % toques.size())
	toques.clear()
	await _clique(centro, 30)
	checar("clique movendo 30 px nao emite (arrasto)", toques.is_empty(), "emitiu %d" % toques.size())

	# 2 dedos
	toques.clear()
	_dedo(0, centro, true)
	_dedo(1, centro + Vector2(3, 0), true)
	_dedo(1, centro + Vector2(3, 0), false)
	_dedo(0, centro, false)
	await process_frame
	_dedo(0, centro, true)
	_dedo(1, centro + Vector2(50, 0), true)
	_dedo(0, centro, false)
	_dedo(1, centro + Vector2(50, 0), false)
	await process_frame
	checar("toque com 2 dedos nunca emite toque_no_mundo", toques.is_empty(), "emitiu %d" % toques.size())
	await _esperar(0.4)

	cam.toque_no_mundo.disconnect(guardar)
	await checar_hud_bloqueia("modo torre")


## Toque/clique nos controles visiveis do HUD (barra de cima, botoes, Subir/Descer) e
## no vao entre os botoes nunca chega no mapa. Subir/Descer so com o dedo, e o modo
## volta ao que era depois (o botao funciona; isso e testado em testes_hud.gd).
func checar_hud_bloqueia(rotulo: String) -> void:
	var toques := []
	var guardar := func(pw): toques.append(pw)
	cam.toque_no_mundo.connect(guardar)
	var hud: Node = mapa.get_node("HUD")
	var visiveis: Array = hud.get_node("Raiz/Botoes").get_children().filter(func(b): return b.visible)
	var alvos := {"barra de cima": hud.get_node("Raiz/Topo")}
	for b in visiveis:
		alvos[b.name] = b
	var so_dedo := []
	for nome in ["Subir", "Descer"]:
		var b: Control = hud.get_node("Raiz/" + nome)
		if b.visible:
			alvos[nome] = b
			so_dedo.append(nome)
	for nome in alvos:
		var centro: Vector2 = (alvos[nome] as Control).get_global_rect().get_center()
		var antes := toques.size()
		if not nome in so_dedo:
			await _clique(centro, 0)
			checar("%s: clique em %s nao emite toque_no_mundo" % [rotulo, nome], toques.size() == antes,
				"emitiu (pos %s)" % centro)
			antes = toques.size()
		var modo: String = jogo.modo_camera
		_dedo(0, centro, true)
		_dedo(0, centro, false)
		await process_frame
		checar("%s: toque com o dedo em %s nao emite toque_no_mundo" % [rotulo, nome], toques.size() == antes, "emitiu")
		if jogo.modo_camera != modo:
			jogo.mudar_modo_camera(modo)
			await process_frame

	# espaco entre dois icones (separacao do container Botoes, que esta em hud_bloqueia)
	var botoes: Control = hud.get_node("Raiz/Botoes")
	for i in visiveis.size() - 1:
		var r1: Rect2 = (visiveis[i] as Control).get_global_rect()
		var r2: Rect2 = (visiveis[i + 1] as Control).get_global_rect()
		var meio := Vector2((r1.end.x + r2.position.x) / 2.0, r1.get_center().y)
		var par := "%s e %s" % [visiveis[i].name, visiveis[i + 1].name]
		var valido := r2.position.x - r1.end.x >= 1.0 and botoes.get_global_rect().has_point(meio) \
			and not r1.has_point(meio) and not r2.has_point(meio)
		checar("%s: ponto entre %s fica no vao (teste valido)" % [rotulo, par], valido,
			"vao de %s px em %s" % [r2.position.x - r1.end.x, meio])
		var antes := toques.size()
		await _clique(meio, 0)
		checar("%s: clique entre %s nao emite toque_no_mundo" % [rotulo, par], toques.size() == antes,
			"emitiu (pos %s)" % meio)
		antes = toques.size()
		_dedo(0, meio, true)
		_dedo(0, meio, false)
		await process_frame
		checar("%s: toque com o dedo entre %s nao emite toque_no_mundo" % [rotulo, par],
			toques.size() == antes, "emitiu (pos %s)" % meio)

	for b in visiveis + so_dedo.map(func(n): return hud.get_node("Raiz/" + n)):
		checar("%s: botao %s tem area de toque de pelo menos 48x48" % [rotulo, b.name],
			b.size.x >= 48.0 and b.size.y >= 48.0, "tamanho %s" % b.size)
		if b.name in ["Tropas", "Atacar"]:
			checar("%s: botao %s continua desativado" % [rotulo, b.name], b.disabled)



# ======================================================================= EXTRAS

func _testes_extras() -> void:
	checar("zoom inicial da torre e 1", is_equal_approx(cam.ZOOM_INICIAL, 1.0), "ZOOM_INICIAL=%s" % cam.ZOOM_INICIAL)
	checar("torre: ZOOM_MIN = 1 e ZOOM_MAX = 2", is_equal_approx(cam.ZOOM_MIN, 1.0) and is_equal_approx(cam.ZOOM_MAX, 2.0),
		"%s / %s" % [cam.ZOOM_MIN, cam.ZOOM_MAX])
	var orient = ProjectSettings.get_setting("display/window/handheld/orientation", 0)
	checar("orientacao = sensor_landscape", orient == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "valor=%s" % orient)

	# tocar na copa da arvore seleciona a casa da arvore
	var arvore: Sprite2D = null
	for n in mapa.get_node("Objetos").get_children():
		if n.get_meta("nome", "") == "Árvore":
			arvore = n
			break
	var casa_arvore: Vector2i = mapa.casa_da_posicao(arvore.global_position)
	# pixel opaco no alto da copa (linha mais alta com pixel opaco, coluna do meio)
	var img := arvore.texture.get_image()
	var copa := Vector2(-1, -1)
	for y in img.get_height():
		var x := img.get_width() / 2
		if img.get_pixel(x, y).a > 0.5:
			copa = Vector2(x, y + 4)
			break
	var local := copa + arvore.offset - (Vector2(img.get_size()) / 2.0 if arvore.centered else Vector2.ZERO)
	var mundo: Vector2 = arvore.to_global(local)
	cam.zoom = Vector2(2, 2)
	cam.position = arvore.global_position
	cam._prender()
	cam.force_update_scroll()
	await process_frame
	var tela_pos: Vector2 = vp.get_canvas_transform() * mundo
	await _clique(tela_pos, 0)
	var sel: Sprite2D = mapa.get_node("Selecao")
	checar("copa da arvore fica fora da casa dela (teste valido)", mapa.casa_da_posicao(mundo) != casa_arvore)
	checar("tocar na copa da arvore seleciona a casa da arvore",
		sel.visible and sel.global_position.is_equal_approx(mapa.centro_da_casa(casa_arvore)),
		"selecionou %s, arvore em %s" % [mapa.casa_da_posicao(sel.global_position), casa_arvore])
	var frente: Node = mapa.get_node_or_null("SelecaoFrente")
	checar("destaque por cima do objeto com 50% de transparencia",
		frente != null and frente.visible and is_equal_approx(frente.modulate.a, 0.5)
		and frente.global_position.is_equal_approx(sel.global_position),
		"no SelecaoFrente %s" % ("nao existe" if frente == null else "visivel=%s alfa=%s" % [frente.visible, frente.modulate.a]))

	# tocar no chao vazio esconde o destaque da frente
	var vazio := Vector2i(-1, -1)
	for y in range(mapa.INICIO_BASE + 3, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 3):
		for x in range(mapa.INICIO_BASE + 3, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 3):
			var c := Vector2i(x, y)
			var perto := false
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if mapa.ocupacao.has(c + Vector2i(dx, dy)):
						perto = true
			if not perto:
				vazio = c
				break
		if vazio.x >= 0:
			break
	cam.position = mapa.centro_da_casa(vazio)
	cam._prender()
	cam.force_update_scroll()
	await process_frame
	await _clique(vp.get_canvas_transform() * mapa.centro_da_casa(vazio), 0)
	checar("tocar no chao vazio seleciona a casa e sem destaque da frente",
		sel.global_position.is_equal_approx(mapa.centro_da_casa(vazio)) and (frente == null or not frente.visible),
		"selecionou %s, esperado %s" % [mapa.casa_da_posicao(sel.global_position), vazio])


# ======================================================================= PONTE E RUA

## Espera a troca de cena acabar (cena nova e Telas parado). false se passar de ~10 s.
func _esperar_troca(antes: Node) -> bool:
	var telas: Node = root.get_node("Telas")
	for i in 600:
		await process_frame
		if current_scene != antes and is_instance_valid(current_scene) and not telas.trocando:
			await process_frame
			return true
	return false


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)


func _testes_ponte() -> void:
	var telas: Node = root.get_node("Telas")
	var save: Node = root.get_node("Save")
	checar("Telas recusa cena que nao existe", not telas.ir_para("lua") and not telas.trocando)
	jogo.mudar_modo_camera("chao")
	jogo.saque_saida = 0
	var ouro_antes: int = jogo.recursos.ouro
	var base: Node = current_scene
	jogo.semente_rua = jogo.SEMENTE_ANTIGA_RUA  # a rua dos testes e sempre a mesma (2027)

	# base -> rua
	_pisar(base, base.CASA_SAIDA_PONTE)
	await process_frame
	checar("pisou no fim da ponte: tela de carregando aparece e nao aceita outro pedido",
		telas.trocando and telas._tela.visible and not telas.ir_para("base"))
	var ok: bool = await _esperar_troca(base)
	var rua: Node = current_scene
	checar("trocou para a rua", ok and rua.has_method("nome_cena") and rua.nome_cena() == "rua",
		str(current_scene))
	if not ok or rua.nome_cena() != "rua":
		return
	var dados = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	checar("gravou ao atravessar: o save ja esta na rua", dados is Dictionary and dados.get("cena_atual") == "rua",
		str(dados.get("cena_atual") if dados is Dictionary else dados))
	checar("Jogo.cena_atual = rua e a tela de carregando sumiu", jogo.cena_atual == "rua" and not telas._tela.visible)
	checar("na rua o heroi nasce depois da ponte, de costas para ela",
		rua.heroi.casa_de(rua.heroi.pos_mapa) == rua.CASA_CHEGADA_PONTE and rua.heroi.direcao == "direita"
		and not rua.CASA_CHEGADA_PONTE in rua.CASAS_PONTE, "%s %s" % [rua.heroi.pos_mapa, rua.heroi.direcao])
	checar("na rua: camera do heroi ativa, modo chao, sem Subir/Tropas/Atacar",
		rua.heroi.camera.is_current() and jogo.modo_camera == "chao" and not rua.hud.get_node("Raiz/Subir").visible
		and not rua.hud.get_node("Raiz/Botoes/Tropas").visible)
	checar("rua: fosso de agua na borda e ponte 2x2 por cima", not rua.pode_andar(Vector2i(0, rua.LINHA_PONTE + 2))
		and not rua.pode_andar(Vector2i(1, rua.LINHA_PONTE - 1)) and rua.pode_andar(Vector2i(1, rua.LINHA_PONTE + 1))
		and rua.pode_andar(rua.CASA_SAIDA_PONTE) and rua.pode_andar(rua.CASA_CHEGADA_PONTE))
	_titulo("GOBLINS: BANDO INICIAL")
	var tg = _script_de_teste("testes_goblins").new()
	tg.nascimento(self, jogo, rua)
	_titulo("RUA: BIOMA E HUD")
	await _script_de_teste("testes_rua").new().rodar(self, jogo, rua)
	_titulo("ARVORES DA RUA E GOBLIN ATRAS DA COPA (lote 4)")
	await _script_de_teste("testes_natureza").new().rua(self, jogo, rua)
	_titulo("GRADE QUADRADA NA RUA (lote 3 da etapa 2)")
	_script_de_teste("testes_grade_quadrada").new().rua(self, rua)
	_titulo("RUA EM PEDACOS DO GERADOR (lote M2)")
	await _script_de_teste("testes_rua_pedacos").new().rodar(self, jogo, rua)
	_titulo("PEDACOS QUE SEGUEM O HEROI (lote M4)")
	await _script_de_teste("testes_rua_andando").new().rodar(self, jogo, rua)
	_titulo("COMBATE DO HEROI")
	await _script_de_teste("testes_combate").new().rodar(self, jogo, rua)
	_titulo("ATAQUE SEM A BOLINHA: MIRA PELO TOQUE E PELO MOUSE (lote A1)")
	await _script_de_teste("testes_ataque").new().rodar(self, jogo, rua)
	_titulo("GOBLINS, MOEDAS E RENASCER")
	await tg.rodar(self, jogo, rua)
	_titulo("MEDIDOR DE LAG E PASSEIO AUTOMATICO (lote M0)")
	await _script_de_teste("testes_medidor").new().rodar(self, jogo, rua)

	# rua -> base com saque
	jogo.saque_saida = 7
	_pisar(rua, rua.CASA_SAIDA_PONTE)
	ok = await _esperar_troca(rua)
	base = current_scene
	checar("voltou para a base", ok and base.nome_cena() == "base", str(current_scene))
	if not ok or base.nome_cena() != "base":
		return
	checar("ao entrar na base o saque vira ouro e zera", jogo.recursos.ouro == ouro_antes + 7
		and jogo.saque_saida == 0, "ouro %d -> %d, saque %d" % [ouro_antes, jogo.recursos.ouro, jogo.saque_saida])
	checar("na base o heroi chega na divisa, de costas para a ponte",
		base.heroi.casa_de(base.heroi.pos_mapa) == base.CASA_CHEGADA_PONTE and base.heroi.direcao == "esquerda",
		"%s %s" % [base.heroi.pos_mapa, base.heroi.direcao])
	checar("a posicao da rua ficou guardada para a proxima vez", not jogo.posicao_heroi("rua").is_empty())

	# partida salva na rua abre na rua; o heroi estava numa casa que hoje e arvore (save
	# antigo, rua de antes do M2): nasce na casa livre mais perto
	telas._abertura_feita = false
	jogo.cena_atual = "rua"
	jogo.semente_rua = jogo.SEMENTE_ANTIGA_RUA
	var arvore := Vector2i(-1, -1)
	var dados_rua: RefCounted = load("res://mundo/gerador_mundo.gd").gerar(jogo.semente_rua, 3)
	for i in dados_rua.objeto.size():
		if dados_rua.objeto[i] == 1 and arvore.x < 0 and i % 48 > 10:
			arvore = Vector2i(i % 48, i / 48)
	# save antigo (v7, direcoes isometricas) gravado no disco e aberto pelo Save de verdade
	jogo.guardar_posicao_heroi("rua", arvore, "sudoeste")
	jogo.guardar_posicao_heroi("base", base.CASA_CHEGADA_PONTE, "noroeste")
	var v7: Dictionary = jogo.exportar_estado()
	v7["versao"] = 7
	var arq := FileAccess.open(save.caminho, FileAccess.WRITE)
	arq.store_string(JSON.stringify(v7))
	arq.close()
	checar("save v7 da rua carrega pelo Save (vira v8)", save.carregar() and jogo.cena_atual == "rua"
		and jogo.posicao_heroi("base").get("direcao") == "esquerda", str(jogo.heroi))
	ok = telas.abrir_cena_salva("base")
	checar("partida salva na rua: ao abrir a base, pede a rua", ok)
	if ok:
		ok = await _esperar_troca(base)
		checar("abriu na rua, onde o jogo foi salvo", ok and current_scene.nome_cena() == "rua")
		if ok:
			var h: Node2D = current_scene.heroi
			var casa: Vector2i = h.casa_de(h.pos_mapa)
			checar("o heroi salvo em cima de uma arvore (%s) nasce numa casa livre ao lado" % arvore,
				arvore.x > 0 and current_scene.ocupacao.get(arvore) != null and h.pode_ficar(h.pos_mapa)
				and casa != arvore and Vector2(casa).distance_to(Vector2(arvore)) < 2.0, "%s" % casa)
			checar("save antigo reabre na rua de verdade: sudoeste virou baixo, com a arte de cima parado_baixo",
				h.direcao == "baixo" and h.sprite.animation == "parado_baixo", "%s %s" % [h.direcao, h.sprite.animation])
	checar("abrir_cena_salva so vale uma vez (depois nao troca mais)", not telas.abrir_cena_salva("base"))

	if current_scene.nome_cena() == "rua":
		_titulo("DESMAIO NA RUA")
		await _script_de_teste("testes_goblins").new().desmaio(self, jogo, current_scene)
	if current_scene.has_method("nome_cena") and current_scene.nome_cena() == "base":
		_titulo("RUA MAIOR DO APK DE TESTE (lote M4)")
		await _script_de_teste("testes_rua_andando").new().rua_grande(self, jogo)
		if current_scene.has_method("nome_cena") and current_scene.nome_cena() == "base":
			_titulo("TROCA DE TELA SO COM O MUNDO PRONTO (lote M4)")
			await _script_de_teste("testes_rua_andando").new().troca_so_com_mundo(self, jogo)
		if current_scene.has_method("nome_cena") and current_scene.nome_cena() == "base":
			_titulo("BOTAO DA CENA DE CIMA NO APK MEDIDOR (T3 da visao de cima)")
			await _script_de_teste("testes_visao_cima").new().botao_cima(self)


# ================================================= NOVO JOGO > APAGAR > VOLTAR

## Novo jogo > Apagar > Voltar pelo caminho de verdade (tela inicial, Telas.comecar_criacao,
## tela de status e troca de cena): o save.json fica igual e nenhum save.anterior.json
## aparece. Duas vezes: pelo botao Voltar e pelo Voltar do Android. No fim volta para a base.
func _testes_criacao_de_verdade() -> void:
	var telas: Node = root.get_node("Telas")
	var save: Node = root.get_node("Save")
	var antes: Node = current_scene
	save.salvar()
	DirAccess.remove_absolute(save.caminho_anterior())
	var texto := FileAccess.get_file_as_string(save.caminho)
	var ouro: int = jogo.recursos.ouro
	checar("ha um save gravado antes do Novo jogo", texto != "")
	for jeito in ["botao Voltar", "Voltar do Android"]:
		var ok: bool = telas.ir_para("inicio", "salvo") and await _esperar_troca(antes)
		var inicio: Node = current_scene
		checar("%s: abriu a tela inicial" % jeito, ok and inicio.has_method("novo_jogo"), str(current_scene))
		if not ok or not inicio.has_method("novo_jogo"):
			return
		inicio.novo_jogo()
		var apagar: Button = inicio.painel_confirmar.find_child("Apagar", true, false)
		apagar.pressed.emit()
		ok = await _esperar_troca(inicio)
		var status: Node = current_scene
		checar("%s: Novo jogo > Apagar abre a tela de status pelo Telas, com o Novo jogo pendente" % jeito,
			ok and status.has_method("seguir") and telas.novo_pendente, str(current_scene))
		if not ok or not status.has_method("seguir"):
			return
		checar("%s: na tela de status o Voltar do Android nao fecha o jogo" % jeito, not quit_on_go_back)
		checar("%s: na tela de status o save antigo ainda esta intacto" % jeito,
			FileAccess.get_file_as_string(save.caminho) == texto and not FileAccess.file_exists(save.caminho_anterior()))
		if jeito == "botao Voltar":
			status.botao_voltar.pressed.emit()
		else:
			root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		ok = await _esperar_troca(status)
		checar("%s: volta para a tela inicial" % jeito, ok and current_scene.has_method("novo_jogo"), str(current_scene))
		checar("%s: save.json igual, sem save.anterior.json novo, partida igual e Novo jogo cancelado" % jeito,
			FileAccess.get_file_as_string(save.caminho) == texto and not FileAccess.file_exists(save.caminho_anterior())
			and jogo.recursos.ouro == ouro and not telas.novo_pendente)
		antes = current_scene
	var ok_base: bool = telas.ir_para("base", "salvo") and await _esperar_troca(antes)
	checar("de volta na base o Voltar do Android nao fecha o jogo (abre a pausa)",
		ok_base and current_scene.has_method("nome_cena") and current_scene.nome_cena() == "base" and not quit_on_go_back)


# ============================================ CRIACAO INTEIRA (lote P4, troca de cena de verdade)

## Gasta as 12 brasas da tela de status (sempre do mesmo jeito) e devolve os status.
func _preencher_status(status: Node) -> Dictionary:
	status.recomecar()
	for n in status.valores:
		while status.sobra() > 0 and status.valores[n] < 6:
			status.mais(n)
	return status.valores.duplicate()


## Abre a tela inicial e faz Novo jogo > Apagar > status > Seguir > abertura. Devolve a
## abertura (ou null se algo nao abriu).
func _ate_a_abertura(rotulo: String) -> Node:
	var telas: Node = root.get_node("Telas")
	var antes: Node = current_scene
	var ok: bool = telas.ir_para("inicio", "salvo") and await _esperar_troca(antes)
	var inicio: Node = current_scene
	if not ok or not inicio.has_method("novo_jogo"):
		checar("%s: abriu a tela inicial" % rotulo, false, str(current_scene))
		return null
	inicio.novo_jogo()
	inicio.painel_confirmar.find_child("Apagar", true, false).pressed.emit()
	ok = await _esperar_troca(inicio)
	var status: Node = current_scene
	if not ok or not status.has_method("seguir"):
		checar("%s: abriu a tela de status" % rotulo, false, str(current_scene))
		return null
	_preencher_status(status)
	status.botao_seguir.pressed.emit()
	status.botao_seguir.pressed.emit()  # toque duplo
	ok = await _esperar_troca(status)
	var abertura: Node = current_scene
	checar("%s: Novo jogo > Apagar > status > Seguir abre a abertura" % rotulo, ok and abertura.has_method("pular"),
		str(current_scene))
	return abertura if ok and abertura.has_method("pular") else null


func _testes_p4_de_verdade() -> void:
	var telas: Node = root.get_node("Telas")
	var save: Node = root.get_node("Save")
	var trocas := []
	var contar := func(n): trocas.append(n)
	telas.cena_trocada.connect(contar)
	jogo.recursos.ouro = 1357
	save.salvar()
	save.carregar()
	DirAccess.remove_absolute(save.caminho_anterior())
	var texto := FileAccess.get_file_as_string(save.caminho)
	var igual := func() -> bool:
		return FileAccess.get_file_as_string(save.caminho) == texto and not FileAccess.file_exists(save.caminho_anterior())

	# 1) Novo jogo > Status > abertura > nome > Voltar > Voltar: o save fica igual
	var abertura: Node = await _ate_a_abertura("caminho com Voltar")
	if abertura == null:
		telas.cena_trocada.disconnect(contar)
		return
	checar("na abertura o save antigo esta intacto e o Voltar do Android nao fecha o jogo", igual.call()
		and not quit_on_go_back and telas.novo_pendente)
	checar("abertura de verdade: toca o video", abertura.modo == "video" and abertura.video.is_playing(), abertura.modo)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # Alt+Tab
	var parado: float = abertura.video.stream_position
	await _esperar(0.4)
	checar("abertura de verdade: Alt+Tab nao troca de cena; o video fica parado",
		current_scene == abertura and abertura.video.paused and is_equal_approx(abertura.video.stream_position, parado)
		and abertura.pausada and not abertura.acabou and not telas.trocando)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _esperar(0.3)
	var andou: float = abertura.video.stream_position - parado
	checar("abertura de verdade: voltando ao jogo o video continua de onde parou", not abertura.video.paused
		and andou > 0.0 and andou < 1.0, "andou %.2f s" % andou)
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # "fechou o jogo" no meio da abertura
	checar("fechar o jogo no meio da abertura mantem o save antigo", igual.call())
	trocas.clear()
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)  # Voltar do Android = Pular
	abertura.botao_pular.pressed.emit()  # junto com um Pular
	abertura.botao_pular.pressed.emit()
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var ok: bool = await _esperar_troca(abertura)
	for i in 10:
		await process_frame
	var nome: Node = current_scene
	checar("Voltar do Android e Pular juntos (com toques repetidos) abrem a tela de nome UMA vez so", ok and nome.has_method("comecar")
		and trocas == ["nome"], str(trocas))
	if not nome.has_method("comecar"):
		telas.cena_trocada.disconnect(contar)
		return
	nome.escrever("Lia")
	nome.apertar()  # Confirmar
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	checar("na tela de nome (mesmo confirmado) e ao fechar o jogo ali o save antigo fica intacto", igual.call()
		and not quit_on_go_back)
	nome.botao_voltar.pressed.emit()
	ok = await _esperar_troca(nome)
	var status: Node = current_scene
	checar("Voltar da tela de nome volta um passo: tela de status com os status escolhidos", ok
		and status.has_method("seguir") and status.sobra() == 0 and telas.novo_pendente, str(current_scene))
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok = await _esperar_troca(status)
	checar("Voltar de novo (Android) volta a tela inicial; save.json igual, sem save.anterior.json, Novo jogo cancelado",
		ok and current_scene.has_method("novo_jogo") and igual.call() and jogo.recursos.ouro == 1357
		and not telas.novo_pendente and not telas.criando)

	# 2) o caminho inteiro ate o Comecar: so agora apaga (com backup) e comeca do zero
	abertura = await _ate_a_abertura("caminho ate o Comecar")
	if abertura == null:
		telas.cena_trocada.disconnect(contar)
		return
	trocas.clear()
	abertura.video.stream_position = abertura.video.get_stream_length() - 0.4  # vai ate o fim
	ok = await _esperar_troca(abertura)
	nome = current_scene
	checar("no fim do video (sem Pular) abre a tela de nome uma vez so", ok and nome.has_method("comecar")
		and trocas == ["nome"], str(trocas))
	if not ok or not nome.has_method("comecar"):
		checar("abriu a tela de nome", false, str(current_scene))
		telas.cena_trocada.disconnect(contar)
		return
	nome.escrever("Lia Mara")
	trocas.clear()
	var gravacoes: int = save.gravacoes
	nome.botao.pressed.emit()  # Confirmar
	nome.botao.pressed.emit()  # Comecar
	nome.botao.pressed.emit()  # toque a mais
	ok = await _esperar_troca(nome)
	for i in 10:
		await process_frame
	var base: Node = current_scene
	var dados = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	checar("Comecar: vai para a base uma vez so, guarda save.anterior.json e grava o jogo novo com o nome",
		ok and base.has_method("nome_cena") and base.nome_cena() == "base" and trocas == ["base"]
		and FileAccess.get_file_as_string(save.caminho_anterior()) == texto and dados is Dictionary
		and dados.personagem.nome == "Lia Mara" and dados.personagem.criado == true
		and int(dados.recursos.ouro) == jogo.RECURSOS_INICIAIS.ouro and save.gravacoes > gravacoes, str(trocas))
	if not base.has_method("nome_cena"):
		telas.cena_trocada.disconnect(contar)
		return
	checar("na base o nome aparece no HUD e o Voltar do Android nao fecha o jogo (abre a pausa)",
		base.hud.nome_heroi.visible and base.hud.nome_heroi.text == "Lia Mara" and not quit_on_go_back)
	checar("o heroi novo nasce na casa dele, perto da torre e sem nada na frente",
		base.casa_da_posicao(base.heroi.position) == base.casa_inicial_heroi() and base.objetos_na_frente_do_heroi().is_empty()
		and base.perto_da_torre())

	# 3) save antigo (sem criacao): Continuar > status > nome (sem abertura) > base inteira
	jogo.personagem.criado = false
	jogo.personagem.nome = ""
	jogo.personagem.status = jogo.Status.iniciais()  # save de antes do P3: status por escolher
	jogo.recursos.ouro = 2468
	save.salvar()
	save.carregar()
	DirAccess.remove_absolute(save.caminho_anterior())
	var construcoes_antes := JSON.stringify(jogo.construcoes)
	ok = telas.ir_para("inicio", "salvo") and await _esperar_troca(base)
	var inicio: Node = current_scene
	inicio.continuar()
	ok = ok and await _esperar_troca(inicio)
	status = current_scene
	checar("save antigo: Continuar passa pela tela de status (sem Novo jogo pendente)", ok and status.has_method("seguir")
		and not telas.novo_pendente)
	if not status.has_method("seguir"):
		telas.cena_trocada.disconnect(contar)
		return
	_preencher_status(status)
	status.seguir()
	ok = await _esperar_troca(status)
	nome = current_scene
	checar("save antigo: depois da status vai direto para o nome, SEM abertura", ok and nome.has_method("comecar"),
		str(current_scene))
	if not nome.has_method("comecar"):
		telas.cena_trocada.disconnect(contar)
		return
	nome.escrever("Caio")
	nome.apertar()
	nome.apertar()
	ok = await _esperar_troca(nome)
	checar("save antigo: no Comecar volta para a base inteira (mesmas construcoes e ouro), sem apagar nada",
		ok and current_scene.has_method("nome_cena") and JSON.stringify(jogo.construcoes) == construcoes_antes
		and jogo.recursos.ouro == 2468 and jogo.nome_heroi() == "Caio" and jogo.personagem.criado
		and not FileAccess.file_exists(save.caminho_anterior()))
	base = current_scene
	ok = telas.ir_para("inicio", "salvo") and await _esperar_troca(base)
	inicio = current_scene
	trocas.clear()
	inicio.continuar()
	ok = ok and await _esperar_troca(inicio)
	checar("save antigo: Continuar de novo vai direto para a base (status e nome so uma vez)", ok
		and current_scene.has_method("nome_cena") and trocas == ["base"], str(trocas))
	await _save_do_p3(trocas)
	telas.cena_trocada.disconnect(contar)


## Save do P3 (a versao do GitHub hoje: status escolhidos, criado false e sem nome) e save
## com criado true sem nome: o Continuar pede so o nome (sem status e sem abertura), uma vez,
## e a base fica inteira. O Voltar da tela de nome volta ao inicio sem mexer no save.
func _save_do_p3(trocas: Array) -> void:
	var telas: Node = root.get_node("Telas")
	var save: Node = root.get_node("Save")
	for caso in ["save do P3 (criado false, sem nome)", "save criado sem nome"]:
		var st: Dictionary = jogo.Status.iniciais()
		st.forca = 6
		st.vigor = 5
		st.labia = 4  # 12 pontos usados
		jogo.personagem = {"nome": "", "status": st, "criado": caso == "save criado sem nome"}
		jogo.heroi.vida = 70
		jogo.recursos.ouro = 3579
		save.bloqueado = false
		save.salvar()
		save.carregar()
		DirAccess.remove_absolute(save.caminho_anterior())
		var texto := FileAccess.get_file_as_string(save.caminho)
		var construcoes_antes := JSON.stringify(jogo.construcoes)
		var antes: Node = current_scene
		var ok: bool = save.estado_carga == "ok" and telas.ir_para("inicio", "salvo") and await _esperar_troca(antes)
		var inicio: Node = current_scene
		trocas.clear()
		inicio.continuar()
		ok = ok and await _esperar_troca(inicio)
		var nome: Node = current_scene
		checar("%s: Continuar vai direto para a tela de nome (sem status e sem abertura)" % caso,
			ok and nome.has_method("comecar") and trocas == ["nome"] and not telas.novo_pendente, str(trocas))
		if not nome.has_method("comecar"):
			return
		root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		ok = await _esperar_troca(nome)
		checar("%s: Voltar da tela de nome volta ao inicio; o save fica igual" % caso, ok
			and current_scene.has_method("novo_jogo") and FileAccess.get_file_as_string(save.caminho) == texto
			and not telas.criando and not telas.so_nome)
		inicio = current_scene
		inicio.continuar()
		ok = await _esperar_troca(inicio)
		nome = current_scene
		if not ok or not nome.has_method("comecar"):
			checar("%s: abriu a tela de nome de novo" % caso, false, str(current_scene))
			return
		nome.escrever("Davi")
		nome.apertar()
		nome.apertar()
		ok = await _esperar_troca(nome)
		checar("%s: no Comecar volta para a base inteira, com o nome e os mesmos status" % caso,
			ok and current_scene.has_method("nome_cena") and JSON.stringify(jogo.construcoes) == construcoes_antes
			and jogo.recursos.ouro == 3579 and jogo.nome_heroi() == "Davi" and jogo.personagem.criado
			and jogo.personagem.status == st and jogo.heroi.vida == 70 and not FileAccess.file_exists(save.caminho_anterior()))
		antes = current_scene
		ok = telas.ir_para("inicio", "salvo") and await _esperar_troca(antes)
		inicio = current_scene
		trocas.clear()
		inicio.continuar()
		ok = ok and await _esperar_troca(inicio)
		checar("%s: Continuar de novo vai direto para a base (o nome so uma vez)" % caso, ok
			and current_scene.has_method("nome_cena") and trocas == ["base"], str(trocas))


## Uma construcao bem na casa onde o heroi nasce (save de antes do P4, quando ali era livre):
## ao abrir a base e ao voltar do desmaio ele vai para a casa livre mais perto.
func _testes_casa_ocupada() -> void:
	var telas: Node = root.get_node("Telas")
	var base: Node = current_scene
	if not base.has_method("nome_cena") or base.nome_cena() != "base":
		checar("comeca na base (teste valido)", false, str(current_scene))
		return
	var casa: Vector2i = base.CASA_INICIAL_HEROI
	var c: Dictionary = jogo.adicionar_construcao("torre_arqueiros", casa, true)
	jogo.heroi.posicoes["base"] = {"casa": [casa.x, casa.y], "direcao": "direita"}
	jogo.cena_atual = "base"
	for entrada in ["salvo", "desmaio"]:
		var antes: Node = current_scene
		var ok: bool = telas.ir_para("base", entrada) and await _esperar_troca(antes)
		var b: Node = current_scene
		if not ok or not b.has_method("nome_cena"):
			checar("%s: abriu a base" % entrada, false, str(current_scene))
			break
		var onde: Vector2i = b.heroi.casa_de(b.heroi.pos_mapa)
		var d := Vector2(onde - casa).length()
		var mais_perto := []
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var k := casa + Vector2i(dx, dy)
				if Vector2(dx, dy).length() < d - 0.001 and b.heroi.pode_ficar(Vector2(k)):
					mais_perto.append(k)
		checar("%s: construcao na casa de nascer: o heroi fica na casa livre mais perto (e perto da torre)" % (
			"ao abrir a base" if entrada == "salvo" else "voltando do desmaio"),
			b.ocupacao.has(casa) and onde != casa and b.heroi.pode_ficar(Vector2(onde)) and d < 2.0
			and mais_perto.is_empty() and b.perto_da_torre(), "%s d %.2f, mais perto %s" % [onde, d, mais_perto])
	jogo.construcoes.erase(c)