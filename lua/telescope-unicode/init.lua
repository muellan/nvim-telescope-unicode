-- telescope-unicode.nvim
-- A Telescope picker that inserts Unicode characters, sourced from UnicodeData.txt.
--
-- Each entry shows: the glyph, its codepoint (U+XXXX) and its name.
-- Selecting inserts the glyph at the cursor. Multi-selection (<Tab>) inserts all
-- chosen glyphs at once.

local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values
local actions = require("telescope.actions")
local action_state = require("telescope.actions.state")
local entry_display = require("telescope.pickers.entry_display")

local M = {}

local defaults = {
  -- Path to UnicodeData.txt. When nil it resolves to
  --   stdpath('data')/telescope-unicode/UnicodeData.txt
  -- and is downloaded on first use (see `fetch`).
  path = nil,
  -- Download UnicodeData.txt from `url` if it is not found at the resolved path.
  fetch = true,
  url = "https://www.unicode.org/Public/UCD/latest/ucd/UnicodeData.txt",
  -- Include control characters (General_Category = Cc). Off by default; their
  -- glyphs don't render and are rarely something you want to insert.
  include_control = false,
  -- Expand algorithmically-named ranges (CJK, Hangul, Tangut, ...). Off by
  -- default: these add tens of thousands of entries whose names are *derived*
  -- from the block label (e.g. "CJK IDEOGRAPH-4E00"), not the canonical name.
  include_ranges = false,
  -- Glyph placement on insert: "after" behaves like `p`, "before" like `P`
  -- (insert at the caret, which is what you usually want from insert mode).
  insert = "after",
}

M.config = vim.deepcopy(defaults)

-- parsed-entry cache, keyed by path + option flags
local cache = {}

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  cache = {}
end

--- Drop the parsed cache (call after editing/replacing UnicodeData.txt).
function M.reload()
  cache = {}
end


------------------------------------------------------------------------------
-- data location
------------------------------------------------------------------------------
local function default_path()
  return vim.fs.joinpath(vim.fn.stdpath("data"), "telescope-unicode", "UnicodeData.txt")
end

local function download(url, dest)
  if vim.fn.executable("curl") == 0 then
    error("telescope-unicode: `curl` not found; set `path` to a local UnicodeData.txt")
  end
  vim.fn.mkdir(vim.fs.dirname(dest), "p")
  local res = vim.system({ "curl", "-fsSL", "-o", dest, url }, { text = true }):wait()
  if res.code ~= 0 then
    error(("telescope-unicode: failed to download %s\n%s"):format(url, res.stderr or ""))
  end
end

local function resolve_path()
  local path = vim.fn.expand(M.config.path or default_path())
  if vim.fn.filereadable(path) == 1 then
    return path
  end
  if not M.config.fetch then
    error("telescope-unicode: UnicodeData.txt not readable at " .. path .. " (and fetch = false)")
  end
  vim.notify("telescope-unicode: downloading UnicodeData.txt …", vim.log.levels.INFO)
  download(M.config.url, path)
  return path
end


------------------------------------------------------------------------------
-- parsing
------------------------------------------------------------------------------
-- UnicodeData.txt is ';'-delimited with 15 fields.
--   [1] codepoint (hex)   [2] name   [3] general category   [11] Unicode-1.0 name

local function hex(s)
  return tonumber(s, 16)
end

local function is_combining(cat)
  return cat == "Mn" or cat == "Mc" or cat == "Me"
end

--- @param path string
--- @param opts table  include_control, include_ranges
--- @return table[]    list of { cp = integer, name = string, cat = string }
local function parse(path, opts)
  local lines = vim.fn.readfile(path)
  local entries = {}
  local i, n = 1, #lines
  while i <= n do
    local line = lines[i]
    i = i + 1
    if line ~= "" then
      local f = vim.split(line, ";", { plain = true })
      local name, cat = f[2], f[3]

      if name and name:sub(1, 1) == "<" and name:find(", First>", 1, true) then
        -- range start; the next line is the matching ", Last>" marker
        local first = hex(f[1])
        local label = name:match("^<(.-), First>$")
        local last = hex(vim.split(lines[i] or "", ";", { plain = true })[1])
        i = i + 1
        if opts.include_ranges and first and last and cat ~= "Cs" then
          -- Cs (surrogates) are not scalar values -> never expand them.
          local base = (label or "?"):upper()
          for cp = first, last do
            if opts.include_control or cat ~= "Cc" then
              entries[#entries + 1] =
                { cp = cp, name = string.format("%s-%04X", base, cp), cat = cat }
            end
          end
        end
      else
        local cp = hex(f[1])
        if cp then
          local disp = name
          if name == "<control>" then
            -- field 2 is a placeholder for controls; the readable name (NULL,
            -- ESCAPE, ...) lives in the Unicode-1.0 name field.
            disp = (f[11] and f[11] ~= "") and f[11] or name
          end
          if opts.include_control or cat ~= "Cc" then
            entries[#entries + 1] = { cp = cp, name = disp, cat = cat }
          end
        end
      end
    end
  end
  return entries
end

local function get_entries()
  local path = resolve_path()
  local key = table.concat(
    { path, tostring(M.config.include_control), tostring(M.config.include_ranges) },
    "\0"
  )
  local items = cache[key]
  if not items then
    items = parse(path, M.config)
    cache[key] = items
  end
  return items
end


------------------------------------------------------------------------------
-- picker
------------------------------------------------------------------------------
local displayer = entry_display.create({
  separator = "  ",
  items = {
    { width = 2 }, -- glyph (dotted-circle prefixed for combining marks)
    { width = 8 }, -- U+XXXX .. U+10FFFF
    { remaining = true }, -- name
  },
})

local function make_display(entry)
  return displayer({
    { entry.glyph, "TelescopeResultsConstant" },
    { entry.cpstr, "TelescopeResultsNumber" },
    entry.name,
  })
end

local function entry_maker(item)
  local char = vim.fn.nr2char(item.cp, 1) -- raw glyph to insert (forced UTF-8)
  local cpstr = string.format("U+%04X", item.cp)
  -- Show combining marks on a dotted circle so they render standalone; the
  -- character actually inserted is still the bare mark.
  local glyph = is_combining(item.cat) and ("\u{25CC}" .. char) or char
  return {
    value = item,
    char = char,
    glyph = glyph,
    cpstr = cpstr,
    name = item.name,
    display = make_display,
    ordinal = string.format("%s %s %04X %s", item.name, cpstr, item.cp, char),
  }
end

local function insert_chars(chars)
  if #chars == 0 then
    return
  end
  local after = M.config.insert ~= "before"
  vim.api.nvim_put({ table.concat(chars) }, "c", after, true)
end

function M.picker(opts)
  opts = opts or {}
  local items = get_entries()

  pickers
    .new(opts, {
      prompt_title = "Unicode",
      finder = finders.new_table({ results = items, entry_maker = entry_maker }),
      sorter = conf.generic_sorter(opts),
      attach_mappings = function(prompt_bufnr)
        actions.select_default:replace(function()
          local picker = action_state.get_current_picker(prompt_bufnr)
          local chars = {}
          local multi = picker:get_multi_selection()
          if #multi > 0 then
            for _, e in ipairs(multi) do
              chars[#chars + 1] = e.char
            end
          else
            local entry = action_state.get_selected_entry()
            if entry then
              chars[#chars + 1] = entry.char
            end
          end
          actions.close(prompt_bufnr)
          insert_chars(chars)
        end)
        return true
      end,
    })
    :find()
end

return M
