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
