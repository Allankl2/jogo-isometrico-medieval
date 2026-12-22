extends RefCounted
## Contas do medidor de lag (funcoes puras, testaveis): percentis do tempo do quadro e
## quantos quadros passaram dos limites de engasgo. O mesmo calculo esta em
## tools/relatorio_medidor.py, que le o registro do celular.

const META_MS := 1000.0 / 60.0  ## 60 FPS estaveis (meta decidida pelo Allan, 22/12)
const ENGASGO_MS := 33.0        ## quadro acima disso = engasgo (2 quadros de 60 FPS)
const ENGASGO_FORTE_MS := 50.0  ## quadro acima disso = engasgo forte (meta: nenhum andando)


## Valor do percentil p (0 a 100) pela posicao mais proxima, na lista ja ORDENADA.
static func percentil(ordenados: Array, p: float) -> float:
	if ordenados.is_empty():
		return 0.0
	var i := clampi(ceili(p / 100.0 * ordenados.size()) - 1, 0, ordenados.size() - 1)
	return float(ordenados[i])


## Resumo de uma lista de tempos de quadro (ms): comum (p50), p95, p99, pior e quantos
## passaram da meta e dos dois limites de engasgo.
static func resumo(quadros_ms: Array) -> Dictionary:
	var o := quadros_ms.duplicate()
	o.sort()
	var acima_meta := 0
	var engasgos := 0
	var fortes := 0
	for q in o:
		if q > META_MS:
			acima_meta += 1
		if q > ENGASGO_MS:
			engasgos += 1
		if q > ENGASGO_FORTE_MS:
			fortes += 1
	return {"quadros": o.size(), "p50": percentil(o, 50), "p95": percentil(o, 95), "p99": percentil(o, 99),
		"pior": float(o[-1]) if not o.is_empty() else 0.0, "acima_meta": acima_meta,
		"engasgos": engasgos, "engasgos_fortes": fortes}
