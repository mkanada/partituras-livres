# 07 - Ficha com as ações no topo e sem campos vazios

## Objetivo

Na ficha da obra: o card do nível e, logo abaixo, Ver partitura, Tocar, Baixar MXL e Baixar MIDI, visíveis sem rolar, em pé e deitado (R03).

- A explicação longa do nível vira um ⓘ que abre um diálogo.
- Campos vazios somem.
- A avaliação só aparece quando há avaliações (R05).
- O endereço da peça vira o botão "Abrir a página da peça" (R12).

## Antes de começar

- O passo 03 está feito: o arquivo `app/lib/ajustes/tema_app.dart` existe.
- `just testes` termina com `All tests passed!`.
- O passo 06 está feito: o arquivo `app/lib/ui/cores_nivel.dart` existe. R05 depende da linha nova.

## Arquivos

- `app/lib/ui/tela_detalhe.dart` (alterar): cópia de `docs/plano/20-ux-ui/codigo/tela_detalhe.dart`

## O que fazer

1. Copie, sem mudar nada:

   ```bash
   cp docs/plano/20-ux-ui/codigo/tela_detalhe.dart app/lib/ui/tela_detalhe.dart
   ```

2. Rode os critérios.
3. Faça o commit com a mensagem `Plano 20, passo 07: ficha com ações no topo` e, na última linha,
   `Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>`.

## Armadilhas

- Não edite os arquivos copiados nem os testes. Se um critério falhar, pare e relate o que saiu: o
  código já foi provado nesta ordem.
- O botão do link usa `url_launcher`, que já está no `pubspec.yaml`. A consulta `https` também já está no `AndroidManifest.xml`. Não rode `flutter pub add`.
- Deitado, a ficha vira duas colunas: são dois `ListView` lado a lado. Testes antigos que rolam a ficha continuam passando com o arquivo copiado.

## Critérios

| # | Comando (na raiz do projeto) | Resultado esperado | Hoje |
|---|---|---|---|
| 1 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R03"` | status 0, `All tests passed!` | falha |
| 2 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R05"` | status 0, `All tests passed!` | falha |
| 3 | `bash docs/plano/20-ux-ui/regua/aceitar.sh "R12"` | status 0, `All tests passed!` | falha |
| 4 | `just testes` | `All tests passed!` | passa |
| 5 | `just analisar` | `No issues found!` | passa |
| 6 | `just formatar --set-exit-if-changed -o none` | status 0 | passa |

## Efeito na régua

- Muda: `itens_ok`, mais 3 (R03, R05 e R12).
- Não pode piorar: `compila` (1), os campos de catálogo e os itens que já passavam.
