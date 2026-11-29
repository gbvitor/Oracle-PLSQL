# rag/ — busca lexical nos documentos do repositório

`buscar.py` acha a seção certa de qualquer `.md` do repositório por palavras, com BM25, e monta um bloco de contexto citável. Só a biblioteca padrão do Python 3.9+; não chama nenhum serviço externo. Explicação e motivos em [06 — repositório como base de conhecimento](../06-repositorio-como-base-de-conhecimento.md).

## Uso

```bash
python3 22-ia-aplicada/rag/buscar.py "tabela mutante trigger"
python3 22-ia-aplicada/rag/buscar.py "ORA-12514 listener" -k 3
python3 22-ia-aplicada/rag/buscar.py "estoque negativo" --area playbooks
python3 22-ia-aplicada/rag/buscar.py "sessão bloqueada" -k 2 --contexto
python3 22-ia-aplicada/rag/buscar.py "bind variable" --json
```

| Opção | Faz |
|---|---|
| `-k N` | Quantos trechos devolver (padrão 5) |
| `--area pasta` | Só documentos cujo caminho começa com `pasta` |
| `--contexto` | Trechos inteiros com a fonte e a instrução de citar, para colar num assistente |
| `--json` | Saída estruturada (pontuação, caminho, seção, âncora, texto) para outras ferramentas |

Usa `indices/catalogo.json` (área e "citado por") quando existe; sem ele, funciona só com os `.md`.

## Limites

- Lexical: não acha sinônimo que não aparece no texto ("travamento" não acha "bloqueio" se a palavra não estiver lá). Tente termos alternativos ou o [índice por problema](../../indices/por-problema.md).
- Indexa a cada execução (o repositório inteiro leva menos de um segundo); não há índice em disco para manter.
