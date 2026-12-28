extends "res://mundo/mapa_iso.gd"
## Camada da vila (lote M5f2): as regras de construir que a base e o mundo grande usam iguais,
## tiradas do mapa_base (que ficou igual). A cadeia: mapa_iso -> esta camada -> mapa_base, e
## mapa_iso -> esta camada -> pedacos -> luta -> rua e mundo grande (a rua nao usa nada daqui).
## - area liberada pelo nivel do castelo (14/18/24/24) em volta do centro da vila;
## - onde se constroi (motivo_casa_nao_serve, motivo_nao_cabe), o patio do quartel e a regra de
##   nao fechar a vila (fecharia_passagem: a busca sai da entrada da vila);
## - construir, por de volta a guardada, mover, limpar arvore e pedra, melhorar o castelo e o
##   quartel, o muro (em sequencia e remover), as tropas no patio e as ferramentas do modo torre
##   (previa, mover, area, aviso do patio, balao de acao).
## Cada mapa diz o que e dele pelos ganchos (secao "ganchos"): o centro da vila, a entrada da
## busca, ate onde ela vai, e como ler o chao, a natureza e o passo de uma casa. A base le a cena
## (as casas estao todas montadas); o mundo grande le os dados do mundo, porque a vila pode ser
## maior que a janela de pedacos montada.

const CENA_CONSTRUCAO := preload("res://construcoes/construcao.tscn")
const VilaNoMapa := preload("res://construcoes/vila_no_mapa.gd")
const Posicionador := preload("res://construir/posicionador.gd")
const Movedor := preload("res://construir/movedor.gd")
const BalaoAcao := preload("res://construir/balao_acao.gd")
const NumeroDano := preload("res://combate/numero_dano.gd")
const NATUREZA := ["Árvore", "Pedra"]
const TEXTO_LIMPAR := "Limpar (+%d %s)"
const TEXTO_MELHORAR := "Melhorar (%s, %d s)"
const TEXTO_CASTELO := "Castelo nível %d"
const TAMANHO_TEXTO_GANHO := 12
const COR_TEXTO_GANHO := Color(1, 0.97, 0.88)
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
## Motivos de a area nao servir para construir (o posicionador mostra vermelho).
const MOTIVO_FORA := "fora da base"
const MOTIVO_OCUPADA := "casa ocupada"
const MOTIVO_CAMINHO := "caminho"
const MOTIVO_RESERVADA := "lugar do herói"
const MOTIVO_PATIO := "pátio do quartel"
const MOTIVO_SEM_PATIO := "sem espaço para o pátio"
## Lado (em casas) da area da base por nivel do castelo, centrada no castelo (decisao do
## Allan, 20/12/2026). A area so cresce; o nivel 4 muda so o visual.
const LADO_AREA_POR_NIVEL := {1: 14, 2: 18, 3: 24, 4: 24}
## Patio na frente do quartel (a porta fica na face de y maior): lado por nivel do
## quartel (decisao do Allan). As tropas ficam nele (Etapa 3).
const TIPOS_COM_PATIO := ["quartel"]
const LADO_PATIO_POR_NIVEL := {1: 3, 2: 3, 3: 4}
const TEXTO_AVISO_PATIO := "O quartel precisa de espaço livre na frente para o pátio: mova-o"
const Y_AVISO_PATIO := 104.0  ## embaixo da barra de cima e do aviso de ataque
const ALTURA_AVISO := 26.0
const AreaBase := preload("res://construir/area_base.gd")
const TropasPatio := preload("res://tropas/tropas_patio.gd")
## Melhoria do quartel sem espaco para o patio do nivel novo (4x4 no nivel 3): bloqueada.
const MOTIVO_MOVER_QUARTEL := "Sem espaço para o pátio: mova o quartel"
## o patio do nivel novo so esta bloqueado por arvore ou pedra (da para limpar)
const MOTIVO_LIMPAR_QUARTEL := "Limpe a frente do quartel ou mova-o"
## Muro (lote C4): construcao 1x1 de Jogo.construcoes, desenhada por muralha/muro.gd (a peca
## sai dos muros vizinhos). Pronto na hora, remove devolvendo o custo, e nunca fecha a vila.
const TIPO_MURO := "muro"
const Muro := preload("res://muralha/muro.gd")
## A construcao nova, movida ou guardada que volta (qualquer tipo, nao so o muro) tiraria o
## ultimo caminho ate a entrada (o fim da ponte) do heroi, da torre de comando, de uma tropa ou
## do patio de um quartel, ou o patio dela nasceria sem caminho: nao entra (a previa e o
## movedor pintam de vermelho).
const MOTIVO_FECHA_PASSAGEM := "Assim fecha a passagem"
const TEXTO_REMOVER := "Remover (+%s)"
const VIZINHOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var castelo: Node2D  ## no do castelo, montado a partir de Jogo.construcoes
var posicionador: Node2D  ## construir/posicionador.gd: previa verde/vermelha antes de construir
var movedor: Node2D  ## construir/movedor.gd: segurar e arrastar uma construcao (modo torre)
var balao_acao: PanelContainer  ## construir/balao_acao.gd: Limpar (arvore/pedra) e Melhorar (castelo)
var area_base: Node2D  ## construir/area_base.gd: area travada escura e patios (modo torre)
var aviso_patio: Label  ## "mova o quartel" quando um quartel nao tem espaco para o patio
var tropas_patio: Node  ## tropas/tropas_patio.gd: o exercito parado no patio do quartel (T2)
var muros := {}  ## casa -> no do muro (lote C4): para achar os vizinhos sem varrer o mapa
var _estagio_muros := 0  ## estagio que os muros mostram (troca quando o castelo sobe de nivel)

# ---------------------------------------------------------------- ganchos (cada mapa diz)

## Centro da vila (a base guarda o dela ao abrir; o mundo grande usa o do Jogo).
func centro_da_vila() -> Vector2i:
	return Jogo.centro_vila


## Casa de onde sai a busca da regra de nao fechar a vila (base: a ponta da ponte; mundo: o
## portao). (-1, -1): sem entrada.
func entrada_da_vila() -> Vector2i:
	return Vector2i(-1, -1)


## true se a busca da passagem pode entrar na casa (o mundo grande fica no 24x24 e no anel).
func na_busca(_casa: Vector2i) -> bool:
	return true


## true se a casa e caminho da vila (ninguem constroi): a cruz de terra da base; no mundo
## grande, tambem os caminhos do mundo (pedacos.gd).
func no_caminho(_casa: Vector2i) -> bool:
	return false


## Casa da torre de comando da vila (cada mapa diz a sua).
func casa_torre_comando() -> Vector2i:
	return Vector2i(-1, -1)


## Casa onde o heroi aparece na vila (desmaio na rua, fundar): fica reservada, ninguem constroi.
func casa_de_nascer_na_vila() -> Vector2i:
	return casa_inicial_heroi()


## true se a casa esta livre para uma construcao: dentro do mapa, sem objeto e sem chao que
## bloqueia (base: esta_livre).
func livre_para_obra(casa: Vector2i) -> bool:
	return esta_livre(casa)


## true se o chao da casa e agua ou rocha (nada se constroi ali).
func chao_bloqueia(casa: Vector2i) -> bool:
	return _chao_bloqueia_objeto(chao.get_cell_source_id(casa))


## true se se anda pela casa (a busca da passagem e a das tropas). Base: pode_andar.
func pode_andar_na_vila(casa: Vector2i) -> bool:
	return pode_andar(casa)


## "Árvore", "Pedra" ou "" na casa (base: o objeto da ocupacao).
func natureza_na_casa(casa: Vector2i) -> String:
	var o = ocupacao.get(casa)
	if o != null and o.get_meta("nome", "") in NATUREZA:
		return o.get_meta("nome")
	return ""


## Nos que podem ser construcao (patios, quarteis). Base: os objetos do mapa.
func nos_da_vila() -> Array:
	return objetos.get_children()


# ---------------------------------------------------------------- ferramentas do modo torre

## Esc e Voltar do Android (pausa, ui/menu_pausa.gd): fecha o construir ou o mover, se um
## estiver aberto. true se fechou algo (o mapa do mundo tambem fecha a previa de fundar).
func fechar_o_aberto() -> bool:
	if posicionador != null and posicionador.ativo:
		posicionador.cancelar()
		return true
	if movedor != null and movedor.movendo:
		movedor.cancelar()
		return true
	return false


## Cria a previa de construir, o mover, o desenho da area e o aviso do patio (o _ready da base
## e do mundo grande chamam, depois de criar o heroi).
func _criar_ferramentas_da_vila() -> void:
	posicionador = Posicionador.new()
	posicionador.name = "Posicionador"
	add_child(posicionador)
	posicionador.configurar(self)
	posicionador.confirmou.connect(construir)
	posicionador.devolveu.connect(por_de_volta)
	hud.construcao_escolhida.connect(posicionador.comecar)
	hud.guardada_escolhida.connect(posicionador.comecar_guardada)
	hud.fechar_aberto = fechar_o_aberto  # Esc e Voltar do Android fecham antes da pausa
	movedor = Movedor.new()
	movedor.name = "Movedor"
	add_child(movedor)
	movedor.configurar(self)
	area_base = AreaBase.new()
	area_base.name = "AreaBase"
	add_child(area_base)
	move_child(area_base, objetos.get_index())  # por cima do chao, por baixo das construcoes
	area_base.configurar(self)
	aviso_patio = Label.new()
	aviso_patio.name = "AvisoPatio"
	aviso_patio.text = TEXTO_AVISO_PATIO
	aviso_patio.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	aviso_patio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixa_no_topo(aviso_patio, Y_AVISO_PATIO)
	hud.get_node("Raiz").add_child(aviso_patio)


## Cria as tropas do patio e liga o aviso do patio ao estado do jogo.
func _criar_tropas_do_patio() -> void:
	tropas_patio = TropasPatio.new()
	tropas_patio.name = "TropasPatio"
	add_child(tropas_patio)
	tropas_patio.configurar(self)
	Jogo.estado_mudou.connect(atualizar_aviso_patio)


## Cria o balao de acao (Limpar, Remover, Melhorar) e liga o painel do quartel (patio do nivel
## novo e Melhorar quartel).
func _criar_balao_acao() -> void:
	balao_acao = BalaoAcao.new()
	balao_acao.name = "BalaoAcao"
	hud.get_node("Raiz").add_child(balao_acao)
	hud.construcao_escolhida.connect(func(_t): balao_acao.esconder())
	hud.guardada_escolhida.connect(func(_id): balao_acao.esconder())
	hud.painel_quartel.checar_patio = motivo_patio_melhoria_quartel
	hud.painel_quartel.pediu_melhorar.connect(melhorar_quartel)


## Toque no modo torre: arvore ou pedra mostra Limpar, o muro mostra Remover, o castelo mostra o
## nivel e Melhorar. true se mostrou um desses (senao quem chama decide: coletar, quartel...).
func _acao_na_torre(obj: Node) -> bool:
	if obj and obj.get_meta("nome", "") in NATUREZA:
		var nome: String = obj.get_meta("nome")
		var r: Array = Jogo.RENDE_LIMPAR[nome]
		balao_acao.mostrar(nome, TEXTO_LIMPAR % [r[1], r[0]], "", obj.position + Vector2(0, -44),
			limpar.bind(obj))
		return true
	if obj and "ficha" in obj and obj.ficha != null and obj.ficha.removivel:
		var ponto: Vector2 = obj.global_position + Vector2(0, obj.topo)
		balao_acao.mostrar(obj.ficha.nome, TEXTO_REMOVER % _texto_custo(obj.ficha.custo), "", ponto,
			remover_construcao.bind(obj))
		return true
	if obj and obj == castelo:
		_mostrar_balao_castelo()
		return true
	return false


# ---------------------------------------------------------------- regras (vieram do mapa_base)

## Lado da area da base agora (pelo nivel do castelo em uso). Com a fogueira e na obra dela
## para o castelo 1 (nivel 0, lote F2), a area do castelo 1.
func lado_area() -> int:
	return LADO_AREA_POR_NIVEL.get(maxi(1, Jogo.nivel_castelo()), LADO_AREA_POR_NIVEL[Jogo.NIVEL_MAXIMO_CASTELO])


## Primeira casa (menor x e y) da area da base agora, centrada no castelo.
func canto_area() -> Vector2i:
	return centro_da_vila() - Vector2i.ONE * (lado_area() / 2)


## Ultima casa (maior x e y) da area da base agora.
func ultima_da_area() -> Vector2i:
	return canto_area() + Vector2i.ONE * (lado_area() - 1)


## true se a casa esta na area da base liberada pelo nivel do castelo (onde se constroi).
## Construcao que ja existe fora dela (save antigo) continua onde esta.
func dentro_da_area(casa: Vector2i) -> bool:
	var a := canto_area()
	var b := ultima_da_area()
	return casa.x >= a.x and casa.y >= a.y and casa.x <= b.x and casa.y <= b.y


## Casas que uma construcao de "tamanho" ocupa com o canto (menor x e y) em "canto".
## Pe de uma construcao (lote C2): o meio da borda de BAIXO da area, em pixels do mundo.
## O no da construcao, a previa e o mover ficam nele; o y_sort ordena por ele.
## As contas da area moram em construcoes/vila_no_mapa.gd (o mundo grande usa as mesmas).
func pe_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return VilaNoMapa.pe_da_area(self, canto, tamanho)


## Meio da area, em pixels do mundo (a camera da torre olha para o meio do castelo).
func centro_da_area(canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return VilaNoMapa.centro_da_area(self, canto, tamanho)


## Canto (menor x e y) da area de tamanho "tamanho" cujo pe fica mais perto de "pe" (o
## contrario de pe_da_area: segurar e soltar parado volta a mesma casa).
func canto_pelo_pe(pe: Vector2, tamanho: Vector2i) -> Vector2i:
	return casa_da_posicao(pe - (pe_da_area(Vector2i.ZERO, tamanho) - centro_da_casa(Vector2i.ZERO)))


func casas_da_area(canto: Vector2i, tamanho: Vector2i) -> Array[Vector2i]:
	return VilaNoMapa.casas_da_area(canto, tamanho)


## Por que essa casa nao serve para construir ("" = serve): precisa estar dentro da base,
## livre (sem agua, rocha, arvore, pedra, construcao ou obra), fora do caminho de terra
## e fora do lugar do heroi (onde ele esta e onde ele nasce).
## ignorar: no que esta sendo movido (as casas dele contam como livres).
func motivo_casa_nao_serve(casa: Vector2i, ignorar: Node = null) -> String:
	if not dentro_da_area(casa):
		return MOTIVO_FORA
	var guardado := motivo_lugar_guardado(casa)
	if guardado != "":
		return guardado
	var livre := livre_para_obra(casa)
	if not livre and ignorar != null and ocupacao.get(casa) == ignorar:
		livre = not chao_bloqueia(casa)
	if not livre:
		return MOTIVO_OCUPADA
	if no_caminho(casa):
		return MOTIVO_CAMINHO
	if casa == casa_de_nascer_na_vila() or (heroi != null and casa in casas_do_heroi()):
		return MOTIVO_RESERVADA
	if patios(ignorar).has(casa):
		return MOTIVO_PATIO
	return ""


## Motivo de a casa estar guardada para algo que ainda vai nascer ("" = nao esta). Aqui nada;
## o mundo grande guarda o lugar do castelo enquanto ha a fogueira (lote F2).
func motivo_lugar_guardado(_casa: Vector2i) -> String:
	return ""


## Por que a construcao "tipo" nao cabe com o canto em "canto" ("" = cabe): a area
## inteira precisa servir, nao so a casa tocada; o quartel precisa tambem do patio na
## frente. ignorar: no que esta sendo movido. nivel: nivel da construcao (tamanho do patio).
func motivo_nao_cabe(tipo: String, canto: Vector2i, ignorar: Node = null, nivel := 1) -> String:
	for casa in casas_da_area(canto, Jogo.ficha(tipo).tamanho):
		var m := motivo_casa_nao_serve(casa, ignorar)
		if m != "":
			return m
	for casa in casas_patio(tipo, canto, nivel):
		if motivo_casa_patio(casa, ignorar) != "":
			return MOTIVO_SEM_PATIO
	if fecharia_passagem(tipo, canto, ignorar, nivel):
		return MOTIVO_FECHA_PASSAGEM
	return ""


## Casas de onde se chega andando ate a entrada da base (a casa da divisa na ponta da ponte),
## pelos 4 vizinhos e pela regra de andar do heroi (pode_andar). fechadas: casas da construcao
## que ainda nao existe (casa -> true). ignorar: a que esta sendo movida (as casas dela abrem).
## Casa -> true.
func alcancaveis(fechadas := {}, ignorar: Node = null) -> Dictionary:
	var vistos := {}
	var inicio := entrada_da_vila()
	if fechadas.has(inicio) or not _passa(inicio, ignorar):
		return vistos
	vistos[inicio] = true
	var fila: Array[Vector2i] = [inicio]
	var i := 0
	while i < fila.size():
		var atual := fila[i]
		i += 1
		for v in VIZINHOS:
			var k := atual + v
			if not vistos.has(k) and not fechadas.has(k) and _passa(k, ignorar):
				vistos[k] = true
				fila.append(k)
	return vistos


## pode_andar, mas as casas da construcao "ignorar" (a que esta sendo movida) contam como chao.
func _passa(casa: Vector2i, ignorar: Node) -> bool:
	if not na_busca(casa):
		return false
	if ignorar != null and ocupacao.get(casa) == ignorar:
		return not _chao_bloqueia_passo(chao.get_cell_source_id(casa))
	return pode_andar_na_vila(casa)


## Conta rapida: as casas de passar em volta da area se ligam entre si sem entrar nela? Entao
## a area nao corta caminho nenhum, e nao precisa da busca no mapa todo.
func _volta_ligada(fechadas: Dictionary, canto: Vector2i, tam: Vector2i, ignorar: Node) -> bool:
	var volta := {}
	for y in range(canto.y - 1, canto.y + tam.y + 1):
		for x in range(canto.x - 1, canto.x + tam.x + 1):
			var k := Vector2i(x, y)
			if not fechadas.has(k) and _passa(k, ignorar):
				volta[k] = true
	if volta.is_empty():
		return false
	var fila: Array[Vector2i] = [volta.keys()[0]]
	var vistos := {fila[0]: true}
	while not fila.is_empty():
		var atual: Vector2i = fila.pop_back()
		for v in VIZINHOS:
			var k := atual + v
			if volta.has(k) and not vistos.has(k):
				vistos[k] = true
				fila.append(k)
	return vistos.size() == volta.size()


## O que precisa continuar com caminho ate a entrada, em grupos de casas (basta uma casa de
## cada grupo): o heroi, a torre de comando (as 4 casas do lado, para subir), cada tropa do
## patio e o patio de cada quartel (menos o de "ignorar", o quartel sendo movido).
func alvos_da_passagem(ignorar: Node = null) -> Array:
	var grupos := []
	if heroi != null:
		grupos.append([heroi.casa_de(heroi.pos_mapa)])
	var torre := []
	for v in VIZINHOS:
		torre.append(casa_torre_comando() + v)
	grupos.append(torre)
	if tropas_patio != null:
		for t in tropas_patio.tropas():
			grupos.append([casa_da_posicao(t.global_position)])
	var por_quartel := {}
	var p := patios(ignorar)
	for k in p:
		if not por_quartel.has(p[k]):
			por_quartel[p[k]] = []
		por_quartel[p[k]].append(k)
	for n in por_quartel:
		grupos.append(por_quartel[n])
	return grupos


## A regra de nao fechar a vila, sem cena: algum grupo que chegava na entrada (antes) deixa de
## chegar (depois)? Grupo que ja estava sem caminho antes nao conta (o muro nao tirou nada).
static func perde_passagem(antes: Dictionary, depois: Dictionary, grupos: Array) -> bool:
	for g in grupos:
		if g.any(func(k): return antes.has(k)) and not g.any(func(k): return depois.has(k)):
			return true
	return false


## true se a construcao "tipo" com o canto em "canto" tiraria o ultimo caminho ate a entrada de
## algum alvo, ou se o patio dela (quartel) nasceria sem caminho. Tropa embaixo dela nao conta
## (ela sai para a casa livre mais perto). ignorar: a construcao sendo movida. nivel: o do patio.
func fecharia_passagem(tipo: String, canto: Vector2i, ignorar: Node = null, nivel := 1) -> bool:
	if not Jogo.ficha(tipo).barra_passo:
		return false  # lote F3: quem nao barra o passo (a tocha) nunca fecha a passagem
	var tam: Vector2i = Jogo.ficha(tipo).tamanho
	var fechadas := {}
	for k in casas_da_area(canto, tam):
		fechadas[k] = true
	var patio := casas_patio(tipo, canto, nivel)
	if patio.is_empty() and _volta_ligada(fechadas, canto, tam, ignorar):
		return false
	var depois := alcancaveis(fechadas, ignorar)
	if not patio.is_empty() and not patio.any(func(k): return depois.has(k)):
		return true
	var grupos := []
	for g in alvos_da_passagem(ignorar):
		var fora: Array = g.filter(func(k): return not fechadas.has(k))
		if not fora.is_empty():
			grupos.append(fora)
	grupos = grupos.filter(func(g): return not g.any(func(k): return depois.has(k)))
	if grupos.is_empty():
		return false  # todos continuam chegando: nem precisa da busca de antes
	return perde_passagem(alcancaveis(), depois, grupos)


## Remove uma construcao removivel (o muro, modo torre): devolve o custo inteiro, tira do
## mapa, arruma os muros do lado, mostra "+5 pedra" e grava na hora. Devolve o total que voltou.
func remover_construcao(n: Node2D) -> int:
	if n == null or not is_instance_valid(n) or not ("dados" in n) or n.ficha == null or not n.ficha.removivel:
		return 0
	var casa: Vector2i = n.dados_casa()
	var devolvido: Dictionary = Jogo.remover_construcao(n.dados)
	if devolvido.is_empty():
		return 0
	if muros.get(casa) == n:
		muros.erase(casa)
	_tirar_objeto(n)
	_atualizar_muros_perto(casa)
	atualizar_aviso_patio()
	_mostrar_ganho(centro_da_casa(casa) + Vector2(0, -20), "+" + _texto_custo(devolvido))
	Save.salvar_agora()
	var total := 0
	for k in devolvido:
		total += int(devolvido[k])
	return total


## "5 pedra" (ou "5 pedra, 2 madeira").
static func _texto_custo(custo: Dictionary) -> String:
	return ", ".join(custo.keys().map(func(k): return "%d %s" % [custo[k], k]))


## Mostra de novo a peca dos muros na casa e nas 4 do lado (um muro entrou ou saiu ali).
func _atualizar_muros_perto(casa: Vector2i) -> void:
	VilaNoMapa.atualizar_muros_perto(muros, casa)


func _mostrar_muro_em(casa: Vector2i) -> void:
	VilaNoMapa.mostrar_muro_em(muros, casa)


## Chamado no tique de 1 s: se o nivel do castelo mudou (a melhoria terminou, ate com o jogo
## fechado), todos os muros trocam de estagio. Sem mudanca, nao mexe em nenhum.
func conferir_estagio_muros() -> void:
	var e := Jogo.estagio_desenho({}, TIPO_MURO)
	if e == _estagio_muros:
		return
	_estagio_muros = e
	VilaNoMapa.mostrar_todos_os_muros(muros)


## Casas do patio de uma construcao (so o quartel tem): na frente da face da porta (y
## maior), centrado nela; quando nao da para centrar (3x3 num quartel de 2 casas), a casa
## que sobra fica a DIREITA, x maior (decisao do Allan, 21/12/2026). Vazio para os outros.
func casas_patio(tipo: String, canto: Vector2i, nivel := 1) -> Array[Vector2i]:
	if not tipo in TIPOS_COM_PATIO:
		return []
	var lado: int = LADO_PATIO_POR_NIVEL.get(nivel, LADO_PATIO_POR_NIVEL[1])
	var tam: Vector2i = Jogo.ficha(tipo).tamanho
	var sobra_esquerda: int = (lado - tam.x) / 2  # divisao inteira: a sobra impar vai para a direita
	return casas_da_area(canto + Vector2i(-sobra_esquerda, tam.y), Vector2i(lado, lado))


## Por que a casa nao serve para patio ("" = serve): dentro da area, sem construcao, arvore,
## pedra ou agua, fora do patio de outro quartel. Caminho e o lugar do heroi servem (e chao
## de andar). ignorar: o quartel sendo movido (as casas dele contam como livres).
func motivo_casa_patio(casa: Vector2i, ignorar: Node = null) -> String:
	if not dentro_da_area(casa):
		return MOTIVO_FORA
	if chao_bloqueia(casa):
		return MOTIVO_OCUPADA
	var dono = ocupacao.get(casa)
	if dono != null and dono != ignorar:
		return MOTIVO_OCUPADA
	if dono == null and natureza_na_casa(casa) != "":
		return MOTIVO_OCUPADA  # mundo grande: arvore ou pedra de um pedaco ainda nao montado
	if patios(ignorar).has(casa):
		return MOTIVO_PATIO
	return ""


## Nivel do patio que o quartel reserva no mapa: o da entrada ("nivel"), que durante a
## melhoria ja e o nivel novo. Assim o 4x4 do nivel 3 fica reservado nos 20 s da obra (ninguem
## constroi nem move nada para la), mesmo com as tropas ainda no 3x3 do nivel em uso.
static func nivel_do_patio(dados: Dictionary) -> int:
	return int(dados.get("nivel", 1))


## Casa -> no do quartel dono, para os patios dos quarteis no mapa (menos "ignorar").
func patios(ignorar: Node = null) -> Dictionary:
	var d := {}
	for n in nos_da_vila():
		if n == ignorar or not ("dados" in n) or n.ficha == null or not n.ficha.id in TIPOS_COM_PATIO:
			continue
		for casa in casas_patio(n.ficha.id, Vector2i(n.dados.casa[0], n.dados.casa[1]), nivel_do_patio(n.dados)):
			d[casa] = n
	return d


## Quarteis cujo patio nao cabe onde estao (save antigo, ou algo mudou): o jogo avisa
## para mover.
func quarteis_sem_patio() -> Array:
	var lista := []
	for n in nos_da_vila():
		if not ("dados" in n) or n.ficha == null or not n.ficha.id in TIPOS_COM_PATIO:
			continue
		var canto := Vector2i(n.dados.casa[0], n.dados.casa[1])
		for casa in casas_patio(n.ficha.id, canto, nivel_do_patio(n.dados)):
			if motivo_casa_patio(casa, n) != "":
				lista.append(n)
				break
	return lista


## Mostra ou esconde o aviso "mova o quartel" e arruma as tropas do patio.
func atualizar_aviso_patio() -> void:
	if aviso_patio:
		var sem := quarteis_sem_patio()
		aviso_patio.visible = not sem.is_empty()
		var so_natureza := true
		for n in sem:
			so_natureza = so_natureza and bloqueio_do_patio(n.ficha.id, Vector2i(n.dados.casa[0], n.dados.casa[1]), nivel_do_patio(n.dados), n) == "natureza"
		aviso_patio.text = MOTIVO_LIMPAR_QUARTEL if not sem.is_empty() and so_natureza else TEXTO_AVISO_PATIO
	if tropas_patio:
		tropas_patio.atualizar()
	if area_base:
		area_base.queue_redraw()


## Casas que o pe do heroi toca agora (os 4 cantos do pe).
func casas_do_heroi() -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	var r: float = heroi.RAIO_PE
	for canto in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		var c := Vector2i(roundi(heroi.pos_mapa.x + canto.x), roundi(heroi.pos_mapa.y + canto.y))
		if not c in casas:
			casas.append(c)
	return casas


## Constroi de verdade: confere a area e a compra, cobra, cria a obra, poe no mapa e
## grava na hora (construir e mudanca importante). Devolve true se construiu.
func construir(tipo: String, canto: Vector2i) -> bool:
	if motivo_nao_cabe(tipo, canto) != "":
		return false
	var c: Dictionary = Jogo.construir(tipo, canto)
	if c.is_empty():
		return false
	colocar_construcao(c)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Poe de volta no mapa uma construcao guardada (loja), de graca e com o mesmo id_unico:
## confere a area e o patio do nivel dela (quartel nivel 3 = 4x4), poe no mapa e grava na
## hora. Devolve true se pos (um segundo Confirmar nao poe outra: ela ja nao esta guardada).
func por_de_volta(id: int, canto: Vector2i) -> bool:
	var c: Dictionary = Jogo.construcao_por_id(id)
	if c.is_empty() or not Jogo.esta_guardada(c):
		return false
	if motivo_nao_cabe(c.tipo, canto, null, nivel_do_patio(c)) != "":
		return false
	Jogo.devolver_construcao(c, canto)
	colocar_construcao(c)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Muda uma construcao de lugar (modo torre, segurar e arrastar): confere a area (as
## casas dela mesma contam como livres), atualiza o Jogo, a ocupacao e o desenho, e grava
## na hora. Devolve true se mudou.
func mover_construcao(n: Node2D, canto: Vector2i) -> bool:
	var c: Dictionary = n.dados
	var f: DadosConstrucao = n.ficha
	if not f.movivel or motivo_nao_cabe(c.tipo, canto, n, int(c.get("nivel", 1))) != "":
		return false
	if Vector2i(c.casa[0], c.casa[1]) == canto:
		return false
	for k in casas_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho):
		if ocupacao.get(k) == n:
			ocupacao.erase(k)
	Jogo.mover_construcao(c, canto)
	for k in casas_da_area(canto, f.tamanho):
		ocupacao[k] = n
	n.posicionar(self)
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


## Limpar terreno (modo torre): tira a arvore ou pedra do mapa, soma o que ela rende
## (Jogo.RENDE_LIMPAR), mostra "+N recurso" e grava na hora. Devolve quanto rendeu.
func limpar(obj: Node2D) -> int:
	if obj == null or not obj.get_meta("nome", "") in NATUREZA:
		return 0
	var casa: Vector2i = obj.get_meta("casa")
	var qtd := Jogo.limpar_terreno(casa, obj.get_meta("nome"))
	if qtd <= 0:
		return 0
	_tirar_objeto(obj)
	atualizar_aviso_patio()  # a pedra ou arvore da frente do quartel: o aviso some na hora
	var recurso: String = Jogo.RENDE_LIMPAR[obj.get_meta("nome")][0]
	_mostrar_ganho(centro_da_casa(casa) + Vector2(0, -20), "+%d %s" % [qtd, recurso])
	Save.salvar_agora()
	return qtd


## Melhorar o castelo (modo torre): cobra, o castelo entra em obra com a barra e o nivel
## novo vale quando ela termina. Grava na hora. Devolve true se comecou.
func melhorar_castelo() -> bool:
	if not Jogo.melhorar_castelo():
		return false
	castelo._atualizar()
	Save.salvar_agora()
	return true


## O patio do proximo nivel do quartel cabe onde ele esta? "" = cabe; senao o motivo.
func motivo_patio_melhoria_quartel() -> String:
	var q: Dictionary = Jogo.quartel()
	if q.is_empty():
		return ""
	var n := _no_do_quartel()
	var proximo := Jogo.nivel_quartel() + 1
	if proximo > Jogo.NIVEL_MAXIMO_QUARTEL:
		return ""
	match bloqueio_do_patio("quartel", Vector2i(q.casa[0], q.casa[1]), proximo, n):
		"natureza":
			return MOTIVO_LIMPAR_QUARTEL
		"outro":
			return MOTIVO_MOVER_QUARTEL
	return ""


## O que bloqueia o patio (tipo, canto, nivel; o proprio quartel n nao conta): "" nada,
## "natureza" so arvore ou pedra (da para limpar), "outro" construcao, agua, caminho, borda.
func bloqueio_do_patio(tipo: String, canto: Vector2i, nivel: int, n: Node = null) -> String:
	var so_natureza := true
	var bloqueado := false
	for casa in casas_patio(tipo, canto, nivel):
		if motivo_casa_patio(casa, n) != "":
			bloqueado = true
			so_natureza = so_natureza and natureza_na_casa(casa) != ""
	if not bloqueado:
		return ""
	return "natureza" if so_natureza else "outro"


## Melhorar o quartel (painel do quartel): confere o patio do nivel novo, cobra, o quartel
## entra em obra e grava na hora. Devolve true se comecou.
func melhorar_quartel() -> bool:
	if motivo_patio_melhoria_quartel() != "" or not Jogo.melhorar_quartel():
		return false
	var n := _no_do_quartel()
	if n:
		n._atualizar()
	atualizar_aviso_patio()
	Save.salvar_agora()
	return true


func _no_do_quartel() -> Node2D:
	for n in nos_da_vila():
		if "ficha" in n and n.ficha != null and n.ficha.id == "quartel":
			return n
	return null


## Tira um objeto (arvore, pedra) do mapa e da ocupacao.
func _tirar_objeto(obj: Node2D) -> void:
	for k in ocupacao.keys():
		if ocupacao[k] == obj:
			ocupacao.erase(k)
	if obj.get_parent():
		obj.get_parent().remove_child(obj)
	obj.queue_free()


## Faixa da largura da tela com o texto no meio, a y px do topo (fica centrada em qualquer
## largura de tela).
func _faixa_no_topo(l: Label, y: float) -> void:
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.offset_bottom = y + ALTURA_AVISO


## "+N recurso" subindo, na fonte do jogo (limpar).
func _mostrar_ganho(pos_mundo: Vector2, texto: String) -> void:
	var n := NumeroDano.mostrar(objetos, pos_mundo, 0, COR_TEXTO_GANHO)
	n.text = texto
	n.name = "TextoGanho"
	n.add_theme_font_override("font", FONTE)
	n.add_theme_font_size_override("font_size", TAMANHO_TEXTO_GANHO)
	n.position = pos_mundo - n.get_minimum_size() / 2.0


## Balao do castelo: nivel e o botao Melhorar (com o motivo quando nao da).
func _mostrar_balao_castelo() -> void:
	var f: DadosConstrucao = Jogo.ficha("castelo")
	var custo := ", ".join(f.custo.keys().map(func(k): return "%d %s" % [f.custo[k], k]))
	balao_acao.mostrar(TEXTO_CASTELO % Jogo.nivel_castelo(), TEXTO_MELHORAR % [custo, f.tempo_obra],
		Jogo.motivo_nao_melhorar(), castelo.global_position + Vector2(0, castelo.topo), melhorar_castelo)


## Cria o no de uma entrada de Jogo.construcoes e marca as casas dela na ocupacao.
func colocar_construcao(c: Dictionary) -> Node2D:
	var f: DadosConstrucao = Jogo.ficha(c.tipo)
	var casas := casas_da_area(Vector2i(c.casa[0], c.casa[1]), f.tamanho)
	for k in casas:
		# a base gera arvores e pedras pela semente: a construcao do jogador ganha da natureza
		var o = ocupacao.get(k)
		if o != null and o.get_meta("nome", "") in NATUREZA:
			_tirar_objeto(o)
	if casas.any(func(k): return ocupacao.has(k) or not dentro_do_mapa(k)):
		push_warning("Construcao %s em %s sobre casa ocupada ou fora do mapa" % [c.tipo, c.casa])
	var n: Node2D = Muro.new() if c.tipo == TIPO_MURO else CENA_CONSTRUCAO.instantiate()
	n.configurar(c, f, self)
	objetos.add_child(n)
	for k in casas:
		ocupacao[k] = n
	if c.tipo == "castelo":
		castelo = n
	if c.tipo == TIPO_MURO:
		muros[casas[0]] = n
		_atualizar_muros_perto(casas[0])
	return n


## Alem do heroi: as tropas do patio (nas duas visoes) e, no modo torre, a previa de
## construir e a construcao levantada. Quem esta na frente delas fica meio transparente.
func desenhos_cobertos() -> Array:
	var lista := super.desenhos_cobertos()
	if tropas_patio != null:
		for t in tropas_patio.tropas():
			if t.is_visible_in_tree():
				lista.append(t)
	if Jogo.modo_camera == "torre":
		if posicionador != null and posicionador.ativo:
			lista.append(posicionador._previa)
		if movedor != null and movedor.movendo and is_instance_valid(movedor.alvo):
			lista.append(movedor.alvo)
	return lista


## A construcao levantada fica com o alfa de levantada (ou menor, se tambem cobre algo).
func alfas_extras(alfas: Dictionary) -> void:
	if movedor != null and movedor.movendo and is_instance_valid(movedor.alvo):
		alfas[movedor.alvo] = minf(alfas.get(movedor.alvo, 1.0), movedor.ALFA_LEVANTADA)
		_clareados.erase(movedor.alvo)  # levantada nao guarda memoria: solta, volta na hora


## Construcao com fileiras_bloqueiam_passo na ficha (o castelo): so as fileiras da frente
## barram o passo; as de tras (telhado) deixam o heroi passar por tras do desenho.
func bloqueia_passo(dono: Node, casa: Vector2i) -> bool:
	if "ficha" in dono and dono.ficha != null and not dono.ficha.barra_passo:
		return false  # lote F3 (base): a tocha nao barra
	if not ("ficha" in dono) or dono.ficha == null or dono.ficha.fileiras_bloqueiam_passo <= 0:
		return true
	return VilaNoMapa.bloqueia_passo(dono, casa)


## Meio da area do castelo: a camera da torre comeca olhando para ele (o no fica no pe,
## na borda de baixo; olhar para o pe subiria a base meia altura do castelo na tela).
func _meio_do_castelo() -> Vector2:
	if castelo == null:  # mundo grande antes de fundar
		return heroi.position if heroi != null else Vector2.ZERO
	return centro_da_area(castelo.dados_casa(), castelo.ficha.tamanho)
