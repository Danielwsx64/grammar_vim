local preview_content = require("grammar_vim.preview_content")
local render = require("grammar_vim.render")

local MAX_WIDTH = 80
local CLOSE_EVENTS = { "CursorMoved", "CursorMovedI", "InsertEnter", "BufLeave" }

local M = {}

---@param float_bufnr integer
---@param highlights grammar_vim.PreviewHighlight[]
local function highlight(float_bufnr, highlights)
  for _, preview_highlight in ipairs(highlights) do
    vim.api.nvim_buf_set_extmark(float_bufnr, render.NAMESPACE, preview_highlight.row, preview_highlight.start_col, {
      end_col = preview_highlight.end_col,
      hl_group = preview_highlight.group,
    })
  end
end

---Opens a float below the cursor of the current window with every suggestion under it. The float replaces an open
---one and closes when the cursor moves, on insert, or when leaving the buffer.
---@return integer|nil winid
---@return string|nil err
function M.open()
  local cursor = vim.api.nvim_win_get_cursor(0)
  local suggestions = render.fresh_suggestions_at(vim.api.nvim_get_current_buf(), cursor[1] - 1, cursor[2])
  if #suggestions == 0 then
    return nil, "no suggestion under the cursor"
  end
  local content = preview_content.build(suggestions)
  -- The user's 'winborder' wins; without one, a border sets the float apart from the text it covers.
  ---@type string|nil
  local border
  if vim.o.winborder == "" then
    border = "rounded"
  end
  local float_bufnr, winid = vim.lsp.util.open_floating_preview(content.lines, "", {
    border = border,
    close_events = CLOSE_EVENTS,
    focus = false,
    focusable = false,
    max_width = MAX_WIDTH,
  })
  highlight(float_bufnr, content.highlights)
  return winid
end

return M
