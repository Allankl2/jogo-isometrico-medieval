extends "res://mundo/mapa_iso.gd"
## A rua: area de luta fora da base. Comeca na outra ponta da ponte, com o fosso atras
## (na borda de x menor). Voltar pela ponte leva para a base (autoload Telas).
## Lote R1: so o chao, o fosso e a ponte. O bioma (terra seca -> corrupcao) vem no R2.

const NOME_CENA := "rua"
const TAMANHO := 48          ## casas de lado (provisorio)
const LARGURA_FOSSO := 2     ## o fosso fica nas colunas x = 0 e 1
const LINHA_PONTE := TAMANHO / 2
# ids das fontes no TileSet (o mesmo da base, por enquanto)
const TERRA := 1
const AGUA := 2
const CASAS_PONTE: Array[Vector2i] = [Vector2i(0, LINHA_PONTE), Vector2i(1, LINHA_PONTE)]
const CASA_SAIDA_PONTE := Vector2i(0, LINHA_PONTE)  ## fim da ponte: volta para a base
## Onde o heroi aparece ao sair da base: logo depois da ponte, virado para longe dela.
const CASA_CHEGADA_PONTE := Vector2i(LARGURA_FOSSO, LINHA_PONTE)
const DIRECAO_CHEGADA_PONTE := "sudeste"


func _ready() -> void:
	if Telas.abrir_cena_salva(NOME_CENA):
		return
	_rng.seed = 2027
	_gerar_chao()
	_montar_ponte(CASAS_PONTE, CASA_SAIDA_PONTE, "base")
	_criar_heroi()
	hud.configurar_cena(NOME_CENA)
	if Jogo.modo_camera != "chao":
		Jogo.mudar_modo_camera("chao")  # na rua nao ha torre
	heroi.camera.make_current()
	heroi.camera.reset_smoothing()


func nome_cena() -> String:
	return NOME_CENA


func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < TAMANHO and casa.y < TAMANHO


## true se a casa e do fosso (agua entre a rua e a base).
func no_fosso(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and casa.x < LARGURA_FOSSO


func casa_inicial_heroi() -> Vector2i:
	return CASA_CHEGADA_PONTE


func direcao_inicial_heroi() -> String:
	return DIRECAO_CHEGADA_PONTE


func _chao_bloqueia_objeto(fonte: int) -> bool:
	return fonte == AGUA


func _gerar_chao() -> void:
	for y in TAMANHO:
		for x in TAMANHO:
			var casa := Vector2i(x, y)
			chao.set_cell(casa, AGUA if no_fosso(casa) else TERRA, Vector2i.ZERO)
