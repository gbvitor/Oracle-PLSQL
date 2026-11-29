# Este repositório como base de conhecimento para IA

## O que é

Uma base de conhecimento serve a uma IA quando dá para **recuperar o trecho certo** e **citar de onde ele veio**. Este repositório foi organizado para isso: tópicos curtos com seções `##` previsíveis, links internos explícitos, rótulos de evidência (**Documentado**, **Testado**...), versões marcadas, e um catálogo estruturado.

## As peças

| Peça | O que oferece |
|---|---|
| [indices/catalogo.json](../indices/catalogo.json) | Por documento: caminho, área, título, resumo, seções, links de saída, scripts e **citado por** (links de entrada) |
| Seções `##` padronizadas ([CONVENCOES.md](../CONVENCOES.md)) | Fatias naturais: "Armadilhas", "Quando usar e quando evitar", "Versão" |
| Rótulos de evidência | O modelo pode separar fato documentado de recomendação |
| [Glossário bilíngue](../referencias/05-glossario.md) | Ponte entre o termo em inglês da documentação/erro e o texto em português |
| [AGENTS.md](../AGENTS.md) | Regras para um agente que escreve no repositório |

## Busca local: rag/buscar.py

[rag/buscar.py](rag/buscar.py) é uma busca **lexical BM25**, só com a biblioteca padrão do Python, sem chamar nenhum serviço:

1. Corta cada `.md` em trechos, um por seção `##` (blocos de código não quebram o corte).
2. Normaliza (minúsculas, sem acento, sem palavras vazias) e dá peso extra a palavras do título do documento e da seção.
3. Pontua com BM25 e desempata levemente a favor de documentos muito citados, usando o `citado_por` do catálogo.
4. Devolve `caminho#âncora` (a âncora que o GitHub gera para a seção) e, com `--contexto`, o texto dos trechos com a instrução de citar as fontes, pronto para colar num assistente.

**Testado** (2026-11-29):

```text
$ python3 22-ia-aplicada/rag/buscar.py "ORA-12514 listener serviço" -k 3
 20.08  17-conectividade/03-listener-e-servicos.md#armadilhas
 17.47  12-sqlplus-sqlcl/01-conexao.md#erros-comuns
 17.44  17-conectividade/01-caminho-de-uma-conexao.md#armadilhas

$ python3 22-ia-aplicada/rag/buscar.py "trigger tabela mutante" -k 1
 16.01  09-plsql-avancado/05-tabela-mutante.md#o-erro
```

Uso e opções em [rag/README.md](rag/README.md).

## Por que lexical e não vetorial (por enquanto)

- O vocabulário aqui é técnico e estável: códigos ORA-, nomes de pacote, comandos. Busca por palavra acerta esses casos melhor que similaridade semântica.
- Zero dependência, zero custo, resultado explicável ("achou porque tem *listener* no título da seção").
- **Evolução natural:** gerar embeddings dos mesmos trechos e guardá-los numa tabela `VECTOR` de um 23ai ([busca vetorial](05-busca-vetorial.md)), combinando com a lexical (busca híbrida). O corte por seção e os metadados do catálogo continuam valendo.

## Boas práticas para quem escreve (e mantém útil para IA)

- **Uma ideia por seção `##`**, com título que diga o assunto ("Armadilhas", "ORA-12514 com o banco aberto"), não "Observações".
- **Termos exatos:** o código do erro, o nome da view, o nome do parâmetro. É por eles que a busca acha.
- **Versão e evidência** explícitas no trecho, não só no topo do arquivo: um trecho recuperado sozinho precisa se sustentar.
- **Não duplicar** conteúdo para "facilitar a IA": duas cópias divergem, e a busca devolve as duas.

## Armadilhas

- **Trecho fora de contexto:** a seção "Armadilhas" sozinha pode omitir a versão. Por isso o `--contexto` traz título do documento e da seção.
- **Catálogo desatualizado:** o `catalogo.json` é gerado; depois de criar documentos, gere de novo (comando em [indices/README.md](../indices/README.md)). Sem ele, a busca funciona, só perde o desempate por citações.

## Veja também

- [Busca vetorial no Oracle](05-busca-vetorial.md)
- [Índices do repositório](../indices/README.md)
- [Trilhas de aprendizado](../indices/trilhas.md)
- [Produtividade](../21-ferramentas/06-produtividade.md)
- [Agentes e MCP](04-agentes-e-mcp.md)
