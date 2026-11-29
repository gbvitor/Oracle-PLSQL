# Parecer técnico — candidata à primeira release consolidada

Data: 2026-11-29. Escopo: repositório público Oracle-PLSQL. Base de evidência: commit 694612318160535e08a1ed08916f32bd3d2e895a. Não é homologação de ERP, produção ou Oracle 19c.

## 1. Parecer

**Favorável à submissão de uma candidata à release para revisão humana**, no escopo de material didático, fontes e manifestos. As workflows funcional e de segurança passaram no mesmo SHA. Não há bloqueador conhecido nessas verificações, dadas as decisões explícitas do mantenedor. Isso não comprova ausência de todos os defeitos, segredos, vulnerabilidades ou impedimentos jurídicos.

Não foi autorizado merge, publicação ou criação de tag. Proposta de versionamento do repositório: v1.0.0-rc.1, condicionada à conferência de tags/releases existentes (consulta pelo conector recusada), seguida de versão final somente após revisão e aprovação. A versão do oradiag permanece 0.7.0 (snapshot formato 4). Não publicar como versão certificada para 19c.

## 2. Comparação de árvores Git

Contagem de blobs, por extensão e diretórios numerados, em árvores completas (sem truncamento). Não é contagem de funcionalidades distintas.

| Indicador | main 0b267e0 | Claude a2bbae3 | Estabilização 6946123 |
|---|---:|---:|---:|
| Arquivos | 423 | 648 | 674 |
| Markdown | 208 | 309 | 313 |
| SQL | 212 | 278 | 279 |
| Python | 0 | 23 | 41 |
| Seções numeradas | 17 | 23 | 23 |

| Comparação | Adicionados | Modificados | Removidos |
|---|---:|---:|---:|
| main → Claude | 225 | 204 | 0 |
| Claude → estabilização | 26 | 39 | 0 |
| main → estabilização | 251 | 206 | 0 |

A expansão original introduziu seções 17–22, referências, playbooks, automação de catálogo e glossário, kit SQL e oradiag. A estabilização priorizou correções comprováveis, segurança, testes, consistência de metadados e CI multiversão. As contagens referem-se à base validada; este parecer acrescenta documentação posterior.

## 3. Evidências

- [Validação funcional #40](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644693): Oracle 21c XE e 26ai Free; 245 unidades SQL por banco, 229 automáticas e 16 manuais, zero falhas; 30 testes unitários do executor, 58 unitários do oradiag e 17 integrações por banco (34 no total). Documentação, links, glossário e catálogo aprovados. As guardas de versão não comprovam execução de funcionalidade indisponível.
- [Segurança #5](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644670): Gitleaks zero achados não excetuados no histórico, zero na árvore atual; exceção histórica individual do literal fictício comprovado. OSV zero vulnerabilidades reportadas no escopo dos manifestos examinados; inventário de licenças mantém três pacotes Oracle non-standard, gate aprovado com exceções específicas apenas de licença. Zero arquivos com extensões de binários/pacotes no controle de caminhos versionados. Não é auditoria exaustiva de conteúdo, dependências transitivas, runtime ou imagens.
- PB09: bloqueios reais comprovados por três conexões; variante Scheduler manual não integralmente homologada no 26ai. PB10: SCN delimitado após reprodução de timeout; mecanismo interno não comprovado.
- Oradiag: captura e comparação, extração DDL, checagem offline, cobertura ALL/DBA, normalização, inventário temporal, perfis com testes positivos e negativos. Não certifica igualdade integral ou atomicidade.
- Decisões explícitas de 29/11/2026: exceção histórica individual; distribuir fontes próprias e manifestos, sem binários Oracle; 19c alvo documental. MIT para código e CC BY 4.0 para textos preservadas. Termos Oracle independentes; sem autorização jurídica de redistribuição de drivers.

## 4. Backlog residual

| Frente | Prioridade proposta | Limite |
|---|---|---|
| AUD-012 | Alta, dependente de infraestrutura | Homologar 19c em PDB descartável autorizado, nunca ambiente empresarial |
| AUD-007 | Média | Partições, jobs, links, outros metadados, fidelidade integral e consistência temporal |
| AUD-008 | Média | Inicialização completa do Compose ainda não comprovada após endurecimento |
| AUD-001/004 | Média | Contratos legados de erros, isolamento integral, alterações de DDL que preservam nome/status, cenários de falha |
| AUD-010 | Média | Revisão exaustiva por RU, edição, configuração e distinção de guardas |
| AUD-016 | Contínua | Dependências transitivas, imagens, licenças de terceiros, revisão humana de confidencialidade e direitos; novas versões exigem nova análise |
| AUD-017 | Posterior | Portal, distribuição Python, ampliação do kit, integrações não homologadas |

O escopo de primeira release não exige completar as expansões futuras. Não declarar o backlog resolvido. A disponibilidade de laboratório 19c é requisito para afirmar homologação específica nessa versão, não para publicar material didático explicitamente identificado como não homologado.

## 5. Critérios para revisão e publicação

1. Conferir CI funcional e segurança do último commit documental.
2. Revisar diff main → branch de estabilização e o parecer; confirmar licenças, confidencialidade e limites. Revisão humana não substituída por scanners.
3. Autorizar explicitamente abertura de PR e conferir versionamento existente. Não criar tag ou release nesta etapa.
4. Após aprovação explícita de merge, validar o SHA resultante na main, preservar histórico e registrar evidências.
5. Após autorização de publicação, criar tag/release de fontes próprias e manifestos; não anexar binários Oracle, snapshots empresariais ou relatórios com dados sensíveis.

Links de revisão: [comparar main e estabilização](https://github.com/gbvitor/Oracle-PLSQL/compare/main...review/oracle-plsql-stabilization), [comparar Claude e estabilização](https://github.com/gbvitor/Oracle-PLSQL/compare/claude/oracle-plsql-repo-architecture-gbb3yv...review/oracle-plsql-stabilization).
