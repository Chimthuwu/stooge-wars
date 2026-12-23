@echo off
rem Stooge Wars desktop launcher. The desktop shortcut
rem (C:\Users\Serge\Desktop\Stooge Wars.lnk) points here so rebuilds never
rem need the shortcut recreated: they only replace the exe below.
setlocal
set "GAME_DIR=Z:\GITHUB\Arena PewPew builds"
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
