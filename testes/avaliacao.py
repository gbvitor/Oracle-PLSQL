"""Classificação conservadora dos resultados do executor SQL.

A compatibilidade com as anotações legadas é temporária. O contrato explícito
`-- Erros esperados:` declara os códigos que devem aparecer (ou `nenhum`).
"""
import re

RE_ERRO = re.compile(r"\b(?:ORA-\d{5}|PLS-\d{5}|SP2-\d{4,5})\b")
RE_DIAGNOSTICO = re.compile(r"^\s*((?:ORA-\d{5}|PLS-\d{5}|SP2-\d{4,5}))\s*:", re.M)
RE_DETALHE = re.compile(r"^(ORA-\d{5}): \((?:detalhes do erro|error details for) ORA-\d{5}\)", re.M | re.I)
RE_COMPILACAO = re.compile(r"compilation errors|erros de compila", re.I)
RE_CONTRATO = re.compile(r"^--\s*Erros esperados\s*:\s*(.*?)\s*$", re.M | re.I)
RE_DADOS = re.compile(r"^--\s*Teste\s*:.*erros como dado", re.M | re.I)
MOLDURA = {"ORA-06512", "ORA-06550", "ORA-04088"}


def avaliar(res, texto_script: str, saida: str, rc: int) -> None:
    obtidos = set(RE_ERRO.findall(saida))
    diagnosticos = set(RE_DIAGNOSTICO.findall(saida))
    res.erros_obtidos = sorted(obtidos)
    contratos = RE_CONTRATO.findall(texto_script)
    contrato = bool(contratos)
    if contrato:
        citados = set(RE_ERRO.findall("\n".join(contratos)))
        if any(not RE_ERRO.search(c) and c.strip().lower() != "nenhum" for c in contratos):
            res.observacoes.append("contrato de erros esperados inválido")
    else:
        # Compatibilidade temporária: migrar para contratos por script.
        citados = set(RE_ERRO.findall(texto_script))
        for m in re.finditer(r"(?:RAISE_APPLICATION_ERROR\s*\(\s*|EXCEPTION_INIT\s*\(\s*\w+\s*,\s*)-(\d{4,5})", texto_script, re.I):
            citados.add(f"ORA-{int(m.group(1)):05d}")
    detalhes = set(RE_DETALHE.findall(saida))
    # Relatórios podem listar códigos em colunas/textos; não dispensam diagnósticos do cliente.
    relevantes = diagnosticos if RE_DADOS.search(texto_script[:3000]) else obtidos
    principais = relevantes - MOLDURA - detalhes
    auxiliares = MOLDURA if principais else set()
    avisos = set(re.findall(r"^(SP2-\d{4,5}): .*(?:advert[eê]ncia|warning)", saida, re.M | re.I))
    inesperados = relevantes - citados - detalhes - auxiliares - avisos
    res.erros_inesperados = sorted(inesperados)
    if contrato:
        faltantes = citados - diagnosticos
        if faltantes:
            res.observacoes.append("erros esperados ausentes: " + ", ".join(sorted(faltantes)))
    if rc == -999:
        res.observacoes.append("timeout (causa não determinada)")
    elif rc != 0:
        res.observacoes.append(f"processo terminou com código {rc}")
    if "FALHOU" in saida:
        res.observacoes.append("teste de aceite com FALHOU")
    if RE_COMPILACAO.search(saida):
        esperado = bool(re.search(r"^--\s*Esperado[^\n]*(?:erros de compila|compilation errors)", texto_script, re.M | re.I))
        if not esperado and not any(c.startswith("PLS-") for c in citados):
            res.observacoes.append("objeto criado com erro de compilação")
    falhou = bool(inesperados or res.observacoes or res.objetos_restantes)
    res.situacao = "falha" if falhou else "ok"
    if falhou:
        alvo = res.erros_inesperados[0] if res.erros_inesperados else "FALHOU" if "FALHOU" in saida else None
        i = saida.find(alvo) if alvo else -1
        res.trecho = saida[max(0, i - 900):i + 400] if i >= 0 else saida[-1300:]
