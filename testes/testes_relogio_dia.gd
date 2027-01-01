extends RefCounted
## Testes do lote D1 (dia e noite: relogio e save). Os numeros decididos estao escritos a mao
## (nao lidos do codigo testado). Cada regra tem uma copia quebrada que reprova:
## a) linha do tempo: 600 s; dia de 0 a 420 (entardecer de 390 a 420), noite de 420 a 600
##    (amanhecer de 570 a 600); escuro 0 de dia, sobe no entardecer, 1 de noite, desce no amanhecer;
## b) a noite N e a do dia N (noite e amanhecer); fora dela, 0;
## c) avancar_relogio: no maximo 0,25 s por passo; o dia vira quando a manha comeca; marca
##    mudanca a cada 10 s e na troca de fase;
## d) quando o relogio anda (tabela): so no mundo, sem "Carregando", sem menu, fora do desmaio e
##    com o foco; no mundo de verdade: loja, painel do quartel, "Carregando", foco, pausa e
##    desmaio param; a previa de fundar e o modo torre nao; fechado o mundo, nao anda; o
##    _process anda sozinho e para com a loja;
## e) perder o foco marca o que andou (e o Save grava ao fechar); fechar no PC e o Voltar do
##    Android tambem marcam, sem mexer no foco (9,75 s sem marca: fecha e reabre na mesma hora);
##    a marca e o sinal relogio_marcou (ouvido so pelo Save), nunca estado_mudou;
## f) save v12: jogo novo no dia 1 de manha; vai e volta; a v11 abre no dia 1, de manha, sem
##    perder nada e sem copia de antes do mundo; valor estranho se conserta; chave desligada:
##    v10 sem os campos.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const JOGO := "res://autoload/jogo.gd"
const SAVE := "res://autoload/save.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const TOTAL := 600.0
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const QUADROS := 5
const PASSO := 0.25
const V10 := 10
const V11 := 11
const V12 := 12
const V13 := 14  ## a versao que o jogo grava agora (v14 desde o lote L1; o nome ficou do F2)
const COPIA_V11 := ".antes_mundo_v11.json"
## hora -> [fase, escuro]
const LINHA_DO_TEMPO := [
	[0.0, "dia", 0.0], [200.0, "dia", 0.0], [389.9, "dia", 0.0],
	[390.0, "entardecer", 0.0], [405.0, "entardecer", 0.5], [419.9, "entardecer", 0.9967],
	[420.0, "noite", 1.0], [500.0, "noite", 1.0], [569.9, "noite", 1.0],
	[570.0, "amanhecer", 1.0], [585.0, "amanhecer", 0.5], [599.9, "amanhecer", 0.0033],
]
const OURO := 4321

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
	for parte in [_linha_do_tempo, _numero_da_noite, _avancar, _tabela, _foco_marca, _save_v12, _v11_abre,
			_estranhos, _chave_desligada, _relogio_do_sistema]:
		parte.call()
		_sair()
	await _no_mundo()
	_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	_apagar_copia()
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
	jogo.relogio_teste = T0
	jogo.relogio_do_dia_no_process = false
	jogo.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	telas.trocando = false
	save.bloqueado = false


func _apagar_copia() -> void:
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


func _no_disco() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


func _gravar(d: Dictionary) -> void:
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


## Um Jogo novo do script "s" (fora da arvore), com a partida nova. Quem chama libera.
func _jogo_de(s: GDScript) -> Node:
	var j: Node = s.new()
	j.relogio_teste = T0
	j.mundo_grande = true
	j.novo_jogo()
	return j


# ---------------------------------------------------------------- a) linha do tempo

func _erros_linha(s: GDScript) -> Array:
	var p := []
	for t in LINHA_DO_TEMPO:
		var f: String = s.fase_em(t[0])
		var e: float = s.escuro_em(t[0])
		if f != t[1] or absf(e - t[2]) > 0.001:
			p.append("hora %.1f: %s com escuro %.4f (era %s, %.4f)" % [t[0], f, e, t[1], t[2]])
	return p


func _linha_do_tempo() -> void:
	var p := _erros_linha(load(JOGO))
	r.checar("D1 a: dia de 0 a 420 s (entardecer nos ultimos 30), noite de 420 a 600 (amanhecer nos ultimos 30); o escuro sobe no entardecer e desce no amanhecer",
		p.is_empty(), str(p.slice(0, 4)))
	var copias := [
		["const INICIO_ENTARDECER := DURACAO_DIA_CLARO - DURACAO_ENTARDECER", "const INICIO_ENTARDECER := DURACAO_DIA_CLARO", "o entardecer depois do dia"],
		["const INICIO_AMANHECER := DURACAO_DIA_TOTAL - DURACAO_AMANHECER", "const INICIO_AMANHECER := DURACAO_DIA_TOTAL", "sem amanhecer"],
		["\t\t\treturn 1.0 - (hora - INICIO_AMANHECER) / DURACAO_AMANHECER", "\t\t\treturn 1.0", "o amanhecer nao clareia"],
	]
	for c in copias:
		var s := _copia(JOGO, c[0], c[1])
		r.checar("D1 a: copia quebrada (%s): o teste REPROVA" % c[2], s != null and not _erros_linha(s).is_empty())


# ---------------------------------------------------------------- b) numero da noite

func _erros_noite(s: GDScript) -> Array:
	var j := _jogo_de(s)
	j.dia = 3
	var p := []
	for t in [[100.0, 0], [400.0, 0], [450.0, 3], [580.0, 3]]:
		j.hora_do_dia = t[0]
		if j.numero_da_noite() != t[1]:
			p.append("dia 3, hora %.0f: noite %d (era %d)" % [t[0], j.numero_da_noite(), t[1]])
	j.free()
	return p


func _numero_da_noite() -> void:
	var p := _erros_noite(load(JOGO))
	r.checar("D1 b: a noite N e a do dia N (de noite e no amanhecer); de dia e no entardecer, 0", p.is_empty(), str(p))
	var s := _copia(JOGO, "\treturn dia if fase() in [FASE_NOITE, FASE_AMANHECER] else 0", "\treturn dia if fase() == FASE_NOITE else 0")
	r.checar("D1 b: copia quebrada (o amanhecer ja nao e da noite): o teste REPROVA", s != null and not _erros_noite(s).is_empty())


# ---------------------------------------------------------------- c) avancar

func _erros_avancar(s: GDScript) -> Array:
	var p := []
	var j := _jogo_de(s)
	if not j.relogio_do_dia_no_process:
		p.append("o relogio nasce sem andar no _process")
	j.dia = 5
	j.hora_do_dia = 300.0
	j.noite_resolvida = 5
	j.novo_jogo()  # tem que zerar o relogio
	var marcas := [0]
	var outras := [0]
	j.relogio_marcou.connect(func(): marcas[0] += 1)
	j.estado_mudou.connect(func(): outras[0] += 1)
	if j.dia != 1 or j.hora_do_dia != 0.0 or j.noite_resolvida != 0:
		p.append("jogo novo no dia %d, hora %.1f, noite %d" % [j.dia, j.hora_do_dia, j.noite_resolvida])
	# passo de no maximo 0,25 s (um travamento nao pula nada)
	marcas[0] = 0
	j.avancar_relogio(5.0)
	if absf(j.hora_do_dia - PASSO) > 0.0001:
		p.append("passo grande andou %.2f s" % j.hora_do_dia)
	j.avancar_relogio(-3.0)
	if absf(j.hora_do_dia - PASSO) > 0.0001:
		p.append("passo negativo mudou a hora (%.2f)" % j.hora_do_dia)
	# marca a cada 10 s
	for i in 38:
		j.avancar_relogio(PASSO)
	if marcas[0] != 0:
		p.append("marcou antes dos 10 s (%d)" % marcas[0])
	j.avancar_relogio(PASSO)
	if marcas[0] != 1:
		p.append("nao marcou aos 10 s (%d)" % marcas[0])
	# troca de fase marca na hora
	j.hora_do_dia = 389.9
	j.avancar_relogio(0.2)
	if j.fase() != "entardecer" or marcas[0] != 2:
		p.append("entardecer: fase %s, marcas %d (era 2)" % [j.fase(), marcas[0]])
	# o dia vira quando a manha comeca
	j.hora_do_dia = 599.9
	j.avancar_relogio(0.2)
	if j.dia != 2 or absf(j.hora_do_dia - 0.1) > 0.001 or j.fase() != "dia" or marcas[0] != 3:
		p.append("virada: dia %d, hora %.2f, fase %s, marcas %d" % [j.dia, j.hora_do_dia, j.fase(), marcas[0]])
	# 599,75 + 0,25 = 600 em ponto: ja e a manha do dia 3
	j.hora_do_dia = 599.75
	j.avancar_relogio(PASSO)
	if j.dia != 3 or j.hora_do_dia != 0.0:
		p.append("600 em ponto: dia %d, hora %.2f (era 3, 0)" % [j.dia, j.hora_do_dia])
	if outras[0] != 0:
		p.append("estado_mudou: o relogio emitiu %d vezes" % outras[0])
	j.free()
	return p


func _avancar() -> void:
	var p := _erros_avancar(load(JOGO))
	r.checar("D1 c: jogo novo no dia 1, de manha; passo de no maximo 0,25 s; marca a cada 10 s e na troca de fase; a manha comeca o dia seguinte",
		p.is_empty(), str(p))
	var copias := [
		["\tvar passo := clampf(seg, 0.0, PASSO_MAXIMO_DIA)", "\tvar passo := maxf(seg, 0.0)", "passo grande", "sem o passo maximo"],
		["\t\tdia += 1  # o dia vira quando a manha comeca", "\t\tpass", "virada", "o dia nao vira"],
		[" or _desde_marca >= MARCAR_DIA_A_CADA", "", "nao marcou aos 10 s", "sem a marca de 10 s"],
		["\tif fase() != antes or ", "\tif ", "entardecer", "sem a marca na troca de fase"],
		["var relogio_do_dia_no_process := true", "var relogio_do_dia_no_process := false", "o relogio nasce", "nasce sem andar no _process"],
		["\tdia = 1\n\thora_do_dia = 0.0\n\tnoite_resolvida = 0\n", "", "jogo novo", "o jogo novo nao zera o relogio"],
		["\tif hora_do_dia >= DURACAO_DIA_TOTAL:", "\tif hora_do_dia > DURACAO_DIA_TOTAL:", "600 em ponto", "600 em ponto ainda e noite"],
		["\trelogio_marcou.emit()\n", "\trelogio_marcou.emit()\n\testado_mudou.emit()\n", "estado_mudou", "a marca tambem emite estado_mudou"],
	]
	for c in copias:
		var s := _copia(JOGO, c[0], c[1])
		r.checar("D1 c: copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_avancar(s).any(func(x): return x.begins_with(c[2])))


# ---------------------------------------------------------------- d) tabela de quando anda

func _erros_tabela(s: GDScript) -> Array:
	var p := []
	# no_mundo, carregando, menu, desmaio, com_foco
	if not s.relogio_anda(true, false, false, false, true):
		p.append("no mundo, sem nada: parado")
	var casos := [["fora do mundo", [false, false, false, false, true]], ["carregando", [true, true, false, false, true]],
		["menu", [true, false, true, false, true]], ["desmaio", [true, false, false, true, true]],
		["sem foco", [true, false, false, false, false]]]
	for c in casos:
		var a: Array = c[1]
		if s.relogio_anda(a[0], a[1], a[2], a[3], a[4]):
			p.append("%s: andou" % c[0])
	return p


func _tabela() -> void:
	var p := _erros_tabela(load(JOGO))
	r.checar("D1 d: o relogio so anda no mundo, sem \"Carregando\", sem menu, fora do desmaio e com o foco", p.is_empty(), str(p))
	var s := _copia(JOGO, "\treturn no_mundo and not carregando and not menu and not desmaio and com_foco",
		"\treturn no_mundo and not carregando and not desmaio and com_foco")
	r.checar("D1 d: copia quebrada (anda com menu aberto): o teste REPROVA",
		s != null and _erros_tabela(s).any(func(x): return x.begins_with("menu")))


# ---------------------------------------------------------------- e) foco marca

## Jogo "s": andou 0,25 s e perdeu o foco; problemas (marca uma vez, para, volta com o foco).
func _erros_foco(s: GDScript) -> Array:
	var p := []
	var j := _jogo_de(s)
	var marcas := [0]
	j.relogio_marcou.connect(func(): marcas[0] += 1)
	j.avancar_relogio(PASSO)
	for par in [[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN, "FOCUS_OUT"],
			[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED, "PAUSED"],
			[Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_IN, "WM_FOCUS_OUT"]]:
		marcas[0] = 0
		j.avancar_relogio(PASSO)
		j.notification(par[0])
		if marcas[0] != 1 or j._com_foco:
			p.append("%s: marcas %d, com foco %s" % [par[2], marcas[0], j._com_foco])
		j.notification(par[0])
		if marcas[0] != 1:
			p.append("%s de novo, sem andar: marcou outra vez" % par[2])
		j.notification(par[1])
		if not j._com_foco:
			p.append("%s: o foco nao voltou" % par[2])
	j.free()
	return p


func _foco_marca() -> void:
	var p := _erros_foco(load(JOGO))
	r.checar("D1 e: perder o foco, pausar ou sair da janela para o relogio e marca uma vez o que ele andou; o foco volta",
		p.is_empty(), str(p))
	var copias := [
		["\t\tif _desde_marca > 0.0:\n\t\t\t_marcar_relogio()\n", "", "FOCUS_OUT", "perder o foco nao marca"],
		["\t\t_com_foco = false\n", "\t\tpass\n", "FOCUS_OUT", "perder o foco nao para"],
	]
	for c in copias:
		var s := _copia(JOGO, c[0], c[1])
		r.checar("D1 e: copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_foco(s).any(func(x): return x.begins_with(c[2])))
	# de verdade: o Jogo marca antes do Save, que grava a hora ao perder o foco
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	save.salvar()
	var g: int = save.gravacoes
	jogo.hora_do_dia = 123.0
	jogo.avancar_relogio(PASSO)
	r.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var disco := _no_disco()
	r.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	r.checar("D1 e: perder o foco no jogo de verdade: o Save grava a hora do dia (123 s)",
		save.gravacoes == g + 1 and int(disco.get("hora_do_dia", -1)) == 123, "gravou %d, hora %s" % [save.gravacoes - g, disco.get("hora_do_dia")])
	_fechar_marca()


## Jogo "s": 9,75 s sem marca, depois fechar (PC) e Voltar (Android). Problemas.
func _erros_fechar(s: GDScript) -> Array:
	var p := []
	var j := _jogo_de(s)
	var marcas := [0]
	j.relogio_marcou.connect(func(): marcas[0] += 1)
	for par in [[Node.NOTIFICATION_WM_CLOSE_REQUEST, "fechar"], [Node.NOTIFICATION_WM_GO_BACK_REQUEST, "voltar"]]:
		marcas[0] = 0
		for i in 39:
			j.avancar_relogio(PASSO)
		if marcas[0] != 0:
			p.append("%s: marcou antes (%d)" % [par[1], marcas[0]])
		j.notification(par[0])
		if marcas[0] != 1:
			p.append("%s: marcas %d (era 1)" % [par[1], marcas[0]])
		if not j._com_foco:
			p.append("%s: mexeu no foco" % par[1])
		j.notification(par[0])
		if marcas[0] != 1:
			p.append("%s de novo, sem andar: marcou outra vez" % par[1])
	j.free()
	return p


func _fechar_marca() -> void:
	var p := _erros_fechar(load(JOGO))
	r.checar("D1 e: fechar no PC e o Voltar do Android marcam o que o relogio andou (9,75 s sem marca), uma vez, sem mexer no foco",
		p.is_empty(), str(p))
	var copias := [
		["\t\tif _desde_marca > 0.0:  # fechar: so marca, o Save grava em seguida\n\t\t\t_marcar_relogio()\n", "\t\tpass\n", "fechar: marcas", "fechar nao marca"],
		["\t\tif _desde_marca > 0.0:  # fechar: so marca, o Save grava em seguida\n", "\t\t_com_foco = false\n\t\tif _desde_marca > 0.0:\n", "fechar: mexeu no foco", "fechar tira o foco"],
	]
	for c in copias:
		var s := _copia(JOGO, c[0], c[1])
		r.checar("D1 e: copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_fechar(s).any(func(x): return x.begins_with(c[2])))
	# de verdade: 9,75 s sem marca, fecha (o Jogo marca, o Save grava) e reabre na mesma hora
	var pr := _fechar_de_verdade(save)
	r.checar("D1 e: 9,75 s sem marca, fechar e reabrir: volta no mesmo dia e na mesma hora (109 s)", pr.is_empty(), str(pr))
	var ss := _copia(SAVE, "\tJogo.relogio_marcou.connect(_marcar)  # lote D1: o relogio do dia tem sinal proprio\n", "")
	var quebrou := false
	if ss != null:
		save.salvar()
		var n: Node = ss.new()
		n.caminho = save.caminho
		n._ready()  # fora da arvore: liga os sinais do Jogo de verdade (soltos no free)
		quebrou = not _fechar_de_verdade(n).is_empty()
		n.free()
		save.salvar()
	r.checar("D1 e: copia quebrada (o Save nao ouve relogio_marcou): o teste REPROVA", quebrou)


## O relogio anda 9,75 s a partir de 100 s do dia 4, o app fecha e abre de novo pelo Save "s".
func _fechar_de_verdade(s: Node) -> Array:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.dia = 4
	jogo.hora_do_dia = 100.0
	s.salvar()
	for i in 39:
		jogo.avancar_relogio(PASSO)
	var p := []
	if s.tem_mudanca():
		p.append("marcou antes de fechar")
	jogo.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	s.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var disco := _no_disco()
	jogo.novo_jogo()
	if not s.carregar():
		return p + ["nao abriu"]
	if int(disco.get("hora_do_dia", -1)) != 109 or jogo.dia != 4 or jogo.hora_do_dia != 109.0:
		p.append("abriu no dia %d, hora %.2f (disco %s)" % [jogo.dia, jogo.hora_do_dia, disco.get("hora_do_dia")])
	return p


# ---------------------------------------------------------------- f) save v12

func _save_v12() -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	_apagar_copia()
	var gravou: bool = save.salvar()
	var d := _no_disco()
	r.checar("D1 f: jogo novo grava a versao do mundo (v14 desde o L1) no dia 1, de manha (hora 0, noite resolvida 0)",
		gravou and int(d.get("versao", 0)) == V13 and d.get("dia") == 1.0 and d.get("hora_do_dia") == 0.0
		and d.get("noite_resolvida") == 0.0, str([d.get("versao"), d.get("dia"), d.get("hora_do_dia"), d.get("noite_resolvida")]))
	jogo.dia = 7
	jogo.hora_do_dia = 345.6
	jogo.noite_resolvida = 6
	save.salvar()
	d = _no_disco()
	jogo.novo_jogo()
	var abriu: bool = save.carregar()
	r.checar("D1 f: dia 7, hora 345,6 s e noite 6 vao e voltam (a hora em segundos inteiros: 345)",
		abriu and d.get("hora_do_dia") == 345.0 and jogo.dia == 7 and jogo.hora_do_dia == 345.0 and jogo.noite_resolvida == 6,
		"dia %d hora %.1f noite %d" % [jogo.dia, jogo.hora_do_dia, jogo.noite_resolvida])


## Um save v11 de verdade (sem o relogio; "extra" a mais) no disco. Devolve a foto sem o relogio.
func _gravar_v11(extra := {}) -> Dictionary:
	jogo.mundo_grande = true
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.recursos["ouro"] = OURO
	jogo.adicionar_construcao("serraria", Vector2i(26, 26), true)
	var d: Dictionary = jogo.exportar_estado()
	for k in ["dia", "hora_do_dia", "noite_resolvida", "inventario", "senhor"]:  # lote L1: a v11 nao tem a mochila nem o senhor
		d.erase(k)
	var foto := d.duplicate(true)
	d["versao"] = V11
	d.merge(extra, true)
	_apagar_copia()
	_gravar(d)
	return foto


## Abre o v11 pelo Save "s" (o de verdade ou uma copia). Problemas.
func _erros_v11(s: Node, extra := {}) -> Array:
	var foto := _gravar_v11(extra)
	jogo.novo_jogo()
	var p := []
	if not s.carregar():
		return ["nao abriu (%s)" % s.estado_carga]
	var agora: Dictionary = jogo.exportar_estado()
	if jogo.dia != 1 or jogo.hora_do_dia != 0.0 or jogo.noite_resolvida != 0:
		p.append("relogio: dia %d, hora %.1f, noite %d (era 1, 0, 0)" % [jogo.dia, jogo.hora_do_dia, jogo.noite_resolvida])
	for k in ["dia", "hora_do_dia", "noite_resolvida", "inventario", "senhor"]:  # lote L1: a conversao poe os dois
		agora.erase(k)
	if agora != foto or int(jogo.recursos.ouro) != OURO:
		p.append("perdeu algo da v11")
	if FileAccess.file_exists(save.caminho_antes_do_mundo()) or s.falta_copia_do_mundo or jogo.mudar_para_mundo:
		p.append("copia de antes do mundo (existe %s, falta %s, marca %s)" % [FileAccess.file_exists(save.caminho_antes_do_mundo()), s.falta_copia_do_mundo, jogo.mudar_para_mundo])
	if not save.caminho_antes_do_mundo().ends_with(COPIA_V11):
		p.append("nome da copia %s" % save.caminho_antes_do_mundo().get_file())
	return p


func _v11_abre() -> void:
	var p := _erros_v11(save)
	r.checar("D1 f: save v11 abre no dia 1, de manha, sem perder nada e sem copia de antes do mundo (a copia segue com o nome v11)",
		p.is_empty(), str(p))
	p = _erros_v11(save, {"dia": 9, "hora_do_dia": 200, "noite_resolvida": 8})
	r.checar("D1 f: v11 com campos do relogio sobrando: comeca no dia 1, de manha, mesmo assim", p.is_empty(), str(p))
	var copias := [
		["\tif Jogo.mundo_grande and int(dados.versao) < VERSAO_PRIMEIRO_MUNDO:", "\tif Jogo.mundo_grande and int(dados.versao) < VERSAO_MUNDO:",
			{}, "copia de antes", "a v11 vira \"de antes do mundo\""],
		["\t\td[\"dia\"] = 1\n\t\td[\"hora_do_dia\"] = 0\n\t\td[\"noite_resolvida\"] = 0\n", "",
			{"dia": 9, "hora_do_dia": 200, "noite_resolvida": 8}, "relogio", "a conversao nao zera o relogio"],
	]
	for c in copias:
		var s := _copia(SAVE, c[0], c[1])
		var quebrou := false
		if s != null:
			var n: Node = s.new()
			n.caminho = save.caminho
			quebrou = _erros_v11(n, c[2]).any(func(x): return x.begins_with(c[3]))
			n.free()
		r.checar("D1 f: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)
	var s := _copia(SAVE, "\treturn caminho.get_basename() + \".antes_mundo_v%d.json\" % VERSAO_PRIMEIRO_MUNDO",
		"\treturn caminho.get_basename() + \".antes_mundo_v%d.json\" % VERSAO_MUNDO")
	var quebrou := false
	if s != null:
		var n: Node = s.new()
		n.caminho = save.caminho
		quebrou = not n.caminho_antes_do_mundo().ends_with(COPIA_V11)
		n.free()
	r.checar("D1 f: copia quebrada (o nome da copia muda com a versao): o teste REPROVA", quebrou)


## v12 com o relogio estranho: abre ("ok") com o relogio consertado. Problemas.
func _erros_estranhos(s: Node) -> Array:
	jogo.mundo_grande = true
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	var bom: Dictionary = jogo.exportar_estado()
	bom["versao"] = V12
	# [dia, hora, noite] gravados -> [dia, hora, noite] esperados
	var casos := [
		[[-3, -1, -1], [1, 0, 0]], [["x", "a", "b"], [1, 0, 0]], [[0, 10, 0], [1, 10, 0]], [[1e12, 600, 99], [1_000_000_000, 0, 99]],
		[[2.7, 1000, 5], [2, 0, 2]], [[4, 599.9, 4], [4, 599, 4]], [[null, null, null], [1, 0, 0]],
	]
	var p := []
	for c in casos:
		var d := bom.duplicate(true)
		for i in 3:
			var k: String = ["dia", "hora_do_dia", "noite_resolvida"][i]
			if c[0][i] == null:
				d.erase(k)
			else:
				d[k] = c[0][i]
		_gravar(d)
		jogo.novo_jogo()
		if not s.carregar():
			p.append("%s: recusou" % [c[0]])
			continue
		var veio := [jogo.dia, int(jogo.hora_do_dia), jogo.noite_resolvida]
		if veio != c[1]:
			p.append("%s: veio %s (era %s)" % [c[0], veio, c[1]])
	return p


func _estranhos() -> void:
	var p := _erros_estranhos(save)
	r.checar("D1 f: relogio estranho no save (negativo, texto, grande demais, quebrado, faltando) se conserta e o save abre",
		p.is_empty(), str(p))
	var s := _copia(SAVE, "\tif _numero(hv) and not is_nan(float(hv)) and float(hv) >= 0.0 and float(hv) < Jogo.DURACAO_DIA_TOTAL:",
		"\tif _numero(hv) and float(hv) >= 0.0:")
	var quebrou := false
	if s != null:
		var n: Node = s.new()
		n.caminho = save.caminho
		quebrou = not _erros_estranhos(n).is_empty()
		n.free()
	r.checar("D1 f: copia quebrada (aceita hora de 600 s ou mais): o teste REPROVA", quebrou)


func _chave_desligada() -> void:
	jogo.mundo_grande = false
	jogo.novo_jogo()
	save.salvar()
	var d := _no_disco()
	var sem := not d.has("dia") and not d.has("hora_do_dia") and not d.has("noite_resolvida")
	r.checar("D1 f: chave desligada (base e rua antigas): o save continua a v10, sem os campos do relogio, e o relogio nao anda",
		int(d.get("versao", 0)) == V10 and sem and not jogo.relogio_do_dia_anda(), str(d.keys()))
	var s := _copia(JOGO, "\tif mundo_grande:\n\t\td[\"semente_mundo\"] = str(semente_mundo)",
		"\td[\"dia\"] = dia\n\tif mundo_grande:\n\t\td[\"semente_mundo\"] = str(semente_mundo)")
	var quebrou := false
	if s != null:
		var j: Node = s.new()
		j.mundo_grande = false
		j.novo_jogo()
		quebrou = j.exportar_estado().has("dia")
		j.free()
	r.checar("D1 f: copia quebrada (a v10 com o dia): o teste REPROVA", quebrou)


func _relogio_do_sistema() -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.dia = 5
	jogo.hora_do_dia = 250.0
	jogo.relogio_teste = T0 + 100000
	jogo.verificar_relogio()
	jogo.relogio_teste = T0  # o relogio do aparelho volta
	jogo.verificar_relogio()
	r.checar("D1: mexer no relogio do aparelho nao muda o dia nem a hora do dia",
		jogo.dia == 5 and jogo.hora_do_dia == 250.0)


# ---------------------------------------------------------------- d) no mundo de verdade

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


func _partida_no_mundo() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE


## O relogio no mundo aberto pelo script "s". Problemas.
func _erros_mundo(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	await r.process_frame
	var p := []
	if jogo.mapa_do_dia != m or not jogo.relogio_do_dia_anda():
		p.append("parado no mundo aberto")
	for painel in ["loja", "painel_quartel"]:
		m.hud.get(painel).abrir()
		if jogo.relogio_do_dia_anda():
			p.append("%s aberto: andou" % painel)
		m.hud.get(painel).fechar()
		if not jogo.relogio_do_dia_anda():
			p.append("%s fechado: parado" % painel)
	telas.trocando = true
	if jogo.relogio_do_dia_anda():
		p.append("carregando: andou")
	telas.trocando = false
	for par in [[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN, "sem foco"],
			[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED, "pausado"]]:
		jogo.notification(par[0])
		if jogo.relogio_do_dia_anda():
			p.append("%s: andou" % par[2])
		jogo.notification(par[1])
	m.heroi.desmaiado = true
	if jogo.relogio_do_dia_anda():
		p.append("desmaio: andou")
	m.heroi.desmaiado = false
	m.abrir_previa()
	if not jogo.relogio_do_dia_anda():
		p.append("previa de fundar: parado")
	m.fechar_previa()
	# o _process anda sozinho (no maximo 0,25 s por quadro) e para com a loja
	jogo.relogio_do_dia_no_process = true
	var h0: float = jogo.hora_do_dia
	for i in QUADROS:
		await r.process_frame
	var andou: float = jogo.hora_do_dia - h0
	if andou <= 0.0 or andou > PASSO * (QUADROS + 1):
		p.append("o _process andou %.3f s em %d quadros" % [andou, QUADROS])
	m.hud.loja.abrir()
	var h1: float = jogo.hora_do_dia
	for i in QUADROS:
		await r.process_frame
	if jogo.hora_do_dia != h1:
		p.append("com a loja o _process andou")
	m.hud.loja.fechar()
	jogo.relogio_do_dia_no_process = false
	# modo torre (com a vila): anda
	m.heroi.pos_mapa = Vector2(NASCIMENTO_2027)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(NASCIMENTO_2027, -1)
	if m.fundar_aqui():
		await r.process_frame
		jogo.mudar_modo_camera("torre")
		await r.process_frame
		if not jogo.relogio_do_dia_anda():
			p.append("modo torre: parado")
		jogo.mudar_modo_camera("chao")
	else:
		p.append("nao fundou")
	_fechar(m)
	if jogo.mapa_do_dia != null or jogo.relogio_do_dia_anda():
		p.append("mundo fechado: andou")
	return p


func _no_mundo() -> void:
	var p: Array = await _erros_mundo(null)
	r.checar("D1 d: no mundo o relogio anda (previa de fundar e modo torre tambem); loja, painel do quartel, \"Carregando\", sem foco, pausado e desmaio param; o _process anda ate 0,25 s por quadro; fechado o mundo, para",
		p.is_empty(), str(p))
	var copias := [
		["\treturn (hud != null and hud.painel_aberto()) or tela_desmaio != null or (heroi != null and heroi.desmaiado)",
			"\treturn tela_desmaio != null or (heroi != null and heroi.desmaiado)", "loja aberto", "anda com a loja aberta"],
		["\tJogo.mapa_do_dia = self  # lote D1: o relogio do dia so anda com o mundo aberto", "\tpass",
			"parado no mundo", "o mundo nao liga o relogio"],
	]
	for c in copias:
		var s := CopiaMapa.copia(MUNDO, "", "", [[c[0], c[1]]])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_mundo(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("D1 d: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	# o Jogo sem olhar o "Carregando" (numa copia do Jogo com o mundo de verdade aberto)
	var sj := _copia(JOGO, "\tvar carregando: bool = telas != null and bool(telas.get(\"trocando\"))", "\tvar carregando := false")
	var quebrou := false
	if sj != null:
		_partida_no_mundo()
		var m := _abrir()
		await r.process_frame
		var j := _jogo_de(sj)
		j.mapa_do_dia = m
		telas.trocando = true
		quebrou = j.relogio_do_dia_anda()
		telas.trocando = false
		j.free()
		_fechar(m)
	r.checar("D1 d: copia quebrada (anda no \"Carregando\"): o teste REPROVA", quebrou)
