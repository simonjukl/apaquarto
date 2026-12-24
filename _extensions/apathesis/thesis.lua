-- Everything that comes from the `thesis:` block in _quarto.yml, except the
-- layout of the pdf's front pages, which is in before-body.tex:
--   1. default labels, each replaceable under `language:`
--   2. the list of abbreviations, read from a csv file and sorted
--   3. the front pages of the html version

local labels = {
  ["figure-table-note"] = "Poznámka",
  ["thesis-statement-title"] = "Prohlášení",
  ["thesis-ai-declaration-title"] = "Deklarace použití AI",
  ["thesis-acknowledgment-title"] = "Poděkování",
  ["thesis-abstract-cs-title"] = "Abstrakt",
  ["thesis-abstract-en-title"] = "Abstract",
  ["thesis-keywords-cs-label"] = "Klíčová slova",
  ["thesis-keywords-en-label"] = "Keywords",
  ["thesis-abbreviations-title"] = "Seznam zkratek",
  ["thesis-advisor-label"] = "Vedoucí práce",
  ["thesis-consultant-label"] = "Konzultant",
  ["thesis-program-label"] = "Studijní program",
}

local str = pandoc.utils.stringify

-- What a document writes under `language:` reaches filters by way of Quarto's
-- parameters rather than its metadata
local params = quarto.json.decode(quarto.base64.decode(os.getenv("QUARTO_FILTER_PARAMS")))
local changed = params.language or {}

local function trim(s) return s:match("^%s*(.-)%s*$") end

-- Reads "abbreviation;meaning" lines; the first line is a header
local function read_abbreviations(path)
  local file = io.open(path, "r")
  if not file then
    quarto.log.warning("Abbreviations file not found: " .. path)
    return nil
  end
  local items = {}
  local header = true
  for line in file:lines() do
    local abbr, meaning = line:match("^([^;]+);(.+)$")
    if abbr and not header then
      table.insert(items, { abbr = trim(abbr), meaning = trim(meaning) })
    end
    header = false
  end
  file:close()
  table.sort(items, function(a, b) return a.abbr:lower() < b.abbr:lower() end)
  return items
end

-- A metadata value as blocks, whether it was written as a line or as paragraphs
local function blocks(value)
  if pandoc.utils.type(value) == "Blocks" then return value end
  if pandoc.utils.type(value) == "Inlines" then
    return pandoc.Blocks({ pandoc.Para(value) })
  end
  return pandoc.Blocks({ pandoc.Para(str(value)) })
end

local function html_front_pages(thesis, language)
  local out = pandoc.Blocks({})
  local function heading(label, id)
    out:insert(pandoc.Header(2, str(language[label]), pandoc.Attr(id, { "unnumbered" })))
  end
  local function labelled(label, value)
    local line = pandoc.Inlines({ pandoc.Strong(str(language[label]) .. ":"), pandoc.Space() })
    line:extend(pandoc.utils.blocks_to_inlines(blocks(value)))
    return line
  end

  local about = pandoc.List({})
  for _, key in ipairs({ "university", "faculty", "department", "type" }) do
    if thesis[key] then about:insert(pandoc.Inlines(str(thesis[key]))) end
  end
  for _, key in ipairs({ "advisor", "consultant", "program" }) do
    if thesis[key] then about:insert(labelled("thesis-" .. key .. "-label", thesis[key])) end
  end
  if #about > 0 then
    out:insert(pandoc.Div({ pandoc.LineBlock(about) }, pandoc.Attr("", { "thesis-about" })))
  end

  local statement = thesis.statement
  if statement and statement.text then
    heading("thesis-statement-title", "prohlaseni")
    out:extend(blocks(statement.text))
    if statement.location and statement.date then
      out:insert(pandoc.Para("V " .. str(statement.location) .. " dne " .. str(statement.date)))
    end
  end
  if thesis["ai-declaration"] and thesis["ai-declaration"].text then
    heading("thesis-ai-declaration-title", "deklarace-ai")
    out:extend(blocks(thesis["ai-declaration"].text))
  end
  if thesis.acknowledgment and thesis.acknowledgment.text then
    heading("thesis-acknowledgment-title", "podekovani")
    out:extend(blocks(thesis.acknowledgment.text))
  end
  for _, lang in ipairs({ "cs", "en" }) do
    local abstract = thesis.abstract and thesis.abstract[lang]
    if abstract and abstract.text then
      heading("thesis-abstract-" .. lang .. "-title", "abstract-" .. lang)
      out:extend(blocks(abstract.text))
      if abstract.keywords then
        out:insert(pandoc.Para(labelled("thesis-keywords-" .. lang .. "-label", abstract.keywords)))
      end
    end
  end
  local items = thesis.abbreviations and thesis.abbreviations.items
  if items then
    heading("thesis-abbreviations-title", "seznam-zkratek")
    local rows = {}
    for _, item in ipairs(items) do
      table.insert(rows, { pandoc.Inlines(str(item.abbr)), { pandoc.Plain(str(item.meaning)) } })
    end
    out:insert(pandoc.Div({ pandoc.DefinitionList(rows) }, pandoc.Attr("", { "thesis-abbreviations" })))
  end
  return out
end

-- Whether this is the first page of the book
local function is_index()
  local input = quarto.doc.input_file:gsub("\\", "/")
  local root = (quarto.project.directory or ""):gsub("\\", "/")
  return input == root .. "/index.qmd" or input == "index.qmd"
end

-- Quarto needs an index.qmd and makes the first chapter of it. If that has no
-- text, its heading is left out: it would take a page of its own in the pdf.
-- The html menu still shows it.
local function without_empty_index(body)
  local first
  for i, block in ipairs(body) do
    if block.t == "Header" and block.level == 1 then
      if first then break end
      first = i
    elseif first and block.t ~= "RawBlock" and str(block) ~= ""
      -- Quarto's own hidden menu texts
      and not (block.t == "Div" and block.classes:includes("hidden")) then
      return body
    end
  end
  if first then body:remove(first) end
  return body
end

function Pandoc(doc)
  local meta = doc.meta
  meta.language = meta.language or {}
  for key, default in pairs(labels) do
    meta.language[key] = pandoc.MetaInlines(pandoc.Inlines(changed[key] or default))
  end

  if FORMAT == "latex" or is_index() then
    doc.blocks = without_empty_index(doc.blocks)
  end

  local thesis = meta.thesis
  if not thesis then return doc end

  if thesis.abbreviations and thesis.abbreviations.file then
    local items = read_abbreviations(str(thesis.abbreviations.file))
    if items then
      local list = pandoc.List({})
      for _, item in ipairs(items) do
        list:insert(pandoc.MetaMap({
          abbr = pandoc.MetaInlines(pandoc.Inlines(item.abbr)),
          meaning = pandoc.MetaInlines(pandoc.Inlines(item.meaning)),
        }))
      end
      thesis.abbreviations.items = pandoc.MetaList(list)
      meta.thesis = thesis
    end
  end

  if quarto.doc.is_format("html") and is_index() then
    local front = html_front_pages(thesis, meta.language)
    front:extend(doc.blocks)
    doc.blocks = front
  end
  return doc
end
