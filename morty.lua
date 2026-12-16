local source = debug.getinfo(1, "S").source 
APP_DIR = source:sub(2):match("^(.*[/\\])")
APP_DIR = APP_DIR or "./"

package.cpath = APP_DIR .. "libs/?.so;" .. package.cpath
package.path = APP_DIR .. "?.lua;" .. 
               APP_DIR .. "modules/?.lua"

local ansi = require("ansi")				    -- > ansi escape seq
local raw_mode = require("raw_mode")	  -- > enable raw mode
local resize = require("resize")        -- > get SIGWINCH -> Terminalsize
local highlighter = require("highlighter")  -- > highlight Syntax
local lfs = require("lfs")              -- > needed for Filebrowser
local Tabs = require("tabs")            -- > to make Tabs
local command = require("commands")     -- > Execute or Compile file

resize.install()

-- Global variables
Content = Content or {} 
View = View or {} 
Snapshot = {}
Clipboard = {}
Extensions = highlighter.get_extensions()
Filename = ""
Modified = false
CursorX , CursorY = 0 , 0
DocumentX, DocumentY = 0, 0
TerminalX, TerminalY = 0, 0
EditorWidth, EditorHeight = 0, 0
StringOffset = 1
ScrollOffset = 1
Language = "none"
Filename = "noname"
TabWidth = 2
Screen = 1
UndoStack = {}
RedoStack = {}
MAX_UNDO = 100
CWD = lfs.currentdir() .. "/"
Path = CWD

Input = ""
AC_List = {}
AC_Word = ""

raw_mode.raw(true)

-- set the editor
function set(resetCursor)

  TerminalY, TerminalX = resize.size() -- notwendig für morty-gui !
--TerminalY, TerminalX = ansi.screen.get_screen_size()
  EditorWidth = TerminalX - 2
  EditorHeight = TerminalY - 2
  
  StringOffset = 1
  ScrollOffset = 1
  
  Snapshot = {}
  Clipboard = {}
  Screen = 1
  
  UndoStack = {}
  RedoStack = {}
  
  Modified = false
  
  if resetCursor then
    CursorX = 1
    CursorY = 2
  end
  
  DocumentX = 1
  DocumentY = 1
  APP_DIR = get_script_dir()

  ansi.cursor.move(CursorY, CursorX)
  if Language == nil then Language = "lua" end
  if TabWidth == nil then TabWidth = highlighter.get_tabwidth(Language) end
  -- make_snapshot() -- save View/Content to Snapshot   for Debug 
end



-- Helper
function get_tabwidth(lang)
  return highlighter.get_tabwidth(lang)
end

function get_script_dir()
  local s = debug.getinfo(1, "S").source
  local path = s:sub(2)
  path = path:match("^(.*[/\\])") or "./"

  return path
end

function center_string(fg_color, bg_color, str)
	local left = math.max(0, math.floor((TerminalX - #str) / 2))
	local right = TerminalX - #str - left
	
	return bg_color .. fg_color .. string.rep(" ", left) .. str ..
					string.rep(" ", right) .. ansi.reset
end

function draw_header(txt)
	txt = txt or ""
  ansi.cursor.move(1, 1)    -- row / col     y  /  x
	
  local header_str = ""
  if Modified then
    header_str = "Morty -» " .. "[ " .. Filename .. " ]*"
  else  
    header_str = "Morty -> " .. "[ " .. Filename .. " ]"
  end
  
  if txt ~= "" then
    header_str = txt
  end
  
  if #header_str > EditorWidth then header_Str = "" end
  
  local str = center_string(ansi.bg.blue, ansi.fg.bright_white, header_str)
	io.write(str)
  ansi.cursor.move(CursorY, CursorX)
end

function draw_footer(text)
	text = text or "[CTRL+O] - Open    [CTRL+Q] - Close Tab    [CTRL+[<-][->]] - Switch Tab"
  ansi.cursor.move(TerminalY, 1)
  
  if #text > EditorWidth then text = "" end
  
  local str = center_string(ansi.bg.blue, ansi.fg.bright_white, text)
	io.write(str)
  ansi.cursor.move(CursorY, CursorX)
end

-- draw all
function draw()
	ansi.cursor.hide()
  ansi.screen.clear_screen()
	draw_header()
  show_tab_bar()
	draw_footer()
	ansi.cursor.move(2,1)
	ansi.cursor.show()
end

function show_document_position()
  ansi.cursor.move(TerminalY - 1, 1)
	ansi.cursor.clear_line()
  local position = ansi.fg.bright_white .. "[" .. DocumentY .. " / " .. DocumentX .. "]" .. ansi.reset
  if #Clipboard > 0 then
    position = position .. " - [".. #Clipboard .. "]"
  end

  position = position .. " - [ " .. string.upper(Language) .. " ]" 
  position = position .. " - [ " .. ansi.fg.yellow .. AC_Word .. ansi.fg.bright_white.. " ] "
  position = position .. ansi.reset
  
  -- --------------
  -- for debugging
  -- --------------
  
  --position = position .. "APP_DIR:" .. APP_DIR

  --if not Path then Path = CWD end
  --position = position .. "$> " .. Path -- .. "   StringOffset: " .. StringOffset
  
  local str = center_string(ansi.bg.std, ansi.fg.white, position)
	io.write(str)
end

function show_tab_bar()
  ansi.cursor.move(1, 1)
  local str = " Morty 1.0 |"
  local tabList = Tabs:list()
  local tabCount = #tabList
  local availableWidth = EditorWidth - #str
  
  io.write(ansi.bg.blue .. ansi.fg.bright_white .. str)
  
  if tabCount == 0 then
    io.write(string.rep(" ", availableWidth))
    io.write(ansi.reset)
    return
  end
  
  local tabWidth = math.floor(availableWidth / tabCount)
  local remaining = availableWidth
  
  local tabList = Tabs:list()
  
  for i = #tabList, 1, -1 do        -- backwards !
    local tab = tabList[i]
    local width = tabWidth
    
    if i == 1 then
      width = remaining
    end
    
    remaining = remaining - width
    
    local title = tab.title or "noname"
    
    if tab.modified then
      title = "[ " .. title .. " ]*"
    else
      title = "[ " .. title .. " ]"
    end
    
    local innerWidth = math.max(0, width - 2)
    
    if #title > innerWidth then 
      title = title:sub(1, innerWidth)
    end
    
    -- center
    local space = innerWidth - #title
    local left = math.floor(space / 2)
    local right = space - left
    
    local text = " " .. string.rep(" ", left) .. title .. string.rep(" ", right)
    
    
    if i == Tabs.active then
      io.write(ansi.bg.yellow .. ansi.fg.bright_white)
    else
      io.write(ansi.bg.blue .. ansi.fg.bright_white)
    end
    
    --local title = tab.filename
    
    io.write(text)
    io.write(ansi.reset)
  end
  ansi.cursor.move(CursorY, CursorX)
  --io.write(ansi.cursor.clear_cursor_eol())
end

function next_tab()
  if Tabs.active < Tabs:count() then
    Tabs:switch(Tabs.active + 1)
    local t = Tabs:getActive()
    clear_editor()
    show_tab_bar()
    update_view()
    show_document_position()
    ansi.cursor.move(CursorY, CursorX)
  end
end

function prev_tab()
  if Tabs.active > 1 then
    Tabs:switch(Tabs.active - 1)
    clear_editor()
    show_tab_bar()
    update_view()
    show_document_position()
    ansi.cursor.move(CursorY, CursorX)
  end
end

function close_active_tab()
  if Modified then
    make_modified_dialog("Save File ?","Modified")
    return
  end
  if Tabs:count() == 1 then     -- last tab
    quit()
  else
    Tabs:close(Tabs.active)
    clear_editor()
    show_tab_bar()
    update_view()
    show_document_position()
    ansi.cursor.move(CursorY, CursorX)
  end
end


 -- Helper to clear the Editor
function clear_editor()
  ansi.cursor.hide()
  for i = 1, EditorHeight - 1 do
    ansi.cursor.move(i + 1, 1)
    ansi.cursor.clear_line()
  end
  ansi.cursor.show()
end

 -- Helper to check if string is longer than EditorWdith
function check_long_string(str)
  if #str > EditorWidth then     
    return true
  else
    return false
  end
end

-- if so: set mark
function set_long_mark(cursor_y, cursor_x)
  ansi.cursor.hide()
  ansi.cursor.move(cursor_y, TerminalX )
  io.write(ansi.bg.blue .. ansi.fg.white .. ">" .. ansi.reset)
  ansi.cursor.show()
end  

-- Quit Morty and reset the raw_mode
function quit()
  ansi.screen.clear_screen()	
  Running = false
end

-- Helper to extract filename from path
function extract_filename(path)
  return path:match("([^/]+)$") or path
end

-- detect if the file to open is binary ( -> no text file)
function is_binary(filename)
  if filename == "noname" then return end
  local file = io.open(filename, "rb")
  
  if not file then return end
  
  local data = file:read(4096)
  file:close()
  
  if not data or #data == 0 then return false end
  
  -- NULL byte ? then binary
  if data:find("\0", 1, true) then return true end
  
  -- count control character
  local control = 0
  
  for i = 1, #data do
    local byte = data:byte(i)
    if(byte < 32 and byte ~= 9 and byte ~= 10 and byte ~= 13) or byte == 127 then
      control = control + 1
    end
  end
  
  -- more than 5% Control character -> bin
  if control / #data > 0.05 then return true end
  
  return false
  
end

-- the load file function  ... remember ASCII only ... change \t to ws
function load_file(filename)
    if filename == "noname" then return end
     
    local file_extension = filename:match("%.([^%.]+)$")

    local result = Extensions[file_extension] or "none"

    if result then
        Language = result
        TabWidth = highlighter.get_tabwidth(Language)
    else
      Language = "none"
      TabWidth = 2
    end
    
    -- Error Message instead of os.exit(1) 
    if is_binary(filename) then
      err = "Binary File -> Cannot Open This File\n"
      make_dialog(err, "Error")
      return err
    end

  local f = io.open(filename, "rb")
  
  if not f then
		err = "Datei konnte nicht geöffnet werden: " .. filename
    make_dialog(err, "Error")
    return err
	end
  
	local file_content =  {}
	
	for line in f:lines() do
    line = line:gsub("\t", string.rep(" ", TabWidth)) -- gsub tabs to ws
    line = line:gsub("[\128-\255]", "?") -- gsub nonASCII with <?>   !
		table.insert(file_content, {text = line, marked = false})
	end
	
	f:close()
	
  Filename = filename
  UndoStack = {}
  RedoStack = {}
  
  if #file_content == 0  then             -- if file is really empty !
    file_content = {{text = "", marked =false}}
  end
  
	return file_content
end

function load_help()
  local helpfile = APP_DIR .. "docs/morty-help.txt"
  Tabs:new(helpfile)
  Content, err = load_file(helpfile)
  
  if err then
    make_dialog(err, "Error")
    local key = read_key()
  end
  
  build_AC_List(Content)
  set(true)
  update_view()
  Tabs:saveState(Tabs:getActive())
  show_document_position()
  draw_header()
  draw_footer()    

  show_tab_bar()
end

-- save the file if Modified ... add \n at end of each line
function save_file(filename)
  if not filename or filename == "noname" then 
    save_as() 
    return
  end
  
  if not Modified then return end
  
  unset_all()
  filename = filename or nil
  
  local file = io.open(filename, "w")
  
  if not file then return false end
  
  if #Content == nil then
    Content[1].text = ""
  end
  
  for i = 1, #Content do
    file:write(Content[i].text, "\n")
  end
  
  file:close()
  
  Modified = False
  local tab = Tabs:getActive()
  tab.modified = false
  
  show_tab_bar()
  move_cursor(CursorY, CursorX)
end


function save_as()
  make_save_as_dialog()
end

function set_view()
  View = {}
  
  for i = 1, EditorHeight - 1 do

      local str = Content[i] and Content[i].text or ""
      if str then
        table.insert(View, i, {text = str, marked = false})
      else
        table.insert(View, i, {text="", marked=false})
      end
  end
end

function update_view()
  ansi.cursor.hide()
  View = {}
  
  for i = 1, EditorHeight - 1 do     -- error: Off by one ?
    local index = ScrollOffset + i - 1
    
    local element = Content[index]
    View[i] = {text = element and element.text or "",
               marked = element and element.marked or false}
  end
  
  show_view()
  show_tab_bar()
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
end


function show_view()
  clear_editor()
  local j = 1
  for i = 1, #View do
    if i > EditorHeight then break end
    
    ansi.cursor.move(j + 1, 1)              -- begin here to change
    local str = View[i].text
    local marked = View[i].marked
    local is_long = check_long_string(str) 
    
    if CursorY == j+1 and StringOffset > 1 then
      str = str:sub(StringOffset, StringOffset + EditorWidth - 1)
    else
      str = string.sub(str, 1, EditorWidth)
    end
    
    local highlighted_str = highlighter.highlight(str, Language)
    
    if marked then
      highlighted_str = mark_str(highlighted_str)
    end
    
    io.write(highlighted_str)
    if is_long then set_long_mark(j + 1, TerminalX) end
    j = j + 1
  end
  --ansi.cursor.show()
end

-- move the cursor .... 
function move_cursor(direction)
  
  if direction == "UP" then
    
    if StringOffset > 1 then        -- in long line 
      ansi.cursor.clear_line()
      local this_str = Content[DocumentY].text
      local marked = Content[DocumentY].marked

      
      if not this_str then this_str = "" end
      
      this_str = string.sub(this_str, 1, EditorWidth)
      this_str = highlighter.highlight(this_str, Language)
      if marked then
        this_str = mark_str(this_str)
      end
      ansi.cursor.move(CursorY, 1)
      io.write(this_str)
      set_long_mark(CursorY, CursorX)
      if not Content[DocumentY-1] then
        set_home()
      end
    end
    StringOffset = 1
    
    if CursorY <= 2 then          -- up to header
      if #Content > (#Content-DocumentY) then
        if DocumentY <= 1 then
          return
        else
          clear_editor()
          local prev_str = Content[DocumentY - 1].text
          local marked = Content[DocumentY - 1].marked
          local is_long = check_long_string(prev_str)
          table.remove(View, #View)
          table.insert(View, 1, {text = prev_str, marked = marked})
          ScrollOffset = ScrollOffset - 1
          update_view()
          --show_view()
          DocumentY = DocumentY - 1
          CursorY = 2
          if not is_long then
            CursorX = #prev_str + 1
          else
            CursorX = EditorWidth
          end
        end
      else
        return
      end
    else
      if not Content[DocumentY] then return end
      
      local current_str = Content[DocumentY].text      
      local next_str = Content[DocumentY - 1].text
      
      if not next_str then
        CursorX = 1
        DocumentX = 1
      end
        
      ansi.cursor.up(1)
      CursorY = CursorY - 1
      DocumentY = DocumentY - 1
        
      if not current_str then return end
        
      if #current_str > #next_str and CursorX > #next_str then
        ansi.cursor.move(DocumentY, #next_str + 1)
        CursorX = #next_str + 1
        DocumentX = CursorX
      else
          local is_long = check_long_string(next_str)
          if not is_long then
            if CursorX <= #next_str + 1 then
              move_cursor(CursorY, CursorX)
              DocumentX = CursorX
            else
              ansi.cursor.move(CursorY, #next_str + 1)
              CursorX = #next_str + 1
              DocumentX = CursorX
            end
          else
            ansi.cursor.move(CursorY, CursorX)
            --CursorX = 1
            DocumentX = CursorX
          end
        end
      end
        
  
  elseif direction == "DOWN" then
    
    if StringOffset > 1 then      -- long line in visible View
      ansi.cursor.clear_line()
      local str = Content[DocumentY].text
      local marked = Content[DocumentY].marked
      if Content[DocumentY+1] then
        local next_str = Content[DocumentY+1].text
      end
      
      str = string.sub(str, 1, EditorWidth)
      str = highlighter.highlight(str, Language)
      if marked then
        str = mark_str(str)
      end
      ansi.cursor.move(CursorY, 1)
      --update_view()
      io.write(str)
      set_long_mark(CursorY, CursorX)
      StringOffset = 1
      CursorX = 1
      DocumentX = 1
      if next_str then 
        DocumentY = DocumentY + 1 
      end
      show_document_position()
      ansi.cursor.move(CursorY, CursorX)
      ansi.cursor.show()
    end

    
    if CursorY >= EditorHeight then   -- down at footer
      if #Content > DocumentY then
        clear_editor()
        local next_str = Content[DocumentY + 1].text
        local marked = Content[DocumentY + 1].marked
        local is_long = check_long_string(next_str)
        table.remove(View, 1)
        table.insert(View, {text = next_str, marked=marked})
        ScrollOffset = ScrollOffset + 1
        --show_view()
        update_view()
        DocumentY = DocumentY + 1
        CursorY = EditorHeight
        if not is_long then
          ansi.cursor.move(CursorY, #next_str + 1)
          CursorX = #next_str + 1
          DocumentX = CursorX
        else
          ansi.cursor.move(CursorY, EditorWidth)
          CursorX = EditorWidth
          DocumentX = CursorX
        end
      else
        return
      end
    elseif CursorY == #Content + 1 then   -- Document end
      return
    else    
      local next_str = Content[DocumentY + 1].text
      if not next_str then return end
                                  --normal down
      if DocumentX > #Content[DocumentY + 1].text + 1 or
         DocumentX >= #next_str + 1 then  -- -> the same ! -> debugging
        if next_str then
          CursorX = #next_str + 1
          DocumentX = CursorX
          DocumentY = DocumentY + 1
          CursorY = CursorY + 1
          show_document_position()
          ansi.cursor.move(CursorY, CursorX)
          ansi.cursor.show()
          return
        end
        return 
      end
      
      local current_str = Content[DocumentY].text
      if not Content[DocumentY + 1] then 
        return 
      end
      
      if next_str == "" then
        io.write('this')
        return
      end
      
      local is_long = check_long_string(next_str)
      
      ansi.cursor.down(1)
      CursorY = CursorY + 1
      DocumentY = DocumentY + 1
      
      if #current_str > #next_str and CursorX > #next_str then
        ansi.cursor.move(DocumentY, #next_str + 1)
        CursorX = #next_str + 1
        DocumentX = CursorX
      else
        if not is_long then
          DocumentX = CursorX
        else
        end
      end
    end
    
  elseif direction == "LEFT" then
    local current_str = Content[DocumentY].text
    local marked = Content[DocumentY].marked
    
    if DocumentY == 1 and DocumentX == 1 then   -- begin of document
      return
    end
    
    if CursorX <= 1 then
      if StringOffset > 1 then
        StringOffset = math.max(1, StringOffset - EditorWidth)
        
        ansi.cursor.move(CursorY, 1)
        ansi.cursor.clear_line()
        
        local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
        local show_slice = highlighter.highlight(slice, Language)
        if marked then
          show_slice = mark_str(show_slice)
        end
        io.write(show_slice)
        
        CursorX = math.min(EditorWidth, #slice)
        set_long_mark(CursorY, CursorX)
        DocumentX = StringOffset + CursorX - 1
        ansi.cursor.move(CursorY, CursorX)
      
      elseif CursorX == 1 and DocumentX == 1 then  -- normal line end 
        local next_str = Content[DocumentY-1].text
        local long = check_long_string(next_str)
        
        if next_str and not long then
        
          if CursorY == 2 and DocumentX >= 1 then
            clear_editor()
            local prev_str = Content[DocumentY-1].text
            local marked = Content[DocumentY-1].marked
            local is_long = check_long_string(prev_str)
            table.remove(View, #View)
            table.insert(View, 1, {text=prev_str, marked=marked})
            ScrollOffset = ScrollOffset - 1
            update_view()
            CursorY = 2
            CursorX = #next_str + 1
            DocumentY = DocumentY - 1
            DocumentX = #next_str + 1
            ansi.cursor.move(CursorY, CursorX)
          else
            CursorY = CursorY - 1
            CursorX = #next_str + 1
            DocumentY = DocumentY - 1
            DocumentX = #next_str + 1
            ansi.cursor.move(CursorY, CursorX)
          end
        else
          -- long_str
          move_cursor("UP")
          local current_str = Content[DocumentY].text
          local marked = Content[DocumentY].marked
          show_end_of_long_string(current_str, marked)
        end
      end
    else
      ansi.cursor.backward(1)
      CursorX = CursorX - 1
      DocumentX = DocumentX - 1
    end
    
  elseif direction == "RIGHT" then
    local current_str = Content[DocumentY].text
    local marked = Content[DocumentY].marked
    
    if CursorX >= EditorWidth then
      
      local next_offset = StringOffset + EditorWidth
      
      if next_offset <= #current_str then
        StringOffset = next_offset
        
        ansi.cursor.move(CursorY, 1)
        ansi.cursor.clear_line()
        
        local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
        local highlighted_slice = highlighter.highlight(slice, Language)
        if marked then
          highlighted_slice = mark_str(highlighted_slice)
        end
        io.write(highlighted_slice)
        
        CursorX = 1
        set_long_mark(CursorY, CursorX)
        DocumentX = StringOffset
        ansi.cursor.move(CursorY, CursorX)
      end
    elseif CursorX >= #Content[DocumentY].text + 1 then -- normal line end
      if not Content[DocumentY + 1] then return end
      
      local next_str = Content[DocumentY + 1].text
      
      if CursorY == EditorHeight then
        move_cursor("DOWN")
        return
      end
      
      CursorY = CursorY + 1
      CursorX = 1
      DocumentY = DocumentY + 1
      DocumentX = 1
    elseif DocumentX == #current_str + 1 then   -- long_str end
      if CursorY == EditorHeight then
        move_cursor("DOWN")
        show_document_position()
        return
      end
      
      if StringOffset > 1 then
        ansi.cursor.clear_line()
        local this_str = Content[DocumentY].text
        local this_str_marked = Content[DocumentY].marked
        
        this_str = string.sub(this_str, 1, EditorWidth)
        this_str = highlighter.highlight(this_str, Language)
        
        if this_str_marked then
           this_str = mark_str(this_str)
        end
        
        ansi.cursor.move(CursorY, 1)
        io.write(this_str)
        set_long_mark(CursorY, CursorX)
      end
      
      --StringOffset = StringOffset + EditorWidth
      
      CursorY = CursorY + 1
      CursorX = 1
      DocumentY = DocumentY + 1
      DocumentX = 1
      
      StringOffset = 1
    else
      ansi.cursor.forward(1)
      CursorX = CursorX + 1
      DocumentX = DocumentX + 1
    end
  else
    return
  end
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()

end

-- write down a character to current_str
function write_down(c)
  local b = c:byte()
  if b == 32 then       -- Space
    Input = "" 
    AC_Word = ""
  elseif c:match("[.,;%{%}%[%]%(%) ]") then   -- <:> -> out
    Input = ""
    AC_Word = ""
  else
    Input = Input .. c
  end

  FindAutoComplete()
  
  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true

  show_tab_bar()
  --local current_str = ""
  --local marked = false
  
  if not Content[DocumentY] then
    Content[DocumentY] = { text = "", marked = false }
  end

  local current_str = Content[DocumentY].text or ""
  local marked = Content[DocumentY].marked or false
  
  
  if marked then unset_mark() end
  
  if CursorX == EditorWidth and #Content[DocumentY].text <= EditorWidth + StringOffset then
    current_str = current_str:sub(1, DocumentX - 1) .. c .. current_str:sub(DocumentX)
    Content[DocumentY].text = current_str
    ansi.cursor.clear_line()
    CursorX = CursorX + 1
    DocumentX = DocumentX + 1
    
    --CursorX = CursorX + 1
    ansi.cursor.move(CursorY, 1)
    write_down(" ")     -- Workaround to keep move_cursor("RIGHT") correct
    --StringOffset = StringOffset + EditorWidth
    return
  elseif CursorX == EditorWidth then
    ansi.cursor.clear_line()
  end
  
  current_str = current_str:sub(1, DocumentX - 1) .. c .. current_str:sub(DocumentX)
  Content[DocumentY].text = current_str
  View[CursorY - 1].text = current_str
  ansi.cursor.hide()
  ansi.cursor.clear_line()
  
  ansi.cursor.move(CursorY, 1)
  local is_long = check_long_string(current_str)
  local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
  local highlighted_slice = highlighter.highlight(slice, Language)
  io.write(highlighted_slice)
  
  if is_long then set_long_mark(CursorY, CursorX) end
  move_cursor("RIGHT")
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
  
  if CursorX > #slice + 1 then
    CursorX = #slice + 1
    ansi.cursor.move(CursorY, CursorX)
  end
  
end

-- if you press DEL ...
function do_delete()
  
  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true
  
  show_tab_bar()
  
  local line = Content[DocumentY].text
  local marked = Content[DocumentY].marked
  
  if marked then
    ansi.cursor.clear_line()
    Content[DocumentY].text = ""
    Content[DocumentY].marked = false
    CursorX = 1
    DocumentX = 1
    show_document_position()
    ansi.cursor.move(CursorY, CursorX)
    return
  end
  
  if DocumentX <= #line then
  
    local left = line:sub(1, DocumentX - 1)
    local right = line:sub(DocumentX + 1)
    local new_str = left .. right
    Content[DocumentY].text = new_str
    View[CursorY - 1].text = new_str
  
    ansi.cursor.clear_line()
    ansi.cursor.move(CursorY, 1)
    local is_long = check_long_string(new_str)
    local slice = new_str:sub(StringOffset, StringOffset + EditorWidth - 1)
    local highlighted_slice = highlighter.highlight(slice, Language)
    io.write(highlighted_slice)
    if is_long then set_long_mark(CursorY, CursorX) end
  end
  
  --View[CursorY - 1] = new_str
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()

end

-- press ENTER
function do_enter()
  add_AC_Line()
  Input = ""
  AC_Word = ""
  
  --save_undo_snapshot()
  
  StringOffset = 1
  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true

  show_tab_bar()
  
  local current_str = Content[DocumentY].text

  
  --if CursorY < EditorHeight then                      -- in the View
    local indent = count_whitespaces(current_str)
    
    local left = string.sub(current_str, 1, DocumentX - 1)
    local right = string.sub(current_str, DocumentX)
    local right_whitespaces = count_whitespaces(right) 
    
    Content[DocumentY].text = left
    View[CursorY - 1].text = left
    
    if CursorX ~= 1 then 
      if right_whitespaces > 0 then 
        --indent = count_whitespaces(Content[DocumentY - 1]) 
      end
      right = string.rep(" ", indent) .. right 
    end
    
    table.insert(Content, DocumentY + 1, {text=right, marked=false})
    table.insert(View, CursorY, {text=right, marked=false})
    table.remove(View, #View)
    
    clear_editor()
    
    local old_x, old_y = CursorX, CursorY
    update_view()
    CursorX, CursorY = old_x, old_y
    ansi.cursor.move(CursorY, CursorX)
    
    show_view()
    
    if indent and CursorX ~= 1 then 
      CursorX = indent + 1
      DocumentX = indent + 1
    end
    move_cursor(CursorY, CursorX)
    
    move_cursor("DOWN")
    
end

-- Helper to count the whitespaces on the left of string
function count_whitespaces(str)
  local count = 0
  for i = 1, #str do
    if str:sub(i, i) == " " then 
      count = count + 1
    else
      break
    end
  end
  
  return count
end

-- ------------------
-- Copy / Cut / Paste
-- ------------------
function do_copy()
  Clipboard = {}
  Input = "" 
  
  for i, element in ipairs(Content) do
    if element.marked == true then
      table.insert(Clipboard, {text=element.text, row=i})
    end
  end
  
  local seen = {}
  local unique_clipboard = {}
  
  -- remove doubled entries
  for _, entry in ipairs(Clipboard) do
    if not seen[entry.row] then
      seen[entry.row] = true
      table.insert(unique_clipboard, entry)
    end
  end
  
  Clipboard = unique_clipboard
  
end

function do_cut()
  --save_undo_snapshot()
  
  Clipboard = {}
  StringOffset = 1
  Input = "" 
  
  local cur_x, cur_y = CursorX, CursorY
  local doc_x, doc_y = DocumentX, DocumentY
  
  -- first copy to Clipboard
  for i, element in ipairs(Content) do
    if element.marked == true then
      table.insert(Clipboard, {text=element.text, row=i})
    end
  end
  
  -- then from last to first ... delete in Content
  for i = #Content, 1, -1 do
    if Content[i].marked == true then
      table.remove(Content, i)
    end
  end
  
  cur_x, cur_y = CursorX, CursorY
  doc_x, doc_y = DocumentX, DocumentY
  
  update_view()
  
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = doc_x, doc_y
  
  if DocumentY > #Content then
    set_end()
  end
  
  if DocumentX > #Content[DocumentY].text then
    set_bol()
  end
  
  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true
  
  show_tab_bar()
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
  
end

function do_paste()
  --save_undo_snapshot()
  
  if #Clipboard == 0 then return end
  
  if StringOffset > 1 then set_bol() end
  
  --StringOffset = 1
  
  for i, c in ipairs(Clipboard) do
    table.insert(Content, DocumentY + i - 1, {text=c.text, marked=false})
  end
  cur_x, cur_y = CursorX, CursorY
  doc_x, doc_y = DocumentX, DocumentY
  
  update_view()

  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = doc_x, doc_y

  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true

  show_tab_bar()
  
  --draw_header()
  show_tab_bar()
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
  
  Clipboard = {}
  Input = "" 
  unset_all()
  
end

-- PAGE DOWN
function page_down()
  StringOffset = 1
  Input = "" 
  local max_scroll = math.max(1, #Content - EditorHeight + 2)
  local next_scroll = ScrollOffset + EditorHeight - 1
  
  if next_scroll + EditorHeight - 1 > #Content then
    next_Scroll = max_scroll
  end
  
  ScrollOffset = math.min(next_scroll, max_scroll)
  
  DocumentY = ScrollOffset + CursorY - 2
  DocumentX = 1
  update_view()
  set_bol()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end


-- PAGE UP
function page_up()
  StringOffset = 1
  Input = "" 
  if ScrollOffset == 1 and DocumentY == 1 and DocumentX == 1 then return end
  
  ScrollOffset = math.max(1, ScrollOffset - EditorHeight + 1)
  
  DocumentY = ScrollOffset + CursorY - 2
  DocumentX = 1
  update_view()
  set_bol()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- set to first position in Content
function set_home()
  Input = "" 
  StringOffset = 1
  if DocumentX == 1 and DocumentY == 1 then return end
  ScrollOffset = 1
  DocumentY = 1
  DocumentX = 1
  CursorX = 1
  CursorY = 2
  update_view()
  ansi.cursor.show()
end

-- set to the last position in Content
function set_end()
  Input = "" 
  if DocumentY == #Content and DocumentX == #Content[DocumentY].text + 1 then return end
  ansi.cursor.hide()
  StringOffset = 1
  local page_size = EditorHeight - 1
  local max_top_line = math.max(1, #Content - page_size + 1)

  ScrollOffset = max_top_line
  DocumentY = ScrollOffset
  DocumentX = 1
  update_view()
  
  local last_y = #View + 1
  local last_x = #View[#View] + 1
  
  CursorY = last_y
  
  DocumentY = #Content
  DocumentX = #Content[DocumentY].text + 1
  CursorX = DocumentX
  if #View < EditorHeight and ScrollOffset == 1 then  -- 
    CursorY = DocumentY + 1
  end
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- Helper to show the end of a long string in the View
function show_end_of_long_string(str, marked)
  local next_offset = StringOffset + EditorWidth
      
  while next_offset <= #str do
    next_offset = StringOffset + EditorWidth
    StringOffset = next_offset
  end
    
  StringOffset = StringOffset - EditorWidth
    
  ansi.cursor.clear_line()
  set_long_mark(CursorY, CursorX)
  ansi.cursor.move(CursorY , 1)
    
  local slice = str:sub(StringOffset, StringOffset + EditorWidth - 1)
        
  local highlighted_slice = highlighter.highlight(slice, Language)
  
  if marked then
    highlighted_slice = mark_str(highlighted_slice)
  end
  
  io.write(highlighted_slice)
  
  --View[CursorY - 1].text = slice

  CursorX = #slice + 1
  set_long_mark(CursorY, CursorX)
  DocumentX = StringOffset + #slice 
  ansi.cursor.move(CursorY, CursorX)
end

-- set at end of current line
function set_eol()
  Input = "" 
  local current_str = Content[DocumentY].text
  local marked = Content[DocumentY].marked
  local is_long = check_long_string(current_str)
  
  if not is_long then
    CursorX, DocumentX = #current_str + 1, #current_str + 1
  else    -- is_long
    show_end_of_long_string(current_str, marked)
  end
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- set to begin of current line
function set_bol()
  Input = "" 
  local current_str = Content[DocumentY].text
  local marked = Content[DocumentY].marked
  local is_long = check_long_string(current_str)
  
  if not is_long then
    CursorX, DocumentX = 1, 1
  else                -- is_long
    StringOffset = 1
    ansi.cursor.clear_line()
    set_long_mark(CursorY, CursorX)
    ansi.cursor.move(CursorY , 1)
    
    local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
        
    local highlighted_slice = highlighter.highlight(slice, Language)
    if marked then
      highlighted_slice = mark_str(highlighted_slice)
    end
    io.write(highlighted_slice)
    
    CursorX, DocumentX = 1, 1
    
  end
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- set mark at current line
function set_mark()
  Input = "" 
  --save_undo_snapshot()
  
  local current_str = Content[DocumentY].text
  Content[DocumentY].marked = true
  
  local cur_x, cur_y = CursorX, CursorY
  local cur_doc_x, cur_doc_y = DocumentX, DocumentY
  
  local is_long = check_long_string(current_str)
  local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
  local h_slice = highlighter.highlight(slice, Language)
  local new_str = ansi.bg.blue .. ansi.fg.white .. h_slice .. ansi.reset
  ansi.cursor.move(CursorY, 1)
  io.write(new_str)

  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y  

  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
end

-- unset the mark at current line
function unset_mark()
  Input = "" 
  --save_undo_snapshot()
  
  local current_str = Content[DocumentY].text
  Content[DocumentY].marked = false
  
  local cur_x, cur_y = CursorX, CursorY
  local cur_doc_x, cur_doc_y = DocumentX, DocumentY
  
  local is_long = check_long_string(current_str)
  local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
  local h_slice = highlighter.highlight(slice, Language)
  ansi.cursor.move(CursorY, 1)
  io.write(h_slice)
  
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y
    
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
end

-- Helper
function mark_str(str)
  local marked_str = ansi.bg.blue .. ansi.fg.white .. str .. ansi.reset
  
  return marked_str
end

-- unset all marks -- > if you press CTRL + U
function unset_all()
  Input = "" 
  for _, entry in ipairs(Content) do
    entry.marked = false
  end
  
  local cur_x, cur_y = CursorX, CursorY
  local cur_doc_x, cur_doc_y = DocumentX, DocumentY
  local cur_stringoffset = StringOffset
  
  Clipboard = {}
  
  if StringOffset <= 1 then    -- normal
    ansi.cursor.hide()
    
    update_view()

    CursorX, CursorY = cur_x, cur_y
  else                        -- in long str with StringOffset
    ansi.cursor.hide()
    local line = Content[DocumentY].text
    Content[DocumentY].marked = false
    local current_slice = line:sub(StringOffset, StringOffset + EditorWidth - 1)
    current_slice = highlighter.highlight(current_slice, Language)
    ansi.cursor.move(CursorY, 1)
    ansi.cursor.clear_line()
    io.write(current_slice)
    
    DocumentX = cur_doc_x
    DocumentY = cur_doc_y
    CursorX = cur_x
    CursorY = cur_y
  end
  

  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- Tab
function do_tab()
  if AC_Word == "" or not AC_Word then
    -- normal Tab
    for i = 1, TabWidth do
      write_down(" ")
    end
    
    return
  end
  
  -- insert AC-Complete Word if ready
  local current_str = Content[DocumentY].text or ""
  
  local rest_word = AC_Word:sub(#Input + 1)
  
    -- Cursor position 
  local pos = math.max(1, math.min(CursorX, #current_str + 1))

  -- Text left / right from Cursor 
  local left  = current_str:sub(1, pos - 1)
  local right = current_str:sub(pos)

  -- insert word
  Content[DocumentY].text = left .. rest_word .. right

  -- set Cursor after
  CursorX = pos + #rest_word

  -- reset Autocomplete
  Input = ""
  AC_Word = ""
  DocumentX = DocumentX + #rest_word
  CursorX = pos + #rest_word
  update_view()
  return
end

-- Backspace
function do_backspace()
  Input = "" 
  unset_mark()
  Modified = true
  local tab = Tabs:getActive()
  tab.modified = true
  
  show_tab_bar()
  
  local line = Content[DocumentY].text
  
  -- long string next view: last position ... do_backspace !
  if DocumentX == StringOffset and StringOffset > 1 then
        if StringOffset > 1 then
          StringOffset = math.max(1, StringOffset - EditorWidth)
        end
        
        ansi.cursor.move(CursorY, 1)
        ansi.cursor.clear_line()
        local slice = line:sub(StringOffset, StringOffset + EditorWidth - 1)
        local show_slice = highlighter.highlight(slice, Language)
        
        io.write(show_slice)
        
        CursorX = EditorWidth
        DocumentX = StringOffset + EditorWidth - 1
        ansi.cursor.move(CursorY, CursorX)
        do_delete()
        return
  end
  
  if DocumentX > 1 then
    local can_do_tabwidth_delete = false
    
    -- character left from cursor
    local left = line:sub(1, DocumentX - 2)
    
    -- character on the left are only whitespaces
    if left:match("^%s*$") then
      local beforeCursor = line:sub(1, DocumentX - 1)
      local whitespaces = beforeCursor:match("(%s*)$") or ""
      if #left >= TabWidth - 1 then
        if DocumentX >= TabWidth - 1 and #whitespaces > 0 then
          local r = line:sub(DocumentX)
          if #r >= 1 then
            can_do_tabwidth_delete = false
          else
            can_do_tabwidth_delete = true
            left = line:sub(1, DocumentX - 2 - (TabWidth - 1))   -- !
          end
        end
      end
    end
    
    -- character right from cursor
    local right = line:sub(DocumentX)
    local new_str = left .. right
    
    Content[DocumentY].text = new_str
    View[CursorY - 1].text = new_str
    
    if can_do_tabwidth_delete then
      CursorX = CursorX - 1 - (TabWidth - 1)
      DocumentX = DocumentX - 1 - (TabWidth - 1)
    else
      CursorX = CursorX - 1
      DocumentX = DocumentX - 1
    end
    -- clear line and write down the new Content
    ansi.cursor.clear_line()
    ansi.cursor.move(CursorY, 1)
    local is_long = check_long_string(new_str)
    local slice = new_str:sub(StringOffset, StringOffset + EditorWidth - 1)
    local highlighted_slice = highlighter.highlight(slice, Language)
    io.write(highlighted_slice)
    if is_long then set_long_mark(CursorY, CursorX) end
    ansi.cursor.move(CursorY, CursorX)
    
    
  elseif DocumentX == 1 then    --left side end ... do_backspace
    
    local old_x = CursorX
    local old_y = CursorY
    if not Content[DocumentY - 1] then return end
    
    local str_above = Content[DocumentY - 1].text
    local right = line:sub(DocumentX)
    local new_str = str_above .. right
    
    if DocumentY == #Content then
      if #right == 0 then     -- last line in Content -> right is 0 then
        table.remove(Content, DocumentY)
        update_view()
        set_end()
        set_eol()
        return
      else            -- very last line in Content -> some right str -> make new above
        move_cursor("UP")
        table.remove(Content, #Content)
        table.remove(Content, DocumentY)
        table.insert(Content, DocumentY, {text=new_str, marked=false})
        update_view()
        set_end()
        --set_eol()
        return
      end
    else
    -- delete current line in Content
      table.remove(Content, DocumentY - 1)
      table.insert(Content, DocumentY - 1, {text=new_str, marked=false})
      table.remove(Content, DocumentY)
    end
    update_view()
    
    CursorX = old_x 
    CursorY = old_y 
    ansi.cursor.move(CursorY, CursorX)
    move_cursor("UP")
    
    if not Content[DocumentY] then return end
    local current_str = Content[DocumentY].text
    ansi.cursor.move(CursorY, #str_above + 1)
    DocumentX = #str_above + 1
    CursorX = #str_above + 1
    
  end
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  ansi.cursor.show()
end

-- The DeepCopy function to Copy Content {} and View {} which both tables 
-- have tables in it
function deep_copy(original, copies)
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

-- for future ideas -> make a snapshot of current state
function make_snapshot()
  Snapshot = {}
  push_snapshot(Snapshot, create_snapshot(), 1)
end

-- restore Snapshot
function restore_saved_snapshot()
  if #Snapshot == 0 then return end
  local snapshot = Snapshot[1]   --
  restore_snapshot(snapshot)
  cur_x, cur_y = CursorX, CursorY
  cur_doc_x, cur_doc_y = DocumentX, DocumentY
  
  ansi.cursor.hide()
  clear_editor()
  update_view()
  
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y
    
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)

  repair_view()
  ansi.cursor.show()
end
-- ------------------------------------------------------


-- create a table of the current Content and View (create snapshot)
function create_snapshot()
  return {
    Content = deep_copy(Content),
    View = deep_copy(View),
    
    DocumentX = DocumentX,
    DocumentY = DocumentY,
    
    CursorX = CursorX,
    CursorY = CursorY,
    
    StringOffset = StringOffset,
    ScrollOffset = ScrollOffset
  }
end

-- restore snapshot
function restore_snapshot(snapshot)
  --if Snapshot == nil or {} then return end
  Content = deep_copy(snapshot.Content)
  View = deep_copy(snapshot.View)

  DocumentX = snapshot.DocumentX
  DocumentY = snapshot.DocumentY
  
  CursorX = snapshot.CursorX
  CursorY = snapshot.CursorY
  
  StringOffset = snapshot.StringOffset
  ScrollOffset = snapshot.ScrollOffset
  
end

-- stack .. push a snapshot from table: UndoStack or RedoStack
function push_snapshot(stack, snapshot, limit)
  table.insert(stack, snapshot)
  
  -- remove oldest
  if #stack > limit then 
    table.remove(stack, 1)
  end
end

-- to call if something changes: write_down(c)  cut  copy  paste  mark etc
function save_undo_snapshot()
  push_snapshot(UndoStack, create_snapshot(), MAX_UNDO)
  RedoStack = {}
end

-- CTRL + Z -> Undo
function Undo()
  Input = "" 
  if #UndoStack == 0  then return end
  ansi.cursor.hide()
  
  -- save current Redo
  push_snapshot(RedoStack, create_snapshot(), MAX_UNDO)
  
  -- get last Undo
  local snapshot = table.remove(UndoStack)
  
  -- restore the snapshot
  restore_snapshot(snapshot)
  
  cur_x, cur_y = CursorX, CursorY
  cur_doc_x, cur_doc_y = DocumentX, DocumentY
  

  clear_editor()
  update_view()
  
  
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y
  Clipboard = {}
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)
  
  repair_view()
  ansi.cursor.show()
end

-- CTRL + Y -> Redo
function Redo()
  Input = "" 
  if #RedoStack == 0 then return end
  
  ansi.cursor.hide()
  
  -- save current Undo
  push_snapshot(UndoStack, create_snapshot(), MAX_UNDO)
  
  -- get last Redo
  local snapshot = table.remove(RedoStack)
  
  -- restore the snapshot
  restore_snapshot(snapshot)
  
  cur_x, cur_y = CursorX, CursorY
  cur_doc_x, cur_doc_y = DocumentX, DocumentY
  

  clear_editor()
  update_view()

  
  CursorX, CursorY = cur_x, cur_y
  DocumentX, DocumentY = cur_doc_x, cur_doc_y
  
  show_document_position()
  ansi.cursor.move(CursorY, CursorX)

  repair_view()
  ansi.cursor.show()
end

-- Helper to correct the view in Undo or Redo in action
function repair_view()
  -- if you change something in long_string; StringOffset > 1 :)
  -- special case if UNDO / REDO
  if StringOffset > 1 and DocumentX > EditorWidth then
    
    local current_str = View[CursorY - 1].text
    local is_long = check_long_string(current_str)
    local marked = View[CursorY - 1].marked
    
    ansi.cursor.hide()
    ansi.cursor.clear_line()
    ansi.cursor.move(CursorY, 1)
  
    local slice = current_str:sub(StringOffset, StringOffset + EditorWidth - 1)
    local highlighted_slice = highlighter.highlight(slice, Language)
    
    io.write(highlighted_slice)
    if is_long then set_long_mark(CursorY, CursorX) end
    if marked then set_mark() end
    ansi.cursor.move(CursorY, CursorX)
  else
   return
   --ansi.cursor.show()
  end
end

-- ---------------------------------------------

--
-- Dialog
--

-- ---------------------------------------------
function draw_dialog(ratio, title)
  ratio = ratio or 2
  title = title or ""
  
  local width = math.floor(EditorWidth / ratio)
  local height = EditorHeight - 2
  
  local x = 2
  local y = 2
  
  ansi.cursor.move(y, x)
  -- upper
  io.write(" " .. string.rep("_", width - 2 - #title - 1) .. title .. "_ ")
  -- inner
  for row = 1, height - 2 do
    ansi.cursor.move(y + row, x)
    io.write("|" .. string.rep(" ", width - 2) .. "|")
  end
  -- down
  ansi.cursor.move(y + height - 1, x)
  io.write("|" .. string.rep("_", width - 2) .. "|")
  io.flush()
  
  return {
    x = x + 1,
    y = y + 1,
    width = width - 2,
    height = height - 2,
    chars = (width - 2) * (height - 2),
    line_length = width - 2
  }
  
end

-- ----------------------------------------

--
-- Autocomplete
--


-- 1. Get Content
function build_AC_List(Content)
    
    local Words = {}
    
    if Language then
      for word in pairs(highlighter.get_keywords(Language)) do
        Words[word] = true
      end
      
      for word in pairs(highlighter.get_globals(Language)) do
        Words[word] = true
      end
    end
    
    for _, Line in ipairs(Content) do

        local Text = Line.text or ""

        Text = Text:gsub("[%(%){%}%[%]]", " ")
        Text = Text:gsub("[.,;:!?\"'`…%-–—]", " ")

        for Word in Text:gmatch("%S+") do
            if #Word > 3 then
                Words[Word] = true
            end
        end
    end

    AC_List = {}

    for Word in pairs(Words) do
        table.insert(AC_List, Word)
    end

    table.sort(AC_List)

    return AC_List
end


-- current_line update if [ENTER]
function add_AC_Line()
    build_AC_List(Content)
    AC_List = AC_List or {}

    if not Content or not Content[DocumentY] then
        return
    end

    local current_line = Content[DocumentY].text or ""

    current_line = current_line:gsub("[%(%){%}%[%]]", " ")
    current_line = current_line:gsub("[.,;:!?\"'`…%-–—]", " ")

    for Word in current_line:gmatch("%S+") do
        if #Word > 3 then
            table.insert(AC_List, Word)
        end
    end

    -- delete Duplicates 
    local Unique = {}
    local CleanList = {}

    for _, Word in ipairs(AC_List) do
        if type(Word) == "string" and not Unique[Word] then
            Unique[Word] = true
            table.insert(CleanList, Word)
        end
    end

    AC_List = CleanList
    table.sort(AC_List)

end


-- 3. Autocomplete
function FindAutoComplete()
    for i, v in ipairs(AC_List) do
      if type(v) ~= "string" then
        print("Error AC_List:", i, v, type(v))
      end
    end
    
    
    AC_Word = ""

    if #Input < 3 then
        return
    end

    for _, Word in ipairs(AC_List) do

        if Word:sub(1, #Input):lower() == Input:lower() then
            AC_Word = Word
            return AC_Word
        end

    end

    return AC_Word
end



-- ----------------------------------------
--
-- Open file dialog
--

function make_openfile_dialog(path)
  Path = path or CWD
  ansi.cursor.hide()
  Screen = 2
  local dialog = draw_dialog(3, "Open File")

  Dir = {}
  Selected_item = 1
  DirOffset = 1
  dialog_x = dialog.x
  dialog_y = dialog.y
  limit_width = dialog.width
  limit_height = dialog.height
  line_limit = dialog.line_length
  
  Dir = get_directory(Path)
  Dir = set_dir_mark(Selected_item, Dir)
  
  draw_header(Path)
  
  draw_footer("[CTRL+C] - Exit    [UP] / [DOWN] - Move    [CTRL+N] - New")
  
  show_directory(Dir, dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limit_width, limit_height, offset
  
end

function clear()
  draw_dialog(3, "Open File")
end

function get_directory(path)
  dir = {}
  local success = pcall(lfs.dir, path)
  
  if not success then 
    path = one_path_up(path)
    Path = path
  end
  
  for file in lfs.dir(path) do
    if file ~= "." then
      local attr = lfs.attributes(path .. "/" .. file)
      if attr.mode == "directory" then
        table.insert(dir, {text = file, marked = false, attr = "directory"})
      elseif attr.mode == "file" then
        table.insert(dir, {text = file, marked = false, attr = "file"})
      end
    end
  end
  
  table.sort(dir, function(a, b) 
    if a.attr == "directory" and b.attr ~= "directory" then
      return true
    elseif a.attr ~="directory" and b.attr == "directory" then
      return false
    end
    
    return a.text:lower() < b.text:lower() 
    end
  )
  
  return dir
end

function show_directory(dir, x, y, limit_width, limit_height, offset)
  x = x or 1
  y = y or 1
  limit_width = limit_width or 80
  limit_height = limit_height or 24
  offset = offset or 1
  
  local start_index = offset
  local end_index = math.min(#dir, offset + limit_height - 1)
  
  for i = start_index, end_index do
    local item = dir[i]
    ansi.cursor.move(y, x)
  
    if #item.text > limit_width then
      item.text = item.text:sub(1, limit_width)
    end
    
    if item.attr == "directory" then
      if not item.marked then
        io.write(ansi.fg.yellow .. item.text .. ansi.reset, "\n")
      else
        io.write(ansi.bg.green .. ansi.fg.yellow .. item.text .. ansi.reset, "\n")
      end
    elseif item.attr == "file" then
      if not item.marked then
        io.write(ansi.fg.bright_white .. item.text .. ansi.reset, "\n")
      else
        io.write(ansi.bg.green .. ansi.fg.bright_white .. item.text .. ansi.reset, "\n")
      end
    end
    x = x
    y = y + 1
  end
  
end

function set_dir_mark(pos, dir)
  if pos >= #dir then
    pos = #dir
  elseif pos <= 1 then
    pos = 1
  end
  
  dir[pos].marked = true
  
  return dir
end

function unset_dir_mark(dir)
  for _, item in ipairs(dir) do
    item.marked = false
  end
  
  return dir
end

function one_path_up(path)
  Path = path
  if not path:find("/") then return end
  
  path = path:gsub("[^/]+/?$", "")
  draw_header(path)
  return path
end

function to_another_path(path, another_path)
  path = path .. another_path .. "/"
  draw_header(path)
  return path
end

function select_file(selected_item)
  --Tabs:saveState(Tabs:getActive())
  
  item = {text = Dir[selected_item].text,
          marked = Dir[selected_item].marked,
          attr = Dir[selected_item].attr
         }
  if item.text == ".." and item.attr == "directory" then
    clear()
    Path = one_path_up(Path)
    Dir = get_directory(Path)
    Selected_item = 1
    DirOffset = 1
    Dir = set_dir_mark(Selected_item, Dir)
    show_directory(Dir, dialog_x, dialog_y, limit_width, limit_height, DirOffset)
  elseif item.text ~= ".." and item.attr == "directory" then
    clear()
    Path = to_another_path(Path, item.text)
    Dir = get_directory(Path)
    Selected_item = 1
    DirOffset = 1
    Dir = set_dir_mark(Selected_item, Dir)
    show_directory(Dir, dialog_x, dialog_y, limit_width, limit_height, DirOffset)
  elseif item.attr == "file" then
    Dir = get_directory(Path)       -- text is gsub'd small EditorView
    filename = Path .. Dir[Selected_item].text

    if is_binary(filename) then
      err = "Binary File -> Cannot Open This File\n"
      make_dialog(err, "Error")
      err = nil
      return
    end
    
    Tabs:new(filename)
    Content, err = load_file(filename)
    
    if err then
      err = "Cannot Open This File\n"
      make_dialog(err, "Error")
      err = nil
      return
    end
    
    build_AC_List(Content)
    set(true)
    update_view()
    Tabs:saveState(Tabs:getActive())
    TabWidth = highlighter.get_tabwidth(Language)
    show_document_position()
    draw_footer()    

    show_tab_bar()
  
  end

end

function reset_openfile_dialog()
  Screen = 1
  --Path = CWD
  Dir = {}
  Selected_item = 1
  DirOffset = 1
  limit_width = TerminalX
  limit_height = TerminalY
  line_limit = EditorWidth

  draw_header()
  show_tab_bar()
  draw_footer()
  ansi.cursor.show()
end

--
function do_file_delete()
  item = {text = Dir[Selected_item].text,
          marked = Dir[Selected_item].marked,
          attr = Dir[Selected_item].attr
         }
         
  local sel_item = Path .. item.text
  
  if item.attr == "file" then
    local ok, err = os.remove(sel_item)
    if not ok then
      make_dialog(err, "Error")
      return
    end
    
    close_tab_by_filename(sel_item)
      
    if lfs.attributes(Path) == nil then Path = one_path_up(Path) end
    
    reset_dialog(Path)
    
  elseif item.attr == "directory" then
    if item.text == ".." then return end
    
    delete_folder(sel_item)
    local current_folder = sel_item .. "/"
    
    close_tab_by_path(current_folder)
    
    if lfs.attributes(Path) == nil then Path = one_path_up(Path) end

    reset_dialog(Path)

  end
    
end

function close_tab_by_filename(filename)
  local tabList = Tabs:list()
  
  for i = #tabList, 1, -1 do
    if tabList[i].filename == filename then
      if Tabs:count() == 1 then do_new_tab() end 
      Tabs:close(i)
    end
  end
  
end

function close_tab_by_path(path)
  local tabList = Tabs:list()
  
  for i = #tabList, 1, -1 do
    if tabList[i].path == path then
      if Tabs:count() == 1 then 
        Screen = 1
        reset_dialog()
        reset_openfile_dialog()
        ansi.screen.clear_screen()
        raw_mode.raw(false)
        os.exit(1)
        return
      else  
        Tabs:close(i)
      end
    end
  end
  
  
end
function delete_folder(path)
  for file in lfs.dir(path) do
    if file ~= "." and file ~= ".." then
      local full_path = path .. "/" .. file
      local attr = lfs.attributes(full_path)
      
      if attr.mode == "directory" then
        delete_folder(full_path)
      else
        local ok, err = os.remove(full_path)
        if not ok then
          make_dialog(err, "Error")
          return
        end
      end
    end
  end
  lfs.rmdir(path)
end

-- ----------------------------------------------

-- ----------------------------------------------
-- select_lang Dialog
--

function make_select_lang_dialog()
  make_snapshot()
  ansi.cursor.hide()
  Screen = 9
  local dialog = draw_dialog(3, "Select Language")

  Selected_item = 1
  LangOffset = 1
  dialog_x = dialog.x
  dialog_y = dialog.y
  limit_width = dialog.width
  limit_height = dialog.height
  line_limit = dialog.line_length
  
  L = {
    { text = "None", marked = true},
    { text = "C", marked = false},
    { text = "CPP", marked = false},
    { text = "Lua", marked = false},
    { text = "Python", marked = false},
    { text = "Ruby", marked = false},
    { text = "Rust", marked = false},
    { text = "Pascal", marked = false}
  }
  
  L = set_dir_mark(Selected_item, L)
  
  draw_footer("[CTRL+C] - Exit    [UP] / [DOWN] - Move    [ENTER] - Select")
  
  show_languages(L, dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limit_width, limit_height, offset
  
end

function show_languages(L, x, y, limit_width, limit_height, offset)
  x = x or 1
  y = y or 1
  limit_width = limit_width or 80
  limit_height = limit_height or 24
  offset = offset or 1
  
  local start_index = offset
  local end_index = math.min(#L, offset + limit_height - 1)
  
  for i = start_index, end_index do
    local item = L[i]
    ansi.cursor.move(y, x)
  
    if #item.text > limit_width then
      item.text = item.text:sub(1, limit_width)
    end
    
    if not item.marked then
      io.write(ansi.fg.yellow .. item.text .. ansi.reset, "\n")
    else
      io.write(ansi.bg.green .. ansi.fg.yellow .. item.text .. ansi.reset, "\n")
    end
    
    x = x
    y = y + 1
  end
end

function dialog2_key(key)
  if key == "UP" then
    Selected_item = math.max(1, Selected_item - 1)
  elseif key == "DOWN" then
    Selected_item = math.min(#L, Selected_item + 1)
  elseif key == "PAGE_UP" then
    Selected_item = math.max(1, Selected_item - limit_height)
  elseif key == "PAGE_DOWN" then
    Selected_item = math.min(#L, Selected_item + limit_height)
  end
  
  local max_offset = math.max(1, #L - limit_height + 1)
  if Selected_item < LangOffset then 
    LangOffset = Selected_item
  elseif Selected_item >= LangOffset + limit_height then
    LangOffset = Selected_item - limit_height +1
  end
  
  LangOffset = math.max(1, math.min(LangOffset, max_offset))
  
  L = unset_lang_mark(L)
  L = set_dir_mark(Selected_item, L)
  clear_lang()
  show_languages(L, dialog_x, dialog_y, limit_width, limit_height, DirOffset)
end


function set_lang_mark(pos, lang)
  if pos >= #lang then
    pos = #lang
  elseif pos <= 1 then
    pos = 1
  end
  
  lang[pos].marked = true
  
  return lang
end

function unset_lang_mark(lang)
  for _, item in ipairs(lang) do
    item.marked = false
  end
  
  return lang
end

function clear_lang()
  draw_dialog(3, "Select Language")
end

function select_lang()
  local pos = Selected_item
  local lang = L[pos].text:lower()
  Language = lang
  TabWidth = highlighter.get_tabwidth(Language)
  build_AC_List(Content)
  reset_select_lang_dialog()
end 

function reset_select_lang_dialog()
  clear_editor()
  Screen = 1
  L = nil
  Selected_item = 1
  LangOffset = 1
  limit_width = TerminalX
  limit_height = TerminalY
  line_limit = EditorWidth

  draw_header()
  show_tab_bar()
  draw_footer()
  restore_saved_snapshot()
  ansi.cursor.show()
end

-- ----------------------------------------------
-- Input
-- 

function make_input_folder_dialog()
  i_put = ""
  Screen = 4
  draw_footer("[CTRL+C] - Exit    [/..] - Folder    [...] - File    [ENTER] - Create")
  ansi.cursor.move(TerminalY - 1 ,1)
  ansi.cursor.clear_line()
  ansi.cursor.move(TerminalY - 1 , 2)
  io.write("> " .. i_put)
  ansi.cursor.show()
end

function insert_c(c)
  i_put = i_put .. c
  ansi.cursor.clear_line()
  ansi.cursor.move(TerminalY - 1, 2)
  io.write("> " .. i_put)
end

function del_c(c)
  i_put = i_put:sub(1, -2)
  --local line = Path .. i_put
  ansi.cursor.clear_line()
  ansi.cursor.move(TerminalY - 1, 2)
  io.write("> " .. i_put)
end

function make_input_folder()
  if i_put:sub(1, 1) == "/" then
    i_put = i_put:sub(2)
    local path = Path .. i_put
    local ok, err = os.execute('mkdir -p "' .. path.. '"')
    if not ok then
      make_dialog(err, "Error")
      return
    end
  else
    f_name = Path .. i_put
    local f, err = io.open(f_name, "a")
    if not f then
      make_dialog(err, "Error")
      return
    else
      f:close()
      reset_input(Path)
    end
  end
  reset_input(Path)
end


function reset_input(path)
  i_put = ""
  Input = "" 
  path = path or CWD
  Path = path
  i_put = nil
  show_document_position()
  Screen = 2
  make_openfile_dialog(Path)
end

-- ---------------------------------------------

--
-- Compiler String Dialog --- [F8]
--

-- uses function del_c(c) and function inser_c(c) from Input

function make_compiler_string_dialog()
  if Language == "none" or filename == "noname" then return end
  
  i_put = command[Language] .. " "
  Screen = 8
  --
  make_snapshot()
  ansi.cursor.hide()

  draw_header(Filename)
  draw_footer("[%s] - 1 = Filename / 2 = Executable    [CTRL+C] - Abort    [ENTER] - Do ")
  
  --show_dialog("", dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limt_width, limit_height, offset
  
  --
  ansi.cursor.move(TerminalY - 1 , 1)
  ansi.cursor.clear_line()
  ansi.cursor.move(TerminalY - 1 , 2)
  io.write("> " .. i_put)
  ansi.cursor.show()
end

function reset_compiler_string()
  i_put = "" 
  Input = ""
  restore_saved_snapshot()
  Screen  = 1
  show_tab_bar()
  draw_footer()
  ansi.cursor.show()
end

function do_compiler_string()
  save_file(Filename)
  
  local ok, result = pcall(function() do_compiler() end)
  
  if not ok then
    make_dialog(result, "Error")
    ansi.cursor.hide()
    local key = read_key()
  end
  
  Screen = 1
  reset_compiler_string()
  
end

function do_compiler()

  local filename = Filename
  local executable = filename:gsub("%.[^./]+$", "")  -- file without .xxx
  local _, count = i_put:gsub("%%s", "")
  
  if count == 0 then 
    return
  elseif count == 1 then
    local c = string.format(i_put, shell_quote(filename))
    local ok, exit_type, exit_code = terminal_execute(c)
  elseif count == 2 then
    local c = string.format(i_put, shell_quote(filename), shell_quote(executable))
    local ok, exit_type, exit_code = terminal_execute(c, true)
  end
  
  if not ok then
    reset_compiler_string()
  end
  
  reset_compiler_string()
end


-- ---------------------------------------------

--
-- Save As Dialog
--

-- uses function del_c(c) and function inser_c(c) from Input

function make_save_as_dialog()
  i_put = ""
  Screen = 6
  --
  make_snapshot()
  ansi.cursor.hide()
  local dialog = draw_dialog(2, "Save As")  
  local dialog_x = dialog.x
  local dialog_y = dialog.y
  local limit_width = dialog.width
  local limit_height = dialog.height
  local line_limit = dialog.line_length
  
  draw_header(Path)
  draw_footer("[CTRL+C] - Abort    [CTRL+S] / [ENTER] - Save")
  
  show_dialog("", dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limt_width, limit_height, offset
  
  --
  ansi.cursor.move(TerminalY - 1 ,1)
  ansi.cursor.clear_line()
  ansi.cursor.move(TerminalY - 1 , 2)
  io.write("> " .. i_put)
  ansi.cursor.show()
end

function save_as_file()
  local p = normalize_path(Path)
  local complete_filename = p .. i_put
  
  if i_put == "" then
    reset_save_as_dialog("noname")
    return
  end
  
  Filename = complete_filename
  Modified = true
  save_file(Filename)
  
  local file_extension = Filename:match("%.([^%.]+)$")
  local result = Extensions[file_extension] or "none"
  if result then
    Language = result
    TabWidth = highlighter.get_tabwidth(Language)
  else
    Language = "none"
    TabWidth = 2
  end
  build_AC_List(Content)
  
  local tab = Tabs:getActive()
  tab.modified = false
  tab.filename = file
  tab.title = Filename:match("([^/]+)$")
  reset_save_as_dialog(Filename)
end

function reset_save_as_dialog(file)
  i_put = "" 
  Input = ""
  file = file or "noname"
  restore_saved_snapshot()
  Screen  = 1
  Filename = file
  show_tab_bar()
  draw_footer()
  --
end

-- ---------------------------------------------

-- ---------------------------------------------
--
-- Delete Dialog
-- 

function make_delete_dialog()
  Screen = 7
  draw_footer("[CTRL+C] - Abort    [ENTER] / [DEL] - Delete")
  ansi.cursor.hide()
  
  local dialog = draw_dialog(3, "Delete")  
  local dialog_x = dialog.x
  local dialog_y = dialog.y
  local limit_width = dialog.width
  local limit_height = dialog.height
  local line_limit = dialog.line_length
  show_dialog("Delete ?", dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
  
end

function reset_delete_dialog()
  path = path or CWD
  Path = path
  i_put = nil
  show_document_position()
  Screen = 2
  make_openfile_dialog(Path)
end

-- ----------------------------------------------

-- ----------------------------------------------
--
-- Error / Message  -> Dialog
--

function make_modified_dialog(str, title)
  Screen = 5
  make_snapshot()
  ansi.cursor.hide()
  local dialog = draw_dialog(2, title)  
  local dialog_x = dialog.x
  local dialog_y = dialog.y
  local limit_width = dialog.width
  local limit_height = dialog.height
  local line_limit = dialog.line_length
  
  
  draw_footer("[CTRL+C] - Abort    [CTRL+Q] - Close Tab    [CTRL+S] - Save")
  
  show_dialog(str, dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limt_width, limit_height, offset
end

function reset_modified_dialog()
  Screen = 1
  restore_saved_snapshot()
  draw_header()
  show_tab_bar()
  draw_footer()
  ansi.cursor.show()
end

function make_dialog(str, title)
  Screen = 3
  local dialog = draw_dialog(2, title)  
  make_snapshot()       -- -> fill Snapshot
  local dialog_x = dialog.x
  local dialog_y = dialog.y
  local limit_width = dialog.width
  local limit_height = dialog.height
  local line_limit = dialog.line_length
  
  
  draw_footer("[CTRL+C] / [ENTER] - Exit")
  
  show_dialog(str, dialog_x, dialog_y, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limt_width, limit_height, offset


end

function show_dialog(str, x, y, limit_width, limit_height, offset)
  str = str or ""
  x = x or 1
  y = y or 1
  limit_width = limit_width or 80
  limit_height = limit_height or 24
  offset = offset or 1
  
  if #str > limit_width then 
    str = string.sub(str, 1, limit_width)
  end
  
  ansi.cursor.move(y, x)
  io.write(str)
  
end

function reset_dialog(path)

  if Filename == "noname" then
    ansi.screen.clear_screen()
    make_snapshot()
  end
  
  restore_saved_snapshot()
  --draw_header()
  show_tab_bar()
  draw_footer()
  make_openfile_dialog(Path)
  --
end

-- ---------------------------------------------
-- ---------------------------------------------


function normalize_path(path)
  -- if ARGV[1]: open with correct path the user puts 
  if not path or path == "" then return nil end
  
  local home = os.getenv("HOME")
  
  if path == "~" then
    return home
  elseif path:sub(1, 2) == "~/" then
    return home .. path:sub(2)
  end
  
  -- absolut
  if path :sub(1,1) == "/" then
    return path
  end
  
  -- relative
  if path:find("/", 1, true) then
    local cwd = io.popen("pwd"):read("*1")
    return cwd .. "/" .. path
  end
  
  return path
end

function do_new()
  Input = "" 
  if Path == nil then Path = CWD end
  clear_editor()
  Tabs:init(Filename)
  Screen = 1
  Content = {{text = "", marked = false}} 
  Filename = "noname" 
  DocumentX, DocumentY = 1, 1 
  UndoStack = {}
  RedoStack = {}
  build_AC_List(Content)
  
end

function do_new_tab()
  Input = "" 
  Tabs:new("noname")
  Content = {{text = "", marked = false}} 
  set(true)
  update_view()

  show_document_position()
  draw_header()
  draw_footer()    
  Screen = 1
  build_AC_List(Content)
  show_tab_bar()
end


function handle_key(key, value)
  local action
  
  if Screen == 1 then                   -- Editor
    action = keymap_main[key]
  elseif Screen == 2 then               -- Filebrowser
    action = keymap_dialog[key]
  elseif Screen == 3 then               -- Errormessage
    action = keymap_error[key]
  elseif Screen == 4 then               -- Input to New File/Folder
    action = keymap_input_folder[key]
  elseif Screen == 5 then               -- Modified Dialog
    action = keymap_modified[key]
  elseif Screen == 6 then               -- Save As
    action = keymap_saveas[key]
  elseif Screen == 7 then               -- Delete_dialog
    action = keymap_delete_dialog[key]
  elseif Screen == 8 then               -- F5 in native compiled lang...
    action = keymap_compiler_string[key]
  elseif Screen == 9 then
    action = keymap_select_lang_dialog[key]
  end
  
  if action then
    action(value)
  end
end

function read_key()
  local c = io.read(1)
  if not c then return end
  
  local b = c:byte()
  
  if b == 17 then       -- CTRL+Q
    return "CTRL_Q"
  elseif b == 3 then
    return "CTRL_C"
  elseif b == 8 then
    return "CTRL_H"
  elseif b == 9 then
    return "TAB"
  elseif b == 14 then
    return "CTRL_N", c
  elseif b == 15 then
    return "CTRL_O"
  elseif b == 19 then
    return "CTRL_S"
  elseif b == 20 then
    return "CTRL_T"
  elseif b == 22 then
    return "CTRL_V"
  elseif b == 24 then
    return "CTRL_X"
  elseif b == 25 then
    return "CTRL_Y"
  elseif b == 26 then
    return "CTRL_Z"
  elseif b == 21 then
    return "CTRL_U"
  elseif b == 22 then
    return "CTRL_V"
  elseif b == 13 then
    return "ENTER"
  elseif b == 27 then
    local second = io.read(1)
      
    if second == "[" or "O" then    -- "O" for vte terminal widget in gtk2
      local ch = io.read(1)
      if ch == "A" then
        return "UP"
      elseif ch == "B" then 
        return "DOWN"
      elseif ch == "C" then
        return "RIGHT"
      elseif ch == "D" then
        return "LEFT"
      elseif ch == "H" then   -- or rough linux terminal :)
        return "HOME"
      elseif ch == "F" then
        return "END"
      elseif ch:match("%d") then
        -- Sequence for e.g.:  F5 = ESC [ 15 ~
        local seq = ch
        
        while true do
          local nextCh = io.read(1)
          if not nextCh then break end

          seq = seq .. nextCh
          local z = 0
          if nextCh == ";" then
            local nc1 = io.read(1)
            local nc2 = io.read(1)
            seq = seq .. nc1 .. nc2
            break
          elseif nextCh == "~" then 
            break 
          end
        end
        
        if seq == "15~" then		-- "17~" -> F6 ... "18~" -> F7
          return "F5"
        elseif seq == "18~" then
          return "F7"
        elseif seq == "19~" then
          return "F8"
        elseif seq == "1~" then
          return "HOME"
        elseif seq == "4~" then
          return "END"
        elseif seq == "3~" then  -- DEL
          return "DEL"
        elseif seq == "5~" then   -- PAGE-UP
          return "PAGE_UP"
        elseif seq == "6~" then   -- PAGE-DOWN
          return "PAGE_DOWN"
        elseif seq == "5u" then
          return "CTRL_ESC"
        elseif seq =="1;5D" then
          return "CTRL_LEFT"
        elseif seq == "1;5C" then
          return "CTRL_RIGHT"
        elseif seq == "1;3D" then -- ALT + LEFT
          return "ALT_LEFT"
        elseif seq == "1;3C" then -- ALT + RIGHT
          return "ALT_RIGHT"
        elseif seq == "1;2C" then   -- SHIFT + RIGHT 
          return "SHIFT_RIGHT"
        elseif seq == "1;2A" then   -- SHIFT + UP
          return "SHIFT_UP"
        elseif seq == "1;2B" then   -- SHIFT + DOWN
          return "SHIFT_DOWN"
        elseif seq == "1;2D" then  -- SHIFT + LEFT  
          return "SHIFT_LEFT"
        else
          return "NOT"
        end
      else
        return "NOT"
      end
    else
      return "NOT"
    end
  elseif b == 127 or b == 8 then
    return "BACKSPACE"
  else
    if b >= 32 and b <= 127 then
      return "ASCII", c
    else
      return "NOT"
    end
  end
end

function dialog_key(key)
  if key == "UP" then
    Selected_item = math.max(1, Selected_item - 1)
  elseif key == "DOWN" then
    Selected_item = math.min(#Dir, Selected_item + 1)
  elseif key == "PAGE_UP" then
    Selected_item = math.max(1, Selected_item - limit_height)
  elseif key == "PAGE_DOWN" then
    Selected_item = math.min(#Dir, Selected_item + limit_height)
  end
  
  local max_offset = math.max(1, #Dir - limit_height + 1)
  if Selected_item < DirOffset then 
    DirOffset = Selected_item
  elseif Selected_item >= DirOffset + limit_height then
    DirOffset = Selected_item - limit_height +1
  end
  
  DirOffset = math.max(1, math.min(DirOffset, max_offset))
  
  Dir = unset_dir_mark(Dir)
  Dir = set_dir_mark(Selected_item, Dir)
  clear()
  show_directory(Dir, dialog_x, dialog_y, limit_width, limit_height, DirOffset)
end

function execute_file()
  make_snapshot()
  
  local lang = Language:upper()
  
  if Filename == "noname" then return end
  save_file(Filename)
  
  if lang == "LUA" or lang == "PYTHON" or lang == "RUBY" then
    execute_script(lang)
  elseif lang == "C" or lang == "RUST" or lang == "PASCAL" or
         lang == "CPP" then
    compile_and_execute(lang)
  else
    return
  end
  
  draw()
  restore_saved_snapshot()
end

function execute_script(lang)
  local lang = lang:lower()
  local c = string.format(command[lang], Filename)
  terminal_execute(c)
end

function compile_and_execute(lang)
  local l = lang:lower()
  local filename = Filename
  local executable = filename:gsub("%.[^./]+$", "")  -- file without .xxx
  
  local c = string.format(command[l], shell_quote(filename), shell_quote(executable))
  
  local ok, exit_type, exit_code = terminal_execute(c, true)
    
  if not ok or exit_code ~= 0 then
    return false
  end
  
  draw_header(run_path)
  
  return true
end

function shell_quote(str)
  return "'" .. str:gsub("'", "'\\''") .. "'"
end

function terminal_execute(command, compiler)
  local exe = Filename:gsub("%.[^./]+$", "")
  
  clear_editor()
  draw_footer("in progress: " .. Filename)
  draw_header("Morty -» " .. exe)
  ansi.cursor.move(2, 1)
  ansi.cursor.hide()
  raw_mode.raw(false)
  
  io.flush()
  
  if compiler then
    draw_header()
  end
  
  local ok, exit_type, exit_code = os.execute(command)
  io.flush()
  
  if not ok then
    draw_header()
    draw_footer("[ENTER] - Return")
    ansi.cursor.move(2,1)
    
    raw_mode.raw(false)
    io.write("\nExitcode: <", exit_code, ">")
    raw_mode.raw(true)
    
    local key = read_key()
    if key == "ENTER" then
      Screen = 1
      restore_saved_snapshot()
      draw_header()
      draw_footer()
      show_tab_bar()
    else
    end
    
    return ok, exit_type, exit_code
  end
  
  raw_mode.raw(true)
  
  if compiler then
    local executable = Filename:gsub("%.[^./]+$", "")  -- file without .xxx
    if ok then
      draw_footer("Compiler success   -   [ENTER] - Execute    [CTRL+C] / [F5] - Return")
      local key = read_key()
      if key == "CTRL_C" then 
        reset_execute()
      elseif key == "ENTER" then
        local run_path = executable
  
        if run_path:sub(1, 1) ~= "/" then
          if run_path:sub(1, 2) ~= "./" then
            run_path = "./" .. run_path
          end
        end
      
        clear_editor()
        raw_mode.raw(false)
        
        -- debugging
        --print("RUN_PATH: ", run_path)
        --print("PWD: ")
        --os.execute("pwd")
        --local key = read_key()
        
        terminal_execute(run_path)
        print("\n")
        raw_mode.raw(true)
        Screen = 1
      end
    else
      draw_footer("Compiler failed    -    Press [ENTER]")
      local key = read_key()
      if key == "ENTER" then
        raw_mode.raw(true)
        Screen = 1
      end
    end
    
    return ok, exit_type, exit_code
  else
    raw_mode.raw(true)
    draw_footer("Press [ENTER]")
    local key = read_key()
    if key == "ENTER" then
      return ok, exit_type, exit_code
    end
  end
  
  return ok, exit_type, exit_code
end

function reset_execute()
  Screen = 1
  return
end

-- ----------------------------------

-- ---------------------------
-- main
-- ---------------------------

-- ----------------------------------

function Main()
  Running = true

  Screen = 1
  
  -- Screen 1
  keymap_main = {
    UP = function() move_cursor("UP") end,
    DOWN = function() move_cursor("DOWN") end,
    LEFT = function() move_cursor("LEFT") end,
    RIGHT = function() move_cursor("RIGHT") end,
    ASCII = function(c) save_undo_snapshot() write_down(c) end,
    BACKSPACE = function() save_undo_snapshot() do_backspace() end,
    SHIFT_LEFT = function() save_undo_snapshot() unset_mark() end,
    SHIFT_RIGHT = function() save_undo_snapshot() set_mark() end,
    SHIFT_UP = function() save_undo_snapshot() unset_mark() move_cursor("UP") end,
    SHIFT_DOWN = function() save_undo_snapshot() set_mark() move_cursor("DOWN") end,
    ALT_LEFT = function() set_bol() end,
    ALT_RIGHT = function() set_eol() end,
    PAGE_UP = page_up,
    PAGE_DOWN = page_down,
    CTRL_LEFT = function() next_tab() end,
    CTRL_RIGHT = function() prev_tab() end,
    DEL = function() save_undo_snapshot() do_delete() end,
    HOME = function() set_home() end,
    END = function() set_end() end,
    ENTER = function() save_undo_snapshot() do_enter() end,
    CTRL_N = function() do_new_tab() end,
    CTRL_U = function() unset_all() end,
    CTRL_V = function() save_undo_snapshot() do_paste() unset_all() end,
    CTRL_Z = function() Undo() end,
    CTRL_Y = function() Redo() end,
    CTRL_X = function() save_undo_snapshot() do_cut() end,
    CTRL_S = function() save_file(Filename) end,
    CTRL_O = function() make_snapshot() make_openfile_dialog(Path) end,
    TAB = function() do_tab() end,
    CTRL_H = function() load_help() end,
    CTRL_C = function() do_copy() show_document_position() ansi.cursor.move(CursorY, CursorX) end,
    CTRL_Q = function() close_active_tab() end,
    F5 = function(Filename) execute_file(Filename) end,
    F7 = function() make_select_lang_dialog() end,
    CTRL_ESC = function() quit() end,
    F8 = function() make_compiler_string_dialog() end
  
  }
  -- Screen 2
  keymap_dialog = {
    CTRL_C = function() restore_saved_snapshot() reset_openfile_dialog() end,
    CTRL_N = function() make_input_folder_dialog() end,
    ENTER = function() select_file(Selected_item, Dir) end,
    UP = function() dialog_key("UP") end,
    DOWN = function() dialog_key("DOWN") end,
    PAGE_UP = function() dialog_key("PAGE_UP") end,
    PAGE_DOWN = function() dialog_key("PAGE_DOWN") end,
    DEL = function() make_delete_dialog() end
  
  }
  
  -- Screen 9
    keymap_select_lang_dialog = {
      CTRL_C = function() reset_select_lang_dialog() end,
      ENTER = function() select_lang() end,
      UP = function() dialog2_key("UP") end,
      DOWN = function() dialog2_key("DOWN") end
  }
  
  -- Screen 3
  keymap_error = {
    CTRL_C = function(Path) reset_dialog(Path) end,
    ENTER = function() reset_dialog() end,
  }
  
  -- Screen 4
  keymap_input_folder = {
    ASCII = function(c) insert_c(c) end,
    BACKSPACE = function(c) del_c(c) end,
    CTRL_C = function() reset_input() end,
    ENTER = function() make_input_folder() end
  }
  -- Screen 5
  keymap_modified = {
    CTRL_C = function() reset_modified_dialog() end,
    CTRL_Q = function() Modified=false reset_modified_dialog() close_active_tab() end,
    CTRL_S = function() save_file(Filename) reset_modified_dialog() close_active_tab() end
  }
  
  -- Screen 6
  keymap_saveas = {
    CTRL_C = function() reset_save_as_dialog() end,
    CTRL_S = function() save_as_file() end,
    ASCII = function(c) insert_c(c) end,
    BACKSPACE = function(c) del_c(c) end,
    ENTER = function() save_as_file() end
  }
  
  -- Screen 7
  keymap_delete_dialog = {
    CTRL_C = function() reset_delete_dialog() end,
    ENTER = function() do_file_delete() end,
    DEL = function() do_file_delete() end
  }
  
  -- Screen 8
  keymap_compiler_string = {
    CTRL_C = function() reset_compiler_string() end,
    ENTER = function() do_compiler_string() end,
    ASCII = function(c) insert_c(c) end,
    BACKSPACE = function(c) del_c(c) end
  }

  while Running do
    if resize.changed() then
      set(true)
      make_snapshot()
      ansi.screen.clear_screen()
      draw()
      restore_saved_snapshot()
    end
  
    local key, value = read_key()
    handle_key(key, value)
  end
  
  raw_mode.raw(false)
end

-- -----------------------------------

-- ---------------------------
-- Morty 1.0
-- ---------------------------

Filename = normalize_path(arg[1])
      
if not Filename then 
  do_new()
  --Filename = "test.lua"
end
    
local file_extension = Filename:match("%.([^%.]+)$")
local result = Extensions[file_extension] or "none"

if result then
  Language = result
  TabWidth = highlighter.get_tabwidth(Language)
else
  Language = "none"
  TabWidth = 2
end
    
if is_binary(Filename) then
  err = "Binary File -> Cannot Open This File\n"
  raw_mode.raw(false)
  io.write(err)
  os.exit()
end
    
if Filename ~= "noname" then
  Tabs:init(Filename)  
  Content, err = load_file(Filename)    -- << for debug
  build_AC_List(Content)
end
    
if err then
  err = "Cannot Open This File ... open\n"
  raw_mode.raw(false)
  io.write(err)
  os.exit()
end


set(true)
show_document_position()
draw()

update_view()
ansi.cursor.move(CursorY, CursorX)
ansi.cursor.show()

Main()
