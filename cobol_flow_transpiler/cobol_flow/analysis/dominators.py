def calcular_dominadores(cfg):
    todos_blocos = set(cfg.blocos.keys())
    if not todos_blocos: return set()
    
    dominadores = {no: todos_blocos.copy() for no in todos_blocos}
    if cfg.raiz_id in dominadores:
        dominadores[cfg.raiz_id] = {cfg.raiz_id}
    
    mudou = True
    while mudou:
        mudou = False
        for no in todos_blocos:
            if no == cfg.raiz_id: continue
            preds = [p for p in todos_blocos if no in cfg.blocos[p].sucessores]
            if not preds: continue
            
            interseccao = dominadores[preds[0]].copy()
            for p in preds[1:]:
                interseccao = interseccao.intersection(dominadores[p])
            
            novo_dom = interseccao.union({no})
            if dominadores[no] != novo_dom:
                dominadores[no] = novo_dom
                mudou = True
                
    arestas_retorno = set()
    for origem in todos_blocos:
        for destino in cfg.blocos[origem].sucessores:
            if destino in dominadores.get(origem, set()):
                arestas_retorno.add((origem, destino))
                
    return arestas_retorno
