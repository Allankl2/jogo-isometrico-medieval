extends RefCounted
## Testes do lote P3: a tela de status "Status A" (12 brasas, 6 status de 1 a 6, painel do
## status escolhido, Recomecar e Seguir). Chamado por rodar_testes.gd: rodar(r, jogo).
## A tela e criada numa camada por cima de tudo e tirada no fim; a partida volta como era.

const CENA := preload("res://personagem/tela_status.tscn")
const Status := preload("res://personagem/status.gd")
const UiCabe := preload("res://testes/ui_cabe.gd")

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
	tela.navegar = false
	camada.add_child(tela)
	await r.process_frame

	await _ajudante_acusa()
	await _cabe_na_tela()  # antes do Seguir (depois dele o Seguir fica travado)
	_voltar()
	_comeco()
	_mais_e_menos()
	_limites_e_toques_rapidos()
	_painel()
	await _seguir_e_recomecar()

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
	r.checar("QA: a tela de status usa o retrato do heroi de cima (heroi_topdown.png), como o HUD",
		_retrato_de_cima(tela.get_script()), tela.retrato.texture.resource_path)
	var fonte := FileAccess.get_file_as_string("res://personagem/tela_status.gd")
	var velho := GDScript.new()
	velho.source_code = fonte.replace("retratos/heroi_topdown.png", "retratos/heroi_novo.png")
	r.checar("copia quebrada (tela de status com o retrato antigo): o teste REPROVA",
		velho.source_code != fonte and velho.reload() == OK and not _retrato_de_cima(velho))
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
	r.checar("Seguir grava os status no Jogo e avisa EXATAMENTE 1 vez (trava depois do primeiro toque)",
		avisos.size() == 1 and avisos[0] == escolhidos and jogo.personagem.status == escolhidos
		and tela.botao_seguir.disabled, str(avisos.size()))
	tela.terminou.disconnect(ouvir)
	tela.botao_recomecar.pressed.emit()
	r.checar("Recomeçar volta tudo para 1 e as 12 brasas", tela.valores == Status.iniciais() and tela.sobra() == 12
		and not tela.botao_seguir.visible)
	await r.process_frame


## Voltar: no canto de baixo a esquerda; leva de volta sem mexer no save nem no Jogo.
func _voltar() -> void:
	var b: Button = tela.botao_voltar
	var g: Rect2 = b.get_global_rect()
	var tela_g: Rect2 = tela.get_global_rect()
	r.checar("tela de status: botao Voltar no canto de baixo a esquerda, grande (180x80)", b != null
		and b.is_visible_in_tree() and b.size.x >= 180 and b.size.y >= 80
		and is_equal_approx(g.position.x - tela_g.position.x, 24.0)
		and is_equal_approx(tela_g.end.y - g.end.y, 24.0), str(g))
	var save: Node = r.root.get_node("Save")
	var antes_arquivo := FileAccess.get_file_as_string(save.caminho) if FileAccess.file_exists(save.caminho) else ""
	var antes_jogo := JSON.stringify(jogo.exportar_estado())
	var voltas := [0]
	var ouvir := func(): voltas[0] += 1
	tela.voltou.connect(ouvir)
	tela.mais("forca")
	b.pressed.emit()
	r.checar("Voltar avisa (na criacao leva a tela inicial) e nao mexe no save nem no Jogo", voltas[0] == 1
		and JSON.stringify(jogo.exportar_estado()) == antes_jogo
		and (FileAccess.get_file_as_string(save.caminho) if FileAccess.file_exists(save.caminho) else "") == antes_arquivo)
	tela.voltou.disconnect(ouvir)
	tela.recomecar()


## Em 1280x720 (PC) e 1600x720 (Redmi 13C): cada botao e texto cabe inteiro na tela, o texto
## cabe dentro do proprio botao (com margem interna) e os botoes tem tamanho de polegar.
func _cabe_na_tela() -> void:
	tela.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for lado in [Vector2(1280, 720), Vector2(1600, 720)]:
		for sobra in [12, 1, 0]:  # "Faltam 12 brasas", "Falta 1 brasa" e o Seguir
			_com_sobra(sobra)
			tela.position = Vector2.ZERO
			tela.size = lado
			await r.process_frame
			await r.process_frame
			var area := Rect2(tela.global_position, lado)
			var p: Array = UiCabe.problemas(tela, area)
			r.checar("tela de status %dx%d (%d brasas sobrando): tudo cabe e nenhum texto encosta na borda do botao"
				% [lado.x, lado.y, sobra], p.is_empty(), str(p))
			var sob: Array = UiCabe.sobrepostos(tela)
			r.checar("tela de status %dx%d (%d brasas sobrando): nenhum botao por cima de outro" % [lado.x, lado.y, sobra],
				sob.is_empty(), str(sob))
		r.checar("tela de status %dx%d: todo botao com area de toque de 80 px ou mais" % [lado.x, lado.y],
			UiCabe.botoes_pequenos(tela).is_empty(), str(UiCabe.botoes_pequenos(tela)))
	tela.recomecar()
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await r.process_frame



## O proprio ajudante acusa os dois defeitos que o QA viu: texto encostando na borda (sem
## margem interna) e texto saindo do botao (cortado).
func _ajudante_acusa() -> void:
	var caixa := Control.new()
	caixa.size = Vector2(400, 200)
	camada.add_child(caixa)
	var sem_margem := Button.new()
	sem_margem.text = "Recomeçar"
	var s := StyleBoxFlat.new()
	sem_margem.add_theme_stylebox_override("normal", s)
	caixa.add_child(sem_margem)
	sem_margem.size = Vector2(300, 60)
	var cortado := Button.new()
	cortado.text = "Faltam 12 brasas para seguir"
	cortado.position = Vector2(0, 100)
	caixa.add_child(cortado)
	cortado.clip_text = true
	cortado.size = Vector2(60, 60)
	await r.process_frame
	var p: Array = UiCabe.problemas(caixa, Rect2(Vector2.ZERO, Vector2(400, 200)))
	var acusou_margem := p.any(func(x): return "sem margem" in x and "Recome" in x)
	var acusou_corte := p.any(func(x): return "nao cabe" in x and "Faltam" in x)
	r.checar("o teste de tela acusa texto encostando na borda e texto cortado no botao", acusou_margem and acusou_corte,
		str(p))
	caixa.queue_free()


## true se o script da tela de status usa o retrato do heroi de cima.
func _retrato_de_cima(script: GDScript) -> bool:
	var t: Texture2D = script.RETRATO
	return t != null and t.resource_path == "res://assets/ui/retratos/heroi_topdown.png" \
		and (tela.retrato.texture == t or script != tela.get_script())
