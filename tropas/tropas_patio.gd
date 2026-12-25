extends Node
## Tropas no patio (Etapa 3, lotes T2 e T3): cada tropa pronta do exercito (Jogo.exercito)
## fica parada no patio do quartel, uma por casa, virada para longe do quartel.
## A fila (ainda treinando) nao aparece.
## Ordem fixa, para o arranjo ser o mesmo toda vez que o jogo abre: soldados, depois
## arqueiros e magos (Jogo.TROPAS_TREINO), da fileira mais perto do quartel para o fundo
## e da esquerda (x menor) para a direita. Usa o patio do nivel do quartel em uso: a melhoria
## nao mexe nelas ate terminar.
## A posicao vem do quartel e do exercito: nada e gravado (o save nao muda).
## As tropas NAO entram na ocupacao do mapa: o heroi passa por elas e o toque continua
## achando o quartel, a arvore ou o chao (objeto_na_posicao so olha Sprite2D).
## Quartel sem espaco para o patio (save antigo): nenhuma tropa aparece, o exercito fica
## igual e o aviso "mova o quartel" continua.
##
## Andar (T3): ao abrir a base cada tropa ja esta na casa dela. Depois, a tropa nova (treino
## terminou) sai da porta do quartel e anda ate a casa dela, e quando o arranjo muda (mover o
## quartel, melhoria pronta) as tropas andam ate a casa nova, pela busca de caminho
## (caminho/caminho_base.gd), desviando do que bloqueia. Se o mapa muda no meio (construiu no
## caminho), a rota e refeita. Sem caminho possivel: a tropa aparece direto na casa dela.
## Andar e movimento, como o do heroi: usa o tempo do quadro (treino e obra seguem a hora).

const Tropa := preload("res://tropas/tropa.gd")
const CaminhoBase := preload("res://caminho/caminho_base.gd")
const PE := Vector2(11, 21)   ## ponto de apoio das tropas mini (assets/LISTA.md)
const META_TROPA := "tropa"   ## metadado com o tipo da tropa
## Maior tempo (s) que a tropa anda num quadro. Depois de Alt+Tab, celular em segundo plano
## ou um quadro lento, o tempo do quadro vem grande e ela pularia varias casas de uma vez:
## limitado, ela so continua andando de onde estava (valor provisorio, nao vem do GDD).
const PASSO_MAXIMO := 0.1
## Ate quantas casas em volta a tropa procura uma casa livre quando construiram em cima dela.
const RAIO_SAIR := 2

var mapa: Node2D
var caminho: CaminhoBase
var teleportes := 0           ## tropas que apareceram direto na casa por falta de caminho
var _assinatura := []         ## [[tipo, casa], ...] do arranjo pedido agora
var _lista: Array = []        ## as tropas, na ordem do arranjo
var _montado := false         ## false so na primeira montagem (abrir a base: sem andar)


## Liga ao mapa da base e monta as tropas (ja nas casas delas). Depois o mapa chama
## atualizar() junto com o aviso do patio (mapa_base.atualizar_aviso_patio: a cada
## estado_mudou e depois de construir, mover ou melhorar).
func configurar(m: Node2D) -> void:
	mapa = m
	caminho = CaminhoBase.new(m)
	atualizar()
	_montado = true


## Tipos das tropas prontas, na ordem do arranjo.
static func tipos_em_ordem(exercito: Dictionary) -> Array[String]:
	var lista: Array[String] = []
	for tipo in Jogo.TROPAS_TREINO:
		for i in maxi(0, int(exercito.get(tipo, 0))):
			lista.append(tipo)
	return lista


## Casas do patio do quartel na ordem do arranjo (fileira mais perto do quartel primeiro,
## depois da esquerda para a direita). Vazio sem quartel ou com o patio sem espaco.
func casas_em_ordem() -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	var q: Node2D = mapa._no_do_quartel()
	if q == null or q in mapa.quarteis_sem_patio():
		return casas
	# patio do nivel EM USO: durante a melhoria as tropas ficam onde estavam (o 3x3 fica dentro
	# do 4x4 reservado) e so se espalham quando o nivel novo vale
	casas = mapa.casas_patio("quartel", Vector2i(q.dados.casa[0], q.dados.casa[1]), maxi(1, Jogo.nivel_quartel()))
	casas.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	return casas


## Arranjo que deveria estar na tela: [[tipo, casa], ...].
func arranjo() -> Array:
	var tipos := tipos_em_ordem(Jogo.exercito)
	var casas := casas_em_ordem()
	var lista := []
	for i in mini(tipos.size(), casas.size()):
		lista.append([tipos[i], casas[i]])
	return lista


## Tropas desenhadas agora (nos), na ordem do arranjo.
func tropas() -> Array:
	return _lista.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())


## Quantas tropas estao andando agora.
func andando() -> int:
	return tropas().filter(func(t): return t.has_meta("rota")).size()


## Casa (fracionada) onde a tropa esta agora.
static func pos_de(t: Node) -> Vector2:
	return t.get_meta("pos")


## Acerta as tropas se o arranjo mudou (treino terminou, quartel mudou de lugar ou de nivel):
## as que ja existem andam ate a casa nova; as novas saem da porta do quartel.
func atualizar() -> void:
	if mapa == null or not is_instance_valid(mapa):
		return
	var novo := arranjo()
	if novo == _assinatura:
		return
	_assinatura = novo
	var sobrando := {}  # tipo -> tropas desse tipo que ja estao na tela, na ordem
	for t in tropas():
		sobrando.get_or_add(t.get_meta(META_TROPA), []).append(t)
	var lista := []
	for i in novo.size():
		var tipo: String = novo[i][0]
		var casa: Vector2i = novo[i][1]
		var livres: Array = sobrando.get(tipo, [])
		var t: AnimatedSprite2D
		if livres.is_empty():
			t = _criar(tipo, casa, i)
			if _montado:
				_sair_da_porta(t)
		else:
			t = livres.pop_front()
		t.set_meta("casa_patio", casa)
		_mandar(t, casa)
		lista.append(t)
	for tipo in sobrando:
		for t in sobrando[tipo]:
			mapa.objetos.remove_child(t)
			t.queue_free()
	_lista = lista


## Anda as tropas dt segundos. Se o mapa mudou (a grade foi refeita), quem esta andando
## refaz a rota a partir de onde esta.
func passar(dt: float) -> void:
	if mapa == null or andando() == 0:
		return  # tropas paradas: nada a fazer (nem conferir a grade)
	caminho.atualizar()
	var passo := minf(dt, PASSO_MAXIMO)
	for t in tropas():
		if not t.has_meta("rota"):
			continue
		if int(t.get_meta("versao")) != caminho.refeitas:
			_mandar(t, t.get_meta("casa_patio"))
			if not t.has_meta("rota"):
				continue
		_andar(t, passo)


func _process(delta: float) -> void:
	passar(delta)


func _criar(tipo: String, casa: Vector2i, i: int) -> AnimatedSprite2D:
	var t: AnimatedSprite2D = Tropa.new()
	t.name = "Tropa%d_%d" % [i, Time.get_ticks_usec()]
	var f: Resource = Jogo.ficha_tropa(tipo)
	t.sprite_frames = f.animacoes
	t.escala_andar = Tropa.ritmo_andar(tipo, f.velocidade, mapa.mundo_de(Vector2.RIGHT).distance_to(mapa.mundo_de(Vector2.ZERO)),
		f.animacoes.get_animation_speed("andar_sudeste"))
	t.offset = -PE
	t.estado = "parado"
	t.direcao = _frente()
	t.set_meta(META_TROPA, tipo)
	t.set_meta("pos", Vector2(casa))
	t.position = mapa.centro_da_casa(casa)
	mapa.objetos.add_child(t)
	return t


## Poe a tropa nova na porta do quartel (meio da face da frente).
func _sair_da_porta(t: Node2D) -> void:
	var q: Node2D = mapa._no_do_quartel()
	if q == null:
		return
	var tam: Vector2i = q.ficha.tamanho
	var porta := Vector2i(q.dados.casa[0], q.dados.casa[1]) + Vector2i(tam.x / 2, tam.y)
	t.set_meta("pos", Vector2(porta) - Vector2(0, 0.5))
	t.position = mapa.mundo_de(pos_de(t))


## Manda a tropa andar ate a casa (rota pela busca de caminho); sem caminho, ela aparece la.
## Se construiram em cima de onde ela esta, ela sai para a casa livre mais perto e segue.
func _mandar(t: AnimatedSprite2D, casa: Vector2i) -> void:
	var pos := pos_de(t)
	if pos.is_equal_approx(Vector2(casa)):
		_parar(t)
		return
	var de := Vector2i(pos.round())
	var r := caminho.rota(de, casa)
	if r.is_empty() and not caminho.livre(de):
		r = _rota_saindo(de, casa, pos)
	if r.is_empty():
		t.set_meta("pos", Vector2(casa))
		teleportes += 1
		_parar(t)
		return
	t.set_meta("rota", r)
	# rota refeita no meio do passo (um pedaco montou, a grade mudou): se a tropa ja saiu da
	# primeira casa em direcao a segunda, segue para a segunda em vez de voltar ao meio da casa
	var ja_passou: bool = r.size() > 1 and pos.distance_to(Vector2(r[1])) < Vector2(r[0]).distance_to(Vector2(r[1]))
	t.set_meta("passo", 1 if ja_passou else 0)
	t.set_meta("versao", caminho.refeitas)
	t.estado = "andar"
	t.tocar()


## A tropa esta numa casa que virou construcao: rota a partir da casa livre mais perto (ate
## RAIO_SAIR casas) que ainda chega ao destino. Vazio se nenhuma serve.
func _rota_saindo(de: Vector2i, casa: Vector2i, pos: Vector2) -> Array[Vector2i]:
	for raio in range(1, RAIO_SAIR + 1):
		var volta: Array[Vector2i] = []
		for dy in range(-raio, raio + 1):
			for dx in range(-raio, raio + 1):
				var c := de + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == raio and caminho.livre(c):
					volta.append(c)
		volta.sort_custom(func(a: Vector2i, b: Vector2i): return pos.distance_to(Vector2(a)) < pos.distance_to(Vector2(b)))
		for c in volta:
			var r := caminho.rota(c, casa)
			if not r.is_empty():
				return r
	return []


func _andar(t: AnimatedSprite2D, dt: float) -> void:
	var velocidade: float = Jogo.ficha_tropa(t.get_meta(META_TROPA)).velocidade  # casas/s
	var falta := velocidade * dt
	var r: Array = t.get_meta("rota")
	var i: int = t.get_meta("passo")
	var pos := pos_de(t)
	while falta > 0.0 and i < r.size():
		var alvo := Vector2(r[i])
		var d := pos.distance_to(alvo)
		if d > 0.001:
			t.direcao = Tropa.direcao_de(mapa.mundo_de(alvo) - mapa.mundo_de(pos), t.direcao)
		if d <= falta:
			pos = alvo
			falta -= d
			i += 1
		else:
			pos += (alvo - pos) / d * falta
			falta = 0.0
	t.set_meta("pos", pos)
	t.set_meta("passo", i)
	t.position = mapa.mundo_de(pos)
	if i >= r.size():
		_parar(t)
	else:
		t.estado = "andar"
		t.tocar()


func _parar(t: AnimatedSprite2D) -> void:
	t.remove_meta("rota")
	t.remove_meta("passo")
	t.remove_meta("versao")
	t.estado = "parado"
	t.direcao = _frente()
	t.position = mapa.mundo_de(pos_de(t))
	if t.is_inside_tree():
		t.tocar()


## Virada para longe do quartel (a frente do patio: y maior).
func _frente() -> String:
	return Tropa.direcao_de(mapa.mundo_de(Vector2(0, 1)) - mapa.mundo_de(Vector2.ZERO))
