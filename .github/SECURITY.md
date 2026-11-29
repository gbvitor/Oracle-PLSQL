# Política de segurança e limites da auditoria

Este repositório público é material didático independente. Oracle 19c é referência documental, não homologação. O executor SQL é exclusivamente para instância descartável autorizada. Não conectar agentes de IA, exemplos de integração ou testes administrativos a bancos empresariais.

## Confidencialidade

Nunca versionar credenciais reais, wallets, dumps, snapshots de schema empresarial, DDL proprietário, logs, planos com dados de negócio ou arquivos de clientes. Use dados fictícios e hosts reservados para exemplos. Guarde resultados locais fora da árvore do projeto. O .gitignore ajuda, mas não protege conteúdo já versionado nem impede inclusão forçada. Senhas fixas de laboratório são públicas e não podem ser reutilizadas em outros ambientes.

Se detectar um possível segredo, não copie o valor para issues, PRs, logs ou chat. Revogue/rotacione o segredo, avalie acesso indevido e trate o histórico com o mantenedor. Para reportar vulnerabilidades, use o canal privado do GitHub Security quando disponível ou combine um canal privado com o mantenedor; não publique detalhes exploráveis de sistemas reais em issues.

## Auditoria automatizada

A workflow de segurança usa Gitleaks v8.30.1 no histórico Git acessível e OSV-Scanner v2.7.1 nos manifestos/lockfiles suportados. A primeira não envia o conteúdo do repositório pela rede e imprime apenas contagem por regra, separadamente para histórico e arquivos versionados de HEAD, sem valores, coordenadas ou relatórios brutos. A segunda consulta bases públicas de vulnerabilidades e licenças; não instala as dependências da aplicação. Ambas devem terminar com sucesso para revisão pré-release; não há exclusões de achados. O segundo passo de licenças usa uma lista de identificadores SPDX observados como filtro diagnóstico para identificar divergências, não como política jurídica aprovada. Divergências continuam bloqueantes.

O histórico acessível ao checkout não equivale necessariamente a todos os forks, objetos não referenciados ou caches. Detecção por padrões não identifica todo dado sensível (como nomes de clientes e dados proprietários); revisão humana continua necessária. OSV e deps.dev dependem da cobertura dos ecossistemas, da resolução de dependências e da disponibilidade dos serviços. Versões diretas fixadas não garantem transitivas resolvidas, e ausência de alerta não prova ausência de vulnerabilidade. O scanner não certifica imagens Oracle, licenças de uso Oracle Database nem todos os componentes em runtime. As imagens dos scanners estão fixadas pelos digests observados na primeira execução; isso evita deriva de tags, mas não comprova a segurança da imagem.

## Estado da revisão em 2026-11-29

CI funcional #35 aprovado em 21c XE e 26ai Free: 245 unidades SQL por banco (229 automáticas, 16 manuais), 30 testes do executor, 58 unitários e 17 integrações do oradiag por banco. CI funcional #36 também aprovado. Na auditoria de segurança #1, Gitleaks apontou um achado generic-api-key no histórico, ainda não classificado como segredo real ou fictício; OSV examinou oito manifestos/lockfiles, não apontou vulnerabilidades conhecidas e registrou três entradas non-standard no inventário de licenças. O resumo não identifica esses pacotes nem prova conformidade. Reexecução com diagnóstico de escopo e licenças pendente. A release permanece bloqueada pela revisão desses achados. Revisão preliminar de caminhos: 670 arquivos na árvore do commit 8bb1eed; modelos Oracle Net usam hosts example.com, não foram encontrados arquivos de wallet/chaves nos caminhos examinados. O lockfile Node contém 34 entradas de pacotes além da raiz, com URLs resolvidas no registry.npmjs.org e integridade presente para as entradas resolvidas. Isto não é inspeção exaustiva de conteúdo ou histórico.

Licenças existentes: MIT para código e CC BY 4.0 para textos, conforme o README. Licenças de terceiros e condições de produtos Oracle são independentes. Não se altera licença nem se publica release sem autorização do mantenedor. A auditoria não constitui parecer jurídico.

## Triagem local de achados de segredo

Em uma cópia local autorizada, com Gitleaks instalado, rode o comando abaixo. O relatório deve ficar fora do repositório, em local de acesso restrito. Consulte somente os metadados necessários para identificar a origem; nunca compartilhe Secret, Match ou o relatório bruto. Se for credencial real, revogue ou rotacione antes de considerar limpeza de histórico. Se for comprovadamente fictícia, registre justificativa e avalie exceção estritamente individual por fingerprint, mediante aprovação. Nenhuma exceção foi adotada nesta etapa.

```powershell
$relatorio = Join-Path $env:TEMP 'opl-gitleaks-local.json'
gitleaks git . --log-opts='--all' --redact=100 --report-format=json --report-path="$relatorio"
Get-Content -Raw $relatorio | ConvertFrom-Json | Select-Object RuleID, File, StartLine, Commit, Fingerprint
```

O comando é para execução privada. Remova o relatório após a triagem. Não cole valores de credenciais em mensagens, mesmo quando julgar que são de teste.

## Referências

- [Gitleaks](https://github.com/gitleaks/gitleaks)
- [OSV-Scanner: artefatos suportados](https://google.github.io/osv-scanner/supported-languages-and-lockfiles/)
- [OSV-Scanner: licenças](https://google.github.io/osv-scanner/usage/license-scanning/)
- [GitHub: secret scanning](https://docs.github.com/en/code-security/concepts/secret-security/about-alerts)
- [GitHub: dependency graph](https://docs.github.com/en/code-security/concepts/supply-chain-security/dependency-graph)
