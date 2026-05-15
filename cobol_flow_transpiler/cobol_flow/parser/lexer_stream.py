def leitor_cobol_fisico(caminho_arquivo):
    with open(caminho_arquivo, 'r', encoding='utf-8') as f:
        for linha in f:
            yield linha.strip()
