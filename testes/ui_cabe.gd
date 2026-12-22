extends RefCounted
## Ajudante dos testes de tela: confere que cada botao e texto visivel cabe inteiro na tela
## e que o texto de cada botao cabe dentro dele, com a margem interna (nao encosta na borda).


## Problemas encontrados em "raiz" (um no ou uma lista de nos; a tela tem o tamanho "area").
## Vazio = tudo cabe.
static func problemas(raiz, area: Rect2) -> Array:
	var lista := []
	for c in _controles(raiz):
		if not c.is_visible_in_tree() or c.size == Vector2.ZERO:
			continue
		var g: Rect2 = c.get_global_rect()
		if (c is Button or c is Label) and not area.grow(0.5).encloses(g):
			lista.append("%s fora da tela: %s" % [_nome(c), g])
		if c is Button and c.text != "":
			var fonte: Font = c.get_theme_font("font")
			var tam: int = c.get_theme_font_size("font_size")
			var largura: float = fonte.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			var caixa: StyleBox = c.get_theme_stylebox("disabled" if c.disabled else "normal")
			var margem := caixa.get_margin(SIDE_LEFT) + caixa.get_margin(SIDE_RIGHT)
			if margem < 8.0:
				lista.append("%s sem margem interna (%s)" % [_nome(c), margem])
			if largura + margem > c.size.x + 0.5:
				lista.append("%s texto \"%s\" nao cabe (%d + %d > %d)" % [_nome(c), c.text, largura, margem, c.size.x])
		elif c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and c.text != "":
			var fonte: Font = c.get_theme_font("font")
			var tam: int = c.get_theme_font_size("font_size")
			var largura: float = fonte.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			if largura > c.size.x + 0.5:
				lista.append("%s texto \"%s\" cortado (%d > %d)" % [_nome(c), c.text, largura, c.size.x])
			# texto dentro de um botao (cartao da loja, do quartel): o texto em si (nao so o
			# Label) cabe dentro do botao, com a margem interna dele
			var botao := _botao_acima(c)
			if botao != null:
				var dentro: Rect2 = area_interna(botao)
				var texto := retangulo_texto(c, largura)
				if not dentro.grow(0.5).encloses(texto):
					lista.append("%s texto \"%s\" sai do botao %s (%s fora de %s)" % [_nome(c), c.text,
						_nome(botao), texto, dentro])
	return lista


## Botoes visiveis (todos, inclusive os so de texto) com area de toque menor que "minimo"
## de altura ou de largura (80 px: uns 8 mm no Redmi 13C, o recomendado para o polegar).
## Mede a area do proprio botao na tela (get_global_rect), nao a da caixa em volta.
## raiz: no ou lista.
static func botoes_pequenos(raiz, minimo := 80.0) -> Array:
	var lista := []
	for c in _controles(raiz):
		if c is Button and c.is_visible_in_tree():
			var area: Vector2 = c.get_global_rect().size
			if area.x < minimo - 0.5 or area.y < minimo - 0.5:
				lista.append("%s: %s" % [_nome(c), area])
	return lista


## Botao mais perto acima do controle (pai, avo...), ou null.
static func _botao_acima(c: Node) -> Button:
	var p := c.get_parent()
	while p != null and p is Control:
		if p is Button:
			return p
		p = p.get_parent()
	return null


## Parte do botao onde o texto pode ficar: o retangulo menos a margem interna da caixa.
static func area_interna(b: Button) -> Rect2:
	var caixa: StyleBox = b.get_theme_stylebox("disabled" if b.disabled else "normal")
	var g := b.get_global_rect()
	return Rect2(g.position + Vector2(caixa.get_margin(SIDE_LEFT), caixa.get_margin(SIDE_TOP)),
		g.size - Vector2(caixa.get_margin(SIDE_LEFT) + caixa.get_margin(SIDE_RIGHT),
		caixa.get_margin(SIDE_TOP) + caixa.get_margin(SIDE_BOTTOM)))


## Retangulo (tela) ocupado pelo texto de uma linha do Label, pelo alinhamento dele.
static func retangulo_texto(l: Label, largura: float) -> Rect2:
	var g := l.get_global_rect()
	var x := g.position.x
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (g.size.x - largura) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += g.size.x - largura
	return Rect2(Vector2(x, g.position.y), Vector2(largura, g.size.y))


## Pares de botoes visiveis que ficam um por cima do outro (nada pode sobrepor). raiz: no ou
## lista (para conferir camadas diferentes juntas, como o HUD e os botoes da previa).
static func sobrepostos(raiz) -> Array:
	var botoes := _controles(raiz).filter(func(c): return c is Button and c.is_visible_in_tree())
	var lista := []
	for i in botoes.size():
		for j in range(i + 1, botoes.size()):
			var a: Rect2 = botoes[i].get_global_rect().grow(-0.5)
			var b: Rect2 = botoes[j].get_global_rect().grow(-0.5)
			if a.intersects(b):
				lista.append("%s x %s" % [_nome(botoes[i]), _nome(botoes[j])])
	return lista


static func _controles(raiz) -> Array:
	var lista := []
	if raiz is Array:
		for n in raiz:
			lista.append_array(_controles(n))
		return lista
	for f in raiz.get_children():
		if f is Control:
			lista.append(f)
		lista.append_array(_controles(f))
	return lista


static func _nome(c: Node) -> String:
	var t: String = c.text if "text" in c else ""
	return "%s(%s)" % [c.name, t]
