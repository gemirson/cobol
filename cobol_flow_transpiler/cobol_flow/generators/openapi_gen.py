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
