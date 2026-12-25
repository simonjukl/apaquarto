# About this repository

This is a fork of [wjschne/apaquarto](https://github.com/wjschne/apaquarto) (W. Joel Schneider, CC0). It adds one extension, `_extensions/apathesis/`: a Czech APA 7 thesis format following the guidelines of the Department of Psychology, Faculty of Arts, Charles University. It is used with Quarto Book projects and renders to PDF and HTML.

It replaces an older standalone repository, `simonjukl/quarto_apathesis`, which was a modified copy of apaquarto 5.0.16 and could not be kept up to date.

## Goals

1. Keep the custom code as small as possible: reuse upstream's filters and only add what the Czech format needs.
2. Make upstream updates easy to merge.
3. Credit the original author, through the fork and in the README.
4. Install with one command: `quarto add simonjukl/apaquarto`, then use the formats `apathesis-pdf` and `apathesis-html`.

## Rules

- **Do not edit upstream's files**, including `_extensions/apaquarto/`, `_extensions/apanote/`, the root `README.md` and `.gitignore`. All changes go in `_extensions/apathesis/`, `example-thesis/`, `.github/README.md` or this file. In trial merges, editing apaquarto in place gave 7 conflicting files and renaming its folder gave 66 conflicts; a separate folder gave none.
- Reuse upstream's filters by relative path (`../apaquarto/apanote.lua`). Upstream's own `_extensions/apanote/_extension.yml` works the same way.
- Keep the repository name and folder names. The repository name sets the install command, and the folder name `apathesis` sets the format names.

## Status

As of 2026-12-25, version 2.3.0 of `_extensions/apathesis/` is written and tested with upstream at commit `8df5d14` (just after 7.3.2) and Quarto 1.12.3.

- [x] Create `_extensions/apathesis/`
- [x] Add an example thesis (`example-thesis/`), which is also the test book and a starting point for a new thesis
- [x] Test installing from a local copy with `quarto add`
- [ ] Test on a real thesis
- [x] Write `.github/README.md`, which GitHub shows instead of the root README
- [x] Test installing from GitHub with `quarto add simonjukl/apaquarto`

## What is in `_extensions/apathesis/`

Prefer a Quarto setting over Lua, and Lua over LaTeX.

| File | Purpose |
|---|---|
| `_extension.yml` | The format: page size, margins, fonts, which filters run |
| `thesis.lua` | Czech labels (changeable under `language:`), abbreviations from a CSV file, front pages in HTML |
| `floats.lua` | Notes under figures and tables in the PDF; one look for tables from different R packages |
| `plot-fonts.lua` | Adds an entry PDF/A requires to the fonts in R plots |
| `nbsp.lua` | Non-breaking spaces after one-letter Czech words, around `=`, before `%` |
| `before-body.tex` | Front pages of the PDF, and where page numbers start |
| `preamble.tex` | What Quarto has no setting for: heading sizes, APA captions, spacing |
| `apa.css` | HTML styles |
| `references-order.html` | Czech order of the reference list in HTML |

How it works, and what to keep in mind when changing it:

- **PDF figures and tables are built by Quarto itself.** `floats.lua` only adds the note. Do not go back to writing whole LaTeX figures in Lua, as version 1 did: that crashed on `fig-subcap`.
- **HTML captions and notes use upstream's filters**, listed under `html:` only. Upstream's `apanote.lua` also writes notes in LaTeX, so in the shared list it prints them twice in the PDF. Upstream's `apalanguage.lua` must run first, or captions stay on one line.
- **Everything stays where it is written** (`H`). Markdown and `knitr::kable()` tables cannot float in LaTeX, so letting others float puts them out of order.
- **Long tables:** the note is not part of the Quarto float, otherwise the title repeats on every page and in the list of tables. `floats.lua` stores it in a box before the table, and `preamble.tex` patches longtable's output routine (`\LT@output`) to print it with the last foot. If the note does not fit under the last row, the last two rows move with it to the next page. Tested with 150 tables of 26 to 75 rows (kable, kableExtra, flextable). If longtable changes and the patch no longer applies, the log warns "longtable has changed". Tables of up to 25 rows are kept on one page.
- **Panel labels** come from `thesis: panel-label`, whose value is the first label written out ("Panel A.", "A", "(a)"). In HTML, `floats.lua` rewrites the label that upstream's `floatwithsubfigure.lua` makes.
- **PDF/A-2u** is the default (`pdf-standard: a-2u`), because Charles University only accepts PDF/A (Opatření rektora č. 43/2026, čl. 5, recommends 2u among others). Three things depend on it:
  - The engine must be LuaLaTeX. XeLaTeX stops at the first equation.
  - LaTeX then replaces `\@makecaption` at the start of the document, which loses the APA captions. `preamble.tex` puts the `caption` package's version back.
  - `cairo_pdf()` leaves `CIDToGIDMap` out of fonts with letters such as ě, ř or β. `plot-fonts.lua` adds it to the plots in `*_files/figure-*/`. Pictures made elsewhere with `cairo_pdf()` are left alone and may fail the check.
- **Two-sided printing** is a Quarto profile, `example-thesis/_quarto-print.yml`, so the online version cannot be affected.
- **Citations** use upstream's `apa.csl`, which sorts by author, then date. Quarto makes the HTML book's reference list in a separate step that ignores the language and sorts it by English rules, so `references-order.html` sorts it again in the browser by the first author's surname (Č after C, Ch after H).
- **Fonts:** Liberation Serif everywhere. R plots get it from the default font of their graphics device (`knitr: opts_chunk: dev.args` in `_extension.yml`), so no R code is needed. A plot that sets its own `family`, or a chunk with another `dev`, is not covered. The font must be installed on the computer. Whoever changes `mainfont` must change it there too.
- **`index.qmd`** must exist in a Quarto book. `thesis.lua` leaves out its heading if it has no text, so it takes no page in the PDF, and in HTML it is the front page. The introduction is a normal chapter.
- **Word** is not supported: `kableExtra` tables stop the render, and the rest is untested.
- **Labels** changed under `language:` reach filters through `QUARTO_FILTER_PARAMS`, not through the metadata.

## Testing

Copy `example-thesis/` to a temporary folder, copy `_extensions/apaquarto` and `_extensions/apathesis` into its `_extensions/`, and run `quarto render`. Then check:

- every `NOTE-…` text appears exactly once in the PDF and once in the HTML
- figures and tables are numbered in order, and "Seznam tabulek" lists each table once
- the log says `[verapdf]: ... PASSED` (needs `quarto install verapdf`), also with an equation and a plot with Czech letters
- page numbers start at Úvod, with no blank page before it
- `pdffonts` on the PDF shows only Liberation fonts (and Latin Modern Math for equations)
- `quarto render --profile print --to apathesis-pdf` still alternates the margins
- how the pages look: a render without errors has hidden real problems before

## Why not upstream's thesis mode or its PDF filters

- **`documentmode: thesis`** follows Temple University's layout (copyright page, "CHAPTER 1", headings in capitals). It has no pages for Prohlášení, Deklarace použití AI, separate Czech and English abstracts or Seznam zkratek, and it does not support PDF books: upstream uses the `article` class, which has no `\chapter`.
- **`floatnote.lua` and `floatlatex.lua`** need `apalatex.tex`, which changes the look (indented paragraphs, unnumbered chapters), and they number figures without the chapter ("Obrázek 1" instead of "Obrázek 1.1").

## Updating from upstream

Merge releases rather than upstream's daily commits:

```bash
git fetch upstream --tags
git merge v7.4.0   # whichever release is newest
```

A merge without conflicts does not prove that the format still works, because upstream may rename or remove a filter that `apathesis` points to. After each merge, check that every `../apaquarto/` path still exists, and test as described above.

On GitHub, never choose "Discard commits" under "Sync fork": it deletes this fork's own commits.

## Practical notes

- Upstream documents its internals in `ARCHITECTURE.md`. Read it before relying on another of its filters.
- `apathesis` and upstream's thesis mode both use a `thesis:` settings block. They didn't clash in testing, but check this after updates.
- Upstream's `.gitignore` ignores `apa.csl` and `.claude`, so new files with those names are skipped by `git add`.
- Render PDFs one at a time if LuaLaTeX reports "no writeable cache path". It appeared once when two renders ran in parallel.
