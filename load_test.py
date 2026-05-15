import time
import re
import os

# ==========================================
# 1. GERADOR DO MONOLITO DE 5 MILHÕES DE LINHAS
# ==========================================
def gerar_monolito_cobol(caminho_arquivo, total_linhas=5000000):
    print(f"[*] Iniciando forja do Monolito COBOL ({total_linhas:,} linhas)...")
    start_time = time.perf_counter()
    
    # Parâmetros de geração
    linhas_por_bloco = 5000
    total_blocos = total_linhas // linhas_por_bloco
    
    with open(caminho_arquivo, 'w', encoding='utf-8') as f:
        f.write("IDENTIFICATION DIVISION.\n")
        f.write("PROGRAM-ID. MONOLITO-TITANICO.\n")
        f.write("DATA DIVISION.\n")
        f.write("01 WS-VARIAVEL PIC 9(9) VALUE 0.\n")
        f.write("PROCEDURE DIVISION.\n")
        
        for i in range(total_blocos):
            f.write(f"BLOCO-DE-NEGOCIO-{i}.\n")
            
            # Injeta o domínio estratégico a cada 10 blocos
            if i % 10 == 0:
                f.write("    READ ARQ-PAGAMENTO-CARTAO\n")
            elif i % 7 == 0:
                f.write("    WRITE ARQ-NOTA-FISCAL\n")
            
            # Gera milhares de linhas de código espaguete "inútil" para estressar o parser
            f.writelines(["    COMPUTE WS-VARIAVEL = WS-VARIAVEL + 1\n"] * (linhas_por_bloco - 3))
            
            # Lógica de saltos (GO TO e Ciclos)
            if i < total_blocos - 1:
                if i > 0 and i % 5 == 0:
                    # Cria um back-edge (Ciclo) de volta para um bloco anterior
                    f.write(f"    IF WS-VARIAVEL > 100 GO TO BLOCO-DE-NEGOCIO-{i-2}.\n")
                f.write(f"    GO TO BLOCO-DE-NEGOCIO-{i+1}.\n")
            else:
                f.write("    DISPLAY 'FIM DO PROGRAMA'.\n")
                
    end_time = time.perf_counter()
    tamanho_mb = os.path.getsize(caminho_arquivo) / (1024 * 1024)
    print(f"[+] Forja concluída! Arquivo criado: {tamanho_mb:.2f} MB em {end_time - start_time:.2f} segundos.\n")

# ==========================================
# 2. MOTOR DE TRANSPILAÇÃO (V4 ATUALIZADO)
# ==========================================
DICIONARIO_VALOR = {
    r"PAGAMENTO|PGTO|CARTAO|SALDO": "TOKEN_PAGAMENTO",
    r"CLIENTE|CLI|CADASTRO": "TOKEN_CLIENTE",
    r"ESTOQUE|LOGISTICA|PRODUTO": "TOKEN_LOGISTICA",
    r"NF|FATURA|NOTA|FISCAL": "TOKEN_FATURAMENTO"
}

class BasicBlock:
    def __init__(self, id_block, nome_rotina):
        self.id = id_block
        self.nome = nome_rotina
        self.instrucoes_count = 0
        self.tokens_valor = set()
        self.sucessores = []
    
    def adicionar_instrucao(self, linha):
        self.instrucoes_count += 1
        # Busca tokens apenas se a linha tiver um verbo I/O (Otimização extra)
        if "READ" in linha or "WRITE" in linha:
            for padrao, token in DICIONARIO_VALOR.items():
                if re.search(padrao, linha, re.IGNORECASE):
                    self.tokens_valor.add(token)

class ControlFlowGraph:
    def __init__(self):
        self.blocos = {}
        self.raiz_id = None

def leitor_cobol_fisico(caminho_arquivo):
    """Lê do disco fisicamente via generator. Memória constante."""
    with open(caminho_arquivo, 'r', encoding='utf-8') as f:
        for linha in f:
            yield linha.strip()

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
            bloco_atual.adicionar_instrucao(linha)
            if "GO TO" in linha or "PERFORM" in linha:
                destino = linha.split()[-1].replace(".", "")
                bloco_atual.sucessores.append(destino)

    nome_para_id = {b.nome: b.id for b in cfg.blocos.values()}
    for bloco in cfg.blocos.values():
        bloco.sucessores = [nome_para_id[suc] for suc in bloco.sucessores if suc in nome_para_id]
        
    return cfg

def calcular_dominadores(cfg):
    todos_blocos = set(cfg.blocos.keys())
    dominadores = {no: todos_blocos.copy() for no in todos_blocos}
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
            if destino in dominadores[origem]:
                arestas_retorno.add((origem, destino))
                
    return arestas_retorno

def gerar_mermaid_compilado(cfg, arestas_retorno):
    linhas = ["flowchart TD"]
    grupos_valor = {}
    
    for b in cfg.blocos.values():
        token = list(b.tokens_valor)[0] if b.tokens_valor else "TECNICO"
        grupos_valor.setdefault(token, []).append(b)
        
    for token, blocos in grupos_valor.items():
        if token != "TECNICO":
            linhas.append(f"\n    subgraph {token}[\"Domínio: {token.replace('TOKEN_', '')}\"]")
            linhas.append("        direction TB")
        for b in blocos:
            rotulo = f"{b.nome}\\n({b.instrucoes_count:,} linhas)"
            linhas.append(f"        {b.id}([\"{rotulo}\"])")
        if token != "TECNICO": linhas.append("    end")
            
    linhas.append("\n    %% Fluxo de Controle Otimizado")
    for origem, bloco in cfg.blocos.items():
        for destino in bloco.sucessores:
            tipo_seta = "-.->|Loop Matemático|" if (origem, destino) in arestas_retorno else "-->"
            linhas.append(f"    {origem} {tipo_seta} {destino}")
            
    return "\n".join(linhas)

# ==========================================
# 3. EXECUÇÃO DO TESTE
# ==========================================
if __name__ == "__main__":
    ARQUIVO_COBOL = "legacy_mainframe_5M.cbl"
    SAIDA_MERMAID = "value_stream_map.mmd"
    
    # 1. Gera os 5 Milhões de linhas
    gerar_monolito_cobol(ARQUIVO_COBOL, total_linhas=5000000)
    
    print("[*] Iniciando Transpilador (Lexer de Fluxo + Árvore de Dominadores)...")
    start_transpiler = time.perf_counter()
    
    # 2. Pipeline de Compilação
    gerador = leitor_cobol_fisico(ARQUIVO_COBOL)
    cfg_otimizado = construir_ir_blocos(gerador)
    arestas_loop = calcular_dominadores(cfg_otimizado)
    mermaid_final = gerar_mermaid_compilado(cfg_otimizado, arestas_loop)
    
    # 3. Salva no disco
    with open(SAIDA_MERMAID, 'w', encoding='utf-8') as f:
        f.write(mermaid_final)
        
    end_transpiler = time.perf_counter()
    
    print(f"[+] Transpilação de 5 Milhões de linhas CONCLUÍDA!")
    print(f"    Tempo total de parsing e matemática: {end_transpiler - start_transpiler:.3f} segundos.")
    print(f"    Blocos extraídos: {len(cfg_otimizado.blocos)}")
    print(f"    Loops identificados: {len(arestas_loop)}")
    print(f"    Resultado salvo em: {SAIDA_MERMAID}")