# apathesis: a Czech APA 7 thesis format for Quarto

A [Quarto](https://quarto.org) format for theses written in Czech in APA 7 style, following the guidelines of the Department of Psychology, Faculty of Arts, Charles University. It renders a Quarto book to PDF and HTML. It is not an official template of the university.

This repository is a fork of [**apaquarto**](https://github.com/wjschne/apaquarto) by W. Joel Schneider, which does much of the work: APA citations, and the notes and captions of figures and tables in HTML. The thesis format is a separate extension in [`_extensions/apathesis`](../_extensions/apathesis), and apaquarto itself is unchanged. For apaquarto's own documentation, see [its website](https://wjschne.github.io/apaquarto/).

## Start a thesis

You need Quarto 1.9 or newer, a LaTeX installation for the PDF, and the Liberation fonts.

1. Copy the folder [`example-thesis`](../example-thesis).
2. In that folder, install the extension:

   ```bash
   quarto add simonjukl/apaquarto
   ```

3. Fill in `_quarto.yml` and render:

   ```bash
   quarto render
   ```

The example also needs R with `knitr`, `rmarkdown`, `flextable`, `kableExtra` and `tinytable`, because it shows tables made in different ways.

## What it does

- Front pages from the `thesis:` settings in `_quarto.yml`: title page, declaration, declaration of AI use, acknowledgment, Czech and English abstract, contents, lists of figures and tables, abbreviations. A page without its setting is left out.
- APA captions, numbers and notes for figures and tables, whether they come from Markdown or R. Write the note as `apa-note`.
- The same font in the text, tables and R plots.
- Non-breaking spaces by Czech typographic rules.
- PDF/A-2u, the archival format universities ask for. After `quarto install verapdf` (needs Java), every render also checks it
- A two-sided version for printing: `quarto render --profile print --to apathesis-pdf`

The comments in [`example-thesis/_quarto.yml`](../example-thesis/_quarto.yml) explain the options. Word output is not supported.

## License

CC0, like apaquarto.
