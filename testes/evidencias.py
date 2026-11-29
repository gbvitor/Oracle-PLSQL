"""Validação da coleta de evidências do executor, sem dependência de Oracle."""
import re

from avaliacao import RE_ERRO

TABELAS = frozenset({'departamentos', 'funcionarios', 'clientes', 'categorias',
                     'produtos', 'pedidos', 'itens_pedido'})
FIM = 'INVENTARIO_FIM_OK'
RE_DADO = re.compile(r'DADOS ([a-z_]+) (\d+):(\d*)')


class InventarioInvalido(RuntimeError):
    pass


def inventario(rc: int, saida: str) -> set[str]:
    if rc != 0 or RE_ERRO.search(saida):
        raise InventarioInvalido(f'coleta falhou (retorno {rc})')
    linhas = [l.strip() for l in saida.splitlines() if l.strip()]
    if not linhas or linhas[-1] != FIM or linhas.count(FIM) != 1:
        raise InventarioInvalido('marcador final ausente ou inválido')
    dados = {}
    objetos = set()
    for l in linhas[:-1]:
        if l.startswith('OBJ ') and len(l) > 4:
            objetos.add(l[4:])
            continue
        m = RE_DADO.fullmatch(l)
        if not m or m[1] in dados or (int(m[2]) > 0 and not m[3]):
            raise InventarioInvalido('linha inesperada ou impressão digital inválida')
        dados[m[1]] = l
    if set(dados) != TABELAS:
        raise InventarioInvalido('inventário de dados incompleto')
    return objetos | set(dados.values())


def ultima_etapa(saida: str) -> str:
    etapas = re.findall(r'^PB10_ETAPA:\s*([^\r\n]+)', saida, re.M)
    return etapas[-1].strip() if etapas else 'não identificada'


def saida_timeout(stdout, stderr) -> str:
    def texto(v):
        return v.decode('utf-8', 'replace') if isinstance(v, bytes) else v or ''
    return texto(stdout) + '\n' + texto(stderr) + '\n<<TIMEOUT>>'
