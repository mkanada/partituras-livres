# Passo 21 — Piloto: de MIDI de execução para partitura

**Estado: proposto (nada feito).** Depende da D18 (fontes CC BY-NC-SA aceitas
enquanto o app for gratuito e sem anúncios).

**Objetivo:** descobrir, com uma amostra pequena e com gabarito, se dá para
gerar de um MIDI de execução humana uma partitura boa o bastante para o app
(ver e ouvir no visualizador, nível de 1 a 100). O piloto **não publica nada**:
termina numa decisão de seguir ou descartar.

**Pré-requisitos:** D18; passos 07 e 08 (medir e nivelar) para o nível. Roda só
no PC, como os passos 06 a 10, e não atrasa o 18.

## Por que um piloto

O MIDI de execução não traz ritmo escrito, grafia das notas, vozes nem
compassos; converter é estimar. O MIDI gerado de partitura (Mutopia) já está na
grade e não precisa disso. Os acervos grandes de execução (MAESTRO, PianoCoRe)
têm o gabarito: **a partitura alinhada à execução**. Dá para converter a
execução e comparar com a partitura certa, nota por nota.

## Fontes do piloto

| Fonte | Papel | A conferir antes |
|---|---|---|
| **PianoCoRe-A** (Zenodo 19186016) | execução + partitura MXL alinhadas (1.591 partituras); serve de gabarito | licença exata (NC-SA ou BY, as fontes divergem) e obras em domínio público |
| **piano-midi.de** | MIDI sequenciado com cuidado, **sem partitura**; testa o caso real de uso | ler `piano-midi.de/copy.htm` (CC BY-SA?) |
| **ASAP** | gabarito extra, 222 partituras e 1.068 execuções | licença |

## Métodos comparados

| Método | Papel |
|---|---|
| `partitura` (grafia, tonalidade, vozes) + quantização simples por grade | linha de base |
| **PM2S** (rastreio de batidas, ISMIR 2022) | método acadêmico, com quantização e compasso |
| Transformer de quantização com batidas (2025) | só se houver código e pesos abertos |
| MuseScore na linha de comando | só como referência se estiver instalado; não faz parte da validação (o Maurício não abre no MuseScore) |

Saída de cada método: MusicXML, depois o mesmo caminho do app (Verovio, `medir`,
`nivelar`).

## Medidas (todas automáticas)

Por peça, contra a partitura de gabarito:

1. **Altura:** notas com a mesma altura e o mesmo início, em F1.
2. **Valor da nota:** acerto da duração escrita entre as notas já casadas.
3. **Compasso e fôrma:** fração de compassos com o mesmo número de tempos.
4. **Grafia:** Dó# contra Réb, na altura certa.
5. **Nível:** diferença entre o nível da partitura gerada e o da de gabarito
   (D16: só precisa estar perto).
6. **Renderiza:** o Verovio abre e desenha sem erro.

**Peça "boa" (a definir na tarefa 1, proposta):** altura F1 ≥ 0,98, valor da
nota ≥ 0,85, compassos ≥ 0,9, diferença de nível ≤ 5 e renderiza.

## Tarefas

- [ ] 1. Ler as licenças de PianoCoRe, ASAP e piano-midi.de nas páginas
  originais; fixar o critério de "boa" acima; anotar tudo neste arquivo.
- [ ] 2. Ambiente isolado (`venv`) com `partitura` e PM2S; nada instalado no
  sistema. Anotar versões.
- [ ] 3. Amostra de **60 peças de piano** do PianoCoRe-A (variando compositor,
  época e dificuldade), baixadas em pasta nova e vazia, lidas só como dados.
- [ ] 4. Escrever o conversor de cada método (MIDI → MXL) e rodar nas 60.
- [ ] 5. Escrever o comparador com as seis medidas e rodar nos dois métodos.
  Testar o comparador antes com a própria partitura contra ela mesma (tem de
  dar 1,0).
- [ ] 6. Rodar 20 peças do piano-midi.de (sem gabarito): só as medidas 3, 4 e 6
  e o nível; ver 5 delas no app e anotar o que está errado.
- [ ] 7. Tabela de resultados neste arquivo: fração de peças boas por método e
  por compositor; piores casos e causa provável (voz, tuplas, rubato).

## Critério de decisão

| Resultado | Decisão |
|---|---|
| ≥ 80% das 60 peças boas (o mesmo limite do passo 19) | seguir: novo passo para o acervo e o campo de licença no índice (D18) |
| 50 a 80% | seguir só com as peças boas, escolhidas por uma pontuação automática de confiança, e dizer isso na tela Sobre |
| < 50% | descartar a ideia; registrar na `DECISOES.md` |

## Riscos

- **Licença:** o PianoCoRe aparece como NC-SA e como BY em lugares diferentes;
  sem a tarefa 1 não se segue.
- **Gabarito não é a única partitura certa:** a mesma música tem várias grafias
  boas. As medidas 2 e 3 podem punir escolhas válidas; por isso o limite é 0,85.
- **Domínio público:** a licença do conjunto não vale para a obra. Só entram
  compositores mortos há mais de 70 anos (D14).
- **Peso:** modelos e dados ocupam GB; ficam fora do git (`dist/`).
