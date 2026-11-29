import unittest

from evidencias import (FIM, TABELAS, InventarioInvalido, inventario, ultima_etapa,
                        saida_timeout, diferencas_objetos)


class TestEvidencias(unittest.TestCase):
    def setUp(self):
        self.dados = '\n'.join(f'DADOS {t} 1:42' for t in sorted(TABELAS))
        self.ok = 'OBJ TABLE CLIENTES\n' + self.dados + '\n' + FIM + '\n'

    def test_inventario_valido(self):
        self.assertEqual(len(inventario(0, self.ok)), 8)
        self.assertIn('TABLE CLIENTES', inventario(0, self.ok))

    def test_retorno_nao_zero(self):
        with self.assertRaises(InventarioInvalido):
            inventario(125, self.ok)

    def test_erro_oracle(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace(FIM, 'ORA-00942: erro\n' + FIM))

    def test_ausencia_de_marcador(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace(FIM, ''))

    def test_fingerprint_ausente(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace('DADOS clientes 1:42\n', ''))

    def test_fingerprint_duplicado(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace(FIM, 'DADOS clientes 1:42\n' + FIM))

    def test_fingerprint_nulo(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace('DADOS clientes 1:42', 'DADOS clientes 1:'))
        self.assertIn('DADOS clientes 0:', inventario(0, self.ok.replace('DADOS clientes 1:42', 'DADOS clientes 0:')))

    def test_saida_parcial_e_stderr(self):
        s = saida_timeout(b'PB10_ETAPA: 5a\n', b'erro do cliente')
        self.assertIn('erro do cliente', s)
        self.assertIn('<<TIMEOUT>>', s)
        self.assertEqual(ultima_etapa(s), '5a')

    def test_ultima_etapa(self):
        self.assertEqual(ultima_etapa('PB10_ETAPA: 1\nPB10_ETAPA: 2\n'), '2')
        self.assertEqual(ultima_etapa('sem marcadores'), 'não identificada')


    def test_invalido_registrado(self):
        a = inventario(0, self.ok)
        b = inventario(0, self.ok.replace(FIM, 'INVALID TABLE CLIENTES\n' + FIM))
        self.assertEqual(diferencas_objetos(a, b), ([], [], ['TABLE CLIENTES']))

    def test_status_sem_objeto(self):
        with self.assertRaises(InventarioInvalido):
            inventario(0, self.ok.replace(FIM, 'INVALID PROCEDURE AUSENTE\n' + FIM))

    def test_remocao(self):
        self.assertEqual(diferencas_objetos({'TABLE T'}, set()), ([], ['TABLE T'], []))

    def test_limpeza_protege_base(self):
        self.assertEqual(diferencas_objetos({'TABLE T', 'TABLE TMP'}, set(),
                                           {'TABLE T'}, limpeza=True), ([], ['TABLE T'], []))

    def test_criacao_e_invalido_novo(self):
        self.assertEqual(diferencas_objetos(set(), {'PROCEDURE P', 'INVALID PROCEDURE P'}),
                         (['PROCEDURE P'], [], ['PROCEDURE P']))
