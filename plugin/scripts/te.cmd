@echo off
setlocal EnableDelayedExpansion
set "DIR=%~dp0"
set "PYTHONUTF8=1"

:: Bootstrap cascade for locating te_bootstrap.py (Windows equivalent of the bash launcher):
:: 1. Git checkout: <repo>\plugin\scripts\te_bootstrap.py
:: 2. CLAUDE_PLUGIN_ROOT: %CLAUDE_PLUGIN_ROOT%\scripts\te (or te_bootstrap.py)
:: 3. TOKENECONOMIZER_HOME: %TOKENECONOMIZER_HOME%\bin\te (or te_bootstrap.py)
:: This matches the bash cascade used on other hosts.

set "TE_BOOTSTRAP="

:: 1. Git checkout: go up two levels from this script and look for plugin/scripts/te_bootstrap.py
for %%I in ("%DIR%..") do set "REPO_ROOT=%%~fI"
for %%I in ("%REPO_ROOT%") do set "REPO_PARENT=%%~dpI"
if exist "%REPO_ROOT%\plugin\scripts\te_bootstrap.py" (
    set "TE_BOOTSTRAP=%REPO_ROOT%\plugin\scripts\te_bootstrap.py"
    goto :found_bootstrap
)

:: 2. CLAUDE_PLUGIN_ROOT: %CLAUDE_PLUGIN_ROOT%\scripts\te_bootstrap.py (or te.cmd's dir)
if defined CLAUDE_PLUGIN_ROOT (
    if exist "%CLAUDE_PLUGIN_ROOT%\scripts\te_bootstrap.py" (
        set "TE_BOOTSTRAP=%CLAUDE_PLUGIN_ROOT%\scripts\te_bootstrap.py"
        goto :found_bootstrap
    )
    if exist "%CLAUDE_PLUGIN_ROOT%\scripts\te" (
        set "TE_BOOTSTRAP=%CLAUDE_PLUGIN_ROOT%\scripts\te"
        goto :found_bootstrap
    )
)

:: 3. TOKENECONOMIZER_HOME: %TOKENECONOMIZER_HOME%\bin\te_bootstrap.py (or te)
if defined TOKENECONOMIZER_HOME (
    if exist "%TOKENECONOMIZER_HOME%\bin\te_bootstrap.py" (
        set "TE_BOOTSTRAP=%TOKENECONOMIZER_HOME%\bin\te_bootstrap.py"
        goto :found_bootstrap
    )
    if exist "%TOKENECONOMIZER_HOME%\bin\te" (
        set "TE_BOOTSTRAP=%TOKENECONOMIZER_HOME%\bin\te"
        goto :found_bootstrap
    )
)

:: Fallback: use the directory where this script lives
set "TE_BOOTSTRAP=%DIR%te_bootstrap.py"

:found_bootstrap

:: 1. TE_PYTHON is the person's own choice: it runs as named when it is there, as a file or as
::    a command on PATH. One that is not there is passed over for the probes below, as the sh
::    launchers do, so a stale setting cannot keep the hook from answering. The name is read with
::    delayed expansion and run in quotes: a path with spaces or parentheses
::    ("C:\Program Files (x86)\...") stays one word and cannot end an `if` block early.
if not defined TE_PYTHON goto :probe
set "TE_PY=%TE_PYTHON:"=%"
if exist "!TE_PY!" (
    set "RUN_PY="!TE_PY!""
    goto :run_cli
)
where /q "!TE_PY!" >nul 2>&1
if !ERRORLEVEL! equ 0 (
    set "RUN_PY="!TE_PY!""
    goto :run_cli
)

:probe

:: Probe script: exits 0 if >= 3.10, exits 1 if older
set "PROBE=import sys; sys.exit(sys.version_info < (3, 10))"
set "OLD_PY="

:: 2. Probe py.exe (-3 launcher)
where py.exe >nul 2>&1
if !ERRORLEVEL! equ 0 (
    py -3 -E -S -c "%PROBE%" >nul 2>&1
    if !ERRORLEVEL! equ 0 (
        set "RUN_PY=py -3"
        goto :run_cli
    ) else if !ERRORLEVEL! equ 1 (
        if not defined OLD_PY set "OLD_PY=py -3"
    )
)

:: 3. Probe python.exe on PATH, skipping WindowsApps store alias
for /f "tokens=*" %%i in ('where python.exe 2^>nul') do (
    echo %%~fi | findstr /i /c:"WindowsApps" >nul
    if errorlevel 1 (
        "%%~fi" -E -S -c "%PROBE%" >nul 2>&1
        if !ERRORLEVEL! equ 0 (
            set "RUN_PY="%%~fi""
            goto :run_cli
        ) else if !ERRORLEVEL! equ 1 (
            if not defined OLD_PY set "OLD_PY="%%~fi""
        )
    )
)

:: 4. Probe python3.exe on PATH, skipping WindowsApps store alias
for /f "tokens=*" %%i in ('where python3.exe 2^>nul') do (
    echo %%~fi | findstr /i /c:"WindowsApps" >nul
    if errorlevel 1 (
        "%%~fi" -E -S -c "%PROBE%" >nul 2>&1
        if !ERRORLEVEL! equ 0 (
            set "RUN_PY="%%~fi""
            goto :run_cli
        ) else if !ERRORLEVEL! equ 1 (
            if not defined OLD_PY set "OLD_PY="%%~fi""
        )
    )
)

:: 5. If only older Python was found, hand off to it so bootstrap reports requirements
if defined OLD_PY (
    set "RUN_PY=%OLD_PY%"
    goto :run_cli
)

echo te: no python3 on PATH (set TE_PYTHON) >&2
exit /b 1

:run_cli
%RUN_PY% "%TE_BOOTSTRAP%" cli %*
exit /b !ERRORLEVEL!
