def gerar_mermaid(cfg, arestas_retorno):
    linhas = ["flowchart TD"]
    grupos_valor = {}
    
    for b in cfg.blocos.values():
        grupos_valor.setdefault(b.dominio, []).append(b)
        
    for token, blocos in grupos_valor.items():
        if token != "CORE_TECNICO":
            linhas.append(f"\n    subgraph {token}[\"Domínio: {token}\"]")
            linhas.append("        direction TB")
        for b in blocos:
            rotulo = f"{b.nome}\\n({b.instrucoes_count} LOC)"
            linhas.append(f"        {b.id}([\"{rotulo}\"])")
        if token != "CORE_TECNICO": linhas.append("    end")
            
    linhas.append("\n    %% Fluxo Topológico")
    for origem, bloco in cfg.blocos.items():
        for destino in bloco.sucessores:
            tipo_seta = "-.->|Loop|" if (origem, destino) in arestas_retorno else "-->"
            linhas.append(f"    {origem} {tipo_seta} {destino}")
            
    return "\n".join(linhas)
