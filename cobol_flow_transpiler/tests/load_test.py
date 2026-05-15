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
