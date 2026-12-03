@echo off
chcp 65001 >nul 2>&1
if exist "%~dp0DanteOs_Relatorio.exe" (
  "%~dp0DanteOs_Relatorio.exe"
  if not errorlevel 1 goto :eof
)
call "%~dp0Gerar_Relatorio_PE.bat"