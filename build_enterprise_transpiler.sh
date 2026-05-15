#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}======================================================${NC}"
echo -e "${YELLOW} COMPILANDO ARQUITETURA COBOL-FLOW ENTERPRISE V5      ${NC}"
echo -e "${BLUE}======================================================${NC}"

ROOT_DIR="cobol_flow_transpiler"
mkdir -p $ROOT_DIR
cd $ROOT_DIR || exit

# 1. Estrutura de Diretórios
mkdir -p cobol_flow/core cobol_flow/parser cobol_flow/analysis cobol_flow/domain cobol_flow/generators tests

# Inicializadores Python
touch cobol_flow/__init__.py cobol_flow/core/__init__.py cobol_flow/parser/__init__.py
touch cobol_flow/analysis/__init__.py cobol_flow/domain/__init__.py cobol_flow/generators/__init__.py tests/__init__.py

# ==============================================================================
# 2. CORE: Estruturas de Dados (Basic Block e Grafo)
# ==============================================================================
cat << 'EOF' > cobol_flow/core/basic_block.py
class BasicBlock:
    def __init__(self, id_block, nome_rotina):
        self.id = id_block
        self.nome = nome_rotina
        self.instrucoes_count = 0
        self.instrucoes = []
        self.sucessores = []
        
        # Atributos Enriquecidos (DDD)
        self.dominio = "CORE_TECNICO"
        self.variaveis_io = []
        self.regras_bdd = []
EOF

cat << 'EOF' > cobol_flow/core/graph.py
class ControlFlowGraph:
    def __init__(self):
        self.blocos = {}
        self.raiz_id = None
EOF

# ==============================================================================
# 3. DOMAIN: Taxonomia e Extrator Semântico (DDD Reverso)
# ==============================================================================
cat << 'EOF' > cobol_flow/domain/taxonomy.py
DICIONARIO_VALOR = {
    r"PAGAMENTO|PGTO|CARTAO|SALDO": "PAGAMENTO",
    r"CLIENTE|CLI|CADASTRO": "CLIENTE",
    r"ESTOQUE|LOGISTICA|PRODUTO": "LOGISTICA",
    r"NF|FATURA|NOTA|FISCAL": "FATURAMENTO"
}
EOF

cat << 'EOF' > cobol_flow/domain/extractor.py
import re
from cobol_flow.domain.taxonomy import DICIONARIO_VALOR

def extrair_dominio(bloco, linha):
    """Atribui domínios estratégicos baseados em heurísticas na linha."""
    for padrao, dominio in DICIONARIO_VALOR.items():
        if re.search(padrao, linha, re.IGNORECASE):
            bloco.dominio = dominio

def inferir_contrato_mock(bloco):
    """
    Simula a extração de variáveis de I/O e regras de negócio.
    Em um cenário futuro (V6), aqui faríamos a chamada para a IA generativa.
    """
    if bloco.dominio != "CORE_TECNICO":
        bloco.variaveis_io = [
            {"nome": "id_transacao", "tipo": "string", "desc": "PIC X(36)"},
            {"nome": "valor_total", "tipo": "decimal", "desc": "PIC 9(12)V99"}
        ]
        bloco.regras_bdd = [
            {"cenario": f"Processamento padrão do fluxo {bloco.nome}",
             "given": f"O serviço upstream acionou {bloco.nome}",
             "when": "A lógica legado for validada com sucesso",
             "then": "Execute as rotinas matemáticas mapeadas",
             "and": "Acione as dependências downstream do grafo"}
        ]
EOF

# ==============================================================================
# 4. PARSER: Lexer de Fluxo Contínuo e IR Builder
# ==============================================================================
cat << 'EOF' > cobol_flow/parser/lexer_stream.py
def leitor_cobol_fisico(caminho_arquivo):
    """Lê do disco fisicamente via generator O(1)."""
    with open(caminho_arquivo, 'r', encoding='utf-8') as f:
        for linha in f:
            yield linha.strip()
EOF

cat << 'EOF' > cobol_flow/parser/ir_builder.py
from cobol_flow.core.graph import ControlFlowGraph
from cobol_flow.core.basic_block import BasicBlock
from cobol_flow.domain.extractor import extrair_dominio, inferir_contrato_mock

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
            if "READ" in linha or "WRITE" in linha or "CALL" in linha:
                extrair_dominio(bloco_atual, linha)
                
            if "GO TO" in linha or "PERFORM" in linha:
                destino = linha.split()[-1].replace(".", "")
                bloco_atual.sucessores.append(destino)

    nome_para_id = {b.nome: b.id for b in cfg.blocos.values()}
    for bloco in cfg.blocos.values():
        bloco.sucessores = [nome_para_id[suc] for suc in bloco.sucessores if suc in nome_para_id]
        inferir_contrato_mock(bloco)
        
    return cfg
EOF

# ==============================================================================
# 5. ANALYSIS: Matemática de Dominadores (Keith Cooper)
# ==============================================================================
cat << 'EOF' > cobol_flow/analysis/dominators.py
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
EOF

# ==============================================================================
# 6. GENERATORS: OpenAPI Blueprint e Mermaid VSM
# ==============================================================================
cat << 'EOF' > cobol_flow/generators/openapi_gen.py
def gerar_blueprint_openapi(cfg, id_bloco_alvo):
    bloco = cfg.blocos.get(id_bloco_alvo)
    if not bloco: return "Bloco não encontrado."

    linhas = []
    linhas.append("# ==========================================")
    linhas.append("# ESPECIFICAÇÃO DE DOMÍNIO GERADA AUTONOMICAMENTE")
    linhas.append(f"# Origem: Mainframe Monolito -> Bloco {bloco.id} ({bloco.instrucoes_count} LOC condensadas)")
    linhas.append("# ==========================================")
    
    linhas.append(f'id_servico: "srv-{bloco.nome.lower()}"')
    linhas.append(f'dominio_estrategico: "{bloco.dominio}"')
    linhas.append('tipo_processamento: "Sincrono / Transacional"\n')
    
    linhas.append("interface_contrato:")
    linhas.append('  openapi_version: "3.0.0"')
    linhas.append("  endpoints:")
    
    path_name = bloco.nome.lower().replace("-", "/")
    linhas.append(f'    - path: "/api/v1/{bloco.dominio.lower()}s/{path_name}"')
    linhas.append('      method: "POST"')
    
    linhas.append("      input_schema:")
    if not bloco.variaveis_io:
        linhas.append('        payload: "object"')
    for var in bloco.variaveis_io:
        linhas.append(f'        {var["nome"]}: "{var["tipo"]} ({var["desc"]})"')
        
    linhas.append("      output_schema:")
    linhas.append('        status_transacao: "string"\n')
    
    linhas.append("regras_de_negocio_bdd:")
    for regra in bloco.regras_bdd:
        linhas.append(f'  - cenario: "{regra["cenario"]}"')
        linhas.append(f'    given: "{regra["given"]}"')
        linhas.append(f'    when: "{regra["when"]}"')
        linhas.append(f'    then: "{regra["then"]}"')
        linhas.append(f'    and: "{regra["and"]}"\n')
    
    linhas.append("dependencias_arquiteturais:")
    for dep_id in bloco.sucessores:
        nome_dep = cfg.blocos[dep_id].nome.lower()
        linhas.append(f'  - chama_servico_interno: "srv-{nome_dep}" # Aresta extraída do Grafo Matemático')
    
    if not bloco.sucessores:
        linhas.append('  - nenhuma_dependencia_downstream')

    return "\n".join(linhas)
EOF

cat << 'EOF' > cobol_flow/generators/mermaid_gen.py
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
            tipo_seta = "-.->|Back-edge|" if (origem, destino) in arestas_retorno else "-->"
            linhas.append(f"    {origem} {tipo_seta} {destino}")
            
    return "\n".join(linhas)
EOF

# ==============================================================================
# 7. CLI (Command Line Interface Principal)
# ==============================================================================
cat << 'EOF' > cobol_flow/cli.py
import argparse
import sys

from cobol_flow.parser.lexer_stream import leitor_cobol_fisico
from cobol_flow.parser.ir_builder import construir_ir_blocos
from cobol_flow.analysis.dominators import calcular_dominadores
from cobol_flow.generators.mermaid_gen import gerar_mermaid
from cobol_flow.generators.openapi_gen import gerar_blueprint_openapi

def main():
    parser = argparse.ArgumentParser(description="COBOL-Flow: Engine de Transpilação Enterprise (Grafos + DDD)")
    parser.add_argument("input", help="Arquivo COBOL alvo (.cbl)")
    parser.add_argument("--format", choices=["mermaid", "openapi"], default="mermaid", help="Formato de saída do artefato")
    parser.add_argument("--target-block", help="ID do Bloco para gerar o OpenAPI (Ex: B2). Se omitido, pega o Raiz.", default=None)
    parser.add_argument("--out", help="Arquivo de destino", default="saida_transpilador.txt")

    args = parser.parse_args()

    print(f"[*] Ingerindo Mainframe legado: {args.input}")
    
    # 1. Pipeline de Ingestão e Construção da IR
    gerador = leitor_cobol_fisico(args.input)
    cfg = construir_ir_blocos(gerador)
    
    print(f"[*] Grafo construído. Blocos lógicos isolados: {len(cfg.blocos)}")

    # 2. Pipeline Matemático (Dominadores)
    arestas_loop = calcular_dominadores(cfg)
    print(f"[*] Teoria de Keith Cooper aplicada. Ciclos matemáticos encontrados: {len(arestas_loop)}")

    # 3. Geração de Artefatos
    if args.format == "mermaid":
        artefato = gerar_mermaid(cfg, arestas_loop)
    else:
        alvo = args.target_block if args.target_block else cfg.raiz_id
        if not alvo:
            print("[!] Falha: Nenhum bloco válido encontrado para gerar especificação.")
            sys.exit(1)
        artefato = gerar_blueprint_openapi(cfg, alvo)

    with open(args.out, "w", encoding="utf-8") as f:
        f.write(artefato)

    print(f"[+] SUCESSO! Artefato de arquitetura salvo em: {args.out}")

if __name__ == "__main__":
    main()
EOF

# ==============================================================================
# 8. TESTE DE GERAÇÃO SINTÉTICA (Gera arquivo mock para teste rápido)
# ==============================================================================
cat << 'EOF' > tests/load_test.py
import os
import time

def mockar_arquivo_teste(caminho):
    linhas = [
        "IDENTIFICATION DIVISION.",
        "PROCEDURE DIVISION.",
        "INICIO-ROTINA.",
        "    READ ARQ-PAGAMENTO-CARTAO",
        "    COMPUTE X = X + 1",
        "    IF OK GO TO PROCESSA-TRANSACAO.",
        "PROCESSA-TRANSACAO.",
        "    WRITE ARQ-NOTA-FISCAL",
        "    GO TO INICIO-ROTINA.",
        "FIM-PROGRAMA.",
        "    DISPLAY 'FIM'."
    ]
    with open(caminho, 'w') as f:
        f.write("\n".join(linhas))

if __name__ == "__main__":
    arquivo = "mainframe_mock.cbl"
    mockar_arquivo_teste(arquivo)
    print(f"Arquivo {arquivo} gerado na raiz. Rode o CLI contra ele.")
EOF

chmod +x cobol_flow/cli.py

echo -e "${GREEN}[+] ARQUITETURA GERADA COMPLETAMENTE!${NC}"
echo -e "${YELLOW}Para validar todo o pipeline:${NC}"
echo -e "  1. cd ${ROOT_DIR}"
echo -e "  2. export PYTHONPATH=."
echo -e "  3. python tests/load_test.py"
echo -e "  4. python -m cobol_flow.cli mainframe_mock.cbl --format mermaid --out value_stream.mmd"
echo -e "  5. python -m cobol_flow.cli mainframe_mock.cbl --format openapi --target-block B2 --out contrato.yaml"
echo -e "${BLUE}======================================================${NC}"