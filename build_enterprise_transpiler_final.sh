#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}======================================================${NC}"
echo -e "${YELLOW} COMPILANDO ARQUITETURA COBOL-FLOW ENTERPRISE (C/ LLM) ${NC}"
echo -e "${BLUE}======================================================${NC}"

ROOT_DIR="cobol_flow_transpiler"
mkdir -p $ROOT_DIR
cd $ROOT_DIR || exit

# 1. Estrutura de Diretórios
mkdir -p cobol_flow/core cobol_flow/parser cobol_flow/analysis cobol_flow/domain cobol_flow/ai cobol_flow/generators tests

# Inicializadores Python
touch cobol_flow/__init__.py cobol_flow/core/__init__.py cobol_flow/parser/__init__.py
touch cobol_flow/analysis/__init__.py cobol_flow/domain/__init__.py cobol_flow/ai/__init__.py
touch cobol_flow/generators/__init__.py tests/__init__.py

# ==============================================================================
# DEPENDÊNCIAS
# ==============================================================================
cat << 'EOF' > requirements.txt
google-generativeai>=0.5.0
pytest>=7.0.0
EOF

# ==============================================================================
# CORE: Estruturas de Dados
# ==============================================================================
cat << 'EOF' > cobol_flow/core/basic_block.py
class BasicBlock:
    def __init__(self, id_block, nome_rotina):
        self.id = id_block
        self.nome = nome_rotina
        self.instrucoes_count = 0
        self.instrucoes = []
        self.sucessores = []
        
        # Atributos Enriquecidos (DDD e LLM)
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
# DOMAIN: Taxonomia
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
EOF

# ==============================================================================
# AI: Tech BA Agent (Motor LLM Gemini)
# ==============================================================================
cat << 'EOF' > cobol_flow/ai/tech_ba_agent.py
import os
import json
import google.generativeai as genai
from cobol_flow.core.basic_block import BasicBlock

# Configuração da API Key
api_key = os.environ.get("GEMINI_API_KEY", "MOCK_KEY")
genai.configure(api_key=api_key)

PROMPT_SISTEMA = """
Você é um Compilador e Analista de Negócios Técnico (Tech BA) especialista em modernização de Mainframes.
Sua missão é analisar o bloco de código COBOL fornecido e extrair estritamente o contrato de interface e as regras de negócio em formato BDD (Given/When/Then).

Regras Absolutas:
1. NÃO adicione lógicas que não estão presentes no código original.
2. A saída DEVE ser estritamente um JSON válido.

Esquema JSON Esperado:
{
  "variaveis_io": [
    {"nome": "string", "tipo": "string", "desc": "string"}
  ],
  "regras_bdd": [
    {
      "cenario": "string",
      "given": "string",
      "when": "string",
      "then": "string",
      "and": "string"
    }
  ]
}
"""

def extrair_contrato_com_ia(bloco: BasicBlock):
    """Envia as instruções do Bloco para o LLM e popula as regras BDD."""
    if bloco.dominio == "CORE_TECNICO" or not bloco.instrucoes:
        return

    # Fallback imediato se não houver chave (útil para CI/CD sem custo)
    if os.environ.get("GEMINI_API_KEY") in [None, "MOCK_KEY", ""]:
        _aplicar_mock_fallback(bloco)
        return

    codigo_fonte = "\n".join(bloco.instrucoes)
    prompt_usuario = f"Código COBOL do parágrafo '{bloco.nome}':\n\n{codigo_fonte}"

    try:
        model = genai.GenerativeModel(
            model_name="gemini-2.5-flash",
            system_instruction=PROMPT_SISTEMA,
            generation_config={"response_mime_type": "application/json", "temperature": 0.1}
        )
        print(f"[*] AI Agent analisando bloco '{bloco.nome}'...")
        resposta = model.generate_content(prompt_usuario)
        contrato_extraido = json.loads(resposta.text)
        
        bloco.variaveis_io = contrato_extraido.get("variaveis_io", [])
        bloco.regras_bdd = contrato_extraido.get("regras_bdd", [])
        
    except Exception as e:
        print(f"  [!] Falha na extração LLM para '{bloco.nome}': {e}. Usando fallback.")
        _aplicar_mock_fallback(bloco)

def _aplicar_mock_fallback(bloco):
    """Mock determinístico para quando a IA estiver offline ou em testes locais."""
    bloco.variaveis_io = [{"nome": "payload_legado", "tipo": "string", "desc": "Extraído via Fallback"}]
    bloco.regras_bdd = [{"cenario": f"Execução de {bloco.nome}", "given": "Serviço chamado", "when": "Lógica acionada", "then": "Processamento concluído", "and": "-"}]
EOF

# ==============================================================================
# PARSER: Lexer e IR Builder
# ==============================================================================
cat << 'EOF' > cobol_flow/parser/lexer_stream.py
def leitor_cobol_fisico(caminho_arquivo):
    with open(caminho_arquivo, 'r', encoding='utf-8') as f:
        for linha in f:
            yield linha.strip()
EOF

cat << 'EOF' > cobol_flow/parser/ir_builder.py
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
EOF

# ==============================================================================
# ANALYSIS: Teoria de Dominadores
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
# GENERATORS: OpenAPI e Mermaid
# ==============================================================================
cat << 'EOF' > cobol_flow/generators/openapi_gen.py
def gerar_blueprint_openapi(cfg, id_bloco_alvo):
    bloco = cfg.blocos.get(id_bloco_alvo)
    if not bloco: return "Bloco não encontrado."

    linhas = []
    linhas.append("# ==========================================")
    linhas.append("# ESPECIFICAÇÃO DE DOMÍNIO GERADA AUTONOMICAMENTE")
    linhas.append(f"# Origem: Mainframe Monolito -> Bloco {bloco.id}")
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
        linhas.append(f'        {var.get("nome", "var")}: "{var.get("tipo", "string")} ({var.get("desc", "")})"')
        
    linhas.append("      output_schema:")
    linhas.append('        status_transacao: "string"\n')
    
    linhas.append("regras_de_negocio_bdd:")
    for regra in bloco.regras_bdd:
        linhas.append(f'  - cenario: "{regra.get("cenario", "")}"')
        linhas.append(f'    given: "{regra.get("given", "")}"')
        linhas.append(f'    when: "{regra.get("when", "")}"')
        linhas.append(f'    then: "{regra.get("then", "")}"')
        linhas.append(f'    and: "{regra.get("and", "")}"\n')
    
    linhas.append("dependencias_arquiteturais:")
    for dep_id in bloco.sucessores:
        nome_dep = cfg.blocos[dep_id].nome.lower()
        linhas.append(f'  - chama_servico_interno: "srv-{nome_dep}"')
    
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
            tipo_seta = "-.->|Loop|" if (origem, destino) in arestas_retorno else "-->"
            linhas.append(f"    {origem} {tipo_seta} {destino}")
            
    return "\n".join(linhas)
EOF

# ==============================================================================
# CLI (Command Line Interface)
# ==============================================================================
cat << 'EOF' > cobol_flow/cli.py
import argparse
import sys
import os

from cobol_flow.parser.lexer_stream import leitor_cobol_fisico
from cobol_flow.parser.ir_builder import construir_ir_blocos
from cobol_flow.analysis.dominators import calcular_dominadores
from cobol_flow.generators.mermaid_gen import gerar_mermaid
from cobol_flow.generators.openapi_gen import gerar_blueprint_openapi

def main():
    parser = argparse.ArgumentParser(description="COBOL-Flow: Engine de Transpilação Enterprise (Grafos + DDD + LLM)")
    parser.add_argument("input", help="Arquivo COBOL alvo (.cbl)")
    parser.add_argument("--format", choices=["mermaid", "openapi"], default="mermaid", help="Formato de saída do artefato")
    parser.add_argument("--target-block", help="ID do Bloco para gerar o OpenAPI (Ex: B2).", default=None)
    parser.add_argument("--out", help="Arquivo de destino", default="saida_transpilador.txt")

    args = parser.parse_args()

    if not os.path.exists(args.input):
        print(f"[!] Erro: Arquivo {args.input} não encontrado.")
        sys.exit(1)

    print(f"[*] Processando Legado: {args.input}")
    
    gerador = leitor_cobol_fisico(args.input)
    cfg = construir_ir_blocos(gerador)
    arestas_loop = calcular_dominadores(cfg)

    if args.format == "mermaid":
        artefato = gerar_mermaid(cfg, arestas_loop)
    else:
        alvo = args.target_block if args.target_block else cfg.raiz_id
        artefato = gerar_blueprint_openapi(cfg, alvo)

    with open(args.out, "w", encoding="utf-8") as f:
        f.write(artefato)

    print(f"[+] SUCESSO! Artefato salvo em: {args.out}")

if __name__ == "__main__":
    main()
EOF

# ==============================================================================
# TESTS: Suite de Estabilidade e Topologia
# ==============================================================================
cat << 'EOF' > tests/test_core_engine.py
import os
import sys

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from cobol_flow.parser.lexer_stream import leitor_cobol_fisico
from cobol_flow.parser.ir_builder import construir_ir_blocos
from cobol_flow.analysis.dominators import calcular_dominadores
from cobol_flow.generators.openapi_gen import gerar_blueprint_openapi

def criar_monolito_complexo(caminho):
    codigo = """IDENTIFICATION DIVISION.
PROCEDURE DIVISION.
RAIZ-SISTEMA.
    READ ARQ-CADASTRO-CLIENTE
    IF CONDICAO-A GO TO VALIDA-PAGAMENTO.
    GO TO FIM-SISTEMA.

VALIDA-PAGAMENTO.
    READ ARQ-PAGAMENTO-CARTAO
    IF SALDO-OK GO TO GERA-NOTA-FISCAL.
    GO TO RAIZ-SISTEMA.

GERA-NOTA-FISCAL.
    WRITE ARQ-NOTA-FISCAL
    GO TO FIM-SISTEMA.

ROTINA-FANTASMA.
    DISPLAY 'ESTE CODIGO E MORTO'.

FIM-SISTEMA.
    DISPLAY 'FIM DE PROCESSAMENTO'.
"""
    with open(caminho, 'w', encoding='utf-8') as f:
        f.write(codigo)

def test_arquitetura_core():
    arquivo_teste = "test_complex_topology.cbl"
    criar_monolito_complexo(arquivo_teste)

    print("[*] Rodando Testes de Estabilidade...")

    # 1. Pipeline
    gerador = leitor_cobol_fisico(arquivo_teste)
    cfg = construir_ir_blocos(gerador)
    assert len(cfg.blocos) == 5
    print("  [PASS] IR Builder")

    # 2. DDD
    nome_id = {b.nome: b.id for b in cfg.blocos.values()}
    assert cfg.blocos[nome_id["VALIDA-PAGAMENTO"]].dominio == "PAGAMENTO"
    print("  [PASS] Domain Extractor")

    # 3. Matemática
    arestas_loop = calcular_dominadores(cfg)
    assert (nome_id["VALIDA-PAGAMENTO"], nome_id["RAIZ-SISTEMA"]) in arestas_loop
    print("  [PASS] Dominators (Loops)")

    # 4. OpenAPI / LLM Mock (Se sem chave)
    blueprint = gerar_blueprint_openapi(cfg, nome_id["VALIDA-PAGAMENTO"])
    assert "id_servico: \"srv-valida-pagamento\"" in blueprint
    print("  [PASS] OpenAPI Gen & LLM Integrations")

    os.remove(arquivo_teste)
    print("\n[+] TODOS OS TESTES PASSARAM!")

if __name__ == "__main__":
    test_arquitetura_core()
EOF

chmod +x cobol_flow/cli.py

echo -e "${GREEN}[+] REPOSITÓRIO FINAL CONSTRUÍDO COM SUCESSO!${NC}"
echo -e "${BLUE}Configuração:${NC}"
echo -e "  cd ${ROOT_DIR}"
echo -e "  pip install -r requirements.txt"
echo -e "${BLUE}Para rodar os testes:${NC}"
echo -e "  export PYTHONPATH=."
echo -e "  python tests/test_core_engine.py"
echo -e "${BLUE}Para injetar IA Real (Opcional):${NC}"
echo -e "  export GEMINI_API_KEY='sua_chave'"
echo -e "${BLUE}======================================================${NC}"cg