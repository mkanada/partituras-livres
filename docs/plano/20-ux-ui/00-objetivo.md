# 20 - Melhorias de UX/UI

## Problema

A revisão das capturas (`just telas`, 2026-12-21) achou 17 problemas de uso. Alguns exemplos:

- Deitado, as setas de página cobrem a partitura e a barra de baixo come a altura.
- Na ficha, "Baixar MXL" só aparece depois de rolar.
- A lista de compositores começa com lixo: "1 7 8 8 - L / blanke", nomes com mojibake ("DvoÅ™Ã¡k"),
  datas e "Arr. by…" dentro do nome, e o mesmo compositor escrito de várias formas.
- "Nota" quer dizer "avaliação" em vários textos, o que confunde numa partitura.
- O erro da abertura mostra `SocketException…`.
- Os baixados repetem a obra uma vez por formato.
- O filtro ativo não aparece em lugar nenhum.
- Não há tema escuro.
- A pasta pública ainda se chama "Partituras PDMX".

A lista completa (itens 1 a 17, mais o gerador de telas) está na tabela da régua abaixo (R01 a R18).

## Objetivo

Os 17 itens da revisão e o gerador de telas ficam resolvidos no app, cada um provado por um teste de
aceitação. O catálogo sai com nomes de compositor limpos: sem mojibake, sem datas nem arranjador, e
sem variantes duplicadas.

## Fora do escopo

- O `../zywny-comum`: só se usa o que já está nele. As mudanças de pedal que estão lá sem commit não
  são deste plano.
- Loja (Google Play), APK de release e envio pelo Hermes.
- Push: os agentes fazem commit em `main` e não fazem push.
- Publicar a release dados-v3 e mudar o `manifest.json`. Isso fica para o arquiteto, depois do passo
  16 (veja "Depois dos passos").
- Juntar "J. S. Bach" com "Johann Sebastian Bach". A normalização só junta variantes de grafia do
  mesmo nome (acento, caixa, pontuação, ordem "Sobrenome, Nome").

## Solução escolhida

O arquiteto já escreveu e provou o código de cada item numa cópia do projeto: todos os 31 testes de
aceitação, as 141 telas e testes antigos, `flutter analyze` e os 180 testes de `tool/` passaram.

- O código pronto está em `docs/plano/20-ux-ui/codigo/`.
- Cada passo copia um ou dois desses arquivos para o lugar dele e confere com os critérios.
- A ordem foi ensaiada: depois de cada passo, o app compila e os testes antigos passam.

**Partitura:** fica igual ao zywny, em pé e deitado.

- Botões de quarto de círculo nos cantos de baixo (`ScorePager`, do zywny-comum).
- Uma coluna de controles à direita.
- Uma faixa fina em cima, com ✕ e o título.

Nada mais cobre a pauta.

**Nomes de compositor:** são arrumados no `tool/build_index.py`, que gera o catálogo. Não se arrumam
no app.

- Nome quebrado: recuperado do texto (`credit-words`) do próprio MXL.
- Datas, opus, "Arr. by…" e prefixos ("Composer:", URLs): saem do nome.
- Variantes de grafia: juntam-se na forma mais usada.

Arrumar no app só esconderia o problema, e a busca continuaria com os nomes quebrados.

## Régua

Comando, a partir da raiz do projeto:

```bash
bash docs/plano/20-ux-ui/regua/medir.sh
```

Para medir só o catálogo, use `bash docs/plano/20-ux-ui/regua/medir.sh catalogo`. Para rodar só alguns
testes de aceitação, use `bash docs/plano/20-ux-ui/regua/aceitar.sh R02`.

| Campo | Linha de base | Meta | Tolerância de piora |
|---|---|---|---|
| obras | 6249 | 6249 | 0 |
| comp_total | 2956 | ≤ 2450 | 0 |
| comp_sem_letra | 7 | 0 | 0 |
| comp_quebrados | 67 | 0 | 0 |
| obras_quebradas | 172 | 0 | 0 |
| comp_com_ano | 169 | 0 | 0 |
| comp_arranjo | 444 | 0 | 0 |
| comp_variantes | 64 | 0 | 0 |
| compila | 0 | 1 | 0 |
| itens_ok | 0 | 17 | 0 (nunca cai) |
| itens_total | 17 | 17 | 0 |

`itens_feitos` lista os itens que passam (R01…R18, sem R04, que é o catálogo). Um item só conta
quando todos os testes dele passam.

Demora cerca de 1 minuto: 20 s para o catálogo e o resto para os testes.

## Autorizações

Os agentes podem, sem perguntar:

- editar e criar os arquivos citados em cada passo;
- rodar `just`, `flutter`, `dart`, `python3`, os testes e a régua;
- fazer `git add` e `git commit` em `main`.

Não podem:

- fazer push;
- criar branch;
- publicar release;
- apagar dados em `dist/` ou em `~/dados`;
- instalar pacotes (o `url_launcher` já foi adicionado);
- acessar a rede;
- mexer em `../zywny-comum`;
- mexer na pasta `regua/`;
- criar sessões, agentes remotos ou tarefas agendadas (`create_session`, `send_message`, `create_trigger` e afins).

Commit por passo: sim, direto em `main`, sem branch.

- Mensagem: `Plano 20, passo NN: <o que o passo fez>`.
- A última linha da mensagem é sempre `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Não pode mudar

- `docs/plano/20-ux-ui/regua/`, que é protegida por `SHA256SUMS`.
- `docs/plano/20-ux-ui/codigo/`: é a fonte que os passos copiam e não se edita.
- O formato do catálogo (`index.sqlite`): mudam só os valores da coluna `composer`.
- O número de obras.
- Os testes que já existem em `app/test/` e em `tool/`: nenhum é apagado, pulado ou afrouxado.
- `applicationId`, assinatura, `manifest.json` e `DATASET_VERSION`.

## Passos

| # | Arquivo | O que faz | Depende de |
|---|---|---|---|
| 01 | [01-nomes-catalogo.md](01-nomes-catalogo.md) | módulo que limpa os nomes de compositor, com testes | nenhum |
| 02 | [02-build-index.md](02-build-index.md) | o `build_index.py` passa a usar o módulo | 01 |
| 03 | [03-contratos.md](03-contratos.md) | textos novos (pt e en), `tema_app.dart` e `telas_pastas.dart`; a régua compila | nenhum |
| 04 | [04-casca.md](04-casca.md) | barra lateral deitado, chips do filtro, menu ⋮ (R02, R11, R17) | 03 |
| 05 | [05-lista-obras.md](05-lista-obras.md) | a lista não fica carregando (R09) | 03 |
| 06 | [06-linha-obra.md](06-linha-obra.md) | selo do nível com cor e linha sem nome de arquivo (R08) | 03 |
| 07 | [07-ficha.md](07-ficha.md) | ficha com ações no topo e sem campos vazios (R03, R05, R12) | 06 |
| 08 | [08-tela-inicial.md](08-tela-inicial.md) | erro de rede em linguagem simples (R06) | 03 |
| 09 | [09-filtros.md](09-filtros.md) | filtros em duas colunas deitado (R10) | 03 |
| 10 | [10-buscar.md](10-buscar.md) | busca vazia com sugestões (R13) | 03 |
| 11 | [11-niveis.md](11-niveis.md) | explicação recolhida e fases em grade (R14) | 06 |
| 12 | [12-ajustes.md](12-ajustes.md) | tema claro/escuro e pasta "Partituras Livres" (R15) | 03 |
| 13 | [13-sobre.md](13-sobre.md) | nome em destaque e link do código (R16) | 03 |
| 14 | [14-baixados.md](14-baixados.md) | baixados por obra, em seções (R07) | 03 |
| 15 | [15-partitura.md](15-partitura.md) | partitura no estilo do zywny (R01) | 03 |
| 16 | [16-gerador-telas.md](16-gerador-telas.md) | gerador com temas claro e escuro (R18), `just telas` e documentação | 03, 15 |

## Depois dos passos

Isto fica com o arquiteto, não com os agentes. O usuário já autorizou a publicação.

1. Rodar a régua e `just tudo`, e ler o diff.
2. Rodar `just telas` e olhar as capturas.
3. Publicar o catálogo novo:
   - mudar `DATASET_VERSION` para `pdmx-v9-piano-3` e o endereço padrão para `dados-v3`;
   - regerar `dist/index.sqlite`;
   - conferir com o `sample_fetch`;
   - criar a release `dados-v3`, com o índice novo e as mesmas fatias;
   - escrever `docs/dados-v3.md`;
   - mudar o `manifest.json`.
4. Push.

## Resultado (2026-12-21)

- Passos 01 a 16 feitos pelos agentes Haiku, todos aprovados na primeira tentativa.
  - O coordenador parou uma vez depois do passo 01: o executor tentou criar uma sessão remota, e a
    permissão foi negada. A tentativa está registrada em `estado.md`.
- Régua no fim:
  - obras=6249, comp_total=2411;
  - comp_sem_letra, comp_quebrados, obras_quebradas, comp_com_ano, comp_arranjo e comp_variantes: 0;
  - compila=1, itens_ok=17.
- `just tudo` passou:
  - 141 testes do app;
  - 180 de `tool/`;
  - análise sem avisos.
- `just telas` gerou 15 telas em pé e 16 deitado para cada idioma (pt e en) e tema (claro e
  escuro).
- Release `dados-v3` publicada:
  - só o índice é novo; as fatias são as da v2;
  - texto em `docs/dados-v3.md`;
  - `sample_fetch` pela URL pública: 200 de 200.
- O `manifest.json` aponta para `pdmx-v9-piano-3`.
