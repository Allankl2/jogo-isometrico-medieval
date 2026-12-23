extends RefCounted
## Testes do lote P4: abertura (video, ou as 6 telas de texto sem ele; Pular, Voltar do
## Android, Alt+Tab, volume, faixas nos lados),
## regras do nome, tela de nome "Nome B" (placa ao vivo, Confirmar -> Comecar, trava do
## Comecar, Voltar), nome no HUD e no save, save apagado so no Comecar, telas cabendo em
## 1280x720 e 1600x720, e a prova de que os testes reprovam uma copia quebrada do jogo.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). O caminho de verdade (troca de
## cena) fica no rodar_testes.gd, no fim. Deixa a partida como achou.

const ABERTURA := preload("res://personagem/tela_abertura.tscn")
const NOME := preload("res://personagem/tela_nome.tscn")
const Nome := preload("res://personagem/nome.gd")
const Status := preload("res://personagem/status.gd")
const UiCabe := preload("res://testes/ui_cabe.gd")
const NOMES_PROIBIDOS := ["Hollowstone", "Morvane", "Bram"]  ## a abertura nao conta isso ainda
const Opcoes := preload("res://inicio/opcoes.gd")
const SEM_VIDEO := "res://assets/video/nao_existe.ogv"  ## arquivo faltando: telas de texto

var r
var jogo: Node
var mapa: Node
var save: Node
var camada: CanvasLayer


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado: Dictionary = jogo.exportar_estado()
	camada = CanvasLayer.new()
	camada.layer = 90
	r.root.add_child(camada)

	await _abertura_video()
	await _abertura_sem_video()
	await _abertura_tempo_e_pular()
	await _abertura_voltar_e_alt_tab()
	_regras_do_nome()
	await _tela_de_nome()
	await _trava_do_comecar()
	await _nome_no_hud_e_no_save()
	_apaga_so_no_comecar_e_save_antigo()
	await _cabe_na_tela()
	await _copia_quebrada_reprova()

	camada.queue_free()
	await r.process_frame
	DirAccess.remove_absolute(save.caminho_anterior())
	save.bloqueado = false
	r.root.get_node("Telas").desistir_criacao()
	jogo.aplicar_estado(guardado)
	save.salvar()
	save.estado_carga = "ok"
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico"):
			for k in jogo.construcoes:
				if k.id_unico == n.get_meta("id_unico"):
					n.dados = k
					n.barra.dados = k
	mapa.hud._atualizar_heroi()


# ---------------------------------------------------------------- ajudantes

func _nova(cena: PackedScene, script: GDScript = null) -> Control:
	var t: Control = cena.instantiate()
	if script:
		t.set_script(script)
	t.navegar = false
	camada.add_child(t)
	await r.process_frame
	return t


func _status_validos() -> Dictionary:
	var st := Status.iniciais()
	st.vigor = 6
	st.forca = 6
	st.agilidade = 3
	return st


## Abertura nova; caminho = arquivo do video (o de verdade se vazio; SEM_VIDEO: telas de texto).
func _nova_abertura(caminho := "", script: GDScript = null) -> Control:
	var t: Control = ABERTURA.instantiate()
	if script:
		t.set_script(script)
	t.navegar = false
	if caminho != "":
		t.caminho_video = caminho
	camada.add_child(t)
	await r.process_frame
	return t


func _esperar(s: float) -> void:
	await r.create_timer(s).timeout


## Toca o tempo das telas de texto em passos de 0,05 s (como quadros a 20 fps).
func _correr(t: Control, segundos: float) -> void:
	for i in roundi(segundos / 0.05):
		t.passar(0.05)


# ---------------------------------------------------------------- abertura com o video

## Pular (dois toques) e o fim do video chegando junto: termina UMA vez so?
func _abre_uma_vez(t: Control) -> bool:
	var fins := [0]
	t.terminou.connect(func(): fins[0] += 1)
	t.botao_pular.pressed.emit()
	t.botao_pular.pressed.emit()
	t.video.finished.emit()
	return fins[0] == 1 and t.acabou and t.botao_pular.disabled


## Voltar do Android no video (com ou sem um Pular junto): termina UMA vez so e para o video?
func _voltar_abre_uma_vez(t: Control, jeito: String) -> bool:
	var fins := [0]
	t.terminou.connect(func(): fins[0] += 1)
	var tocando: bool = t.modo == "video" and t.video.is_playing()
	match jeito:
		"Voltar sozinho":
			t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			return tocando and fins[0] == 1 and t.acabou and not t.video.is_playing()  # sem Pular e sem o fim do video
		"Voltar duas vezes":
			t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		"Voltar e Pular":
			t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			t.botao_pular.pressed.emit()
		_:
			t.botao_pular.pressed.emit()
			t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.video.finished.emit()  # e o fim do video chegando junto
	return tocando and fins[0] == 1 and t.acabou and not t.video.is_playing()


## Sem foco o video para (a posicao nao anda) e, com foco, continua de onde parou, sem pular.
## foi, volta: as notificacoes (Alt+Tab ou celular em segundo plano).
func _pausa_e_volta(t: Control, foi: int, volta: int) -> bool:
	await _esperar(0.2)
	t.notification(foi)
	var parado: float = t.video.stream_position
	await _esperar(0.5)
	var ok: bool = t.video.paused and t.pausada and is_equal_approx(t.video.stream_position, parado)
	t.notification(volta)
	await _esperar(0.3)
	var andou: float = t.video.stream_position - parado
	return ok and not t.video.paused and t.video.is_playing() and andou > 0.0 and andou < 1.0


func _abertura_video() -> void:
	var t: Control = await _nova_abertura()
	var fins := [0]
	t.terminou.connect(func(): fins[0] += 1)
	r.checar("abertura: toca o video da historia (uns 78 s) com o Pular; as telas de texto ficam escondidas",
		t.modo == "video" and t.video.is_playing() and t.video.get_stream_length() > 70.0 and t.quadro.visible
		and not t.frase.visible and t.botao_pular.is_visible_in_tree(), "modo %s" % t.modo)
	if t.modo != "video":
		t.queue_free()
		return
	r.checar("abertura: o som do video sai no canal Master (so o volume do aparelho)", t.video.bus == "Master")
	# as Opcoes (musica e efeitos no zero) nao mexem no volume do video
	var i_master := AudioServer.get_bus_index("Master")
	var db_antes := AudioServer.get_bus_volume_db(i_master)
	var opcoes_antes := Opcoes.carregar()
	Opcoes.aplicar({"musica": 0.0, "efeitos": 0.0, "tela_cheia": false}, true)
	var igual := is_equal_approx(AudioServer.get_bus_volume_db(i_master), db_antes) and not AudioServer.is_bus_mute(i_master)
	Opcoes.aplicar(opcoes_antes, true)
	r.checar("volume da musica e dos efeitos nas Opcoes nao mexe no som do video (vale o volume do aparelho)", igual
		and t.video.bus == AudioServer.get_bus_name(i_master))
	r.checar("video: Alt+Tab pausa o video e o som e, ao voltar, continua de onde parou (sem pular)",
		await _pausa_e_volta(t, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN))
	r.checar("video: celular em segundo plano tambem pausa e depois continua de onde parou",
		await _pausa_e_volta(t, Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED))
	r.checar("video: depois das pausas nada terminou sozinho", fins[0] == 0 and not t.acabou)
	t.queue_free()

	# Voltar do Android = Pular (sozinho, duas vezes, e junto com o Pular nas duas ordens)
	for jeito in ["Voltar sozinho", "Voltar duas vezes", "Voltar e Pular", "Pular e Voltar"]:
		t = await _nova_abertura()
		await _esperar(0.2)
		r.checar("video: Voltar do Android faz o mesmo que o Pular (%s): abre o nome UMA vez so e o video para" % jeito,
			_voltar_abre_uma_vez(t, jeito), "modo %s" % t.modo)
		t.queue_free()

	# pelo Pular (dois toques e o fim chegando junto)
	t = await _nova_abertura()
	await _esperar(0.3)
	r.checar("video: Pular com dois toques rapidos (e o fim do video junto) vai para o nome UMA vez so, e o video para",
		_abre_uma_vez(t) and not t.video.is_playing())
	t.queue_free()

	# pelo fim do video
	t = await _nova_abertura()
	fins[0] = 0
	t.terminou.connect(func(): fins[0] += 1)
	t.video.stream_position = t.video.get_stream_length() - 0.4
	for i in 40:
		await _esperar(0.1)
		if t.acabou:
			break
	r.checar("video: no fim do video vai para o nome sozinho, uma vez so", fins[0] == 1 and t.acabou
		and t.botao_pular.disabled)
	t.pular()
	t.video.finished.emit()
	await _esperar(0.2)
	r.checar("depois do fim, nem o Pular nem outro fim abrem o nome de novo", fins[0] == 1)
	t.queue_free()

	# Pular no ultimo segundo
	t = await _nova_abertura()
	fins[0] = 0
	t.terminou.connect(func(): fins[0] += 1)
	t.video.stream_position = t.video.get_stream_length() - 0.9
	await _esperar(0.4)
	var tocando: bool = t.video.is_playing() and not t.acabou
	t.botao_pular.pressed.emit()
	await _esperar(1.2)  # o fim do video (que ja nao vem: o Pular parou o video)
	t.video.finished.emit()  # e se viesse mesmo assim
	r.checar("Pular no ultimo segundo do video: abre o nome uma vez so", tocando and fins[0] == 1
		and not t.video.is_playing())
	t.queue_free()

	# faixas nos lados em 1600x720; cheio em 1280x720
	t = await _nova_abertura()
	t.set_anchors_preset(Control.PRESET_TOP_LEFT)
	t.position = Vector2.ZERO
	for lado: Vector2 in [Vector2(1280, 720), Vector2(1600, 720)]:
		t.size = lado
		await r.process_frame
		await r.process_frame
		var area := Rect2(t.global_position, lado)
		var vr: Rect2 = t.video.get_global_rect()
		var faixa: float = (lado.x - 1280.0) / 2.0
		var esperado := Rect2(t.global_position + Vector2(faixa, 0), Vector2(1280, 720))
		var p: Array = UiCabe.problemas(t, area) + UiCabe.botoes_pequenos(t)
		var pr: Rect2 = t.botao_pular.get_global_rect()
		r.checar("video %dx%d: %s, sem esticar nem cortar (16:9 inteiro); Pular de 80 px dentro da tela" % [lado.x,
			lado.y, "cheio" if faixa == 0.0 else "faixas pretas de %d px nos lados" % faixa],
			vr.position.is_equal_approx(esperado.position) and vr.size.is_equal_approx(esperado.size) and p.is_empty()
			and area.encloses(pr), "%s %s" % [vr, p])
		r.checar("video %dx%d: o Pular fica no canto de cima a direita, longe da legenda (embaixo do video)" % [lado.x, lado.y],
			pr.end.y <= area.position.y + area.size.y * 0.25 and pr.end.x >= area.end.x - t.MARGEM - 1.0, str(pr))
	t.queue_free()
	await r.process_frame


## Arquivo do video faltando ou estragado: as telas de texto, sem travar.
func _abertura_sem_video() -> void:
	var vazio := "user://video_teste_vazio.ogv"
	var lixo := "user://video_teste_lixo.ogv"
	var f := FileAccess.open(vazio, FileAccess.WRITE)
	f.close()
	f = FileAccess.open(lixo, FileAccess.WRITE)
	var bytes := PackedByteArray()
	for i in 8192:
		bytes.append((i * 37 + 11) % 256)
	f.store_buffer(bytes)
	f.close()
	for caso in [["faltando", SEM_VIDEO], ["vazio", vazio], ["estragado (nao e video)", lixo]]:
		var t: Control = await _nova_abertura(caso[1])
		var fins := [0]
		t.terminou.connect(func(): fins[0] += 1)
		var ok: bool = t.modo == "texto" and t.frase.visible and not t.quadro.visible and not t.video.is_playing() \
			and t.frase.text == t.FRASES[0] and t.botao_pular.anchor_top == 1.0  # Pular no canto de baixo
		_correr(t, 6.0)
		ok = ok and t.tela == 1
		t.pular()
		t.pular()
		r.checar("video %s: mostra as telas de texto no lugar (andam e o Pular abre o nome uma vez), sem travar" % caso[0],
			ok and fins[0] == 1, "modo %s" % t.modo)
		t.queue_free()
	DirAccess.remove_absolute(vazio)
	DirAccess.remove_absolute(lixo)
	await r.process_frame


# ---------------------------------------------------------------- 1) telas de texto: 6 telas e Pular

func _abertura_tempo_e_pular() -> void:
	var t: Control = await _nova_abertura(SEM_VIDEO)
	var fins := [0]
	t.terminou.connect(func(): fins[0] += 1)
	r.checar("abertura: 6 telas de uns 6 s (5 frases e a tela preta do fim)", t.FRASES.size() == 6
		and is_equal_approx(t.TEMPO_TELA, 6.0) and t.FRASES[5] == "" and t.FRASES[4] == "Tudo ficou escuro…")
	var cita := []
	for f in t.FRASES:
		for proibido in NOMES_PROIBIDOS:
			if proibido.to_lower() in f.to_lower():
				cita.append(proibido)
	r.checar("as frases nao citam Hollowstone, Morvane nem Bram", cita.is_empty(), str(cita))
	var telas_vistas := [t.tela]
	var textos := [t.frase.text]
	for i in 5:
		_correr(t, 6.0)
		telas_vistas.append(t.tela)
		textos.append(t.frase.text)
	r.checar("cada tela fica 6 s e passa para a seguinte (0 a 5), cada uma com a sua frase",
		telas_vistas == [0, 1, 2, 3, 4, 5] and textos == Array(t.FRASES) and fins[0] == 0, str(telas_vistas))
	_correr(t, 2.0)
	r.checar("a frase aparece e some devagar (no meio da tela fica inteira)", is_equal_approx(t.frase.modulate.a, 1.0)
		or t.FRASES[t.tela] == "")
	_correr(t, 4.5)
	r.checar("no fim da tela preta termina sozinha, uma vez so (vai para o nome)", fins[0] == 1 and t.acabou)
	_correr(t, 20.0)
	t.pular()
	r.checar("depois de terminar, nem o tempo nem o Pular terminam de novo", fins[0] == 1)
	t.queue_free()

	t = await _nova_abertura(SEM_VIDEO)
	fins[0] = 0
	t.terminou.connect(func(): fins[0] += 1)
	_correr(t, 7.0)
	t.botao_pular.pressed.emit()
	t.botao_pular.pressed.emit()  # dois toques rapidos
	r.checar("Pular (na 2a tela) vai direto para o nome; dois toques rapidos terminam UMA vez so",
		fins[0] == 1 and t.acabou and t.tela == 1 and t.botao_pular.disabled)
	_correr(t, 40.0)
	r.checar("depois do Pular o tempo nao anda mais (nao pula telas nem termina de novo)", t.tela == 1 and fins[0] == 1)
	t.queue_free()
	await r.process_frame


# ---------------------------------------------------------------- 2) Voltar do Android e Alt+Tab

func _abertura_voltar_e_alt_tab() -> void:
	var t: Control = await _nova_abertura(SEM_VIDEO)
	var fins := [0]
	t.terminou.connect(func(): fins[0] += 1)
	_correr(t, 3.0)
	t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	r.checar("abertura: Voltar do Android nao pula tela, nao termina e nao trava (o tempo continua)",
		t.tela == 0 and fins[0] == 0 and not t.acabou)
	_correr(t, 3.5)
	r.checar("depois do Voltar a abertura segue normal (passou para a 2a tela)", t.tela == 1)
	var antes: float = t.tempo_na_tela
	t.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # Alt+Tab
	_correr(t, 30.0)
	r.checar("Alt+Tab: sem foco o tempo para (nao pula telas enquanto o jogador nao ve)", t.tela == 1
		and is_equal_approx(t.tempo_na_tela, antes) and fins[0] == 0 and t.pausada)
	t.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_correr(t, 1.0)
	r.checar("voltando ao jogo a abertura continua de onde parou (nao travou)", t.tela == 1
		and t.tempo_na_tela > antes and not t.pausada)
	t.notification(Node.NOTIFICATION_APPLICATION_PAUSED)  # celular em segundo plano
	_correr(t, 30.0)
	t.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	r.checar("celular em segundo plano: tambem para e depois continua", t.tela == 1 and not t.pausada)
	t.passar(60.0)  # um quadro enorme (janela presa por um minuto)
	r.checar("um quadro muito longo conta no maximo %.1f s (nao pula varias telas de uma vez)" % t.PASSO_MAXIMO,
		t.tela == 1 or (t.tela == 2 and t.tempo_na_tela < 0.2))
	t.botao_pular.pressed.emit()
	r.checar("e o Pular continua funcionando", fins[0] == 1)
	t.queue_free()
	await r.process_frame


# ---------------------------------------------------------------- 3) regras do nome

func _regras_do_nome() -> void:
	var bons := ["Jo", "José", "Ana Maria", "Jean-Luc", "ÇÃÕ", "Ícaro", "Doze letras", "abcdefghijkl", "  Lia  "]
	var ruins := ["", "A", "  ", "            ", "--", "- -", " a", "Ana1", "R2D2", "Ana!", "abcdefghijklm", "a😀"]
	var errados := []
	for n in bons:
		if not Nome.valido(n):
			errados.append("recusou " + n)
	for n in ruins:
		if Nome.valido(n):
			errados.append("aceitou " + n)
	r.checar("nome: 2 a 12, com acento, espaco e hifen; so espacos, numero, simbolo, emoji e 13+ recusados",
		errados.is_empty(), str(errados))
	r.checar("nome: o que nao vale nem entra no campo (numero, simbolo, emoji) e corta em 12",
		Nome.filtrar("Ana1!") == "Ana" and Nome.filtrar("a😀b") == "ab" and Nome.filtrar("abcdefghijklmnop") == "abcdefghijkl"
		and Nome.filtrar("Jean-Luc é") == "Jean-Luc é")
	r.checar("nome guardado sem os espacos das pontas", Nome.limpo("  Lia  ") == "Lia")


# ---------------------------------------------------------------- tela de nome

func _tela_de_nome() -> void:
	var t: Control = await _nova(NOME)
	r.checar("tela de nome: comeca vazia, placa \"???\", Confirmar desligado e dica de 2 letras",
		t.campo.text == "" and t.placa_nome.text == "???" and t.botao.text == "Confirmar" and t.botao.disabled
		and t.dica.text == t.TEXTO_FALTA and t.contagem.text == "0/12")
	r.checar("herói da tela de nome: o heroi de cima parado de frente (parado_baixo), aumentado 4x (256x256), sem filtro (pixel art)",
		t.heroi.custom_minimum_size == Vector2(256, 256) and t.heroi.texture != null
		and t.heroi.texture == load("res://heroi/heroi_cima.tres").get_frame_texture("parado_baixo", 0)
		and t.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR)
	var tela_fonte := FileAccess.get_file_as_string("res://personagem/tela_nome.gd")
	r.checar("QA: a placa fica a uns 14 px do cabelo do heroi (entre 10 e 18), como antes", absf(_espaco_ate_o_cabelo(t) - 14.0) <= 4.0,
		str(_espaco_ate_o_cabelo(t)))
	var longe := GDScript.new()
	longe.source_code = tela_fonte.replace("const ESPACO_PLACA := -42", "const ESPACO_PLACA := 6")
	if longe.source_code != tela_fonte and longe.reload() == OK:
		var tl: Control = await _nova(NOME, longe)
		r.checar("copia quebrada (placa a 62 px, o espaco de antes do ajuste): o teste REPROVA", absf(_espaco_ate_o_cabelo(tl) - 14.0) > 4.0,
			str(_espaco_ate_o_cabelo(tl)))
		tl.queue_free()
	else:
		r.checar("copia quebrada da placa compila (teste valido)", false)
	var tamanho_antes: Vector2i = r.root.size
	var cortes := []
	for tam in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = tam
		await r.process_frame
		t._posicionar()
		var tela_r := Rect2(Vector2.ZERO, t.get_viewport_rect().size)
		for c in [t.placa.get_child(0), t.heroi, t.painel]:
			if not tela_r.encloses((c as Control).get_global_rect()):
				cortes.append("%s em %s" % [c.name, tam])
	r.root.size = tamanho_antes
	await r.process_frame
	t._posicionar()
	r.checar("tela de nome em 1280x720 e 1600x720: placa, heroi e painel inteiros na tela", cortes.is_empty(), str(cortes))
	t.escrever("Allan")
	r.checar("contador de letras: \"Allan\" mostra 5/12", t.contagem.text == "5/12", t.contagem.text)
	t.escrever("   ")
	r.checar("nome so de espacos: Confirmar continua desligado", t.botao.disabled)
	t.apertar()
	r.checar("... e apertar mesmo assim nao confirma", not t.confirmado)
	t.escrever("Zé")
	r.checar("placa do nome ao vivo: mostra o que esta escrito", t.placa_nome.text == "Zé" and not t.botao.disabled
		and t.contagem.text == "2/12")
	t.escrever("Zé1!😀")
	r.checar("numero, simbolo e emoji nem entram no campo", t.campo.text == "Zé")
	t.escrever("abcdefghijklmnop")
	r.checar("passou de 12: corta em 12", t.campo.text == "abcdefghijkl" and t.contagem.text == "12/12")
	t.escrever("Jean-Luc")
	t.botao.pressed.emit()
	r.checar("Confirmar com nome bom vira Comecar (\"Nome guardado...\"), ainda sem comecar",
		t.confirmado and t.botao.text == "Começar" and t.dica.text == t.TEXTO_CONFIRMADO and not t._comecou)
	t.escrever("Jean-Lu")
	r.checar("editar o nome depois de confirmar volta para o Confirmar", not t.confirmado and t.botao.text == "Confirmar")
	var voltas := [0]
	t.voltou.connect(func(): voltas[0] += 1)
	var arquivo := FileAccess.get_file_as_string(save.caminho) if FileAccess.file_exists(save.caminho) else ""
	var estado := JSON.stringify(jogo.exportar_estado())
	t.botao_voltar.pressed.emit()
	r.checar("Voltar da tela de nome avisa (volta um passo) e nao mexe no Jogo nem no save", voltas[0] == 1
		and JSON.stringify(jogo.exportar_estado()) == estado
		and (FileAccess.get_file_as_string(save.caminho) if FileAccess.file_exists(save.caminho) else "") == arquivo)
	t.queue_free()
	await r.process_frame


# ---------------------------------------------------------------- 5) trava do Comecar

## true se dois toques rapidos no Comecar comecam UMA vez so (um heroi so).
func _comeca_uma_vez(t: Control) -> bool:
	var vezes := [0]
	t.comecou.connect(func(_n): vezes[0] += 1)
	t.escrever("Lia")
	t.botao.pressed.emit()   # Confirmar
	t.botao.pressed.emit()   # Comecar
	t.botao.pressed.emit()   # toque a mais
	t.apertar()
	t.comecar()
	return vezes[0] == 1


func _trava_do_comecar() -> void:
	var t: Control = await _nova(NOME)
	r.checar("Comecar travado: tres toques rapidos comecam UMA vez so (um heroi so)", _comeca_uma_vez(t)
		and t.botao.disabled and not t.campo.editable)
	var voltas := [0]
	t.voltou.connect(func(): voltas[0] += 1)
	t.voltar()
	r.checar("depois do Comecar o Voltar nao faz nada", voltas[0] == 0)
	t.queue_free()
	await r.process_frame


# ---------------------------------------------------------------- 3) nome no HUD e no save

func _nome_no_hud_e_no_save() -> void:
	jogo.novo_jogo()
	mapa.hud._atualizar_heroi()
	r.checar("sem nome (antes da criacao) o HUD nao mostra nome", not mapa.hud.nome_heroi.visible)
	r.checar("concluir com nome ruim nao muda nada", not jogo.concluir_personagem(" ", _status_validos())
		and jogo.nome_heroi() == "" and not jogo.personagem.criado)
	jogo.concluir_personagem("  Ána-Luísa ", _status_validos())
	r.checar("o nome aparece no HUD, ao lado do retrato", mapa.hud.nome_heroi.visible
		and mapa.hud.nome_heroi.text == "Ána-Luísa" and mapa.hud.nome_heroi.get_parent() == mapa.hud.heroi_info)
	# o nome mais largo (12 letras W) cabe no topo do HUD, sem cobrir nada, nas duas telas
	var tamanho_antes: Vector2i = r.root.size
	var largo := "WWWWWWWWWWWW"
	jogo.personagem.nome = largo
	jogo.mudar_modo_camera("torre")
	jogo.mudar_modo_camera("chao")  # o HUD do chao (retrato, nome e vida)
	mapa.hud._atualizar_heroi()
	for lado in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = lado
		for i in 3:
			await r.process_frame
		var area := Rect2(Vector2.ZERO, Vector2(lado))
		var nome_r: Rect2 = UiCabe.retangulo_texto(mapa.hud.nome_heroi, mapa.hud.nome_heroi.size.x)
		nome_r.position += mapa.hud.nome_heroi.global_position
		var cobre := []
		for outro in [mapa.hud.vida, mapa.hud.nivel_castelo, mapa.hud.selo, mapa.hud.saque]:
			if outro.is_visible_in_tree() and nome_r.intersects(outro.get_global_rect()):
				cobre.append(outro.name)
		var p: Array = UiCabe.problemas(mapa.hud, area)
		r.checar("HUD %dx%d: o nome mais largo (12 letras) cabe inteiro, sem cobrir a vida nem os selos" % [lado.x, lado.y],
			mapa.hud.nome_heroi.is_visible_in_tree() and area.encloses(nome_r) and cobre.is_empty() and p.is_empty()
			and mapa.hud.nome_heroi.text == largo,
			"%s cobre %s %s" % [nome_r, cobre, p])
	r.root.size = tamanho_antes
	jogo.personagem.nome = "Ána-Luísa"
	mapa.hud._atualizar_heroi()
	save.bloqueado = false
	save.salvar()
	jogo.novo_jogo()
	save.carregar()
	r.checar("o nome (com acento e hifen) fica depois de fechar e abrir o jogo",
		save.estado_carga == "ok" and jogo.nome_heroi() == "Ána-Luísa" and jogo.personagem.criado)
	mapa.hud._atualizar_heroi()
	r.checar("... e o HUD mostra o nome carregado", mapa.hud.nome_heroi.text == "Ána-Luísa")
	var texto := FileAccess.get_file_as_string(save.caminho)
	var d = JSON.parse_string(texto)
	d.personagem.nome = "X"
	d.recursos.ouro = 5151
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	save.carregar()
	r.checar("save com personagem criado e nome que nao serve: abre (base inteira) e pede o nome uma vez",
		save.estado_carga == "ok" and jogo.recursos.ouro == 5151 and jogo.nome_heroi() == "" and not jogo.personagem.criado
		and Status.validos(jogo.personagem.status) and jogo.falta_na_criacao() == "nome")
	d.personagem.nome = ""
	f = FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	save.carregar()
	r.checar("... e com nome vazio tambem (abre e pede so o nome)", save.estado_carga == "ok"
		and jogo.recursos.ouro == 5151 and jogo.falta_na_criacao() == "nome")
	f = FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	save.carregar()


# ---------------------------------------------------------------- 4) e 6) save so no Comecar

## Testa o Telas "t" (o de verdade ou uma copia): num Novo jogo, o Seguir e o Voltar do nome
## nao mexem no save; o Comecar guarda save.anterior.json e comeca do zero com o nome.
func _apaga_so_no_comecar(t: Node) -> bool:
	jogo.novo_jogo()
	jogo.recursos.ouro = 4321
	save.bloqueado = false
	save.salvar()
	DirAccess.remove_absolute(save.caminho_anterior())
	var texto := FileAccess.get_file_as_string(save.caminho)
	t.novo_pendente = true
	t.criando = true
	t._destino_criacao = "base"
	var ok := true
	ok = ok and t.concluir_status(_status_validos()) == "abertura"
	ok = ok and FileAccess.get_file_as_string(save.caminho) == texto and not FileAccess.file_exists(save.caminho_anterior())
	ok = ok and jogo.recursos.ouro == 4321 and not save.tem_mudanca()
	ok = ok and t.status_para_mostrar() == _status_validos()  # Voltar do nome: status como estavam
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # "fechou o jogo" no meio do nome
	ok = ok and FileAccess.get_file_as_string(save.caminho) == texto
	ok = ok and t.concluir_nome("Bia") == "base"
	ok = ok and FileAccess.get_file_as_string(save.caminho_anterior()) == texto
	var arquivo := FileAccess.get_file_as_string(save.caminho)
	var novo = JSON.parse_string(arquivo) if arquivo.begins_with("{") else null
	ok = ok and novo is Dictionary and novo.personagem.nome == "Bia" and novo.personagem.criado == true
	ok = ok and int(novo.recursos.ouro) == jogo.RECURSOS_INICIAIS.ouro and not t.novo_pendente
	return ok


func _apaga_so_no_comecar_e_save_antigo() -> void:
	var telas: Node = r.root.get_node("Telas")
	r.checar("Novo jogo: Seguir, Voltar do nome e fechar o jogo nao mexem no save; so o Comecar apaga (com backup)",
		_apaga_so_no_comecar(telas))
	# 6) save antigo (sem criacao): status -> nome (sem abertura), base inteira
	jogo.novo_jogo()
	jogo.recursos.ouro = 999
	jogo.adicionar_construcao("fazenda", Vector2i(26, 26), true)
	var do_p3 := _status_validos()
	do_p3.forca = 3
	do_p3.labia = 4
	jogo.personagem.status = do_p3  # save do P3: status escolhidos, mas sem nome (criado false)
	save.salvar()
	DirAccess.remove_absolute(save.caminho_anterior())
	var antes: Dictionary = jogo.exportar_estado()
	telas.novo_pendente = false
	telas.criando = true
	telas.status_escolhido = {}
	r.checar("save antigo: a tela de status abre com os status que ele ja tinha", telas.status_para_mostrar() == do_p3)
	var proxima: String = telas.concluir_status(_status_validos())
	r.checar("save antigo: o Seguir vai direto para o nome (sem abertura)", proxima == "nome")
	var destino: String = telas.concluir_nome("Caio")
	var depois: Dictionary = jogo.exportar_estado()
	var iguais := true
	for k in ["recursos", "construcoes", "removidos", "fila", "exercito", "proximo_id"]:
		if JSON.stringify(depois[k]) != JSON.stringify(antes[k]):
			iguais = false
	r.checar("save antigo: no Comecar a base fica inteira (recursos, construcoes...), sem apagar nada, com nome e criado",
		destino == "base" and iguais and jogo.recursos.ouro == 999 and jogo.nome_heroi() == "Caio" and jogo.personagem.criado
		and not FileAccess.file_exists(save.caminho_anterior()) and jogo.personagem.status == _status_validos())


# ---------------------------------------------------------------- 7) cabe na tela

func _cabe_na_tela() -> void:
	for cena in [ABERTURA, NOME]:
		var t: Control
		if cena == ABERTURA:
			t = await _nova_abertura(SEM_VIDEO)  # telas de texto (a frase precisa caber)
		else:
			t = await _nova(cena)
		var nome_tela := "abertura" if cena == ABERTURA else "tela de nome"
		t.set_anchors_preset(Control.PRESET_TOP_LEFT)
		for lado in [Vector2(1280, 720), Vector2(1600, 720)]:
			var casos: Array = [0, 4] if cena == ABERTURA else ["", "abcdefghijkl", "WWWWWWWWWWWW"]
			for caso in casos:
				if cena == ABERTURA:
					t.tela = caso
					t.tempo_na_tela = 3.0
					t._mostrar()
				else:
					t.escrever(caso)
				t.position = Vector2.ZERO
				t.size = lado
				await r.process_frame
				await r.process_frame
				if cena == NOME:
					t._posicionar()
					await r.process_frame
				var area := Rect2(t.global_position, lado)
				var p: Array = UiCabe.problemas(t, area)
				var sob: Array = UiCabe.sobrepostos(t)
				var pequenos: Array = UiCabe.botoes_pequenos(t)
				var extra := true
				var motivo := ""
				if cena == ABERTURA:
					var fr: Rect2 = UiCabe.retangulo_texto(t.frase, t.frase.size.x)
					fr.position += t.frase.global_position
					extra = area.encloses(fr) and area.encloses(t.botao_pular.get_global_rect())
					motivo = "frase %s" % fr
				else:
					var pl: Rect2 = t.placa.get_global_rect()
					extra = (area.encloses(pl) and not pl.intersects(t.painel.get_global_rect())
						and not pl.intersects(t.botao_voltar.get_global_rect()) and t.botao_voltar.is_visible_in_tree()
						and area.encloses(t.botao_voltar.get_global_rect()) and area.encloses(t.painel.get_global_rect()))
					motivo = "placa %s painel %s" % [pl, t.painel.get_global_rect()]
				r.checar("%s %dx%d (%s): tudo cabe, nada cortado nem por cima, botoes de 80 px%s" % [nome_tela, lado.x,
					lado.y, str(caso), ", Voltar visivel" if cena == NOME else ""],
					p.is_empty() and sob.is_empty() and pequenos.is_empty() and extra, str(p + sob + pequenos) + " " + motivo)
		t.queue_free()
		await r.process_frame


# ---------------------------------------------------------------- 8) copia quebrada reprova

## Copia de um script com um trecho trocado (para provar que os testes pegam o defeito).
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	if s.reload() != OK:
		return null
	return s


func _copia_quebrada_reprova() -> void:
	# a) o Telas apagando o save no Seguir da status (como era antes do P4)
	var s := _copia("res://autoload/telas.gd", "	status_escolhido = status.duplicate()\n",
		"	status_escolhido = status.duplicate()\n	if novo_pendente:\n		Save.apagar_e_recomecar()\n")
	var copia: Node = s.new() if s else null
	r.checar("copia quebrada do Telas (apaga o save no Seguir): o teste do save REPROVA",
		copia != null and not _apaga_so_no_comecar(copia))
	if copia:
		copia.free()
	# b) o Telas sem apagar no Comecar
	s = _copia("res://autoload/telas.gd", "	if novo_pendente:\n		Save.apagar_e_recomecar()\n		novo_pendente = false\n", "")
	copia = s.new() if s else null
	r.checar("copia quebrada do Telas (nao apaga no Comecar): o teste do save REPROVA",
		copia != null and not _apaga_so_no_comecar(copia))
	if copia:
		copia.free()
	r.checar("e o Telas de verdade passa no mesmo teste", _apaga_so_no_comecar(r.root.get_node("Telas")))
	# c) a tela de nome sem a trava do Comecar
	s = _copia("res://personagem/tela_nome.gd",
		"	if _comecou or not confirmado or not Nome.valido(campo.text):\n		return\n	_comecou = true\n",
		"	if not confirmado or not Nome.valido(campo.text):\n		return\n")
	if s == null:
		r.checar("copia quebrada da tela de nome (sem trava) montada", false)
		return
	var t: Control = await _nova(NOME, s)
	r.checar("copia quebrada da tela de nome (sem trava no Comecar): o teste dos dois toques REPROVA",
		not _comeca_uma_vez(t))
	t.queue_free()
	t = await _nova(NOME)
	r.checar("e a tela de nome de verdade passa no mesmo teste", _comeca_uma_vez(t))
	t.queue_free()
	await r.process_frame
	# d) a abertura sem a trava do "abre uma vez so"
	s = _copia("res://personagem/tela_abertura.gd", "	if acabou:\n		return\n	acabou = true\n", "	acabou = true\n")
	if s == null:
		r.checar("copia quebrada da abertura (sem trava) montada", false)
		return
	t = await _nova_abertura("", s)
	r.checar("copia quebrada da abertura (sem trava): o teste do \"abre o nome uma vez so\" REPROVA",
		t.modo == "video" and not _abre_uma_vez(t))
	t.queue_free()
	t = await _nova_abertura()
	r.checar("e a abertura de verdade passa no mesmo teste", _abre_uma_vez(t))
	t.queue_free()
	# f) o Voltar do Android terminando sem passar pela trava do Pular
	s = _copia("res://personagem/tela_abertura.gd", "	if modo == \"video\":\n		pular()\n", "	if modo == \"video\":\n		terminou.emit()\n")
	if s == null:
		r.checar("copia quebrada da abertura (Voltar sem trava) montada", false)
		return
	for jeito in ["Voltar duas vezes", "Voltar e Pular"]:
		t = await _nova_abertura("", s)
		await _esperar(0.2)
		r.checar("copia quebrada da abertura (Voltar sem trava): o teste do Voltar (%s) REPROVA" % jeito,
			t.modo == "video" and not _voltar_abre_uma_vez(t, jeito))
		t.queue_free()
	t = await _nova_abertura()
	await _esperar(0.2)
	r.checar("e a abertura de verdade passa no mesmo teste", _voltar_abre_uma_vez(t, "Voltar e Pular"))
	t.queue_free()
	# g) a abertura com o Voltar sem fazer nada no video (como era antes)
	s = _copia("res://personagem/tela_abertura.gd", "func voltar() -> void:\n	if modo == \"video\":\n		pular()\n",
		"func voltar() -> void:\n	pass\n")
	if s == null:
		r.checar("copia quebrada da abertura (Voltar parado) montada", false)
		return
	t = await _nova_abertura("", s)
	await _esperar(0.2)
	r.checar("copia quebrada da abertura (Voltar nao faz nada): o teste do Voltar sozinho REPROVA",
		t.modo == "video" and not _voltar_abre_uma_vez(t, "Voltar sozinho"))
	t.queue_free()
	# e) a abertura sem pausar o video
	s = _copia("res://personagem/tela_abertura.gd", "		video.paused = p\n", "		pass\n")
	if s == null:
		r.checar("copia quebrada da abertura (sem pausa) montada", false)
		return
	t = await _nova_abertura("", s)
	r.checar("copia quebrada da abertura (nao pausa o video): o teste do Alt+Tab REPROVA",
		t.modo == "video" and not await _pausa_e_volta(t, Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
		Node.NOTIFICATION_APPLICATION_FOCUS_IN))
	t.queue_free()
	t = await _nova_abertura()
	r.checar("e a abertura de verdade passa no mesmo teste", await _pausa_e_volta(t,
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN))
	t.queue_free()
	await r.process_frame


## Px entre o fim da placa do nome e o primeiro pixel pintado do heroi (o cabelo).
func _espaco_ate_o_cabelo(t: Control) -> float:
	var caixa: Control = t.placa.get_child(0)
	var img: Image = t.heroi.texture.get_image()
	var cabelo: float = t.heroi.get_global_rect().position.y + img.get_used_rect().position.y * t.ESCALA_HEROI
	return cabelo - caixa.get_global_rect().end.y
