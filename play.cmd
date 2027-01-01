@echo off
setlocal
set "GODOT_GUI=C:\Users\chris\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64.exe"
if exist "%GODOT_GUI%" (
    start "" "%GODOT_GUI%" --path "%~dp0."
) else (
    start "" godot-gui --path "%~dp0."
)
endlocal
