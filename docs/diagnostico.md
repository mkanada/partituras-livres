# Diagnóstico no app (registro e relatório)

O app grava um registro de diagnóstico sempre ligado, sem Firebase e sem
envio automático. Quem quiser mandar o relatório escolhe o destino na folha
de compartilhar do Android.

Como no zywny-aprendizado (`DiagLog`, `zywny_diag`), mas só local:

- **Onde fica:** `Android/data/io.github.mkanada.partituraslivres/files/diag/`
  (pasta externa do app, sem permissão extra).
  - `app.log`: histórico das aberturas, rotacionado a 2 MB (`app.1.log`).
  - `sAAAAMMDD-HHMMSSmmm.log`: uma sessão por abertura do app. Ficam as duas
    últimas encerradas e a atual.
  - `relatorios/`: os zips enviados (os 5 mais recentes).
- **Formato da linha:** `AAAA-MM-DDTHH:MM:SS.mmm +Nms [tag] mensagem`. O `+Nms`
  conta desde o início do registro (perto do começo do app).
- **Tags:**
  - `tempo`: medições da abertura e das consultas (`abrir catálogo (até a tela
    ficar pronta): 115 ms`). Se a etapa falhar, a linha diz `FALHOU` com o tempo
    até a falha.
  - `erro`: erros do Flutter, da plataforma e os tratados (com a pilha).
  - `download`, `atualizacao`: download do índice (HTTP, retomada) e checagem de
    versão nova em segundo plano.
  - `quadro`: frames com mais de 100 ms (construção e desenho).
  - `ciclo`: pausa e volta do app; `memoria`: pressão de memória do sistema.
  - `vivo`: batimento a cada 10 s, com a memória em uso (um buraco grande
    entre dois batimentos indica travamento).
  - `app`, `tela`, `relatorio`, `debug` (debugPrint).
- **Privacidade:** a busca global registra só o número de termos, não o texto
  digitado. O relatório não inclui nada do aparelho além do sistema, do idioma e
  da tela.

## Enviar um relatório

1. Toque no ícone de inseto na barra superior (também funciona durante o
   carregamento do catálogo).
2. Escreva, se quiser, o que estava fazendo.
3. Toque em **Enviar** e escolha o destino na folha de compartilhar.

O zip tem:

- `relatorio.txt`: o que a pessoa escreveu e as medições e erros mais recentes
  (até 300 linhas, de `app.log`), para ler sem ferramenta.
- `estado.json`: aparelho, versão do app, versão dos dados e o estado da tela
  (compositor selecionado, contagens, busca).
- `logs/`: `app.log` e as sessões guardadas, por completo.

Para investigar, comece por `relatorio.txt`; os `logs/` dão a sequência
completa.

## Onde está no código

- `app/lib/diag/`: `diag_log.dart` (registro, `medir`, retratos, captura de
  erros), `diag_storage.dart` (memória e arquivos), `diag_relatorio.dart` (zip),
  `diag_entrega.dart` (pasta e folha de compartilhar).
- As medições ficam onde a operação acontece: `catalog/abrir_catalogo.dart`,
  `catalog/index_store.dart`, `catalog/catalog.dart`, e `main.dart`.
- Testes: `app/test/diag_test.dart`.
