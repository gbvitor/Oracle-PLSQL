# Índices

Formas de chegar ao conteúdo sem saber onde ele está.

| Índice | Para |
|---|---|
| [Trilhas de aprendizado](trilhas.md) | Estudar um assunto em ordem, por objetivo |
| [Índice por problema](por-problema.md) | "Está dando erro...", "preciso descobrir...", "como eu faço..." |
| [Catálogo A–Z](catalogo.md) | Todos os documentos, com resumo; os mais citados |
| [catalogo.json](catalogo.json) | O mesmo catálogo estruturado (título, resumo, seções, links de entrada e saída, scripts) para busca, RAG e agentes |
| [Glossário bilíngue](../referencias/05-glossario.md) | Termos em inglês e português, por letra, por categoria, siglas e armadilhas de tradução |

O catálogo e o glossário são **gerados**: `python3 manutencao/gerar_catalogo.py` e `python3 manutencao/gerar_glossario.py`. O CI verifica o catálogo e o glossário com `--verificar`; regenere ambos conforme necessário antes do commit. As trilhas e o índice por problema são escritos à mão — ao criar um tópico, acrescente-o onde couber.

## Veja também

- Busca local sobre o catálogo, sem dependências nem API externa: [22-ia-aplicada/rag](../22-ia-aplicada/rag/README.md).
