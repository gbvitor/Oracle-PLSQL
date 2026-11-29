import unittest
from types import SimpleNamespace
from avaliacao import avaliar


class TestAvaliacao(unittest.TestCase):
    def resultado(self, script='', saida='', rc=0, objetos=(), observacoes=()):
        r = SimpleNamespace(objetos_restantes=list(objetos), observacoes=list(observacoes), trecho='')
        avaliar(r, script, saida, rc)
        return r

    def test_sucesso(self):
        self.assertEqual(self.resultado(saida='1 linha selecionada').situacao, 'ok')

    def test_codigo_de_retorno(self):
        for rc in (1, 125, -9, -999):
            with self.subTest(rc=rc):
                self.assertEqual(self.resultado(rc=rc).situacao, 'falha')

    def test_erro_numerico_nao_e_moldura(self):
        self.assertEqual(self.resultado(saida='ORA-06502: erro numérico\nORA-06512: linha 1').erros_inesperados, ['ORA-06502'])

    def test_moldura_sozinha(self):
        self.assertEqual(self.resultado(saida='ORA-06550: linha 1').situacao, 'falha')

    def test_dados_nao_ocultam_diagnostico(self):
        s = '-- Teste  : automatico — saída lista erros como dado'
        self.assertEqual(self.resultado(s, 'JOB_A FAILED ORA-01476').situacao, 'ok')
        self.assertEqual(self.resultado(s, 'ORA-00942: tabela inexistente').situacao, 'falha')

    def test_contrato_rejeita_codigo_apenas_citado(self):
        s = '-- Erros esperados: nenhum\n-- ORA-00942 é um exemplo'
        self.assertEqual(self.resultado(s, 'ORA-00942: tabela inexistente').situacao, 'falha')

    def test_contrato_exige_erro(self):
        s = '-- Erros esperados: ORA-00001'
        self.assertEqual(self.resultado(s, '').situacao, 'falha')
        self.assertEqual(self.resultado(s, 'ORA-00001: duplicidade').situacao, 'ok')

    def test_contrato_invalido(self):
        self.assertEqual(self.resultado('-- Erros esperados: erro qualquer').situacao, 'falha')

    def test_compilacao(self):
        self.assertEqual(self.resultado('-- comentário sobre compilação', 'Warning: Procedure created with compilation errors.').situacao, 'falha')

    def test_residuo_ou_dados_alterados(self):
        self.assertEqual(self.resultado(objetos=['TABLE TMP']).situacao, 'falha')
        self.assertEqual(self.resultado(observacoes=['dados de exemplo alterados: clientes']).situacao, 'falha')

    def test_erro_legado_esperado(self):
        self.assertEqual(self.resultado('-- Esperado: ORA-00001', 'ORA-00001: duplicidade').situacao, 'ok')


if __name__ == '__main__':
    unittest.main()


# Os dados de uma consulta CSV podem conter códigos de erro sem serem
# diagnósticos do SQL*Plus; a saída do cliente fora da linha deve falhar.
class TestHistoricoCsv(unittest.TestCase):
    def test_historico_e_diagnostico(self):
        script = '-- Teste  : automatico — saída lista erros como dado'
        linha = '"ESTUDO","JOB","ORA-01476: erro | ORA-06512: linha 1"\n'
        def resultado(saida):
            r = SimpleNamespace(objetos_restantes=[], observacoes=[], trecho='')
            avaliar(r, script, saida, 0)
            return r.situacao
        self.assertEqual(resultado(linha), 'ok')
        self.assertEqual(resultado(linha + 'ORA-00942: tabela inexistente\n'), 'falha')
