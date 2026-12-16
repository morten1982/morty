package.cpath = "./?.so;" .. package.cpath
local lfs = require("lfs")
local ansi = require("ansi")
local raw_mode = require("raw_mode")

raw_mode.raw(true)


function clear()
  ansi.screen.clear_screen()
  ansi.cursor.move(1,1)
end

function get_input_open()

  while true do
  
    local c = io.read(1)
    if not c then break end
  
    local b = c:byte() 

    if b == 3 then        -- CTRL+Q
      raw_mode.raw(false)
      os.exit()
    elseif b == 13 then   -- ENTER
      select_file(Selected_item)
    elseif b == 27 then   -- ESC -Sequenz
      local second = io.read(1)
			
      if not second then break end
      
			if second == "[" or "O" then    -- "O" for vte terminal widget in gtk2
        local ch = io.read(1)
        if not ch then break end
        
        if ch == "A" then                   -- Arrow Up
          if Selected_item > 1 then
            Selected_item = Selected_item - 1
          
            if Selected_item < DirOffset then
              DirOffset = Selected_item
            end
          end
        
        elseif ch == "B" then               -- Down
          
          if Selected_item < #Dir then
            Selected_item = Selected_item + 1
            
            if Selected_item >= DirOffset + limit_height then
              DirOffset = Selected_item - limit_height + 1
            end
          end
        end
          
        Dir = unset_dir_mark(Dir)
        Dir = set_dir_mark(Selected_item, Dir)
        clear()
        show_directory(Dir, 5, 5, limit_width, limit_height, DirOffset)
      end
    else
    end
  end
  
end


function get_directory(path, dir)
  dir = {}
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
  
  io.write("\nDirOffset: ", DirOffset, "\n")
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
  if not path:find("/") then return end
  
  path = path:gsub("[^/]+/?$", "")
  return path
end

function to_another_path(path, another_path)
  path = path .. another_path .. "/"
  print(path)
  
  return path
end

function select_file(selected_item)
  item = {text = Dir[selected_item].text,
          marked = Dir[selected_item].marked,
          attr = Dir[selected_item].attr
         }
  if item.text == ".." and item.attr == "directory" then
    clear()
    Path = one_path_up(Path)
    Dir = get_directory(Path, Dir)
    Selected_item = 1
    DirOffset = 1
    Dir = set_dir_mark(Selected_item, Dir)
    show_directory(Dir, 5, 5, limit_width, limit_height, DirOffset)
  elseif item.text ~= ".." and item.attr == "directory" then
    clear()
    Path = to_another_path(Path, item.text)
    Dir = get_directory(Path, Dir)
    Selected_item = 1
    DirOffset = 1
    Dir = set_dir_mark(Selected_item, Dir)
    show_directory(Dir, 5, 5, limit_width, limit_height, DirOffset)
  elseif item.attr == "file" then
    filename = Path .. item.text
    io.write(filename)
  end

end


Path = lfs.currentdir() .. "/"
Dir = {}
Selected_item = 1
DirOffset = 1
limit_width = 20
limit_height = 8

--Path = one_path_up(Path)
io.write(Path, "\n")

Dir = get_directory(Path, Dir)
Dir = set_dir_mark(Selected_item, Dir)

show_directory(Dir, 5, 5, limit_width, limit_height, DirOffset)   
              -- dir, x, y, limt_width, limit_height, offset

get_input_open()






