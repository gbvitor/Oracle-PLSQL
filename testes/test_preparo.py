import unittest
from unittest.mock import Mock

from executar_sql import preparar_usuario


class TestPreparo(unittest.TestCase):
    def test_usuario_existente_nao_modifica(self):
        db = Mock(usuario="estudo")
        db.como_dba.return_value = (0, "USUARIO_EXISTE 1\n")
        with self.assertRaises(SystemExit):
            preparar_usuario(db)
        self.assertEqual(db.como_dba.call_count, 1)
        db.como_estudo.assert_not_called()

    def test_descoberta_falha(self):
        db = Mock(usuario="estudo")
        db.como_dba.return_value = (1, "ORA-00942: erro")
        with self.assertRaises(SystemExit):
            preparar_usuario(db)
        db.como_estudo.assert_not_called()

    def test_criacao_falha_nao_instala(self):
        db = Mock(usuario="estudo")
        db.como_dba.side_effect = [(0, "USUARIO_EXISTE 0\n"), (1, "ORA-01920")]
        with self.assertRaises(SystemExit):
            preparar_usuario(db)
        db.como_estudo.assert_not_called()

    def test_preparo_novo(self):
        db = Mock(usuario="estudo", destino="/tmp/repo")
        db.como_dba.side_effect = [(0, "USUARIO_EXISTE 0\n"), (0, "")]
        db.como_estudo.return_value = (0, "OK")
        preparar_usuario(db)
        self.assertEqual(db.como_dba.call_count, 2)
        db.como_estudo.assert_called_once()
        roteiro = db.como_dba.call_args.args[0]
        self.assertNotIn("DROP USER", roteiro.upper())
        self.assertNotIn("KILL SESSION", roteiro.upper())
