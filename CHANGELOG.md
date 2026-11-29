# Changelog

Mudanças relevantes do repositório e do oradiag. Os identificadores de versão do oradiag são independentes de tags/releases do repositório.

## Não publicado — candidata à primeira release consolidada

Base de expansão: branch original do Claude. Estabilização independente: branch review/oracle-plsql-stabilization. Nenhuma tag ou release foi criada por esta revisão.

### Adicionado

- Seções 17–22: conectividade, integrações, automação e dados, engenharia de software, ferramentas e IA aplicada, preservando 00–16.
- Glossário bilíngue com fonte TOML; catálogo JSON e Markdown, trilhas, índice por problema, playbooks e kit SQL.
- Oradiag com snapshot, diff, doc, ddl e checar.
- CI multiversão com Oracle 21c XE 21.3.0 e 26ai Free 23.26.4, testes de integração e relatórios separados.

### Corrigido e reforçado

- Executor: classificação de erros, evidência de timeout, inventário obrigatório, detecção de resíduos, dados alterados, remoções e novos objetos inválidos.
- Playbook 09: demonstração Scheduler classificada como manual após falhas intermitentes no 26ai; validação automatizada substituída por teste de três conexões reais com as consultas do próprio playbook. Integração aprovada nos dois bancos desde o CI #35; não comprova agendamento simultâneo.
- Flashback: delimitação do SCN no playbook 10 após reprodução experimental de consumo excessivo de TEMP; não se comprovou o mecanismo interno nem a ocorrência em 19c.
- Laboratório: porta Compose restrita ao localhost, senha administrativa obrigatória, preparação recusa usuário existente e exige autorização de laboratório descartável.
- Perfis opcionais separados de desenvolvimento, integração, diagnóstico e agente; testes positivos e negativos nos dois bancos.
- Kit 05: classificação de candidatos de índices de apoio a FKs, sem DDL automático; kit 15: busca limitada por linhas e colunas, com cobertura parcial explícita.
- Documentação: compatibilidade por RU, estado vigente e verificação do catálogo no CI.
- Segurança: Gitleaks no histórico e na árvore atual, OSV-Scanner, exceção histórica individual aprovada para valor fictício removido, exceções de licença específicas para três dependências externas Oracle e controle de extensões de binários/pacotes. Distribuição restrita a fontes próprias e manifestos.

### Oradiag

| Versão | Mudança principal |
|---|---|
| 0.1.0 | Snapshot, diff e doc (implementação original) |
| 0.2.0 | Preservação de espaços e literais; formato 2 |
| 0.3.0 | Seleção ALL/DBA e gate de cobertura |
| 0.4.0 | Atributos estruturais de colunas, FKs, CHECKs, identity e triggers; formato 3 |
| 0.5.0 | Dependências, ordenação de triggers e DDL pontual; formato 4 |
| 0.6.0 | Sondagem temporal do inventário antes/depois |
| 0.7.0 | Checagem offline de estados estruturais |

Recapture os dois ambientes com a versão atual para usar gates. Formatos históricos diferentes não são comparáveis. Consulte [oradiag](kit/oradiag/README.md).

### Evidência e limitações

Referência aprovada: [validação #40](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644693) e [segurança #5](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644670), commit 6946123, 2026-11-29. Em cada banco: 245 unidades SQL (229 automáticas, 16 manuais), zero falhas e 17 integrações aprovadas. Além disso, 30 testes do executor e 58 unitários do oradiag aprovados. A contagem inclui guardas de versão; não equivale a teste de todas as funcionalidades. O parecer documental posterior ainda depende do CI.

- 19c: alvo documental, não homologado. Veja [compatibilidade](referencias/06-compatibilidade-oracle.md).
- O oradiag não certifica igualdade integral do schema, consistência atômica ou saúde do banco.
- O executor é exclusivo de laboratório descartável. Contratos legados, isolamento integral e validação de todos os casos de falha ainda têm limitações.
- Sem validação integral de inicialização do Compose após a mudança; recursos manuais e integrações sem infraestrutura permanecem identificados.
- Licenças existentes preservadas: MIT para código e CC BY 4.0 para textos, conforme [README](README.md). Controles de segurança aprovados no escopo medido; não certificam ausência de segredos ou vulnerabilidades, nem direitos de redistribuição de binários Oracle.
- Publicação, tag e merge dependem de revisão e autorização do mantenedor.

Veja [continuidade](CONTINUIDADE.md) e [testes](testes/README.md).
