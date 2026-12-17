# Passo 18 — Publicação na Google Play

**Objetivo:** "Partituras Livres" disponível para qualquer pessoa na Play (D7).

**Pré-requisitos:** passo 17. Conta pessoal da Play (já existe).

> **Comece já, em paralelo com os outros passos:** a conta pessoal foi
> criada depois de 13/11/2023, então a Google exige um **teste fechado com
> pelo menos 12 testadores inscritos por 14 dias seguidos** antes de
> liberar a produção. Junte uma lista de 15–20 pessoas (folga para
> desistências): amigos, família, grupos de coral, igreja, escola de música.
> Cada uma precisa de uma conta Google e de um celular Android.

## Tarefas

### Preparação (pode ser feita antes do app ficar pronto)
- [ ] Lista de testadores com os e-mails das contas Google (num Grupo do
  Google facilita adicionar todos de uma vez).
- [ ] Política de privacidade, em pt e en: o app não coleta dados pessoais;
  só baixa arquivos do GitHub. Publicar no GitHub Pages do repositório ou
  como página do repositório.
- [ ] Ficha da loja em pt-BR e en-US: descrição curta e longa, ícone
  512×512, imagem de destaque 1024×500, pelo menos 2 capturas de tela,
  créditos do PDMX (CC-BY 4.0).
- [ ] Questionários do Play Console: classificação de conteúdo, público-alvo,
  segurança dos dados (nenhum dado coletado), app sem anúncios.

### Teste fechado
- [ ] Criar o app no Play Console com o pacote
  `io.github.mkanada.partituraslivres` (D6) e ativar a assinatura de apps
  da Play (a chave do passo 12 vira a chave de upload).
- [ ] `flutter build appbundle --release`; subir o `.aab` na faixa de
  teste fechado e adicionar os testadores.
- [ ] Mandar aos testadores o link de inscrição e pedir que **não saiam do
  teste** e usem o app algumas vezes. A contagem de 14 dias só vale com
  12+ inscritos o tempo todo.
- [ ] Corrigir o que aparecer e subir novas versões no próprio teste
  (incrementar o número de build no `pubspec.yaml`).

### Produção
- [ ] Depois de 14 dias seguidos com 12+ testadores, pedir acesso à
  produção no Play Console (responder às perguntas sobre o teste).
- [ ] Após a aprovação, promover a versão para produção.

## Depois de publicado

- Atualizar os dados: nova release `dados-vN` + novo `manifest.json`; o app
  baixa o índice novo sem precisar de versão nova na loja.
- Cada versão nova do app: incrementar `version` no `pubspec.yaml`.

## Pronto quando

- O app aparece na busca da Play Store e instala num celular que não
  participou do teste.
