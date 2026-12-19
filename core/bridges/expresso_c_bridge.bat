@echo off
REM espresso_c_bridge.bat - Windows batch version of the Espresso bridge
REM EXPERIMENTAL: not tested yet (needs a C Espresso binary).
REM This script converts boolean expressions to PLA format, runs C Espresso, and converts back

setlocal enabledelayedexpansion

REM Check if espresso is installed
where espresso >nul 2>&1
if %ERRORLEVEL% neq 0 (
    echo Error: espresso command not found >&2
    echo Please install the Berkeley Espresso logic minimizer >&2
    exit /b 1
)

REM Parse arguments
set "EXPR="
set "INPUT_FILE="
set "OUTPUT_FILE="

:parse_args
if "%~1"=="" goto end_parse_args
if "%~1"=="-f" (
    set "INPUT_FILE=%~2"
    shift
    shift
    goto parse_args
)
if "%~1"=="--file" (
    set "INPUT_FILE=%~2"
    shift
    shift
    goto parse_args
)
if "%~1"=="-o" (
    set "OUTPUT_FILE=%~2"
    shift
    shift
    goto parse_args
)
if "%~1"=="--output" (
    set "OUTPUT_FILE=%~2"
    shift
    shift
    goto parse_args
)
set "EXPR=%~1"
shift
goto parse_args

:end_parse_args

REM Get expression from file or command line
if not "%INPUT_FILE%"=="" (
    if not exist "%INPUT_FILE%" (
        echo Error: Input file not found: %INPUT_FILE% >&2
        exit /b 1
    )
    set /p EXPR=<"%INPUT_FILE%"
)

if "%EXPR%"=="" (
    echo Error: No expression provided >&2
    echo Usage: %0 ^<expression^> [--file/-f ^<input_file^>] [--output/-o ^<output_file^>] >&2
    exit /b 1
)

REM Create temporary files
set "TEMP_DIR=%TEMP%\espresso_bridge_%RANDOM%"
mkdir "%TEMP_DIR%" 2>nul
set "PLA_INPUT=%TEMP_DIR%\input.pla"
set "PLA_OUTPUT=%TEMP_DIR%\output.pla"

REM Convert expression to PLA format
call :expr_to_pla "%EXPR%" "%PLA_INPUT%"

REM Run Espresso
espresso -o "%PLA_OUTPUT%" "%PLA_INPUT%" >nul

REM Convert back to expression
call :pla_to_expr "%PLA_OUTPUT%" result

REM Output result
if not "%OUTPUT_FILE%"=="" (
    echo !result! > "%OUTPUT_FILE%"
) else (
    echo !result!
)

REM Clean up temporary files
rd /s /q "%TEMP_DIR%" 2>nul

exit /b 0

REM Function to convert expression to PLA format
:expr_to_pla
setlocal enabledelayedexpansion
set "expr=%~1"
set "pla_file=%~2"

REM This is a simplified implementation that handles basic SOP expressions
REM In a real implementation, you would need a more robust parser

REM Extract variables (very simplified approach)
set "vars="
for %%c in (a b c d e f g h i j k l m n o p q r s t u v w x y z) do (
    echo %expr% | findstr /c:"%%c" >nul
    if !ERRORLEVEL! equ 0 (
        set "vars=!vars! %%c"
    )
)
set "vars=!vars:~1!"
set /a var_count=0
for %%v in (!vars!) do set /a var_count+=1

REM Write PLA header
echo .i !var_count! > "%pla_file%"
echo .o 1 >> "%pla_file%"
echo # Variables: !vars! >> "%pla_file%"

REM Split expression on 'or' to get product terms (very simplified)
set "expr=%expr:(=%"
set "expr=%expr:)=%"
for %%t in ("%expr:or=" "%") do (
    if not "%%~t"=="" (
        set "term=%%~t"
        set "term=!term: =!"
        
        REM Create a PLA line with '-' for don't-care values
        set "line="
        for /l %%i in (1,1,!var_count!) do set "line=!line!-"
        
        REM Split the term on 'and' to get literals
        for %%l in ("!term:and=" "!") do (
            if not "%%~l"=="" (
                set "literal=%%~l"
                set "literal=!literal: =!"
                
                REM Check if this is a negated literal
                echo !literal! | findstr /c:"not" >nul
                if !ERRORLEVEL! equ 0 (
                    REM Extract variable name from not(var)
                    for /f "tokens=1,2 delims=()" %%a in ("!literal!") do set "var=%%b"
                    
                    REM Find variable index
                    set /a idx=0
                    for %%v in (!vars!) do (
                        if "%%v"=="!var!" (
                            REM Set to 0 for negated variable
                            set "line=!line:~0,%idx%!0!line:~%idx%+1!"
                        )
                        set /a idx+=1
                    )
                ) else (
                    REM It's a positive literal
                    set "var=!literal!"
                    
                    REM Find variable index
                    set /a idx=0
                    for %%v in (!vars!) do (
                        if "%%v"=="!var!" (
                            REM Set to 1 for positive variable
                            set "line=!line:~0,%idx%!1!line:~%idx%+1!"
                        )
                        set /a idx+=1
                    )
                )
            )
        )
        
        REM Add output column (always 1 for SOP)
        echo !line! 1 >> "%pla_file%"
    )
)

REM Add PLA footer
echo .e >> "%pla_file%"
endlocal
exit /b 0

REM Function to convert PLA format back to expression
:pla_to_expr
setlocal enabledelayedexpansion
set "pla_file=%~1"
set "terms="

REM Read variable names from comment
for /f "tokens=1,* delims=:" %%a in ('findstr /c:"# Variables:" "%pla_file%"') do set "vars=%%b"
set "vars=!vars:~1!"

REM Read PLA lines (skip header and footer)
for /f "tokens=1,2" %%a in ('findstr /v "^[.#]" "%pla_file%"') do (
    set "input=%%a"
    set "output=%%b"
    
    REM Skip lines with output 0
    if "!output!"=="1" (
        REM Convert PLA line to product term
        set "term="
        set /a index=0
        
        for %%v in (!vars!) do (
            call set "value=%%input:~!index!,1%%"
            
            if "!value!"=="1" (
                REM Positive literal
                if "!term!"=="" (
                    set "term=%%v"
                ) else (
                    set "term=!term! and %%v"
                )
            ) else if "!value!"=="0" (
                REM Negative literal
                if "!term!"=="" (
                    set "term=not(%%v)"
                ) else (
                    set "term=!term! and not(%%v)"
                )
            )
            
            set /a index+=1
        )
        
        REM Add this term to the expression
        if "!terms!"=="" (
            set "terms=(!term!)"
        ) else (
            set "terms=!terms! or (!term!)"
        )
    )
)

REM Return the result
endlocal & set "%~2=%terms%"
exit /b 0