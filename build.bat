@echo off
setlocal EnableExtensions
cd /d "%~dp0"

call "%~dp0restore-source.bat"
if errorlevel 1 (
    pause
    exit /b 1
)

rem A built DeFormer Studio EXE does not need Rust to run. Rust is only needed
rem when building the application from source. If Cargo is absent, bootstrap a
rem private stable Rust toolchain inside this project folder without changing
rem the user's global PATH or Python installation.
rem Reuse a private toolchain from an earlier build before checking global Cargo.
if exist "%~dp0.deformer-build-tools\cargo\bin\cargo.exe" (
    set "RUSTUP_HOME=%~dp0.deformer-build-tools\rustup"
    set "CARGO_HOME=%~dp0.deformer-build-tools\cargo"
    set "PATH=%~dp0.deformer-build-tools\cargo\bin;%PATH%"
)
where cargo >nul 2>nul
if errorlevel 1 (
    echo Rust Cargo was not found. Installing a private Rust build toolchain...
    set "BUILD_TOOLS=%~dp0.deformer-build-tools"
    set "RUSTUP_HOME=%~dp0.deformer-build-tools\rustup"
    set "CARGO_HOME=%~dp0.deformer-build-tools\cargo"
    if not exist "%~dp0.deformer-build-tools" mkdir "%~dp0.deformer-build-tools"
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $installer=Join-Path $env:TEMP 'deformer-studio-rustup-init.exe'; Invoke-WebRequest -UseBasicParsing -Uri 'https://win.rustup.rs/x86_64' -OutFile $installer; & $installer -y --profile minimal --default-toolchain stable --no-modify-path; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }"
    if errorlevel 1 (
        echo.
        echo Rust setup failed. Check the installer output and your internet connection.
        pause
        exit /b 1
    )
    set "PATH=%~dp0.deformer-build-tools\cargo\bin;%PATH%"
    where cargo >nul 2>nul
    if errorlevel 1 (
        echo.
        echo Rust was installed, but Cargo is not available in this build session.
        echo Close this window, run build.bat again, and try once more.
        pause
        exit /b 1
    )
)

rem The Rust MSVC target also needs Microsoft's C++ linker and Windows SDK.
where link.exe >nul 2>nul
if errorlevel 1 (
    echo.
    echo Microsoft's C++ linker was not found.
    echo Install Visual Studio Build Tools with the "Desktop development with C++" workload,
    echo then run this script from an x64 Native Tools Command Prompt.
    echo Official page: https://visualstudio.microsoft.com/visual-cpp-build-tools/
    pause
    exit /b 1
)

echo Building DeFormer Studio for Windows...
cargo build --release
if errorlevel 1 (
    echo.
    echo Build failed. Review the compiler output above.
    pause
    exit /b 1
)
copy /Y "target\release\deformer-studio.exe" "deformer-studio.exe" >nul
if errorlevel 1 (
    echo Could not copy the executable into this folder.
    pause
    exit /b 1
)
echo.
echo Build complete: %CD%\deformer-studio.exe
echo Put deformer_s.pt beside this EXE, then double-click the EXE.
echo A compiled EXE does not require Rust or a global Python installation to run.
pause
