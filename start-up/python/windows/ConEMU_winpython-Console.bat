:: start-up script
set "PATH=C:\Program Files\swipl\bin;%PATH%"
set SWIPLT=utf8
call C:\WPy64-31050\scripts\env_for_icons.bat

:: Navigate to project root and save the path
cd ..\..\..
set "TARGETDIR=%CD%"

:: Start ConEmu in the target directory  
"C:\Program Files\ConEmu\ConEmu64.exe" -Dir "%TARGETDIR%"