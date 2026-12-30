@echo off
cd /d "%~dp0"
if not exist lancador.pck goto falta
if not exist godot.exe goto falta
start "" godot.exe --main-pack lancador.pck
exit /b
:falta
echo.
echo  Extraia o zip inteiro para uma pasta e abra o JOGAR de la.
echo.
pause
