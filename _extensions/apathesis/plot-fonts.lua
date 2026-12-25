-- Makes the fonts in R plots acceptable for PDF/A.
--
-- cairo_pdf() writes letters outside Western European encoding (ě, ř, ů, β) as
-- a separate font and leaves out its CIDToGIDMap entry, which PDF/A requires.
-- The missing entry means "Identity", so writing it down changes nothing in how
-- the plot looks. The room for it is made by removing line breaks and spaces:
-- a pdf lists the position of every object, so the file must keep its length.
--
-- Only plots made by the document itself are touched, never other pictures.

if FORMAT ~= "latex" then return {} end

local cairo = "   /CIDSystemInfo\n   << /Registry (Adobe)\n      /Ordering (Identity)\n" ..
  "      /Supplement 0\n   >>\n"
local fixed = "/CIDSystemInfo<</Registry(Adobe)/Ordering(Identity)/Supplement 0>>\n" ..
  "/CIDToGIDMap/Identity"
fixed = fixed .. (" "):rep(#cairo - #fixed - 1) .. "\n"

local function replace_all(text, old, new)
  local parts, start = {}, 1
  while true do
    local from, to = text:find(old, start, true)
    if not from then break end
    -- Fonts made by a newer cairo might already have the entry
    local rest = text:sub(to + 1, (text:find("endobj", to, true) or #text))
    parts[#parts + 1] = text:sub(start, from - 1)
    parts[#parts + 1] = rest:find("/CIDToGIDMap", 1, true) and old or new
    start = to + 1
  end
  parts[#parts + 1] = text:sub(start)
  return table.concat(parts)
end

return {
  { Image = function(img)
      if not img.src:find("_files/figure%-[^/]+/[^/]+%.pdf$") then return nil end
      local file = io.open(img.src, "rb")
      if not file then
        quarto.log.warning("plot-fonts.lua could not open " .. img.src)
        return nil
      end
      local before = file:read("a")
      file:close()
      local after = replace_all(before, cairo, fixed)
      if after == before then return nil end
      file = io.open(img.src, "wb")
      if file then
        file:write(after)
        file:close()
      end
    end },
}
