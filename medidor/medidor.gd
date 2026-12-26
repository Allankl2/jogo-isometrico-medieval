extends CanvasLayer
## Medidor de lag (lote M0 do mapa novo). So existe no APK de teste: o Telas liga este
## no quando o export tem a marca "medidor" (preset "Android medidor"); o export normal
## nem leva esta pasta. Nada aqui muda o jogo nem o save.
## - Painel no alto da tela: FPS, tempo do quadro (medio e pior dos ultimos 2 s),
##   engasgos (quadros acima de 33 e de 50 ms), nos, objetos e desenhos do quadro,
##   memoria e o pedaco de 16x16 casas em que o heroi esta.
## - Registro: cada quadro vira uma linha de um CSV em user://medidor/, gravado em blocos
##   (nunca uma escrita por quadro). O cabecalho tem versao, aparelho, semente e o resumo
##   da rua; mudancas de cena, de pedaco, de foco e o passeio viram "evento".
##   Para nao encher o celular: cada registro para em LIMITE_BYTES (anota "# limite" no
##   fim) e, ao abrir, so os REGISTROS_GUARDADOS mais novos ficam (os outros sao apagados).
## - Botao "Passeio" (na rua e no mundo grande): o heroi anda sozinho o percurso fixo (passeio.gd).
##   No mundo (lote D2) o passeio e de noite forcada: o escuro do mapa fica no maximo durante ele
##   (camada_escuro.forcado), sem mexer no relogio do dia nem no save.
## - Botao "Cena de cima" (so na tela inicial, lote T3): abre pelo Telas a cena de teste da
##   visao de cima, que so este APK leva; nela o heroi anda com o dedo e o botao vira "Sair".
## Tempo medido com o relogio do sistema em microssegundos (Time.get_ticks_usec).

const Estatistica := preload("res://medidor/estatistica.gd")
const Passeio := preload("res://medidor/passeio.gd")
const ResumoMapa := preload("res://medidor/resumo_mapa.gd")
const GeradorMundo := preload("res://mundo/gerador_mundo.gd")

const PASTA := "user://medidor"
const JANELA_S := 2.0              ## s de quadros que o painel resume
const LINHAS_POR_BLOCO := 120      ## linhas juntadas antes de gravar no arquivo
const QUADROS_POR_PAINEL := 15     ## o texto do painel muda a cada 15 quadros
const LADO_PEDACO := 16
const ALTURA_BOTAO := 80.0         ## px (regra dos botoes)
const LIMITE_BYTES := 20 * 1024 * 1024  ## 20 MB por registro (uns 70 min a 60 FPS)
const REGISTROS_GUARDADOS := 5     ## registros lag_*.csv que ficam no celular (com o novo)
## Mundos gerados no comeco (lote M1): [lado em pedacos, com mar]. O resumo tem que bater com
## o do PC (resumo_mapa.gd) e o tempo mostra quanto o Redmi leva para gerar.
const MUNDOS_DE_PROVA := [[3, false], [12, true]]
const SEMENTE_DE_PROVA := 2027
## montar_us: tempo que a rua gastou montando e desmontando pedacos no quadro (M4).
## Cena de teste da visao de cima (T3): so o export "Android medidor" leva esta cena.
const CENA_CIMA := "res://testes/cenas/teste_cima.tscn"
const NOME_CIMA := "cima"            ## nome da cena no Telas.cenas_extras
const NOME_INICIO := "TelaInicial"   ## no da tela inicial (de onde o botao abre a cena)
const CABECALHO := "t_ms,quadro_ms,cpu_ms,fps,cena,casa_x,casa_y,pedaco_x,pedaco_y,nos,objetos,desenhos,mem_mb,montar_us,evento"

var pasta := PASTA                 ## os testes trocam por uma pasta propria
var caminho_registro := ""
var blocos_gravados := 0           ## quantas vezes escreveu no arquivo (os testes olham)
var linhas_gravadas := 0
var limite_bytes := LIMITE_BYTES   ## os testes usam um limite pequeno
var bytes_gravados := 0
var no_limite := false             ## true: o registro chegou ao limite e parou de gravar
var cena_de_teste: Node            ## os testes trocam a cena olhada (null = a cena atual)
var gerar_mundos := true           ## os testes desligam (geram os mundos por conta propria)
var painel: Label
var botao: Button
var botao_cima: Button
var passeio: Node

var _arquivo: FileAccess
var _linhas := PackedStringArray()
var _janela: Array = []            ## [t_ms, quadro_ms] dos ultimos JANELA_S
var _ultimo_us := 0
var _inicio_us := 0
var _quadros := 0
var _engasgos := 0
var _fortes := 0
var _eventos := PackedStringArray()
var _cena: Node
var _pedaco := Vector2i(-999, -999)
var _noite_forcada: CanvasLayer    ## o escuro do mundo com a noite forcada pelo passeio (D2)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	painel = Label.new()
	painel.name = "Painel"
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_theme_font_size_override("font_size", 18)
	painel.add_theme_color_override("font_color", Color.WHITE)
	painel.add_theme_color_override("font_outline_color", Color.BLACK)
	painel.add_theme_constant_override("outline_size", 6)
	painel.position = Vector2(300, 6)
	add_child(painel)
	botao = Button.new()
	botao.name = "Passeio"
	botao.text = "Passeio"
	botao.custom_minimum_size = Vector2(200, ALTURA_BOTAO)
	botao.position = Vector2(540, 70)
	botao.visible = false
	botao.pressed.connect(_ao_tocar_passeio)
	add_child(botao)
	botao_cima = Button.new()
	botao_cima.name = "CenaCima"
	botao_cima.text = "Cena de cima"
	botao_cima.custom_minimum_size = Vector2(240, ALTURA_BOTAO)
	botao_cima.position = Vector2(760, 70)
	botao_cima.visible = false
	botao_cima.pressed.connect(_ao_tocar_cima)
	add_child(botao_cima)
	var telas := get_node_or_null("/root/Telas")
	if telas != null and ResourceLoader.exists(CENA_CIMA):
		telas.cenas_extras[NOME_CIMA] = CENA_CIMA
	passeio = Passeio.new()
	passeio.name = "PasseioAutomatico"
	passeio.terminou.connect(_ao_terminar_passeio)
	add_child(passeio)
	_inicio_us = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var agora := Time.get_ticks_usec()
	if _ultimo_us == 0:
		_abrir_registro()
		if gerar_mundos:
			_gerar_mundos_de_prova()
		_ultimo_us = Time.get_ticks_usec()
		return
	var quadro_ms := (agora - _ultimo_us) / 1000.0
	_ultimo_us = agora
	_quadros += 1
	if quadro_ms > Estatistica.ENGASGO_MS:
		_engasgos += 1
	if quadro_ms > Estatistica.ENGASGO_FORTE_MS:
		_fortes += 1
	var t_ms := (agora - _inicio_us) / 1000.0
	_janela.append([t_ms, quadro_ms])
	while not _janela.is_empty() and t_ms - _janela[0][0] > JANELA_S * 1000.0:
		_janela.pop_front()
	_ver_cena_e_pedaco()
	_anotar(t_ms, quadro_ms)
	if _quadros % QUADROS_POR_PAINEL == 0:
		_atualizar_painel()


## Anota um evento na linha deste quadro (ex.: "passeio:inicio").
func evento(texto: String) -> void:
	_eventos.append(texto)


## Grava ja as linhas juntadas (tambem ao sair, pausar ou perder o foco).
## No limite de tamanho anota "# limite" uma vez e para de gravar (o painel continua).
func gravar() -> void:
	if _linhas.is_empty() or _arquivo == null:
		return
	if no_limite:
		_linhas.clear()
		return
	var bloco := ("\n".join(_linhas) + "\n").to_utf8_buffer()
	if bytes_gravados + bloco.size() > limite_bytes:
		no_limite = true
		_linhas.clear()
		_arquivo.store_string("# limite: o registro parou em %d bytes (LIMITE_BYTES)\n" % bytes_gravados)
		_arquivo.flush()
		return
	_arquivo.store_buffer(bloco)
	_arquivo.flush()
	bytes_gravados += bloco.size()
	linhas_gravadas += _linhas.size()
	_linhas.clear()
	blocos_gravados += 1


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		evento("foco:fora" if what == NOTIFICATION_APPLICATION_FOCUS_OUT else "saindo")
		gravar()
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		evento("foco:dentro")
	if what == NOTIFICATION_EXIT_TREE:
		var telas := get_node_or_null("/root/Telas")
		if telas != null:
			telas.cenas_extras.erase(NOME_CIMA)


# ---------------------------------------------------------------- registro

func _abrir_registro() -> void:
	DirAccess.make_dir_recursive_absolute(pasta)
	apagar_antigos()
	var hora := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	caminho_registro = pasta.path_join("lag_%s_%03d.csv" % [hora, Time.get_ticks_msec() % 1000])
	_arquivo = FileAccess.open(caminho_registro, FileAccess.WRITE)
	if _arquivo == null:
		push_warning("Medidor: nao consegui abrir %s" % caminho_registro)
		return
	_arquivo.store_string("# jogo %s | aparelho %s | %s | data %s\n" % [
		ProjectSettings.get_setting("application/config/version", "?"), OS.get_model_name(),
		OS.get_name(), Time.get_datetime_string_from_system()])
	_arquivo.store_string(CABECALHO + "\n")
	_arquivo.flush()
	bytes_gravados = _arquivo.get_position()


## Apaga os registros mais velhos (lag_*.csv; o nome tem data e hora, entao a ordem do
## nome e a ordem do tempo), deixando lugar para o novo: ficam REGISTROS_GUARDADOS no total.
func apagar_antigos() -> void:
	var lista := Array(DirAccess.get_files_at(pasta)).filter(_e_registro)
	lista.sort()
	while lista.size() > REGISTROS_GUARDADOS - 1:
		DirAccess.remove_absolute(pasta.path_join(lista.pop_front()))


func _e_registro(arq: String) -> bool:
	return arq.begins_with("lag_") and arq.ends_with(".csv")


## Gera os mundos de prova e anota "mundo:<lado>:<resumo>:<ms>" (fica no primeiro quadro,
## que o relatorio deixa fora da conta).
func _gerar_mundos_de_prova() -> void:
	for m in MUNDOS_DE_PROVA:
		var t0 := Time.get_ticks_usec()
		var d: RefCounted = GeradorMundo.gerar(SEMENTE_DE_PROVA, m[0], m[1])
		evento("mundo:%dx%d%s:%s:%.0fms" % [m[0], m[0], "mar" if m[1] else "", d.resumo(),
			(Time.get_ticks_usec() - t0) / 1000.0])


func _anotar(t_ms: float, quadro_ms: float) -> void:
	var casa := Vector2i(-1, -1)
	var cena := ""
	if is_instance_valid(_cena):
		cena = _cena.nome_cena() if _cena.has_method("nome_cena") else String(_cena.name)
		var h = heroi_da_cena(_cena)
		if h != null:
			casa = h.casa_de(h.pos_mapa)
	var pedaco := Vector2i(floori(casa.x / float(LADO_PEDACO)), floori(casa.y / float(LADO_PEDACO)))
	var montar_us: int = _cena.get("trabalho_us") if is_instance_valid(_cena) and "trabalho_us" in _cena else 0
	_linhas.append("%.1f,%.2f,%.2f,%d,%s,%d,%d,%d,%d,%d,%d,%d,%.1f,%d,%s" % [t_ms, quadro_ms,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Engine.get_frames_per_second(),
		cena, casa.x, casa.y, pedaco.x, pedaco.y, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, montar_us, " ".join(_eventos)])
	_eventos.clear()
	if _linhas.size() >= LINHAS_POR_BLOCO:
		gravar()


# ---------------------------------------------------------------- cena, pedaco, painel

func _ver_cena_e_pedaco() -> void:
	var cena := cena_de_teste if cena_de_teste != null else get_tree().current_scene
	if cena != _cena:
		_cena = cena
		_pedaco = Vector2i(-999, -999)
		if is_instance_valid(cena):
			var nome: String = cena.nome_cena() if cena.has_method("nome_cena") else String(cena.name)
			evento("cena:" + nome)
			if nome == "rua" and "semente" in cena:
				evento("semente:%d" % cena.semente)
				if cena.tamanho == cena.TAMANHO:
					evento("resumo:" + ResumoMapa.resumo(cena))
				else:  # rua maior do APK de teste: so parte dela fica montada
					evento("rua_grande:%d" % cena.tamanho)
		if passeio.rodando:
			passeio.parar("parado")
	botao.visible = _passeio_aqui()
	var na_cima := _nome_da_cena() == NOME_CIMA
	botao_cima.visible = na_cima or _nome_da_cena() == NOME_INICIO
	botao_cima.text = "Sair" if na_cima else "Cena de cima"
	if not is_instance_valid(_cena):
		return
	var h = heroi_da_cena(_cena)
	if h == null:
		return
	var casa: Vector2i = h.casa_de(h.pos_mapa)
	var p := Vector2i(floori(casa.x / float(LADO_PEDACO)), floori(casa.y / float(LADO_PEDACO)))
	if p != _pedaco:
		if _pedaco.x > -999:
			evento("pedaco:%d,%d" % [p.x, p.y])
		_pedaco = p


## O heroi de verdade da cena (com pos_mapa e casa_de) ou null. Na tela do nome o "heroi"
## e so uma imagem (TextureRect): nao conta.
static func heroi_da_cena(cena: Node):
	if cena == null or not is_instance_valid(cena):
		return null
	var h = cena.get("heroi")
	if h is Node2D and is_instance_valid(h) and "pos_mapa" in h and h.has_method("casa_de"):
		return h
	return null


func _atualizar_painel() -> void:
	var tempos := []
	for q in _janela:
		tempos.append(q[1])
	var r := Estatistica.resumo(tempos)
	var media := 0.0
	for q in tempos:
		media += q
	media /= maxf(1.0, tempos.size())
	painel.text = "FPS %d | quadro %.1f ms (pior %.1f) | engasgos %d (>50 ms: %d) | nos %d | objetos %d | desenhos %d | %.0f MB | pedaco %d,%d%s" % [
		Engine.get_frames_per_second(), media, r.pior, _engasgos, _fortes,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, _pedaco.x, _pedaco.y,
		" | PASSEIO %d/%d" % [passeio.indice, passeio.rota.size()] if passeio.rodando else ""]


# ---------------------------------------------------------------- cena de cima

func _nome_da_cena() -> String:
	if not is_instance_valid(_cena):
		return ""
	return _cena.nome_cena() if _cena.has_method("nome_cena") else String(_cena.name)


## Na tela inicial abre a cena de teste de cima; nela, volta para a tela inicial.
func _ao_tocar_cima() -> void:
	var telas := get_node_or_null("/root/Telas")
	if telas == null:
		return
	if _nome_da_cena() == NOME_CIMA:
		telas.ir_para("inicio", "salvo")
	elif _nome_da_cena() == NOME_INICIO:
		telas.ir_para(NOME_CIMA, "salvo")


# ---------------------------------------------------------------- passeio

func _ao_tocar_passeio() -> void:
	if passeio.rodando:
		passeio.parar("parado")
		return
	if not _passeio_aqui():
		return
	passeio.comecar(_cena)
	botao.text = "Parar"
	evento("passeio:inicio")
	var escuro = _cena.get("camada_escuro")
	if escuro != null:
		escuro.forcado = 1.0  # passeio do mundo: noite forcada (so a tela; relogio e save iguais)
		_noite_forcada = escuro
		evento("noite:forcada")


## O passeio tem percurso na rua e no mundo grande.
func _passeio_aqui() -> bool:
	return is_instance_valid(_cena) and _cena.has_method("nome_cena") and _cena.nome_cena() in ["rua", "mundo"]


func _ao_terminar_passeio(motivo: String) -> void:
	botao.text = "Passeio"
	if is_instance_valid(_noite_forcada):
		_noite_forcada.forcado = -1.0
	_noite_forcada = null
	evento("passeio:fim:%s:presos=%d:golpes=%d:%.0fs" % [motivo, passeio.presos, passeio.golpes, passeio.tempo])
	gravar()
