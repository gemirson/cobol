import re
from cobol_flow.domain.taxonomy import DICIONARIO_VALOR

def extrair_dominio(bloco, linha):
    """Atribui domínios estratégicos baseados em heurísticas na linha."""
    for padrao, dominio in DICIONARIO_VALOR.items():
        if re.search(padrao, linha, re.IGNORECASE):
            bloco.dominio = dominio
