# telescope-unicode.nvim

A [Telescope](https://github.com/nvim-telescope/telescope.nvim) picker for inserting
Unicode characters, sourced from the Unicode Character Database's `UnicodeData.txt`.

Each entry shows the **glyph**, its **codepoint** (`U+XXXX`) and its **name**. Selecting
inserts the glyph at the cursor. The prompt fuzzy-matches against name, `U+XXXX`, the bare
hex, and the glyph itself, so `grinning`, `1f600`, `U+1F600` and pasting `😀` all find it.

```
😀  U+1F600  GRINNING FACE
☃   U+2603   SNOWMAN
→   U+2192   RIGHTWARDS ARROW
```



## Install

`UnicodeData.txt` is not bundled; it is downloaded once to
`stdpath("data")/telescope-unicode/UnicodeData.txt` on first use (override with `path`).

### lazy.nvim

```lua
{
  "muellan/nvim-telescope-unicode",
  dependencies = { "nvim-lua/plenary.nvim" },
  config = function()
    require("telescope").load_extension("unicode")
  end,
}
```

Point the runtimepath at this repo like any other plugin (it lives under
`lua/telescope/_extensions/unicode.lua` and `lua/telescope-unicode/`).



## Usage

```vim
:Telescope unicode
```

```lua
require("telescope").extensions.unicode.unicode()
```

Recommended mappings:

```lua
vim.keymap.set("n", "<leader>iu", "<cmd>Telescope unicode<cr>", { desc = "Insert unicode" })
vim.keymap.set("i", "<C-x><C-u>", "<cmd>Telescope unicode<cr>", { desc = "Insert unicode" })
```
The insert-mode one uses `<cmd>` so it never leaves insert mode, and the glyph lands at the
caret.

Press `<Tab>` to multi-select; `<CR>` then inserts all chosen glyphs at once.



## Configuration

Defaults:

```lua
require("telescope").setup({
  extensions = {
    unicode = {
      path = nil,        -- explicit UnicodeData.txt path; nil = data-dir + auto-download
      fetch = true,      -- download UnicodeData.txt if missing
      url = "https://www.unicode.org/Public/UCD/latest/ucd/UnicodeData.txt",
      include_control = false, -- include control characters
      include_ranges = false,  -- expand CJK/Hangul/… ranges (see caveat below)
      insert = "after",  -- "after" = like p; "before" = at the caret / like P
    },
  },
})
```



## Notes

- **Ranges (`include_ranges`).** `UnicodeData.txt` lists large algorithmic blocks (CJK,
  Hangul, Tangut, private use) only as `First>/Last>` markers. They are skipped by default:
  enabling adds tens of thousands of entries, and the names are *derived* from the block
  label (e.g. `CJK IDEOGRAPH-4E00`), not the canonical algorithmic names. Surrogate blocks
  are never expanded (they aren't scalar values).
- **Control characters.** For `Cc` entries the descriptive name (NULL, ESCAPE, …) is taken
  from the Unicode-1.0 name field, since field 2 is just `<control>`.
- **Combining marks** are shown on a dotted circle (`◌́`) so they render standalone; the
  inserted character is the bare mark.
- Entries are parsed once and cached per option set. Call
  `require("telescope-unicode").reload()` after replacing the data file.
- Requires Neovim ≥ 0.10 (`vim.system`, `vim.fs.joinpath`).
