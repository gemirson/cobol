#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}==================================================${NC}"
echo -e "${BLUE}   COBOL-Flow Transpiler v2.0 (Math + Anchor)     ${NC}"
echo -e "${BLUE}==================================================${NC}"

PROJECT_DIR="cobol_flow_v2"
echo -e "${GREEN}[*] Criando diretório: ./${PROJECT_DIR}${NC}"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR" || exit

echo -e "${GREEN}[*] Configurando ambiente virtual (venv)...${NC}"
python3 -m venv venv

echo -e "${GREEN}[*] Escrevendo o motor principal em main.py...${NC}"
cat << 'EOF' > main.py
import random

class NóCOBOL:
    def __init__(self, id_no, tipo, conteudo):
        self.id = id_no
        self.tipo = tipo
        self.conteudo = conteudo
        self.primo = 1

class GrafoCOBOL:
    def __init__(self):
        self.nos = {}
        self.arestas = []
        
    def adicionar_no(self, id_no, tipo, conteudo):
        self.nos[id_no] = NóCOBOL(id_no, tipo, conteudo)
        
    def adicionar_aresta(self, origem, destino, label=""):
        self.arestas.append((origem, destino, label))

def parser_cobol_mock():
    """Gera o AST Mock do nosso COBOL legado."""
    grafo = GrafoCOBOL()
    grafo.adicionar_no('A', 'IO', 'READ ARQ-ENTRADA')
    grafo.adicionar_no('B', 'IF', 'IDADE > 18')
    grafo.adicionar_no('C', 'PERFORM', 'MAIOR-IDADE')
    grafo.adicionar_no('D', 'PERFORM', 'MENOR-IDADE')
    grafo.adicionar_no('E', 'IO', 'DISPLAY "FIM"')
    
    grafo.adicionar_aresta('A', 'B', 'Sucesso')
    grafo.adicionar_aresta('A', 'E', 'AT END')
    grafo.adicionar_aresta('B', 'C', 'Sim')
    grafo.adicionar_aresta('B', 'D', 'Não')
    grafo.adicionar_aresta('C', 'A', 'Retorno Loop')
    grafo.adicionar_aresta('D', 'A', 'Retorno Loop')
    return grafo

def aplicar_teoria_numeros(grafo):
    """Atribui números primos a cada vértice."""
    def gerar_primos(n):
        primos, num = [], 2
        while len(primos) < n:
            if all(num % i != 0 for i in range(2, int(num**0.5) + 1)):
                primos.append(num)
            num += 1
        return primos

    primos = gerar_primos(len(grafo.nos))
    for i, chave in enumerate(grafo.nos.keys()):
        grafo.nos[chave].primo = primos[i]

def rastrear_ciclos(grafo, raiz_id):
    """
    Usa Teoria dos Números para encontrar ciclos.
    Se o produto do caminho for divisível pelo primo do próximo nó,
    esse nó já foi visitado no caminho atual.
    """
    arestas_retorno = set()
    visitados = set()
    
    def dfs(no_id, produto_caminho):
        no_atual = grafo.nos[no_id]
        novo_produto = produto_caminho * no_atual.primo
        visitados.add(no_id)
        
        for origem, destino, _ in grafo.arestas:
            if origem == no_id:
                vizinho = grafo.nos[destino]
                # Teste fundamental: P % p_i == 0
                if novo_produto % vizinho.primo == 0:
                    arestas_retorno.add((origem, destino))
                elif destino not in visitados:
                    dfs(destino, novo_produto)
                    
    dfs(raiz_id, 1)
    return arestas_retorno

def fitness_ag(ordem_nos, grafo, arestas_retorno, raiz_id):
    """
    Função de custo que combina âncora de gravidade e isolamento de ciclos.
    """
    penalidade = 0
    posicoes = {n: i for i, n in enumerate(ordem_nos)}
    
    # 1. Âncora de Gravidade: Nó raiz DEVE ficar no topo
    penalidade += (posicoes[raiz_id] * 5000)
    
    # 2. Roteamento de Arestas
    for origem, destino, _ in grafo.arestas:
        is_ciclo = (origem, destino) in arestas_retorno
        
        if not is_ciclo:
            # Fluxo normal: penaliza se origem estiver abaixo do destino
            if posicoes[origem] >= posicoes[destino]:
                penalidade += ((posicoes[origem] - posicoes[destino]) * 10)
        else:
            # Fluxo de ciclo: isento de penalidade direcional, pois DEVE voltar
            pass 
            
    return 1.0 / (1.0 + penalidade)

def otimizacao_genetica(grafo, arestas_retorno, raiz_id, geracoes=200):
    """Motor Evolutivo."""
    chaves_nos = list(grafo.nos.keys())
    melhor_ordem = chaves_nos[:]
    melhor_fitness = fitness_ag(melhor_ordem, grafo, arestas_retorno, raiz_id)
    
    for _ in range(geracoes):
        candidato = melhor_ordem[:]
        idx1, idx2 = random.sample(range(len(candidato)), 2)
        candidato[idx1], candidato[idx2] = candidato[idx2], candidato[idx1]
        
        fit_candidato = fitness_ag(candidato, grafo, arestas_retorno, raiz_id)
        if fit_candidato > melhor_fitness:
            melhor_fitness = fit_candidato
            melhor_ordem = candidato
            
    return melhor_ordem

def gerar_mermaid(grafo, ordem_otimizada, arestas_retorno):
    linhas_mermaid = ["flowchart TD"]
    formas = {
        'PARAGRAFO': ('(', ')'), 'IF': ('{', '}'), 
        'PERFORM': ('[[', ']]'), 'IO': ('[/', '/]'), 'GOTO': ('((', '))')
    }
    
    # Declaração dos nós
    for id_no in ordem_otimizada:
        no = grafo.nos[id_no]
        abertura, fechamento = formas.get(no.tipo, ('[', ']'))
        linhas_mermaid.append(f"    {id_no}{abertura}\"{no.conteudo}\"{fechamento}")
        
    linhas_mermaid.append("")
    
    # Declaração das arestas (com distinção de ciclos)
    for origem, destino, label in grafo.arestas:
        tipo_seta = "-->"
        if (origem, destino) in arestas_retorno:
            tipo_seta = "-.->" # Força pontilhado para ciclos identificados pela T. dos Números
            
        texto_label = f"|{label}|" if label else ""
        linhas_mermaid.append(f"    {origem} {tipo_seta}{texto_label} {destino}")
        
    linhas_mermaid.append("\n    %% Estilos dinâmicos")
    linhas_mermaid.append("    classDef io fill:#f9f,stroke:#333,stroke-width:2px,color:#000;")
    linhas_mermaid.append("    classDef perform fill:#bbf,stroke:#333,stroke-width:2px,color:#000;")
    linhas_mermaid.append("    classDef if node fill:#ffd,stroke:#333,stroke-width:2px,color:#000;")
    
    for id_no in ordem_otimizada:
        if grafo.nos[id_no].tipo == 'IO':
            linhas_mermaid.append(f"    class {id_no} io;")
        elif grafo.nos[id_no].tipo == 'PERFORM':
            linhas_mermaid.append(f"    class {id_no} perform;")
        elif grafo.nos[id_no].tipo == 'IF':
            linhas_mermaid.append(f"    class {id_no} if;")
            
    return "\n".join(linhas_mermaid)

if __name__ == "__main__":
    grafo_extraido = parser_cobol_mock()
    raiz = 'A' # O ponto de entrada conhecido do programa
    
    # 1. Atribui carga matemática (Primos)
    aplicar_teoria_numeros(grafo_extraido)
    
    # 2. Mapeamento algorítmico de ciclos (DFS + Modulo)
    arestas_loop = rastrear_ciclos(grafo_extraido, raiz)
    
    # 3. Organização topológica evolutiva
    ordem_ideal = otimizacao_genetica(grafo_extraido, arestas_loop, raiz, geracoes=500)
    
    # 4. Geração do código visual
    resultado_final = gerar_mermaid(grafo_extraido, ordem_ideal, arestas_loop)
    print(resultado_final)
EOF

chmod +x main.py

echo -e "${GREEN}SUCESSO! Novo projeto gerado.${NC}"
echo -e "${BLUE}Rode o transpilador com:${NC}"
echo -e "  cd ${PROJECT_DIR} && source venv/bin/activate && python main.py"
echo -e "${BLUE}==================================================${NC}"