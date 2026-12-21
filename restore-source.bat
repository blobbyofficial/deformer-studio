@echo off
setlocal EnableExtensions
cd /d "%~dp0"

rem Restore the checked-in source snapshot only when the working files are absent.
rem This keeps local edits intact during normal rebuilds.
if exist "src\main.rs" if exist "worker.py" if exist "tests\test_audio_preflight.py" goto verify

set "SOURCE_ARCHIVE=%~dp0source\deformer-studio-source-0.2.6.tar.xz"
if not exist "%SOURCE_ARCHIVE%" (
    echo.
    echo The DeFormer Studio source archive is missing:
    echo %SOURCE_ARCHIVE%
    echo Re-download or repair the repository checkout.
    exit /b 1
)

where tar.exe >nul 2>nul
if errorlevel 1 (
    echo.
    echo Windows tar.exe was not found. Install a current Windows version
    echo with the built-in tar utility, then run this script again.
    exit /b 1
)

echo Restoring DeFormer Studio source files...
tar.exe -xf "%SOURCE_ARCHIVE%" -C "%~dp0"
if errorlevel 1 (
    echo.
    echo Could not extract the source archive.
    exit /b 1
)

:verify
if not exist "src\main.rs" (
    echo Rust application source is missing after extraction.
    exit /b 1
)
if not exist "worker.py" (
    echo Python inference worker is missing after extraction.
    exit /b 1
)
if not exist "tests\test_audio_preflight.py" (
    echo Regression tests are missing after extraction.
    exit /b 1
)

if not exist "%~dp0.source-overrides\apply-patches.ps1" (
    echo The maintained source patch is missing.
    exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0.source-overrides\apply-patches.ps1"
if errorlevel 1 (
    echo Could not apply the maintained source patch.
    exit /b 1
)

echo Source files are ready.
exit /b 0
