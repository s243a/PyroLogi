:: call C:\WPy64-31050\scripts\cmd.bat

set "PATH=C:\Program Files\swipl\bin;%PATH%"
set SWIPLT=utf8
call C:\WPy64-31050\scripts\env_for_icons.bat
C:\Program^ Files\ConEmu\ConEmu64.exe cmd "cmd.exe /k swipl.exe -l ..\..\..\init.pl"