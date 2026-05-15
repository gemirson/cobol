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
