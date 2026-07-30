local ok, telescope = pcall(require, "telescope")
if not ok then
  error("telescope-unicode.nvim requires nvim-telescope/telescope.nvim")
end

local unicode = require("telescope-unicode")

return telescope.register_extension({
  setup = unicode.setup,
  exports = {
    -- :Telescope unicode   /   require("telescope").extensions.unicode.unicode()
    unicode = unicode.picker,
  },
})
