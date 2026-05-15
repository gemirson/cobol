#!/bin/bash

# Configuração de cores para o terminal
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # Sem Cor

echo -e "${BLUE}==================================================${NC}"
echo -e "${BLUE}   GERADOR DE PROJETO: COBOL-Flow Transpiler      ${NC}"
echo -e "${BLUE}==================================================${NC}"

# 1. Cria o diretório do projeto
PROJECT_DIR="cobol_flow_transpiler"
echo -e "${GREEN}[*] Criando diretório base: ./${PROJECT_DIR}${NC}"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR" || exit

# 2. Configura o ambiente virtual (Boas práticas de isolamento)
echo -e "${GREEN}[*] Configurando ambiente virtual Python (venv)...${NC}"
python3 -m venv venv

# 3. Gera o arquivo de dependências (vazio por enquanto, usa apenas stdlib)
echo -e "${GREEN}[*] Gerando requirements.txt...${NC}"
touch requirements.txt

# 4. Gera o código-fonte Python do Transpilador
echo -e "${GREEN}[*] Escrevendo main.py (Parser, Otimização e Mermaid)...${NC}"
cat << 'EOF' > main.py
import random

class NóCOBOL:
    def __init__(self, id_no, tipo, conteudo):
        self.id = id_no
        self.tipo = tipo
        self.conteudo = conteudo
        self.primo = 1
        self.coord_y = 0

class GrafoCOBOL:
    def __init__(self):
        self.nos = {}
        self.arestas = []
        
    def adicionar_no(self, id_no, tipo, conteudo):
        self.nos[id_no] = NóCOBOL(id_no, tipo, conteudo)
        
    def adicionar_aresta(self, origem, destino, label=""):
        self.arestas.append((origem, destino, label))

def parser_cobol_mock(codigo):
    """Gera o AST Mock baseado no COBOL legado."""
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

def gerar_primos(n):
    primos, num = [], 2
    while len(primos) < n:
        if all(num % i != 0 for i in range(2, int(num**0.5) + 1)):
            primos.append(num)
        num += 1
    return primos

def aplicar_teoria_numeros(grafo):
    primos = gerar_primos(len(grafo.nos))
    for i, chave in enumerate(grafo.nos.keys()):
        grafo.nos[chave].primo = primos[i]

def fitness_ag(ordem_nos, arestas):
    penalidade = 0
    posicoes = {n: i for i, n in enumerate(ordem_nos)}
    
    for origem, destino, _ in arestas:
        if posicoes[origem] >= posicoes[destino]:
            penalidade += (posicoes[origem] - posicoes[destino])
    return 1.0 / (1.0 + penalidade)

def otimizacao_genetica(grafo, geracoes=100):
    chaves_nos = list(grafo.nos.keys())
    melhor_ordem = chaves_nos[:]
    melhor_fitness = fitness_ag(melhor_ordem, grafo.arestas)
    
    for _ in range(geracoes):
        candidato = melhor_ordem[:]
        idx1, idx2 = random.sample(range(len(candidato)), 2)
        candidato[idx1], candidato[idx2] = candidato[idx2], candidato[idx1]
        
        fit_candidato = fitness_ag(candidato, grafo.arestas)
        if fit_candidato > melhor_fitness:
            melhor_fitness = fit_candidato
            melhor_ordem = candidato
            
    return melhor_ordem

def calcular_energia_convexa(grafo):
    k = 50.0 
    for u, v, _ in grafo.arestas:
        grafo.nos[u].coord_y += k * 0.1
        grafo.nos[v].coord_y -= k * 0.1

def gerar_mermaid(grafo, ordem_otimizada):
    linhas_mermaid = ["flowchart TD"]
    formas = {
        'PARAGRAFO': ('(', ')'), 'IF': ('{', '}'), 
        'PERFORM': ('[[', ']]'), 'IO': ('[/', '/]'), 'GOTO': ('((', '))')
    }
    
    for id_no in ordem_otimizada:
        no = grafo.nos[id_no]
        abertura, fechamento = formas.get(no.tipo, ('[', ']'))
        linhas_mermaid.append(f"    {id_no}{abertura}\"{no.conteudo}\"{fechamento}")
        
    linhas_mermaid.append("")
    posicoes = {n: i for i, n in enumerate(ordem_otimizada)}
    
    for origem, destino, label in grafo.arestas:
        tipo_seta = "-->"
        if posicoes[origem] > posicoes[destino]:
            tipo_seta = "-.->"
            
        texto_label = f"|{label}|" if label else ""
        linhas_mermaid.append(f"    {origem} {tipo_seta}{texto_label} {destino}")
        
    linhas_mermaid.append("\n    %% Estilos dinâmicos")
    linhas_mermaid.append("    classDef io fill:#f9f,stroke:#333,stroke-width:2px;")
    linhas_mermaid.append("    classDef perform fill:#bbf,stroke:#333,stroke-width:2px;")
    
    for id_no in ordem_otimizada:
        if grafo.nos[id_no].tipo == 'IO':
            linhas_mermaid.append(f"    class {id_no} io;")
        elif grafo.nos[id_no].tipo == 'PERFORM':
            linhas_mermaid.append(f"    class {id_no} perform;")
            
    return "\n".join(linhas_mermaid)

if __name__ == "__main__":
    codigo_cobol_bruto = "MOCK" # Em prod, leria de um arquivo
    grafo_extraido = parser_cobol_mock(codigo_cobol_bruto)
    aplicar_teoria_numeros(grafo_extraido)
    calcular_energia_convexa(grafo_extraido)
    
    # Otimização com Algoritmo Genético
    ordem_ideal = otimizacao_genetica(grafo_extraido, geracoes=500)
    
    resultado_final = gerar_mermaid(grafo_extraido, ordem_ideal)
    print(resultado_final)
EOF

# 5. Gera um template Markdown para visualização rápida
echo -e "${GREEN}[*] Gerando template de visualização (preview.md)...${NC}"
cat << 'EOF' > preview.md
# Visualização do Fluxo COBOL

Cole a saída gerada pelo `main.py` dentro do bloco de código abaixo:

```mermaid
%% INSIRA_O_CODIGO_MERMAID_AQUI