# Partituras Livres

App Android para baixar, no celular, partituras de piano do acervo
[PDMX](https://doi.org/10.5281/zenodo.15571083): partituras de domínio público
em MusicXML.

> **Em desenvolvimento.** Este repositório começou como um navegador desktop
> (Flutter) e está virando o app Android. Ainda não há versão utilizável.

## Documentação

- Decisões do projeto: [`docs/DECISOES.md`](docs/DECISOES.md)
- Plano passo a passo: [`docs/plano/`](docs/plano/00-visao-geral.md)

## O que o app vai fazer

- Só partituras de piano, cada uma com um nível de dificuldade de 1 a 100
  (D11 e D12).
- Oferece só as obras com licença compatível (`no_license_conflict`, D1).
- Entrega MusicXML comprimido (`.mxl`) e MIDI (`.mid`). Sem PDF (D2).
- Baixa só os bytes de cada partitura, de arquivos hospedados no GitHub
  Releases (D3 e D4).
- Interface em português e inglês (D8). Só Android (D10).

## Licença

- Código: MIT, ver [`LICENSE`](LICENSE).
- Dados: o acervo PDMX é CC-BY 4.0. Crédito: Long et al., *PDMX: A
  Large-Scale Public Domain MusicXML Dataset for Symbolic Music Processing*,
  arXiv:2409.10831; Zenodo, [DOI 10.5281/zenodo.15571083](https://doi.org/10.5281/zenodo.15571083).
