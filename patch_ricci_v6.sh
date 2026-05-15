#!/bin/bash

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${BLUE}======================================================${NC}"
echo -e "${YELLOW} APLICANDO PATCH V6: GEOMETRIA OLLIVIER-RICCI         ${NC}"
echo -e "${BLUE}======================================================${NC}"

ROOT_DIR="cobol_flow_transpiler"
if [ ! -d "$ROOT_DIR" ]; then
  echo "[!] Erro: Diretório $ROOT_DIR não encontrado. Rode o script principal primeiro."
  exit 1
fi

cd "$ROOT_DIR" || exit

# ==============================================================================
# 1. ATUALIZAR DEPENDÊNCIAS MATEMÁTICAS
# ==============================================================================
echo -e "${GREEN}[*] Adicionando NetworkX e GraphRicciCurvature ao requirements.txt...${NC}"
cat << 'EOF' >> requirements.txt
networkx>=3.0
GraphRicciCurvature>=0.5.3
EOF

# ==============================================================================
# 2. INJETAR O MÓDULO DE GEOMETRIA (ricci_shatter.py)
# ==============================================================================
echo -e "${GREEN}[*] Criando cobol_flow/analysis/ricci_shatter.py...${NC}"
cat << 'EOF' > cobol_flow/analysis/ricci_shatter.py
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
EOF

# ==============================================================================
# 3. ATUALIZAR O CLI PARA SUPORTAR O MODO SHATTER
# ==============================================================================
echo -e "${GREEN}[*] Atualizando cobol_flow/cli.py para integrar o motor geométrico...${NC}"
cat << 'EOF' > cobol_flow/cli.py
import argparse
import sys
import os

from cobol_flow.parser.lexer_stream import leitor_cobol_fisico
from cobol_flow.parser.ir_builder import construir_ir_blocos
from cobol_flow.analysis.dominators import calcular_dominadores
from cobol_flow.analysis.ricci_shatter import estilhacar_monolito_por_geometria
from cobol_flow.generators.mermaid_gen import gerar_mermaid
from cobol_flow.generators.openapi_gen import gerar_blueprint_openapi

def main():
    parser = argparse.ArgumentParser(description="COBOL-Flow: Engine de Transpilação Enterprise (Grafos + DDD + LLM + Ricci)")
    parser.add_argument("input", help="Arquivo COBOL alvo (.cbl)")
    parser.add_argument("--format", choices=["mermaid", "openapi"], default="mermaid", help="Formato de saída do artefato")
    parser.add_argument("--target-block", help="ID do Bloco para gerar o OpenAPI.", default=None)
    parser.add_argument("--shatter", action="store_true", help="Ativa a geometria de Ollivier-Ricci para fatiar o monolito")
    parser.add_argument("--out", help="Arquivo de destino", default="saida_transpilador.txt")

    args = parser.parse_args()

    if not os.path.exists(args.input):
        print(f"[!] Erro: Arquivo {args.input} não encontrado.")
        sys.exit(1)

    print(f"[*] Processando Legado: {args.input}")
    
    gerador = leitor_cobol_fisico(args.input)
    cfg = construir_ir_blocos(gerador)
    arestas_loop = calcular_dominadores(cfg)

    # Injeção da Curvatura Discreta de Ricci
    if args.shatter:
        microsservicos, pontes_cortadas = estilhacar_monolito_por_geometria(cfg)
        # Opcional: Adicionar marcações no grafo (CFG) para refletir no Mermaid
        # que aquelas arestas específicas representam cruzamento de fronteiras.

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

chmod +x cobol_flow/cli.py

echo -e "${GREEN}[+] PATCH APLICADO COM SUCESSO!${NC}"
echo -e "${BLUE}Instruções de Uso:${NC}"
echo -e "  1. pip install -r requirements.txt (Para baixar o solver do Transporte Ótimo)"
echo -e "  2. python -m cobol_flow.cli arquivo.cbl --shatter --format mermaid"
echo -e "${BLUE}======================================================${NC}"