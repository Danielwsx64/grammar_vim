---@class grammar_vim.Chunk
---@field first_row integer 0-based buffer row of `lines[1]`
---@field lines string[]

---@class grammar_vim.LineSpan
---@field first integer 1-based index into the split lines
---@field last integer Inclusive
---@field size integer Characters, counting one newline per line

local M = {}

---@param line string
---@return boolean
local function is_blank(line)
  return vim.trim(line) == ""
end

---@param lines string[]
---@param first integer
---@param last integer
---@return grammar_vim.LineSpan
local function span_of(lines, first, last)
  local size = 0
  for index = first, last do
    size = size + vim.fn.strchars(lines[index]) + 1
  end
  return { first = first, last = last, size = size }
end

---@param lines string[]
---@param index integer
---@return boolean
local function starts_paragraph(lines, index)
  return not is_blank(lines[index]) and is_blank(lines[index - 1])
end

-- A paragraph owns the blank lines after it (the first one also owns any leading blanks), so every chunk boundary
-- falls on the start of a paragraph.
---@param lines string[]
---@return grammar_vim.LineSpan[]
local function paragraphs(lines)
  if #lines == 0 then
    return {}
  end
  local spans = {}
  local first = 1
  for index = 2, #lines do
    if starts_paragraph(lines, index) then
      table.insert(spans, span_of(lines, first, index - 1))
      first = index
    end
  end
  table.insert(spans, span_of(lines, first, #lines))
  return spans
end

---@param lines string[]
---@param paragraph grammar_vim.LineSpan
---@param max_chars integer
---@return grammar_vim.LineSpan[]
local function fitting_units(lines, paragraph, max_chars)
  if paragraph.size <= max_chars then
    return { paragraph }
  end
  local units = {}
  for index = paragraph.first, paragraph.last do
    table.insert(units, span_of(lines, index, index))
  end
  return units
end

---@param current grammar_vim.LineSpan|nil
---@param unit grammar_vim.LineSpan
---@return grammar_vim.LineSpan
local function merge(current, unit)
  if not current then
    return { first = unit.first, last = unit.last, size = unit.size }
  end
  return { first = current.first, last = unit.last, size = current.size + unit.size }
end

---@param units grammar_vim.LineSpan[]
---@param max_chars integer
---@return grammar_vim.LineSpan[]
local function pack(units, max_chars)
  local packed = {}
  local current = nil
  for _, unit in ipairs(units) do
    if current and current.size + unit.size > max_chars then
      table.insert(packed, current)
      current = nil
    end
    current = merge(current, unit)
  end
  if current then
    table.insert(packed, current)
  end
  return packed
end

---@param chunk grammar_vim.Chunk
---@return boolean
local function has_text(chunk)
  return not vim.iter(chunk.lines):all(is_blank)
end

---Splits lines into chunks of at most `max_chars` characters, cutting between paragraphs where possible. A paragraph
---larger than the limit is cut between lines, and a single line larger than the limit becomes a chunk of its own.
---Chunks with no text are left out.
---@param lines string[]
---@param first_row integer 0-based buffer row of `lines[1]`
---@param max_chars integer
---@return grammar_vim.Chunk[]
function M.split(lines, first_row, max_chars)
  local units = vim.iter(paragraphs(lines)):fold({}, function(all, paragraph)
    return vim.list_extend(all, fitting_units(lines, paragraph, max_chars))
  end)
  return vim
    .iter(pack(units, max_chars))
    :map(function(span)
      return { first_row = first_row + span.first - 1, lines = vim.list_slice(lines, span.first, span.last) }
    end)
    :filter(has_text)
    :totable()
end

return M
