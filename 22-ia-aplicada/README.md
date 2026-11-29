# 22 — Inteligência artificial aplicada a SQL e PL/SQL

Para quem já usa ou pretende usar assistentes de IA no trabalho com Oracle e quer fazer isso com método: saber onde a IA ajuda e onde inventa, dar contexto sem expor dados, verificar tudo no banco antes de confiar, conectar agentes sem entregar a produção, e usar busca vetorial dentro do próprio banco.

A tese da seção: **IA gera hipóteses e rascunhos; a evidência vem do banco; a decisão é sua.** É o mesmo método dos [playbooks](../playbooks/README.md).

Pré-requisitos: [10 — Dicionário de dados](../10-dicionario-de-dados/README.md), [11 — Performance](../11-performance/README.md) (para pedir e ler planos) e [20 — Engenharia de software](../20-engenharia-de-software/README.md) (testes, implantação).

Validação: os scripts foram executados em Oracle 21c XE 21.3 e 26ai Free 23.26.4; o servidor MCP com SQLcl 26.3.1; a busca local com Python 3.13 (2026-11-29). Select AI e geração de embeddings no banco (ONNX) **não** foram testados — estão marcados no texto.

| # | Tópico | Conteúdo |
|---|---|---|
| 01 | [Panorama honesto](01-panorama.md) | Onde ajuda (rascunho, plano, testes, documentação, revisão) e onde falha (funções inventadas, colunas presumidas, versão, semântica, performance) |
| 02 | [Contexto de schema](02-contexto-de-schema.md) · [sql](02-contexto-de-schema.sql) | Ficha compacta do schema em Markdown e JSON a partir do dicionário, sem dados; o que nunca enviar; caso mínimo fictício |
| 03 | [Fluxo verificável e prompts](03-fluxo-verificavel-e-prompts.md) | IA propõe → dicionário confirma → teste → comparação → revisão; checklist de SQL gerado; prompts para erro ORA, revisão, testes, plano, documentação |
| 04 | [Agentes, MCP e riscos](04-agentes-e-mcp.md) | Servidor MCP do SQLcl testado: ferramentas, autocommit, log, usuário somente leitura; configuração segura; AGENTS.md |
| 05 | [Busca vetorial e Select AI](05-busca-vetorial.md) · [sql](05-busca-vetorial.sql) | `[23ai+]` VECTOR, VECTOR_DISTANCE, busca híbrida, índice IVF, `FETCH APPROX`; de onde vêm os embeddings; Select AI no Autonomous |
| 06 | [O repositório como base de conhecimento](06-repositorio-como-base-de-conhecimento.md) · [rag/](rag/README.md) | Catálogo, corte por seção, busca BM25 local com fontes citáveis, como escrever para ser recuperável |

Continua em [Playbooks](../playbooks/README.md).
