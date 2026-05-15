from cobol_flow.core.graph import ControlFlowGraph
from cobol_flow.core.basic_block import BasicBlock
from cobol_flow.domain.extractor import extrair_dominio
from cobol_flow.ai.tech_ba_agent import extrair_contrato_com_ia

def construir_ir_blocos(gerador_linhas):
    cfg = ControlFlowGraph()
    bloco_atual = None
    in_procedure = False
    contador_blocos = 0
    
    for linha in gerador_linhas:
        if not linha: continue
        if "PROCEDURE DIVISION" in linha:
            in_procedure = True
            continue
        if not in_procedure: continue
            
        if linha.endswith("."):
            nome_paragrafo = linha.replace(".", "")
            if " " not in nome_paragrafo:
                contador_blocos += 1
                id_bloco = f"B{contador_blocos}"
                bloco_atual = BasicBlock(id_bloco, nome_paragrafo)
                cfg.blocos[id_bloco] = bloco_atual
                if cfg.raiz_id is None: cfg.raiz_id = id_bloco
                continue
                
        if bloco_atual:
            bloco_atual.instrucoes_count += 1
            bloco_atual.instrucoes.append(linha) # Guarda para o LLM
            
            if "READ" in linha or "WRITE" in linha or "CALL" in linha:
                extrair_dominio(bloco_atual, linha)
                
            if "GO TO" in linha or "PERFORM" in linha:
                destino = linha.split()[-1].replace(".", "")
                bloco_atual.sucessores.append(destino)

    nome_para_id = {b.nome: b.id for b in cfg.blocos.values()}
    for bloco in cfg.blocos.values():
        bloco.sucessores = [nome_para_id[suc] for suc in bloco.sucessores if suc in nome_para_id]
        
        # INTEGRAÇÃO DO LLM (O Agente BA atua aqui nas fronteiras extraídas)
        extrair_contrato_com_ia(bloco)
        
    return cfg
