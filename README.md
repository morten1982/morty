![morty](images/morty_256x256.png)


# Morty - Morten's Terminal Text Editor written in Lua

# How to start ?
If you on a Linux x64 system then you are good to go:

- you need Lua 5.4
- and luafilesystem from luarocks


 $ lua morty.lua
 
or

 $ ./morty-gui 
 
 for the "windowed" terminal program.


# What is Morty ?

![pic1](images/quickshot_01.png)

Morty is a terminal code / text editor written in Lua using Ansi Escape Sequences.

It started to become something like kilo (the c editor written in 1000 lines of code).
But as times go by: I thought it would be great to do something like nano. 
If you load a file -> the file extension make it ready for syntax highlighting.
These Languages are supported:
C, CPP, Rust, Pascal,
Lua, Ruby, Python 

you can add some more languages: they are hold in:
highlighter.lua in /modules
The Highlighter is as simple as possible: so multiline comments or strings are
not supported.

![pic2](images/quickshot_02.png)

in commands.lua in /modules: you can change the commands to start with F5.
For example: you can change gcc to another compiler of your choice.
Make sure %s is present either once (script) or twice (compiled language).

# It can only do ASCII.
Why? 
Because it uses lua's <#string>-operator to get the length of a line.
It is open source -> if you want to implement UTF-8 -> do it :)
But you have to rewrite it. 
It uses a lot of commands for linux, so it is:
Linux only !
If you load a file -> non ascii characters were translated to <?> and
tabs are translated to whitespaces - remind this ! :)

The Filebrowser requires luafilesystem (lfs) to do some file operation stuff:

![pic3](images/quickshot_03.png)


It uses some shared libs that can be found in /libs 
raw_mode.so and resize.so 
the c files can be found in /c_src
and the how to compile this files can be found in /docs.

raw_mode.so enables to set the editor in raw_mode;
lua has no ability to do this so I have to "glue" it in a c file.

resize.so captures SIGWINCH: the terminal resize event.
Morty should be responsive if you change the terminal size
This is another "Linux only" option.

morty-gui is just a simple GTK2 program that holds an VTE Terminal widget to
make morty.lua as a "window" in GUI mode:

![pic7](images/quickshot_07.png)


Feel free to use this as a blueprint for your stuff or just for learning Lua.
I worked 7 weeks for it. Some parts are AI assisted. E.g:
- the great UNDO / REDO stack :) 
- and the Tabs.lua file.
- mortylua.c has also some AI assisted things in it.
  => it is a snapshot and static linked Lua 5.4 interpreter.
- mortyrocks can install lua-modules via luarocks in the /lib section.
- and of course the nice green monster symbol ;)
 
I'm not a professional developer, just doing this at my freetime for fun.
I used it to learn Lua (string manipulation, I/O stuff; Ansi Sequences)

Feel free to fork it and make it better.

Greetings

Morten.


# Using morty:

Shortcuts 

[Editor]:
---------

- ARROW-Keys         - Move cursor
- Shift Left / Right - unset / set mark at line
- Shift Up / Down    - the same if your terminal can do this
- ALT + Left / Right - set cursor at begin / end of line
- PAGE Up / Down     - Move Cursor one page up / down
- CTRL Left / Right  - select next / previous tab
- CTRL + N           - make new tab
- CTRL + U           - unset all marks, clear Clipboard
- CTRL + C           - copy marked lines -> in Clipboard
- CTRL + X           - cut marked lines -> in Clipboard
- CTRL + V           - paste Clipboard at postion
- CTRL + Z           - Undo
- CTRL + Y           - Redo
- CTRL + S           - Save file
- CTRL + O           - Open Filebrowser
- TAB                - do tab or insert Autocomplete
- CTRL + H           - open Help
- CTRL + Q           - close tab; if last tab -> close Morty
- F5                 - execute script or compile file
- F7                 - select Language for syntax highlighting
- F8                 - show compiler string -> you can add this if you want


[Filebrowser]:
--------------

- CTRL + C           - Close Filebrowser
- CTRL + N           - Make new file or folder
- ENTER              - Select file or folder; if folder, open it
- UP / DOWN
- PAGE Up / Down     - move selection
- DEL                - Delete selection, if folder: delete folder recursiv (!)
                     -> so be careful 
          


Some more pictures.... :



![pic5](images/quickshot_05.png)


![pic4](images/quickshot_04.png)


:) :

![pic8](images/quickshot_08.png)



