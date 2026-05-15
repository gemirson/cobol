#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}======================================================${NC}"
echo -e "${YELLOW} COBOL-Flow V4: Enterprise Compiler Optimization      ${NC}"
echo -e "${BLUE}======================================================${NC}"

PROJECT_DIR="cobol_flow_v4"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR" || exit

python3 -m venv venv

cat << 'EOF' > main.py
import re

# ==========================================
# 1. TAXONOMIA ESTRATÉGICA (DDD Reverso)
# ==========================================
DICIONARIO_VALOR = {
    r"PAGAMENTO|PGTO|CARTAO|SALDO": "TOKEN_PAGAMENTO",
    r"CLIENTE|CLI|CADASTRO": "TOKEN_CLIENTE",
    r"ESTOQUE|LOGISTICA|PRODUTO": "TOKEN_LOGISTICA",
    r"NF|FATURA|NOTA|FISCAL": "TOKEN_FATURAMENTO"
}

# ==========================================
# 2. REPRESENTAÇÃO INTERMEDIÁRIA (IR) - Keith Cooper
# ==========================================
class BasicBlock:
    """
    Um Bloco Básico é uma sequência de instruções com apenas
    uma entrada e uma saída. Reduz drasticamente o número de nós.
    """
    def __init__(self, id_block, nome_rotina):
        self.id = id_block
        self.nome = nome_rotina
        self.instrucoes = []
        self.tokens_valor = set()
        self.sucessores = []
    
    def adicionar_instrucao(self, linha):
        self.instrucoes.append(linha)
        # Extração de tokens em tempo de leitura (streaming)
        for padrao, token in DICIONARIO_VALOR.items():
            if re.search(padrao, linha, re.IGNORECASE):
                self.tokens_valor.add(token)

class ControlFlowGraph:
    def __init__(self):
        self.blocos = {}
        self.raiz_id = None
        
    def add_aresta(self, origem_id, destino_id):
        if origem_id in self.blocos:
            self.blocos[origem_id].sucessores.append(destino_id)

# ==========================================
# 3. STREAMING LEXER (Agnóstico a LOC)
# ==========================================
def leitor_cobol_infinito(caminho_arquivo_mock):
    """
    Simula um generator (yield) que leria um arquivo de 10 milhões de linhas
    sem jogar tudo na RAM. O(1) de uso de memória na leitura.
    """
    codigo_mock = [
        "DATA DIVISION.",
        "01 WS-CLIENTE PIC X(50).", # Ignorado
        "PROCEDURE DIVISION.",
        "INICIO-PROGRAMA.",
        "    READ ARQ-CADASTRO-CLIENTE",
        "    IF STATUS-PGTO = 'OK'",
        "       GO TO PROCESSA-PGTO.",
        "    GO TO TRATAMENTO-ERRO.",
        "PROCESSA-PGTO.",
        "    COMPUTE SALDO = SALDO - 100",
        "    PERFORM GERA-NOTA-FISCAL",
        "    GO TO INICIO-PROGRAMA.", # Ciclo de Mainframe
        "GERA-NOTA-FISCAL.",
        "    WRITE ARQ-LOGISTICA",
        "TRATAMENTO-ERRO.",
        "    DISPLAY 'FIM'."
    ]
    for linha in codigo_mock:
        yield linha.strip()

def construir_ir_blocos(gerador_linhas):
    cfg = ControlFlowGraph()
    bloco_atual = None
    in_procedure_division = False
    contador_blocos = 0
    
    for linha in gerador_linhas:
        if not linha: continue
        
        # Ignora tudo até chegar na execução real
        if "PROCEDURE DIVISION" in linha:
            in_procedure_division = True
            continue
            
        if not in_procedure_division:
            continue
            
        # Detecta um Novo Parágrafo/Rótulo (Quebra de Bloco)
        if linha.endswith("."):
            nome_paragrafo = linha.replace(".", "")
            if " " not in nome_paragrafo: # Heurística simples para rótulo
                contador_blocos += 1
                id_bloco = f"B{contador_blocos}"
                bloco_atual = BasicBlock(id_bloco, nome_paragrafo)
                cfg.blocos[id_bloco] = bloco_atual
                
                if cfg.raiz_id is None:
                    cfg.raiz_id = id_bloco
                continue
                
        # Se estamos dentro de um bloco, adicionamos a instrução
        if bloco_atual:
            bloco_atual.adicionar_instrucao(linha)
            
            # Avalia saltos para construir arestas do CFG
            if "GO TO" in linha or "PERFORM" in linha:
                destino = linha.split()[-1].replace(".", "")
                # Guardamos o nome do destino, resolveremos as arestas depois
                bloco_atual.sucessores.append(destino)

    # Resolve os nomes dos parágrafos para IDs de Blocos
    nome_para_id = {b.nome: b.id for b in cfg.blocos.values()}
    for bloco in cfg.blocos.values():
        sucessores_resolvidos = []
        for suc in bloco.sucessores:
            if suc in nome_para_id:
                sucessores_resolvidos.append(nome_para_id[suc])
        bloco.sucessores = sucessores_resolvidos
        
    return cfg

# ==========================================
# 4. ANÁLISE DE DOMINADORES (Data-Flow de Cooper)
# ==========================================
def calcular_dominadores(cfg):
    """
    Algoritmo iterativo de Keith Cooper para árvores de dominadores.
    Escala para O(N^2) no pior caso, infinitamente melhor que fatorial.
    """
    todos_blocos = set(cfg.blocos.keys())
    dominadores = {no: todos_blocos.copy() for no in todos_blocos}
    dominadores[cfg.raiz_id] = {cfg.raiz_id}
    
    mudou = True
    while mudou:
        mudou = False
        for no in todos_blocos:
            if no == cfg.raiz_id: continue
            
            # Predecessores do nó atual
            preds = [p for p in todos_blocos if no in cfg.blocos[p].sucessores]
            if not preds: continue
            
            # Intersecção dos dominadores dos predecessores
            interseccao = dominadores[preds[0]].copy()
            for p in preds[1:]:
                interseccao = interseccao.intersection(dominadores[p])
            
            novo_dom = interseccao.union({no})
            if dominadores[no] != novo_dom:
                dominadores[no] = novo_dom
                mudou = True
                
    # Detecta Back-Edges (Ciclos)
    arestas_retorno = set()
    for origem in todos_blocos:
        for destino in cfg.blocos[origem].sucessores:
            # Se o destino domina a origem, a aresta que volta pra ele é um ciclo
            if destino in dominadores[origem]:
                arestas_retorno.add((origem, destino))
                
    return arestas_retorno

# ==========================================
# 5. RENDERIZAÇÃO (Value Stream Agrupado)
# ==========================================
def gerar_mermaid_compilado(cfg, arestas_retorno):
    linhas = ["flowchart TD"]
    grupos_valor = {}
    
    for id_bloco, bloco in cfg.blocos.items():
        if not bloco.tokens_valor:
            token = "TECNICO"
        else:
            token = list(bloco.tokens_valor)[0] # Pega o domínio primário
            
        if token not in grupos_valor:
            grupos_valor[token] = []
        grupos_valor[token].append(bloco)
        
    for token, blocos in grupos_valor.items():
        if token != "TECNICO":
            linhas.append(f"\n    subgraph {token}[\"Domínio: {token.replace('TOKEN_', '')}\"]")
            linhas.append("        direction TB")
        
        for b in blocos:
            # Consolida o nome do bloco com o número de instruções (Peephole)
            qtd_linhas = len(b.instrucoes)
            rotulo = f"{b.nome} ({qtd_linhas} inst.)"
            linhas.append(f"        {b.id}([\"{rotulo}\"])")
            
        if token != "TECNICO":
            linhas.append("    end")
            
    linhas.append("\n    %% Fluxo de Controle Otimizado")
    for origem, bloco in cfg.blocos.items():
        for destino in bloco.sucessores:
            tipo_seta = "-.->|Loop|" if (origem, destino) in arestas_retorno else "-->"
            linhas.append(f"    {origem} {tipo_seta} {destino}")
            
    return "\n".join(linhas)

if __name__ == "__main__":
    gerador = leitor_cobol_infinito(None)
    cfg_otimizado = construir_ir_blocos(gerador)
    arestas_loop = calcular_dominadores(cfg_otimizado)
    mermaid_final = gerar_mermaid_compilado(cfg_otimizado, arestas_loop)
    
    print(mermaid_final)
EOF

chmod +x main.py

echo -e "${GREEN}SUCESSO! Otimização de compilador aplicada.${NC}"
echo -e "${BLUE}Execute:${NC}"
echo -e "  cd ${PROJECT_DIR} && source venv/bin/activate && python main.py"
echo -e "${BLUE}======================================================${NC}"