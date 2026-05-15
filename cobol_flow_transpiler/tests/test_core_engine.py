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
