extends Node2D
## Barra de tempo da obra, em cima da arte da construcao (filha do no da construcao).
## Mostra quanto da obra ja passou e os segundos que faltam; some quando a obra termina.
## Atualiza so quando a construcao pede (1 vez por segundo, pelo Timer unico do Jogo).

const LARGURA := 48.0
const ALTURA := 7.0
const FOLGA_ACIMA := 6.0       ## px entre o topo da arte e a barra
const COR_FUNDO := Color(0.118, 0.078, 0.059, 0.85)
const COR_CHEIA := Color("f2c14e")
const COR_TEXTO := Color.WHITE
const TAMANHO_TEXTO := 10

var dados: Dictionary
var ficha: DadosConstrucao
var fracao := 0.0     ## 0 = obra comecando, 1 = pronta
var faltam := 0       ## segundos


## Liga a barra a uma construcao e poe em cima do desenho (topo da parte opaca da arte).
func configurar(c: Dictionary, f: DadosConstrucao) -> void:
	dados = c
	ficha = f
	z_index = 5  # por cima das construcoes vizinhas
	var topo := -f.ponto_apoio.y
	if f.textura:
		var img := f.textura.get_image()
		if img:
			topo += img.get_used_rect().position.y
	position = Vector2(0, topo - FOLGA_ACIMA - ALTURA)
	atualizar()


## Le a hora do Jogo e redesenha; esconde quando a obra terminou.
func atualizar() -> void:
	faltam = Jogo.segundos_para_terminar(dados)
	visible = faltam > 0
	var total := maxf(ficha.tempo_obra, 1.0)
	fracao = clampf(1.0 - faltam / total, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(-LARGURA / 2.0, 0, LARGURA, ALTURA)
	draw_rect(r.grow(1.0), COR_FUNDO)
	draw_rect(Rect2(r.position, Vector2(r.size.x * fracao, r.size.y)), COR_CHEIA)
	var fonte := ThemeDB.fallback_font
	var texto := "%d s" % faltam
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO).x
	draw_string(fonte, Vector2(-largura / 2.0, -2), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO, COR_TEXTO)
