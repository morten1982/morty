local lfs = require("lfs")

local Tabs = {}
Tabs.items = {}
Tabs.active = 0
Tabs.nextID = 1

local function deepCopy(original, copies)
  copies = copies or {}
  
  if type(original) ~= "table" then return original end
  
  if copies[original] then return copies[original] end
  
  local copy = {}
  copies[original] = copy
  
  for key, value in pairs(original) do
    copy[deep_copy(key, copies)] = deep_copy(value, copies)
  end
  
  return setmetatable(copy, getmetatable(original))
end

local function extract_filename(path)
  return path:match("([^/]+)$") or path
end

local function extract_path(filename)
  return filename:match("^(.*[/\\])") or lfs.currentdir() .. "/"
end

local function createTab(filename)
  return {
    id = Tabs.nextID,
    filename = filename or "noname",
    title = extract_filename(filename) or "noname",
    path = extract_path(filename),
    
    content = {},
    view = {},
    documentX = 0,
    documentY = 0,
    
    cursorX = 1,
    cursorY = 3,
    
    undostack = {},
    redostack = {},
    
    input = "",
    ac_list = {},
    ac_word = "",
    
    modified = false
  }
end


function Tabs:saveState(tab)
  if not tab then return end
  
  tab.content = deepCopy(Content or {{text = "", marked=false}})
  tab.view = deepCopy(View or {{text="", marked=false}})
  tab.filename = Filename or "noname"
  tab.documentX = DocumentX or 1
  tab.documentY = DocumentY or 1
  tab.cursorX = CursorX or 1
  tab.cursorY = CursorY or 3
  tab.undostack = deepCopy(UndoStack or {})
  tab.redoStack = deepCopy(RedoStack or {})
  tab.stringoffset = StringOffset or 1
  tab.scrolloffset = ScrollOffset or 1
  tab.language = Language or "none"
  tab.tabwidth = TabWidth
  tab.input = Input
  tab.ac_list = deepCopy(AC_List)
  tab.ac_word = AC_Word
  tab.modified = Modified or false
  tab.path = extract_path(tab.filename)
end

function Tabs:loadState(tab)
  Content = deepCopy(tab.content or {{text = "", marked=false}})
  View = deepCopy(tab.view or {{text = "", marked=false}})
  Filename = tab.filename
  DocumentX = tab.documentX or 1
  DocumentY = tab.documentY or 1
  CursorX = tab.cursorX or 1
  CursorY = tab.cursorY or 3
  UndoStack = deepCopy(tab.undostack or {})
  RedoStack = deepCopy(tab.redostack or {})
  StringOffset = tab.stringoffset
  ScrollOffset = tab.scrolloffset
  Language = tab.language or "none"
  TabWidth = tab.tabwidth
  Input = tab.input
  AC_List = deepCopy(tab.ac_list)
  AC_Word = tab.ac_word
  Modified = tab.modified or false
  Path = tab.path
end

function Tabs:getActive()
  if self.active == 0 then return nil end
  
  return self.items[self.active]
end

function Tabs:get(index)
  return self.items[index]
end

function Tabs:new(filename)
  
  -- save current tab first
  if self:getActive() then
    self:saveState(self:getActive())
  end
  
  local tab = createTab(filename)
  
  tab.id = self.nextID
  self.nextID = self.nextID + 1
  
  table.insert(self.items, tab)
  self.active = #self.items
  
  self:loadState(tab)
  
  return tab
  
end

function Tabs:switch(index)
  if not self.items[index] then return false end
  
  -- save current active tab
  if self:getActive() then
    self:saveState(self:getActive())
  end
  
  self.active = index
  
  -- restore new active tab
  self:loadState(self:getActive())
  
  return true
end

function Tabs:close(index)
  if not self.items[index] then return false end
  
  -- save current tab
  if index == self.active then
    self:saveState(self:getActive())
  end
  
  table.remove(self.items, index)
  
  -- no tabs left
  if #self.items == 0 then
    self.active = 0
    self:new("noname")
    return true
  end
  
  if index < self.active then
    self.active = self.active - 1
  elseif index == self.active then
    self.active = math.min(index, #self.items)
  end
  
  -- restore active tab
  self:loadState(self:getActive())
  
  return true
end

function Tabs:count()
  return #self.items
end

function Tabs:list()
  return self.items
end

function Tabs:init(filename)
  if self:getActive() then
    return self:getActive()
  end
  
  return self:new(filename or "noname")
end

return Tabs
