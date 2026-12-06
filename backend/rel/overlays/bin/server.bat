call "%~dp0\game_aval" eval GameAval.Release.migrate
call "%~dp0\game_aval" eval GameAval.Release.seed
set PHX_SERVER=true
call "%~dp0\game_aval" start
