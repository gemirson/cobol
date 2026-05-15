import networkx as nx

try:
    from GraphRicciCurvature.OllivierRicci import OllivierRicci
    HAS_RICCI = True
except ImportError:
    HAS_RICCI = False

def estilhacar_monolito_por_geometria(cfg, limiar_corte=-0.1):
    """
    Usa a Curvatura de Ollivier-Ricci (Distância de Wasserstein) para fatiar o 
    Mainframe em Microsserviços baseados puramente em topologia de execução.
    """
    if not HAS_RICCI:
        print("[!] Aviso: GraphRicciCurvature não instalado. O fatiamento geométrico foi pulado.")
        return [], []

    print("[*] Iniciando Análise Geométrica (Ollivier-Ricci)...")
    
    # 1. Converte a IR (Intermediate Representation) para o formato Matemático
    G = nx.DiGraph()
    for bloco in cfg.blocos.values():
        G.add_node(bloco.id, nome=bloco.nome, loc=bloco.instrucoes_count)
        for sucessor in bloco.sucessores:
            G.add_edge(bloco.id, sucessor)
            
    if len(G.edges) == 0:
        return [], []

    # 2. Calcula a Curvatura de Ricci (Transporte Ótimo)
    orc = OllivierRicci(G, alpha=0.5, verbose="ERROR")
    orc.compute_ricci_curvature()
    G_ricci = orc.G.copy()
    
    # 3. O Cirurgião Topológico (Shattering)
    arestas_para_cortar = []
    for u, v, data in G_ricci.edges(data=True):
        curvatura = data.get('ricciCurvature', 0)
        # Se a curvatura for altamente negativa, é uma ponte entre domínios distintos
        if curvatura < limiar_corte:
            arestas_para_cortar.append((u, v))
            
    print(f"[*] Geometria concluída: {len(arestas_para_cortar)} 'Pontes Inter-Domínio' detectadas (Curvatura < {limiar_corte}).")
    
    # 4. Quebra o monolito cortando os acoplamentos fracos
    G_ricci.remove_edges_from(arestas_para_cortar)
    
    # 5. Mapeia os novos Bounded Contexts (Sub-grafos isolados)
    microsservicos = list(nx.weakly_connected_components(G_ricci))
    
    print(f"[+] O Monolito foi fatiado matematicamente em {len(microsservicos)} Microsserviços Coesos.")
    for i, micro in enumerate(microsservicos, 1):
        nomes = [G.nodes[n]['nome'] for n in micro]
        print(f"    - Micro {i}: {len(micro)} parágrafos -> {nomes}")
        
    return microsservicos, arestas_para_cortar
