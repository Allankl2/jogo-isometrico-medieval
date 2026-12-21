extends RefCounted
## Testes do lote P3: a tela de status "Status A" (12 brasas, 6 status de 1 a 6, painel do
## status escolhido, Recomecar e Seguir). Chamado por rodar_testes.gd: rodar(r, jogo).
## A tela e criada numa camada por cima de tudo e tirada no fim; a partida volta como era.

const CENA := preload("res://personagem/tela_status.tscn")
const Status := preload("res://personagem/status.gd")

var r
var jogo: Node
var tela: Control
var camada: CanvasLayer


func rodar(executor, j: Node) -> void:
	r = executor
	jogo = j
	var guardado := {"personagem": jogo.personagem.duplicate(true), "heroi": jogo.heroi.duplicate(true)}
	camada = CanvasLayer.new()
	camada.layer = 90
	r.root.add_child(camada)
	tela = CENA.instantiate()
	camada.add_child(tela)
	await r.process_frame

	_comeco()
	_mais_e_menos()
	_limites_e_toques_rapidos()
	_painel()
	await _seguir_e_recomecar()
	await _cabe_na_tela()

	camada.queue_free()
	await r.process_frame
	jogo.personagem = guardado.personagem
	jogo.heroi = guardado.heroi
	jogo.marcar_mudanca()


func _comeco() -> void:
	var acesas: int = tela.brasas.filter(func(b): return b.color == tela.COR_BRASA).size()
	r.checar("tela de status: comeca com os 6 status em 1 e as 12 brasas acesas", tela.valores == Status.iniciais()
		and tela.sobra() == 12 and tela.brasas.size() == 12 and acesas == 12 and tela.sobra_texto.text == "12")
	r.checar("Seguir escondido; no lugar, \"Faltam 12 brasas\" desligado", not tela.botao_seguir.visible
		and tela.botao_faltam.visible and tela.botao_faltam.disabled and tela.botao_faltam.text == "Faltam 12 brasas")
	r.checar("retrato do heroi novo aumentado 5x (240), sem filtro", tela.retrato.custom_minimum_size == Vector2(240, 240)
		and tela.retrato.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var l: Dictionary = tela.linhas["forca"]
	r.checar("status em 1: - desligado, + ligado, 1 quadradinho aceso (a base)", l.menos.disabled and not l.mais.disabled
		and l.pips[0].color == tela.COR_PIP_BASE and l.pips[1].color == tela.COR_PIP_VAZIO)


func _mais_e_menos() -> void:
	var l: Dictionary = tela.linhas["vigor"]
	l.mais.pressed.emit()
	r.checar("+ no Vigor: vale 2, sobram 11 brasas (uma apaga) e o Vigor fica escolhido", tela.valores.vigor == 2
		and tela.sobra() == 11 and tela.brasas[11].color == tela.COR_BRASA_APAGADA and tela.selecionado == "vigor"
		and l.valor.text == "2" and l.pips[1].color == tela.COR_OURO)
	l.menos.pressed.emit()
	r.checar("- no Vigor: volta a 1 e a 12 brasas", tela.valores.vigor == 1 and tela.sobra() == 12)
	r.checar("\"Falta 1 brasa\" no singular", _com_sobra(1) and tela.botao_faltam.text == "Falta 1 brasa")
	tela.recomecar()


## Deixa a tela com "sobra" brasas livres (gastando nas primeiras linhas).
func _com_sobra(sobra: int) -> bool:
	tela.recomecar()
	var gastar := 12 - sobra
	for n in Status.NOMES:
		while gastar > 0 and tela.valores[n] < Status.MAXIMO:
			tela.mais(n)
			gastar -= 1
	return tela.sobra() == sobra


func _limites_e_toques_rapidos() -> void:
	tela.recomecar()
	var l: Dictionary = tela.linhas["forca"]
	for i in 8:  # toques rapidos a mais
		l.mais.pressed.emit()
	r.checar("nao passa de 6: 8 toques rapidos no + da Forca param em 6 (5 brasas) e o + desliga",
		tela.valores.forca == 6 and tela.sobra() == 7 and l.mais.disabled and tela.sel_nivel.text == "nível 6 de 6")
	for i in 8:
		l.menos.pressed.emit()
	r.checar("nao fica abaixo de 1: 8 toques no - param em 1 e o - desliga", tela.valores.forca == 1 and l.menos.disabled
		and tela.sobra() == 12)
	_com_sobra(0)
	var vazio := ""
	for n in Status.NOMES:
		if tela.valores[n] < Status.MAXIMO:
			vazio = n
	var lv: Dictionary = tela.linhas[vazio]
	lv.mais.pressed.emit()
	lv.mais.pressed.emit()
	r.checar("sem brasa: o + desliga e toques a mais nao gastam brasa que nao existe", tela.sobra() == 0
		and lv.mais.disabled and tela.valores[vazio] == 1, "%s=%d sobra %d" % [vazio, tela.valores[vazio], tela.sobra()])
	var soma := 0
	for n in tela.valores:
		soma += tela.valores[n]
	r.checar("nunca usa mais que 12 brasas (soma dos status = 18)", soma == 18)
	tela.recomecar()


func _painel() -> void:
	var erros := []
	for n in Status.NOMES:
		tela.linhas[n].nome.pressed.emit()
		var t: Array = tela.TEXTOS[n]
		var tag: String = tela.TEXTO_JA_VALE if t[2] else t[3]
		if tela.selecionado != n or tela.sel_nome.text != t[0] or tela.sel_texto.text != t[1] or tela.sel_tag.text != tag:
			erros.append(n)
	r.checar("tocar em cada status abre a explicacao dele (nome, texto do canvas e quando vale)", erros.is_empty(),
		str(erros))
	tela.linhas["forca"].nome.pressed.emit()
	r.checar("Forca, Vigor e Agilidade: \"Já vale no começo\"; Inteligencia: \"Vale quando chegar a magia\"",
		tela.sel_tag.text == "Já vale no começo" and tela.TEXTOS.inteligencia[3] == "Vale quando chegar a magia"
		and tela.TEXTOS.labia[3] == "Vale quando chegar o porteiro")


func _seguir_e_recomecar() -> void:
	tela.recomecar()
	var avisos := []
	var ouvir := func(s): avisos.append(s)
	tela.terminou.connect(ouvir)
	tela.seguir()
	r.checar("Seguir com brasas sobrando nao faz nada", avisos.is_empty())
	_com_sobra(0)
	r.checar("12 brasas usadas: aparece o Seguir (e some o \"Faltam\")", tela.botao_seguir.visible
		and not tela.botao_faltam.visible and tela.sobra_texto.text == "0")
	var escolhidos: Dictionary = tela.valores.duplicate()
	tela.botao_seguir.pressed.emit()
	tela.botao_seguir.pressed.emit()  # toque duplo
	r.checar("Seguir grava os status no Jogo e avisa (os mesmos valores da tela)", avisos.size() >= 1
		and avisos[0] == escolhidos and jogo.personagem.status == escolhidos)
	tela.terminou.disconnect(ouvir)
	tela.botao_recomecar.pressed.emit()
	r.checar("Recomeçar volta tudo para 1 e as 12 brasas", tela.valores == Status.iniciais() and tela.sobra() == 12
		and not tela.botao_seguir.visible)
	await r.process_frame


## As tres colunas cabem na tela do PC (1280x720) e do Redmi 13C (1600x720), sem passar das
## bordas (o modo sem janela dos testes tem outro tamanho, entao a tela recebe o tamanho).
func _cabe_na_tela() -> void:
	tela.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for lado in [Vector2(1280, 720), Vector2(1600, 720)]:
		tela.position = Vector2.ZERO
		tela.size = lado
		await r.process_frame
		await r.process_frame
		var area := Rect2(tela.global_position, lado)
		var fora := []
		for c in [tela.retrato, tela.botao_seguir, tela.botao_recomecar, tela.botao_faltam, tela.sel_texto,
				tela.sel_tag, tela.linhas["labia"].mais, tela.linhas["forca"].pips[5], tela.brasas[11]]:
			var g: Rect2 = c.get_global_rect()
			if c.visible and not area.encloses(g):
				fora.append([c.name, g])
		r.checar("tela de status cabe em %dx%d: nada passa das bordas" % [lado.x, lado.y], fora.is_empty(), str(fora))
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
