extends RefCounted
## Regra dos testes de tempo medidos em muitos quadros (proposta do qa, medida na main 71d9547).
## Um tranco isolado do PC passa; lentidao constante ou repetida reprova. A meta de 60 FPS no
## celular nao muda. Nao rodar estes testes ao lado de outra copia dos testes ou do jogo aberto.

## Passo de quadro (tropas, arena): reprova com media >= 1,0 ms, p95 >= 2,0 ms ou mais de
## max(1, 1% dos quadros) acima de 4,0 ms.
const MEDIA_MS := 1.0
const P95_MS := 2.0
const PICO_MS := 4.0
## Montagem da rua: reprova com mais de 1 quadro acima de 3,0 ms, ou com a mediana dos quadros
## com montagem (acima de 0,5 ms) acima de 2,5 ms.
const PICO_MONTAGEM_MS := 3.0
const PICOS_MONTAGEM := 1
const COM_MONTAGEM_MS := 0.5
const MEDIANA_MONTAGEM_MS := 2.5


static func media(ms: Array) -> float:
	var t := 0.0
	for v in ms:
		t += v
	return t / maxi(1, ms.size())


## Valor no percentil p (0 a 1), pelo vizinho mais perto na lista ordenada.
static func percentil(ms: Array, p: float) -> float:
	if ms.is_empty():
		return 0.0
	var o := ms.duplicate()
	o.sort()
	return o[clampi(ceili(p * o.size()) - 1, 0, o.size() - 1)]


static func picos(ms: Array, teto: float) -> int:
	return ms.filter(func(v): return v > teto).size()


## "" se os quadros passam; senao o motivo, com media, p95 e numero de picos.
static func erro_quadros(ms: Array) -> String:
	var m := media(ms)
	var p95 := percentil(ms, 0.95)
	var n := picos(ms, PICO_MS)
	var limite := maxi(1, floori(ms.size() * 0.01))
	var e := []
	if m >= MEDIA_MS:
		e.append("media")
	if p95 >= P95_MS:
		e.append("p95")
	if n > limite:
		e.append("picos")
	if e.is_empty():
		return ""
	return "%s: media %.3f ms, p95 %.3f ms, %d picos acima de %.1f ms (ate %d), %d quadros" % [
		"/".join(e), m, p95, n, PICO_MS, limite, ms.size()]


## "" se a montagem passa; senao o motivo, com a mediana, o p95 e o numero de picos.
static func erro_montagem(ms: Array) -> String:
	var com := ms.filter(func(v): return v > COM_MONTAGEM_MS)
	var mediana := percentil(com, 0.5)
	var n := picos(ms, PICO_MONTAGEM_MS)
	var e := []
	if n > PICOS_MONTAGEM:
		e.append("picos")
	if mediana > MEDIANA_MONTAGEM_MS:
		e.append("mediana")
	if e.is_empty():
		return ""
	return "%s: mediana %.3f ms (%d quadros com montagem), p95 %.3f ms, %d picos acima de %.1f ms, %d quadros" % [
		"/".join(e), mediana, com.size(), percentil(com, 0.95), n, PICO_MONTAGEM_MS, ms.size()]


## Resumo para o print dos testes.
static func resumo(ms: Array) -> String:
	return "media %.3f ms, p95 %.3f ms, pior %.3f ms, %d quadros" % [media(ms), percentil(ms, 0.95),
		ms.max() if not ms.is_empty() else 0.0, ms.size()]
