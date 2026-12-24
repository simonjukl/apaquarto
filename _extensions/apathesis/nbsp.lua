-- Non-breaking spaces so a line break never lands where it reads badly:
--   * after a lone one-letter Czech preposition/conjunction (a, i, k, o, s, u,
--     v, z -- the only one-letter words in Czech, so any Str matching exactly
--     one of these is always one), which Czech typographic convention never
--     leaves alone at the end of a line;
--   * on both sides of a standalone "=" (e.g. "N = 209", "p = 0,04"), so a
--     short symbol/value pair never splits across a line break;
--   * before a standalone "%" or "SD" (e.g. "12,5 %", "2 SD"), so the number
--     and its unit never split;
--   * after "kap." (e.g. "kap. 7.5"), so a chapter-locator abbreviation never
--     splits from the number it refers to.
--
-- Other units (s., č., kg, cm, ...) are deliberately NOT included yet: unlike
-- "=", "%" and "SD", which are single fixed tokens that appear the same way
-- every time, unit abbreviations are inconsistent in the source text (spacing,
-- capitalisation, whether the abbreviation is followed by a period) and would
-- need a per-unit check to avoid false positives. Add them here one at a time
-- once their exact written form in the text is settled.
--
-- Implemented as a literal U+00A0 character (not a raw "~"), so it survives
-- unchanged into every output format: the LaTeX writer renders it as "~", the
-- HTML writer as a non-breaking space entity.
--
-- Math ($...$) and Code spans are separate Pandoc AST node types, not lists of
-- Str/Space, so this filter -- which only rewrites Inlines lists -- cannot
-- reach into them and leaves both untouched.

local onechar = {
  ["a"] = true, ["i"] = true, ["k"] = true, ["o"] = true,
  ["s"] = true, ["u"] = true, ["v"] = true, ["z"] = true,
  ["A"] = true, ["I"] = true, ["K"] = true, ["O"] = true,
  ["S"] = true, ["U"] = true, ["V"] = true, ["Z"] = true,
}

-- tokens that a touching space should always glue to (checked on either side,
-- e.g. "=", or only on the preceding side, e.g. "%" glues to the number before
-- it but not to whatever follows it)
local glue_either_side = { ["="] = true }
local glue_before_only = { ["%"] = true, ["SD"] = true }
local glue_after_only = { ["kap."] = true }

local NBSP = "\u{00A0}"

function Inlines(inlines)
  for i = 1, #inlines do
    local el = inlines[i]
    if el.t == "Space" then
      local prev = inlines[i - 1]
      local nxt = inlines[i + 1]
      local touches_glue_token = (nxt and nxt.t == "Str" and glue_before_only[nxt.text])
        or (prev and prev.t == "Str" and glue_either_side[prev.text])
        or (nxt and nxt.t == "Str" and glue_either_side[nxt.text])
        or (prev and prev.t == "Str" and glue_after_only[prev.text])
      local after_onechar = prev and prev.t == "Str" and onechar[prev.text]
      if touches_glue_token or after_onechar then
        inlines[i] = pandoc.Str(NBSP)
      end
    end
  end
  return inlines
end