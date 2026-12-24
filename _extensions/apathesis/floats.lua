-- Notes under figures and tables in the pdf (apa-note), and one look for
-- tables made by different R packages.
--
-- Quarto builds the figure or table itself, with its caption, position and
-- panels; preamble.tex gives the caption its APA look. This only adds the note
-- under it. In html the notes are written by apaquarto's filters.

local str = pandoc.utils.stringify

-- thesis: panel-label says how the panels of a figure are labelled, by
-- writing the first label: "Panel A.", "A", "(a)"
local before, letter, after = "Panel ", "A", "."

local function read_panel_label(meta)
  local setting = meta.thesis and meta.thesis["panel-label"]
  if not setting then return end
  local b, l, a = str(setting):match("^(.-)([Aa])([^%a]*)$")
  if l then
    before, letter, after = b, l, a
  else
    quarto.log.warning('panel-label should end with the letter A or a, for example "(a)"')
  end
end

-- flextable sets its default font, Arial, in every cell, out of reach of
-- apa.css. The text's own font is used instead; one chosen in R is kept.
if quarto.doc.is_format("html") then
  return {
    { Meta = read_panel_label },
    -- apaquarto writes the label as "Panel A" in bold, then a full stop
    { Inlines = function(inlines)
        local first, second = inlines[1], inlines[2]
        if not (first and first.t == "Strong") then return nil end
        local found = str(first):match("^Panel ([A-Z])$")
        if not found then return nil end
        if letter == "a" then found = found:lower() end
        inlines[1] = pandoc.Strong({ pandoc.Str(before .. found .. after) })
        if second and second.t == "Str" and second.text:sub(1, 1) == "." then
          second.text = second.text:sub(2)
          inlines[2] = second
        end
        return inlines
      end },
    { RawBlock = function(raw)
        if raw.format ~= "html" or not raw.text:find('class="tabwid', 1, true) then return nil end
        raw.text = raw.text:gsub("font%-family:'Arial'", "font-family:inherit")
        return raw
      end },
  }
end
if FORMAT ~= "latex" then return {} end

local word = "Poznámka"

local function read_label(meta)
  local label = meta.language and meta.language["figure-table-note"]
  if label then word = str(label) end
  read_panel_label(meta)
  if PANELS_SET then return end
  PANELS_SET = true
  -- Set late, as Quarto loads the subcaption package after preamble.tex
  quarto.doc.include_text("in-header", table.concat({
    "\\DeclareCaptionLabelFormat{panel}{" .. before .. "#2" .. after .. "}",
    "\\AtBeginDocument{\\captionsetup[sub]{labelformat=panel, labelsep=space, skip=6pt}%",
    "  \\renewcommand{\\thesubfigure}{\\" .. (letter == "a" and "alph" or "Alph") .. "{subfigure}}}",
  }, "\n"))
end

-- An R chunk's note is on the chunk, not on the figure in it. Before Quarto
-- builds its figures, it is copied to the image, where it can be found later.
local function note_to_image(div)
  local note = div.attributes["apa-note"]
  if not note then return nil end
  return div:walk({
    Image = function(img)
      img.attributes["apa-note"] = note
      return img
    end,
  })
end

local function find_note(float, content)
  if float.attributes["apa-note"] then return float.attributes["apa-note"] end
  local note
  content:walk({
    Image = function(img) note = note or img.attributes["apa-note"] end,
  })
  return note
end

-- A figure with panels is a grid. The note gets a full-width row of its own.
local function add_note_row(float, panels)
  local attributes = float.attributes
  if attributes["layout"] then
    local ok, rows = pcall(quarto.json.decode, attributes["layout"])
    if not ok then return end
    if type(rows[1]) ~= "table" then rows = { rows } end
    table.insert(rows, { 1 })
    attributes["layout"] = quarto.json.encode(rows)
    return
  end
  local columns = tonumber(attributes["layout-ncol"])
  local nrow = tonumber(attributes["layout-nrow"])
  if not columns and nrow then columns = math.ceil(panels / nrow) end
  if not columns then return end
  local rows = {}
  for first = 1, panels, columns do
    local row = {}
    for i = first, first + columns - 1 do
      -- A negative width is an empty space
      table.insert(row, i <= panels and 1 or -1)
    end
    table.insert(rows, row)
  end
  table.insert(rows, { 1 })
  attributes["layout-ncol"] = nil
  attributes["layout-nrow"] = nil
  attributes["layout"] = quarto.json.encode(rows)
end

-- Whether a table is a longtable, which can run over several pages. Tables
-- written in Markdown or by knitr::kable() always are.
local function is_long(content)
  local long = false
  content:walk({
    Table = function() long = true end,
    RawBlock = function(raw)
      if raw.text:find("\\begin{longtable}", 1, true) then long = true end
    end,
  })
  return long
end

-- The only table in the content, when there is nothing else beside it
local function lone_table(content)
  local tables, others = pandoc.List({}), 0
  content:walk({
    Table = function(tbl) tables:insert(tbl) return tbl, false end,
    RawBlock = function() others = others + 1 end,
    Para = function() others = others + 1 end,
    traverse = "topdown",
  })
  if #tables == 1 and others == 0 then return tables[1] end
end

-- A longtable breaks wherever a page ends, even one of three rows. One that
-- fits on a page is kept whole, with its title and note, by asking for the
-- room its rows need.
local max_rows = 25
local around = 8 -- lines for the title, the header, the note and the spacing

local function keep_together(content)
  local rows = 0
  content:walk({
    Table = function(tbl)
      for _, body in ipairs(tbl.bodies) do rows = rows + #body.body end
    end,
    RawBlock = function(raw)
      local _, breaks = raw.text:gsub("\\\\%s", "")
      rows = rows + breaks
    end,
  })
  if rows > max_rows then return pandoc.Div({}) end
  return pandoc.RawBlock("latex", "\\Needspace*{" .. (rows + around) .. "\\baselineskip}")
end

local function write_note(float)
  -- A panel's note belongs to the whole figure
  if float.parent_id then return nil end
  -- A chunk with eval: false has a label but no output; Quarto warns about it
  if not float.content then return nil end
  local content = pandoc.Blocks({})
  if pandoc.utils.type(float.content) == "Block" then
    content:insert(float.content)
  else
    content:extend(float.content)
  end
  local note = find_note(float, content)
  local long = is_long(content)
  local panels = float.attributes["layout"] or float.attributes["layout-ncol"]
    or float.attributes["layout-nrow"]
  if not long and not panels then
    content:insert(1, pandoc.RawBlock("latex", "\\apathesisbody"))
  end
  -- Quarto prints the title of a table over several pages once, and lists it
  -- once, only when the table is not wrapped in an R chunk's output
  if long then
    local tbl = lone_table(content)
    if tbl then float.content = tbl end
  end
  if not note then
    if long then
      return pandoc.Div({ keep_together(content), float.__quarto_custom_node })
    end
    if panels then return nil end
    float.content = content
    return float
  end

  add_note_row(float, #content)
  local text = pandoc.Inlines({
    pandoc.RawInline("latex", long and "\\strut " or "\\apathesisnote "),
    pandoc.Emph({ pandoc.Str(word .. ".") }),
    pandoc.Space(),
  })
  text:extend(pandoc.utils.blocks_to_inlines(quarto.utils.string_to_blocks(note)))
  if long then
    -- Beside the table rather than in it: inside, Quarto would repeat the title
    -- on every page and list the table once for each. The note is stored first,
    -- and preamble.tex prints it with the last rows of the table.
    return pandoc.Div({
      keep_together(content),
      pandoc.RawBlock("latex", "\\begin{apathesislongnote}"),
      pandoc.Para(text),
      pandoc.RawBlock("latex", "\\end{apathesislongnote}"),
      float.__quarto_custom_node,
      pandoc.RawBlock("latex", "\\apathesisleftnote") })
  end
  content:insert(pandoc.Para(text))
  float.content = content
  return float
end

-- flextable and tinytable centre their tables in latex of their own
local function align_left(raw)
  if raw.format ~= "latex" and raw.format ~= "tex" then return nil end
  if not raw.text:find("\\begin{longtable}", 1, true)
    and not raw.text:find("\\begin{tblr}", 1, true)
    and not raw.text:find("\\begin{tabular}", 1, true) then
    return nil
  end
  raw.text = raw.text
    :gsub("\\begin{longtable}%[c%]", "\\begin{longtable}[l]")
    :gsub("\\centering%s*\n", "\n")
    -- flextable's default font, as in html, and its extra line spacing
    :gsub("\\fontspec{Arial} ?", "")
    :gsub("\\arraystretch}{1%.5}", "\\arraystretch}{1}")
    -- No padding outside the first and last column, as in Markdown tables
    :gsub("(\\begin{tabular}%[?[tcb]?%]?)(%b{})", function(open, columns)
      if columns:find("@{}", 1, true) then return nil end
      return open .. "{@{}" .. columns:sub(2, -2) .. "@{}}"
    end)
  return raw
end

return {
  { Meta = read_label },
  { Div = note_to_image },
  { FloatRefTarget = write_note, RawBlock = align_left },
}
