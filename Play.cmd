@echo off
setlocal
set "GODOT=%~dp0runtime\Godot.exe"
if not exist "%GODOT%" set "GODOT=G:\Godot\Godot_v4.7-stable_win64.exe"
if exist "%GODOT%" (
  start "" "%GODOT%" --path "%~dp0."
  exit /b
)
echo Extract the entire portable package, or open project.godot in Godot 4.7.
pause
