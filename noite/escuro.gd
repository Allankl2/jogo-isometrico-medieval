extends CanvasLayer
## Lote D2 (dia e noite): o escuro da noite no mundo grande. Uma camada de tela cheia entre o
## mundo e o HUD, com o shader noite/escuro.gdshader, que multiplica o que ja esta na tela (nao
## le a tela). A forca vem de Jogo.escuro(): 0 de dia, sobe no entardecer, 1 de noite e desce
## no amanhecer. De dia a camada fica invisivel (sem custo).
## - O HUD (loja, painel do quartel, avisos, tela de desmaio) fica na camada CAMADA_HUD, por
##   cima do escuro; o "Carregando..." (Telas) e o medidor ficam ainda mais em cima.
## - A previa de fundar, de noite, desenha na camada "AcimaDoEscuro" (segue a camera).
## - Luz suave em volta do heroi: raio de RAIO_LUZ_CASAS casas, contado pela camera de agora
##   (qualquer zoom, no chao e na torre).
## - O shader tem lugar para as luzes da vila (ate MAXIMO_LUZES): lote D3, abaixo.
## So o mundo grande cria esta camada: a base e a rua antigas nao tem noite.
## Lote D3: as luzes da vila (noite/luzes_vila.gd escolhe ate MAXIMO_LUZES). A posicao de todas as
## luzes, tambem a do heroi, e calculada de novo logo antes de desenhar (RenderingServer.frame_pre_draw):
## na troca de zoom a camera so assenta depois dos _process, e a luz atrasaria 1 quadro.
## Numeros provisorios (o GDD nao define): todas as constantes daqui.

const SHADER := preload("res://noite/escuro.gdshader")
const LuzesVila := preload("res://noite/luzes_vila.gd")

const CAMADA_ESCURO := 1          ## por cima do mundo (camada 0)
const CAMADA_ACIMA_DO_ESCURO := 2 ## a previa de fundar, de noite
const CAMADA_HUD := 3             ## o HUD do mundo (o mapa do mundo sobe o HUD para ca)
const FORCA_MAXIMA := 0.7         ## o escuro nunca passa de 70%
const BORDA := 0.15               ## o meio da tela fica em 85% da forca; as bordas, na forca inteira
const COR_NOITE := Color(0.0, 0.12, 0.38)  ## azul-escuro
const RAIO_LUZ_CASAS := 6.0       ## raio da luz do heroi, em casas
const MIOLO_LUZ := 0.45           ## parte do raio com a luz cheia
const LUZ_MAXIMA := 0.85          ## quanto do escuro a luz tira no miolo
const MAXIMO_LUZES := 12          ## luzes da vila que o shader aceita (D3)

var mapa: Node2D                  ## mundo/mapa_mundo.gd
var retangulo: ColorRect          ## a tela cheia com o shader
var acima: CanvasLayer            ## "AcimaDoEscuro": segue a camera, por cima do escuro
## Medidor (APK de teste): >= 0 troca o Jogo.escuro() por este valor (noite forcada, sem mexer no
## relogio nem no save). -1 = o escuro de verdade.
var forcado := -1.0
var luzes_vila: Node               ## noite/luzes_vila.gd (lote D3): quais construcoes dao luz
var _luzes_postas: Array = []      ## a ultima lista passada ao shader (so troca se mudou)


## Liga ao mapa do mundo: cria a tela cheia com o shader e a camada de cima. O mapa ja tem o heroi.
func configurar(m: Node2D) -> void:
	mapa = m
	layer = CAMADA_ESCURO
	retangulo = ColorRect.new()
	retangulo.name = "Tela"
	retangulo.mouse_filter = Control.MOUSE_FILTER_IGNORE  # o toque passa para o mundo
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("forca_maxima", FORCA_MAXIMA)
	mat.set_shader_parameter("borda", BORDA)
	mat.set_shader_parameter("cor_noite", COR_NOITE)
	mat.set_shader_parameter("miolo", MIOLO_LUZ)
	mat.set_shader_parameter("luz_maxima", LUZ_MAXIMA)
	mat.set_shader_parameter("qtd_luzes", 0)
	retangulo.material = mat
	add_child(retangulo)
	retangulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	acima = CanvasLayer.new()
	acima.name = "AcimaDoEscuro"
	acima.layer = CAMADA_ACIMA_DO_ESCURO
	acima.follow_viewport_enabled = true  # desenha nas casas do mundo, como se estivesse no mapa
	mapa.add_child(acima)
	luzes_vila = LuzesVila.new()
	luzes_vila.name = "LuzesVila"
	luzes_vila.mapa = mapa
	add_child(luzes_vila)
	atualizar()


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_antes_de_desenhar)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_antes_de_desenhar):
		RenderingServer.frame_pre_draw.disconnect(_antes_de_desenhar)


## Logo antes de desenhar o quadro: as luzes no lugar da camera de agora (de dia, nada).
func _antes_de_desenhar() -> void:
	if visible and retangulo != null:
		posicionar_luzes()


## A forca do escuro agora (0 a 1).
func forca() -> float:
	return forcado if forcado >= 0.0 else Jogo.escuro()


## true quando esta escurecendo (entardecer, noite, amanhecer ou a noite forcada).
func ativo() -> bool:
	return forca() > 0.0


func _process(_delta: float) -> void:
	atualizar()


## Liga ou desliga a camada e passa a forca e a luz do heroi para o shader.
func atualizar() -> void:
	var f := forca()
	visible = f > 0.0
	if not visible:
		return
	var mat := retangulo.material as ShaderMaterial
	mat.set_shader_parameter("forca", f)
	posicionar_luzes()


## Passa ao shader o tamanho da tela, a luz do heroi e as luzes da vila, pela camera de agora.
func posicionar_luzes() -> void:
	var mat := retangulo.material as ShaderMaterial
	var tela := get_viewport().get_visible_rect().size
	mat.set_shader_parameter("tamanho", tela)
	mat.set_shader_parameter("luz_heroi", luz_do_heroi())
	mat.set_shader_parameter("raio_heroi", raio_da_luz())
	if luzes_vila == null or mapa == null:
		return
	var lista: Array = luzes_vila.escolher(get_viewport().get_canvas_transform(), lado_na_tela(), tela, MAXIMO_LUZES)
	if lista != _luzes_postas:  # sem vila fica [] e nada muda no shader
		_luzes_postas = lista
		definir_luzes(lista)


## Lado de uma casa em px da tela, no zoom da camera de agora (0 sem o mapa).
func lado_na_tela() -> float:
	if mapa == null or mapa.chao == null:
		return 0.0
	var casa := Vector2(float(mapa.chao.tile_set.tile_size.x) * mapa.chao.global_scale.x, 0.0)
	return get_viewport().get_canvas_transform().basis_xform(casa).length()


## Centro da luz do heroi em px da tela (pela camera de agora).
func luz_do_heroi() -> Vector2:
	if mapa == null or mapa.heroi == null:
		return Vector2(-100000, -100000)
	return get_viewport().get_canvas_transform() * mapa.heroi.global_position


## Raio da luz do heroi em px da tela: RAIO_LUZ_CASAS casas no zoom da camera de agora.
func raio_da_luz() -> float:
	if mapa == null or mapa.heroi == null:
		return 0.0
	var lado: float = float(mapa.chao.tile_set.tile_size.x) * mapa.chao.global_scale.x
	return get_viewport().get_canvas_transform().basis_xform(Vector2(RAIO_LUZ_CASAS * lado, 0.0)).length()


## Luzes da vila (lote D3: posicionar_luzes chama com a escolha de noite/luzes_vila.gd): [[centro em px da tela, raio em px], ...], ate
## MAXIMO_LUZES (as outras ficam de fora).
func definir_luzes(lista: Array) -> void:
	var centros := PackedVector2Array()
	var raios := PackedFloat32Array()
	for l in lista.slice(0, MAXIMO_LUZES):
		centros.append(l[0])
		raios.append(l[1])
	centros.resize(MAXIMO_LUZES)
	raios.resize(MAXIMO_LUZES)
	var mat := retangulo.material as ShaderMaterial
	mat.set_shader_parameter("luzes", centros)
	mat.set_shader_parameter("raios", raios)
	mat.set_shader_parameter("qtd_luzes", mini(lista.size(), MAXIMO_LUZES))
