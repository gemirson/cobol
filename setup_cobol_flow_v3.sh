#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}======================================================${NC}"
echo -e "${YELLOW}   COBOL-Flow Transpiler v3.0 (Value Stream Map)      ${NC}"
echo -e "${BLUE}======================================================${NC}"

PROJECT_DIR="cobol_flow_v3"
echo -e "${GREEN}[*] Criando diretório: ./${PROJECT_DIR}${NC}"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR" || exit

echo -e "${GREEN}[*] Configurando ambiente virtual (venv)...${NC}"
python3 -m venv venv

echo -e "${GREEN}[*] Escrevendo o motor principal em main.py...${NC}"
cat << 'EOF' > main.py
import random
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
# 2. ESTRUTURA DO GRAFO (AST + Semântica)
# ==========================================
class NóCOBOL:
    def __init__(self, id_no, tipo, conteudo):
        self.id = id_no
        self.tipo = tipo
        self.conteudo = conteudo
        self.primo = 1
        self.tokens_valor = set()

    def classificar_tokens(self):
        """Avalia o conteúdo do nó e atribui tokens baseados no dicionário de negócio."""
        for padrao, token in DICIONARIO_VALOR.items():
            if re.search(padrao, self.conteudo, re.IGNORECASE):
                self.tokens_valor.add(token)

class GrafoCOBOL:
    def __init__(self):
        self.nos = {}
        self.arestas = []
        
    def adicionar_no(self, id_no, tipo, conteudo):
        self.nos[id_no] = NóCOBOL(id_no, tipo, conteudo)
        
    def adicionar_aresta(self, origem, destino, label=""):
        self.arestas.append((origem, destino, label))

def parser_cobol_mock():
    """Gera o AST Mock enriquecido com jargões de negócio."""
    grafo = GrafoCOBOL()
    grafo.adicionar_no('A', 'IO', 'READ ARQ-CADASTRO-CLIENTE')
    grafo.adicionar_no('B', 'IF', 'STATUS-PGTO = "OK"')
    grafo.adicionar_no('C', 'PERFORM', 'PROCESSA-PAGAMENTO-CARTAO')
    grafo.adicionar_no('D', 'PERFORM', 'GERA-NOTA-FISCAL')
    grafo.adicionar_no('E', 'IO', 'WRITE ARQ-LOGISTICA-PRODUTO')
    grafo.adicionar_no('F', 'GOTO', 'GO TO TRATAMENTO-ERRO')
    
    grafo.adicionar_aresta('A', 'B', 'Valida Cliente')
    grafo.adicionar_aresta('B', 'C', 'Tem Saldo')
    grafo.adicionar_aresta('B', 'F', 'Sem Saldo')
    grafo.adicionar_aresta('C', 'D', 'Pgto Aprovado')
    grafo.adicionar_aresta('D', 'E', 'Produto Liberado')
    
    # Executa a Tokenização de Valor após a extração
    for no in grafo.nos.values():
        no.classificar_tokens()
        
    return grafo

# ==========================================
# 3. MATEMÁTICA E RASTREABILIDADE
# ==========================================
def aplicar_teoria_numeros(grafo):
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
    arestas_retorno = set()
    visitados = set()
    
    def dfs(no_id, produto_caminho):
        no_atual = grafo.nos[no_id]
        novo_produto = produto_caminho * no_atual.primo
        visitados.add(no_id)
        
        for origem, destino, _ in grafo.arestas:
            if origem == no_id:
                vizinho = grafo.nos[destino]
                if novo_produto % vizinho.primo == 0:
                    arestas_retorno.add((origem, destino))
                elif destino not in visitados:
                    dfs(destino, novo_produto)
                    
    dfs(raiz_id, 1)
    return arestas_retorno

def fitness_ag(ordem_nos, grafo, arestas_retorno, raiz_id):
    penalidade = 0
    posicoes = {n: i for i, n in enumerate(ordem_nos)}
    penalidade += (posicoes[raiz_id] * 5000)
    
    for origem, destino, _ in grafo.arestas:
        if (origem, destino) not in arestas_retorno:
            if posicoes[origem] >= posicoes[destino]:
                penalidade += ((posicoes[origem] - posicoes[destino]) * 10)
    return 1.0 / (1.0 + penalidade)

def otimizacao_genetica(grafo, arestas_retorno, raiz_id, geracoes=200):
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

# ==========================================
# 4. GERAÇÃO DE SAÍDA (VALUE STREAM MAP)
# ==========================================
def gerar_mermaid_cadeia_valor(grafo, ordem_otimizada, arestas_retorno):
    linhas_mermaid = ["flowchart TD"]
    
    # Agrupa nós pelos tokens de negócio
    grupos_valor = {}
    nos_sem_token = []
    
    for id_no in ordem_otimizada:
        no = grafo.nos[id_no]
        if not no.tokens_valor:
            nos_sem_token.append(id_no)
        else:
            for token in no.tokens_valor:
                if token not in grupos_valor:
                    grupos_valor[token] = []
                grupos_valor[token].append(id_no)
                
    formas = {
        'PARAGRAFO': ('(', ')'), 'IF': ('{', '}'), 
        'PERFORM': ('[[', ']]'), 'IO': ('[/', '/]'), 'GOTO': ('((', '))')
    }
    
    # Desenha os Bounded Contexts (Subgraphs)
    for token, lista_nos in grupos_valor.items():
        nome_dominio = token.replace("TOKEN_", "Domínio: ")
        linhas_mermaid.append(f"\n    subgraph {token}[\"{nome_dominio}\"]")
        linhas_mermaid.append("        direction TB")
        for id_no in lista_nos:
            no = grafo.nos[id_no]
            ab, fc = formas.get(no.tipo, ('[', ']'))
            linhas_mermaid.append(f"        {id_no}{ab}\"{no.conteudo}\"{fc}")
        linhas_mermaid.append("    end")
        
    # Nós técnicos (GOTO, etc) sem contexto de negócio mapeado
    linhas_mermaid.append("\n    %% Componentes Técnicos Auxiliares")
    for id_no in nos_sem_token:
        no = grafo.nos[id_no]
        ab, fc = formas.get(no.tipo, ('[', ']'))
        linhas_mermaid.append(f"    {id_no}{ab}\"{no.conteudo}\"{fc}")
        
    # Desenha o roteamento entre os domínios
    linhas_mermaid.append("\n    %% Fluxo de Execução")
    for origem, destino, label in grafo.arestas:
        tipo_seta = "-.->" if (origem, destino) in arestas_retorno else "-->"
        texto_label = f"|{label}|" if label else ""
        linhas_mermaid.append(f"    {origem} {tipo_seta}{texto_label} {destino}")

    # Estilização
    linhas_mermaid.append("\n    %% Estilos")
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
    raiz = 'A'
    
    aplicar_teoria_numeros(grafo_extraido)
    arestas_loop = rastrear_ciclos(grafo_extraido, raiz)
    ordem_ideal = otimizacao_genetica(grafo_extraido, arestas_loop, raiz, geracoes=500)
    
    resultado_final = gerar_mermaid_cadeia_valor(grafo_extraido, ordem_ideal, arestas_loop)
    print(resultado_final)
EOF

chmod +x main.py

echo -e "${GREEN}SUCESSO! Projeto V3 estruturado.${NC}"
echo -e "${BLUE}Para visualizar o Mapeamento da Cadeia de Valor, rode:${NC}"
echo -e "  cd ${PROJECT_DIR} && source venv/bin/activate && python main.py"
echo -e "${BLUE}======================================================${NC}"