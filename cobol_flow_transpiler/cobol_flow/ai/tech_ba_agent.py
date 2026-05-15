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
