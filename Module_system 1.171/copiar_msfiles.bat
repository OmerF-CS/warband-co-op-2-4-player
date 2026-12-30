@echo off
rem Copia os arquivos que o Lua precisa para entender os nomes das operacoes e constantes do jogo.
rem Coloque este .bat na pasta do module system (onde esta o build_module.bat) e de duplo clique.
cd /d "%~dp0"
set "DEST=C:\Program Files (x86)\Steam\steamapps\common\MountBlade Warband\Modules\warband_coop\lua\msfiles"
if not "%~1"=="" set "DEST=%~1"
echo Destino: %DEST%
if not exist "%DEST%" mkdir "%DEST%"
for %%F in (header_parties.py header_skills.py header_troops.py ID_parties.py ID_party_templates.py ID_troops.py ID_factions.py ID_map_icons.py ID_scripts.py ID_menus.py ID_items.py header_item_modifiers.py ID_quests.py) do call :copiar %%F
echo.
echo ATENCAO: o header_operations.py desta pasta NAO e copiado. Use o do WSE2 (veja o aviso do assistente).
echo Pronto. Se algum arquivo apareceu como FALTA, rode o build_module.bat antes e tente de novo.
pause
exit /b 0

:copiar
if exist "%~1" (
  copy /Y "%~1" "%DEST%\" >nul
  echo copiado: %~1
) else (
  echo FALTA: %~1
)
exit /b 0
