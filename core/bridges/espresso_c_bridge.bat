@echo off
REM espresso_c_bridge.bat - Windows version of espresso_c_bridge.sh
REM EXPERIMENTAL: not yet run on Windows.
REM
REM   espresso_c_bridge.bat --pla FILE [-o OUT]
REM       Run espresso on a PLA file; the minimized PLA goes to stdout or OUT.
REM       This is what core\prolog\algorithms\espresso_pla.pl calls.
REM
REM   espresso_c_bridge.bat "EXPR" [-o OUT]
REM   espresso_c_bridge.bat -f FILE [-o OUT]
REM       Minimize a PyroLogi expression (~ & v ==> <=>); needs swipl.
REM
REM espresso.exe is found on PATH, or set ESPRESSO=C:\path\to\espresso.exe.
REM The Linux script it mirrors is tested by tests\prolog\test_espresso_c_bridge.pl.

setlocal

if "%ESPRESSO%"=="" (set "ESPRESSO_BIN=espresso") else (set "ESPRESSO_BIN=%ESPRESSO%")
set "PLA_FILE="
set "EXPR="
set "EXPR_FILE="
set "OUTPUT_FILE="

:parse_args
if "%~1"=="" goto end_parse_args
if /i "%~1"=="--pla" (set "PLA_FILE=%~2" & shift & shift & goto parse_args)
if /i "%~1"=="-f" (set "EXPR_FILE=%~2" & shift & shift & goto parse_args)
if /i "%~1"=="--file" (set "EXPR_FILE=%~2" & shift & shift & goto parse_args)
if /i "%~1"=="-o" (set "OUTPUT_FILE=%~2" & shift & shift & goto parse_args)
if /i "%~1"=="--output" (set "OUTPUT_FILE=%~2" & shift & shift & goto parse_args)
set "EXPR=%~1"
shift
goto parse_args
:end_parse_args

if not "%PLA_FILE%"=="" goto run_pla

if not "%EXPR_FILE%"=="" (
    if not exist "%EXPR_FILE%" (
        echo Error: input file not found: %EXPR_FILE% 1>&2
        exit /b 1
    )
    set /p EXPR=<"%EXPR_FILE%"
)
if "%EXPR%"=="" (
    echo Error: no expression or PLA file given 1>&2
    echo Usage: %~nx0 --pla FILE [-o OUT]  or  %~nx0 "EXPR" [-o OUT] 1>&2
    exit /b 2
)
where swipl >nul 2>&1
if errorlevel 1 (
    echo Error: swipl not found; expression mode needs SWI-Prolog 1>&2
    exit /b 127
)
set "PLA_MODULE=%~dp0..\prolog\algorithms\espresso_pla.pl"
if "%OUTPUT_FILE%"=="" (
    swipl -q -g espresso_pla:cli_minimize -t halt "%PLA_MODULE%" -- "%EXPR%"
) else (
    swipl -q -g espresso_pla:cli_minimize -t halt "%PLA_MODULE%" -- "%EXPR%" > "%OUTPUT_FILE%"
)
exit /b %ERRORLEVEL%

:run_pla
where "%ESPRESSO_BIN%" >nul 2>&1
if errorlevel 1 if not exist "%ESPRESSO_BIN%" (
    echo Error: espresso not found ^(looked for "%ESPRESSO_BIN%"^) 1>&2
    exit /b 127
)
if not exist "%PLA_FILE%" (
    echo Error: PLA file not found: %PLA_FILE% 1>&2
    exit /b 1
)
REM espresso writes the cover to stdout; its -o flag is the output format.
if "%OUTPUT_FILE%"=="" (
    "%ESPRESSO_BIN%" "%PLA_FILE%"
) else (
    "%ESPRESSO_BIN%" "%PLA_FILE%" > "%OUTPUT_FILE%"
)
exit /b %ERRORLEVEL%
