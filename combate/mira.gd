extends RefCounted
## Mira do ataque sem a bolinha (GDD, decisao de 23/12/2026), em funcoes puras (testaveis
## sem cena): para que lado o heroi golpeia e que golpe o jeito de tocar pede.
## O ponto tocado escolhe a direcao: o lado mais perto entre os 4, medido do corpo do heroi
## (ALTURA_CORPO acima do pe), sem folga e sem depender de para onde ele olhava.
## O golpe (celular): vale o que acontecer primeiro. Passou de ARCO_PX antes de TEMPO_FORTE
## = arco; chegou a TEMPO_FORTE dentro de ARCO_PX = forte (deslizar depois nao muda);
## soltou antes dos dois = estocada (decisao do Allan, 23/12: tambem entre 0,25 e 0,4 s).
## No PC o clique esquerdo nao vira arco pela distancia (o arco e o clique direito).
## Provisorio (GDD: ajustar no teste do Redmi): TEMPO_FORTE, ARCO_PX e ALTURA_CORPO.

const Golpes := preload("res://combate/golpes.gd")

const ESTOCADA := Golpes.ESTOCADA
const ARCO := Golpes.HORIZONTAL   ## arco largo: ate 3 alvos, dano menor
const FORTE := Golpes.VERTICAL    ## golpe forte: 1 alvo, mais dano e alcance

const TEMPO_FORTE := 0.4    ## s segurando parado para o golpe forte (provisorio)
const ARCO_PX := 20.0       ## px de tela deslizando para o arco (provisorio)
const ALTURA_CORPO := 10.0  ## px acima do pe: de onde a direcao e medida (provisorio)


## Ponto do corpo do heroi (mundo) de onde a direcao e medida, a partir do pe.
static func origem(pe: Vector2) -> Vector2:
	return pe - Vector2(0.0, ALTURA_CORPO)


## Lado reto (direita, baixo, cima, esquerda) mais perto de "ponto" visto de "de", sem
## folga: so o angulo conta. Empate exato em 45 graus fica com o lado horizontal.
## Ponto em cima da origem: "" (o heroi nao vira).
static func direcao_para(de: Vector2, ponto: Vector2) -> String:
	var v := ponto - de
	if v == Vector2.ZERO:
		return ""
	if absf(v.x) >= absf(v.y):
		return "direita" if v.x > 0.0 else "esquerda"
	return "baixo" if v.y > 0.0 else "cima"


## Um toque (ou clique esquerdo) do comeco ao fim: decide o golpe com o que acontecer
## primeiro. Tempos em ms (relogio de quem usa), posicoes em px de tela.
class Toque:
	var inicio: Vector2      ## onde o dedo encostou (o arco sai para este lado)
	var inicio_ms: int
	var com_arco: bool       ## false no mouse: arrastar com o esquerdo nao vira arco
	var golpe := ""          ## decidido ("" = ainda nao)

	func _init(pos: Vector2, ms: int, arco := true) -> void:
		inicio = pos
		inicio_ms = ms
		com_arco = arco

	## Atualiza com a posicao e o tempo de agora. O tempo e conferido antes: quem chega
	## a TEMPO_FORTE sem ter passado de ARCO_PX ja e forte. Devolve o golpe decidido.
	func atualizar(pos: Vector2, ms: int) -> String:
		if golpe != "":
			return golpe
		if ms - inicio_ms >= roundi(TEMPO_FORTE * 1000.0):
			golpe = FORTE
		elif com_arco and pos.distance_to(inicio) > ARCO_PX:
			golpe = ARCO
		return golpe

	## Soltou: o golpe decidido, ou a estocada se nada decidiu antes.
	func soltar(pos: Vector2, ms: int) -> String:
		atualizar(pos, ms)
		return golpe if golpe != "" else ESTOCADA
