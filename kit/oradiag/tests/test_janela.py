from oradiag.janela import assinatura, avaliar_janela, janela_estavel, marco


def test_assinatura_independente_da_ordem():
    a = [{"object_id": 1}, {"object_id": 2}]
    assert assinatura(a) == assinatura(list(reversed(a)))


def test_assinatura_detecta_objeto_alterado():
    a = assinatura([{"object_id": 1, "status": "VALID"}])
    b = assinatura([{"object_id": 1, "status": "INVALID"}])
    assert not janela_estavel(avaliar_janela(a, b))


def test_assinatura_detecta_objeto_novo():
    assert not janela_estavel(avaliar_janela(assinatura([]), assinatura([{"object_id": 1}])))


def test_janela_estavel_exige_evidencia():
    a = assinatura([])
    assert janela_estavel(avaliar_janela(a, a))
    assert not janela_estavel({})
    assert not janela_estavel(None)
    assert not janela_estavel({"metodo": "inventario_objetos_v1", "estado": "sem_mudanca_detectada"})
    assert not janela_estavel(dict(avaliar_janela(a, a), depois=assinatura([{"id": 1}])))


def test_marco_usa_filtro_por_dono():
    def ler(sql, **binds):
        assert "last_ddl_time" in sql
        assert "owner = :o" in sql
        assert binds == {"o": "ESTUDO"}
        return [{"object_id": 1}]
    assert marco(ler, "ESTUDO") == assinatura([{"object_id": 1}])
