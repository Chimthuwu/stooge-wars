@echo off
rem Stooge Wars desktop launcher. The desktop shortcut
rem (C:\Users\Serge\Desktop\Stooge Wars.lnk) points here so rebuilds never
rem need the shortcut recreated. Use the newest finished Windows release.
setlocal
set "GAME_DIR=Z:\GITHUB\Arena PewPew builds"
set "LOCAL_GAME=%~dp0..\build\windows\IonCircuit.exe"
if exist "%LOCAL_GAME%" (
    rem A later standard export takes precedence over a project-local build.
    powershell.exe -NoProfile -NonInteractive -Command "if ([IO.File]::GetLastWriteTimeUtc($env:LOCAL_GAME) -le [IO.File]::GetLastWriteTimeUtc($env:GAME_DIR + '\IonCircuit.exe')) { exit 1 }"
    if not errorlevel 1 set "GAME_DIR=%~dp0..\build\windows"
)
set "GAME_EXE=%GAME_DIR%\IonCircuit.exe"
if not exist "%GAME_EXE%" (
    echo Stooge Wars was not found at:
    echo   %GAME_EXE%
    echo Build the game first: godot --headless --path . --export-release "Windows Desktop" "%GAME_EXE%"
    pause
    exit /b 1
)
start "" /D "%GAME_DIR%" "%GAME_EXE%" %*
exit /b 0
