@echo off
title COOP - Programa auxiliar
cd /d "%~dp0"

rem v89: o mod traz um Python 2.7 portatil (coop_tools\python27). O normal e abrir pelo coop_launcher.exe.
set "PY="
if exist "%~dp0python27\python.exe" (
  set "PY=%~dp0python27\python.exe"
  set "PYTHONHOME=%~dp0python27"
)
if not defined PY if exist "C:\Python27\python.exe" set "PY=C:\Python27\python.exe"
if not defined PY where python >nul 2>nul && set "PY=python"
if not defined PY goto sem_python

echo Usando: %PY%
echo Deixe esta janela aberta enquanto joga. Feche-a para parar.
"%PY%" coop_helper.py --luadir "%~dp0..\lua"
pause
exit /b 0

:sem_python
echo Python 2.7 nao foi encontrado neste PC.
echo Procurei em coop_tools\python27, C:\Python27\python.exe e no PATH.
pause
exit /b 1
