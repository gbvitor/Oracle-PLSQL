# Política de segurança e limites da auditoria

Este repositório público é material didático independente. Oracle 19c é referência documental, não homologação. O executor SQL é exclusivamente para instância descartável autorizada. Não conectar agentes de IA, exemplos de integração ou testes administrativos a bancos empresariais.

## Confidencialidade

Nunca versionar credenciais reais, wallets, dumps, snapshots de schema empresarial, DDL proprietário, logs, planos com dados de negócio ou arquivos de clientes. Use dados fictícios e hosts reservados para exemplos. Guarde resultados locais fora da árvore do projeto. O .gitignore ajuda, mas não protege conteúdo já versionado nem impede inclusão forçada. Senhas fixas de laboratório são públicas e não podem ser reutilizadas em outros ambientes.

Se detectar um possível segredo, não copie o valor para issues, PRs, logs ou chat. Revogue/rotacione o segredo, avalie acesso indevido e trate o histórico com o mantenedor. Para reportar vulnerabilidades, use o canal privado do GitHub Security quando disponível ou combine um canal privado com o mantenedor; não publique detalhes exploráveis de sistemas reais em issues.

## Auditoria automatizada

A workflow de segurança usa Gitleaks v8.30.1 no histórico Git acessível e OSV-Scanner v2.7.1 nos manifestos/lockfiles suportados. A primeira não envia o conteúdo do repositório pela rede e imprime apenas contagem por regra, separadamente para histórico e arquivos versionados de HEAD, sem valores, coordenadas ou relatórios brutos. A segunda consulta bases públicas de vulnerabilidades e licenças; não instala as dependências da aplicação. Ambas devem terminar com sucesso para revisão pré-release. A única exceção de segredo autorizada está em .gitleaksignore e restringe-se ao fingerprint histórico do valor fictício já removido. O inventário OSV sem exceções é mantido. O gate de licenças usa .github/osv-licencas.toml com três exceções de licença por pacote, versão e ecossistema, no escopo de distribuição somente de fontes e manifestos. Não ignora vulnerabilidades, não altera a licença declarada dos drivers, não permite genericamente non-standard. Novas divergências continuam bloqueantes.

O histórico acessível ao checkout não equivale necessariamente a todos os forks, objetos não referenciados ou caches. Detecção por padrões não identifica todo dado sensível (como nomes de clientes e dados proprietários); revisão humana continua necessária. OSV e deps.dev dependem da cobertura dos ecossistemas, da resolução de dependências e da disponibilidade dos serviços. Versões diretas fixadas não garantem transitivas resolvidas, e ausência de alerta não prova ausência de vulnerabilidade. O scanner não certifica imagens Oracle, licenças de uso Oracle Database nem todos os componentes em runtime. As imagens dos scanners estão fixadas pelos digests observados na primeira execução; isso evita deriva de tags, mas não comprova a segurança da imagem.

## Estado da revisão em 2026-11-29

CI funcional #35 aprovado em 21c XE e 26ai Free: 245 unidades SQL por banco (229 automáticas, 16 manuais), 30 testes do executor, 58 unitários e 17 integrações do oradiag por banco. CI funcional #36 também aprovado. Na auditoria de segurança #1, Gitleaks apontou um achado generic-api-key no histórico, ainda não classificado como segredo real ou fictício; OSV examinou oito manifestos/lockfiles, não apontou vulnerabilidades conhecidas e registrou três entradas non-standard no inventário de licenças. O resumo não identifica esses pacotes nem prova conformidade. Reexecução com diagnóstico de escopo e licenças pendente. A release permanece bloqueada pela revisão desses achados. Revisão preliminar de caminhos: 670 arquivos na árvore do commit 8bb1eed; modelos Oracle Net usam hosts example.com, não foram encontrados arquivos de wallet/chaves nos caminhos examinados. O lockfile Node contém 34 entradas de pacotes além da raiz, com URLs resolvidas no registry.npmjs.org e integridade presente para as entradas resolvidas. Isto não é inspeção exaustiva de conteúdo ou histórico.

Licenças existentes: MIT para código e CC BY 4.0 para textos, conforme o README. Licenças de terceiros e condições de produtos Oracle são independentes. Não se altera licença nem se publica release sem autorização do mantenedor. A auditoria não constitui parecer jurídico.

## Resultado vigente — auditoria de segurança #5

[Execução #5](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46308644670), commit 6946123: histórico e árvore atual retornaram 0 no Gitleaks; histórico tem uma exceção individual aprovada para literal fictício, árvore atual sem achados. OSV reportou zero vulnerabilidades conhecidas no escopo e três registros non-standard no inventário sem exceções; gate específico de licenças aprovado. Controle de extensões de binários/pacotes retornou zero caminhos. As verificações não constituem garantia exaustiva. Validação funcional #40 também aprovada. A candidata está tecnicamente apta à revisão humana no escopo definido, sem autorização de merge/publicação.

## Evidência da auditoria de segurança #2

[Execução de segurança #2](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46304707801), commit 8b65e44: Gitleaks retornou 1 no histórico e 1 na árvore atual, em ambos os casos com um achado generic-api-key. A localização não está nos logs públicos por desenho. A triagem privada posterior (relatório abaixo) classificou os dois achados como um único literal fictício. Nenhuma exclusão foi adotada.

OSV examinou oito manifestos/lockfiles e não reportou vulnerabilidades conhecidas. O filtro de licenças identificou os seguintes três pacotes:

| Pacote | Versão | Evidência de licença |
|---|---|---|
| com.oracle.database.jdbc:ojdbc11 | 23.26.4.0.0 | [Metadados Maven Central](https://central.sonatype.com/artifact/com.oracle.database.jdbc/ojdbc11): Oracle Free Use Terms and Conditions (FUTC) |
| com.oracle.database.jdbc:ucp11 | 23.26.4.0.0 | [POM da versão exata](https://central.sonatype.com/artifact/com.oracle.database.jdbc/ucp11/23.26.4.0.0) declara FUTC; segundo a auditoria local relatada, META-INF/license.txt do JAR tem título Oracle Free Distribution, Hosting, and Use Terms and Conditions. Divergência textual requer revisão humana antes de redistribuição |
| Oracle.ManagedDataAccess.Core | 23.26.401 | [Licença do pacote NuGet](https://www.nuget.org/packages/Oracle.ManagedDataAccess.Core/23.26.401/License): Oracle Free Distribution, Hosting, and Use Terms and Conditions |

As licenças Oracle não são MIT nem CC BY. O texto FUTC ([Oracle](https://www.oracle.com/downloads/licenses/oracle-free-license.html)) concede direitos condicionados de uso interno e redistribuição do programa não modificado, com preservação de avisos e licença; a autorização de treinamento para terceiros tem condição própria. O texto do NuGet tem termos específicos para treinamento, hospedagem e redistribuição, também sujeitos a condições. Não são declarações de ausência de licença nem, por si só, prova de infração.

Na árvore verificada de 8bb1eed não foram localizados arquivos JAR, DLL ou NUPKG nos caminhos examinados; os manifestos declaram dependências externas. Decisão aprovada em 29/11/2026: distribuir apenas fontes próprias e manifestos, sem incorporar binários Oracle; cada usuário deve obter os drivers pelos canais oficiais e observar os termos aplicáveis. O CI verifica extensões de binários e arquivos compactados nos caminhos versionados (controle preventivo, não inspeção de conteúdo). As três dependências exatas recebem exceções apenas no gate de licenças; o inventário completo e a verificação de vulnerabilidades permanecem. Qualquer mudança de versão ou distribuição de binários requer nova revisão. Não adicionar non-standard a uma lista global de licenças permitidas. A auditoria de licença não constitui parecer jurídico, e a inspeção de todo o histórico e de artefatos futuros não foi concluída.

## Resultado da triagem privada (relatório do Claude, commit a4e4b1e)

O mantenedor forneceu relatório de execução em clone completo (70 commits), Gitleaks 8.30.1, digest coincidente com o CI, sem rede e com valores mascarados. Foi identificado o mesmo literal de teste no workflow de validação do Compose, introduzido em b6aad42. A leitura independente do workflow confirma que a atribuição é usada apenas no comando docker compose config e na comparação da configuração resultante; esse passo não inicia um banco. Classificação: dado fictício de teste, não credencial operacional segundo a evidência examinada. Não há indicação de necessidade de rotação ou reescrita de histórico para esse item. O valor não é reproduzido.

O teste foi alterado para gerar valor efêmero por secrets.token_hex e comparar a variável em memória, sem imprimir o valor. A [auditoria #4](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46307776579) confirmou zero achados na árvore atual e um no histórico. Em 29/11/2026, o mantenedor aprovou a exceção individual histórica. O fingerprint foi reconstruído com SHA completo, caminho, regra e linha 39 (confirmada no arquivo histórico), conforme a implementação AddFinding do [Gitleaks v8.30.1](https://github.com/gitleaks/gitleaks/blob/v8.30.1/detect/detect.go). O relatório externo não forneceu a string completa; a auditoria #5 confirmou a correspondência. O histórico não será reescrito.

Para UCP 23.26.4.0.0, o relatório local informa POM e JAR obtidos do Maven Central, SHA-1 conferidos com os publicados, MANIFEST.MF com versão exata e Oracle Corporation, POM declarando FUTC sem pai ou dependências e texto embutido no JAR com título distinto. Os valores dos SHA-1 não foram fornecidos; não foram inventados. A verificação dos binários e checksums é relatada pelo auditor externo, não repetida nesta revisão. A identificação documental da licença declarada está concluída. A decisão do mantenedor em 29/11/2026 restringe a distribuição a fontes próprias e manifestos, sem incorporar binários Oracle; não resolve a divergência jurídica do texto embutido nem autoriza redistribuição de binários.

## Triagem local de achados de segredo

Em uma cópia local autorizada, com Gitleaks instalado, rode o comando abaixo. O relatório deve ficar fora do repositório, em local de acesso restrito. Consulte somente os metadados necessários para identificar a origem; nunca compartilhe Secret, Match ou o relatório bruto. Se for credencial real, revogue ou rotacione antes de considerar limpeza de histórico. Se for comprovadamente fictícia, registre justificativa e avalie exceção estritamente individual por fingerprint, mediante aprovação. A exceção histórica individual foi aprovada e registrada posteriormente; não se estende a outros achados.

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
