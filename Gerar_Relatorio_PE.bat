@echo off
setlocal EnableExtensions EnableDelayedExpansion
title DanteOs - Relatorio de Especificacoes
echo.
echo   === DanteOs - Relatorio de Especificacoes (modo boot/PE) ===
echo.
echo   Coletando informacoes...
where wmic >nul 2>&1 || echo   [AVISO] WMIC nao encontrado: alguns dados virao do registro ou ficarao em branco.

set "BR=<br>"
set "NOME=%COMPUTERNAME%"
if not defined NOME set "NOME=PC_WinPE"
set "NOME=!NOME: =_!"

call :wm FAB "wmic computersystem get Manufacturer" Manufacturer
call :wm MOD "wmic computersystem get Model" Model
if not defined FAB call :rg FAB "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemManufacturer
if not defined MOD call :rg MOD "HKLM\HARDWARE\DESCRIPTION\System\BIOS" SystemProductName
set "MODELO=!FAB! !MOD!"
if "!MODELO!"==" " set "MODELO=Desktop Montado / Nao identificado"

call :wm SERIAL "wmic bios get SerialNumber" SerialNumber
echo !SERIAL!| find /i "O.E.M" >nul && set "SERIAL="
echo !SERIAL!| find /i "To Be Filled" >nul && set "SERIAL="
echo !SERIAL!| find /i "Default" >nul && set "SERIAL="
echo !SERIAL!| find /i "0123456789" >nul && set "SERIAL="

call :wm PMF "wmic baseboard get Manufacturer" Manufacturer
call :wm PMP "wmic baseboard get Product" Product
if not defined PMF call :rg PMF "HKLM\HARDWARE\DESCRIPTION\System\BIOS" BaseBoardManufacturer
if not defined PMP call :rg PMP "HKLM\HARDWARE\DESCRIPTION\System\BIOS" BaseBoardProduct
set "PLACAMAE=!PMF! !PMP!"
if "!PLACAMAE!"==" " set "PLACAMAE=Nao identificada"

call :wm CPU "wmic cpu get Name" Name
call :wm NUC "wmic cpu get NumberOfCores" NumberOfCores
call :wm THR "wmic cpu get NumberOfLogicalProcessors" NumberOfLogicalProcessors
if not defined CPU call :rg CPU "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" ProcessorNameString
if defined NUC set "CPU=!CPU! (!NUC! nucleos / !THR! threads)"

rem ---------- RAM ----------
set "QTD=0"
set "TOTM=0"
set "TAMS="
set "CODE="
set "SPD="
set "PN="
for /f "delims=" %%x in ('wmic memorychip get Capacity^,PartNumber^,SMBIOSMemoryType^,Speed /value 2^>nul') do for /f "tokens=1,* delims==" %%a in ("%%x") do call :memline "%%a" "%%b"
set /a TOTGB=(TOTM*931+500000)/1000000
if %TOTM%==0 call :wm TPM "wmic computersystem get TotalPhysicalMemory" TotalPhysicalMemory
if %TOTM%==0 if defined TPM set "TPM=!TPM:~0,-6!"
if %TOTM%==0 if defined TPM set /a TOTGB=(TPM*931+500000)/1000000

set "DDR="
if "%CODE%"=="20" set "DDR=DDR"
if "%CODE%"=="21" set "DDR=DDR2"
if "%CODE%"=="24" set "DDR=DDR3"
if "%CODE%"=="26" set "DDR=DDR4"
if "%CODE%"=="27" set "DDR=LPDDR"
if "%CODE%"=="28" set "DDR=LPDDR2"
if "%CODE%"=="29" set "DDR=LPDDR3"
if "%CODE%"=="30" set "DDR=LPDDR4"
if "%CODE%"=="34" set "DDR=DDR5"
if "%CODE%"=="35" set "DDR=LPDDR5"
if not defined DDR for %%t in (DDR5 DDR4 DDR3 DDR2) do if not defined DDR (echo !PN!| find /i "%%t" >nul && set "DDR=%%t")
if not defined DDR if defined SPD (
  if !SPD! GEQ 4000 (set "DDR=DDR5 [estimado]") else if !SPD! GEQ 2133 (set "DDR=DDR4 [estimado]") else if !SPD! GEQ 1333 (set "DDR=DDR3 [estimado]") else if !SPD! GEQ 667 (set "DDR=DDR2/DDR3 [estimado]") else (set "DDR=DDR/DDR2 [estimado]")
)
if not defined DDR set "DDR=Tipo nao informado"

set "RAM=!TOTGB! GB - !DDR!"
if defined SPD set "RAM=!RAM! (!SPD! MHz)"
if %QTD% GTR 0 set "RAM=!RAM! - !QTD! slot(s): [!TAMS!]"

rem ---------- Video ----------
set "GPU="
for /f "delims=" %%x in ('wmic path win32_videocontroller get Name /value 2^>nul') do for /f "tokens=1,* delims==" %%a in ("%%x") do if /i "%%a"=="Name" call :addgpu "%%b"
if not defined GPU set "GPU=Nao identificada"

rem ---------- Discos ----------
set "DISCOS="
set "IT="
set "DM="
for /f "delims=" %%x in ('wmic diskdrive get InterfaceType^,Model^,Size /value 2^>nul') do for /f "tokens=1,* delims==" %%a in ("%%x") do call :diskline "%%a" "%%b"
if not defined DISCOS set "DISCOS=Nao identificado"

rem ---------- Sistema ----------
call :wm OSC "wmic os get Caption" Caption
call :wm OSV "wmic os get Version" Version
call :wm OSA "wmic os get OSArchitecture" OSArchitecture
if not defined OSC call :rg OSC "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" ProductName
if not defined OSV call :rg OSV "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" CurrentBuild
if not defined OSA set "OSA=%PROCESSOR_ARCHITECTURE%"
set "SISTEMA=!OSC! (!OSA!) - Versao !OSV!"

rem ---------- Modo PE (pendrive) ou Windows normal ----------
set "EMPE="
set "SUB=PDF"
if /i "%SystemDrive%"=="X:" set "EMPE=1"
reg query "HKLM\SYSTEM\CurrentControlSet\Control\MiniNT" >nul 2>&1 && set "EMPE=1"
echo !OSC!| find /i "Windows PE" >nul && set "EMPE=1"
echo !OSC!| find /i "Preinstallation" >nul && set "EMPE=1"
if defined EMPE set "SUB=PDF_PE"
if defined EMPE (
  set "SISTEMA="
  for %%d in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do if exist "%%d:\Windows\System32\config\SOFTWARE" call :osoff %%d
  if not defined SISTEMA set "SISTEMA=Nenhum Windows instalado no disco (boot via pendrive)"
)

rem ---------- Endereco fisico (MAC) ----------
set "MAC="
set "MC="
for /f "delims=" %%x in ('wmic nic where "PhysicalAdapter=true" get MACAddress^,Name /value 2^>nul') do for /f "tokens=1,* delims==" %%a in ("%%x") do call :nicline "%%a" "%%b"
if not defined MAC for /f "tokens=1,2,3 delims=," %%a in ('getmac /v /fo csv /nh 2^>nul') do call :getmacline "%%~a" "%%~b" "%%~c"
if not defined MAC set "MAC=Nao identificado"

rem ---------- Data ----------
call :wm LDT "wmic os get LocalDateTime" LocalDateTime
if defined LDT (
  set "DATA=!LDT:~6,2!/!LDT:~4,2!/!LDT:~0,4! !LDT:~8,2!:!LDT:~10,2!"
  set "DATAARQ=!LDT:~0,4!-!LDT:~4,2!-!LDT:~6,2!_!LDT:~8,2!-!LDT:~10,2!"
) else (
  set "DATA=Diagnostico_PE"
  set "DATAARQ=Relatorio_PE"
)

rem ---------- Tombo, OBS e Layout ----------
echo.
set "TOMBO="
set /p "TOMBO=  Digite o numero do TOMBO / Patrimonio (ou ENTER se nao houver): "
if defined TOMBO set "TOMBO=!TOMBO:&=&amp;!"
if defined TOMBO set "TOMBO=!TOMBO:<=&lt;!"
if defined TOMBO set "TOMBO=!TOMBO:>=&gt;!"

set "SERIETOMBO=Nao informado"
if defined SERIAL set "SERIETOMBO=!SERIAL!"
if defined TOMBO set "SERIETOMBO=<b>!TOMBO!</b>"
if defined SERIAL if defined TOMBO set "SERIETOMBO=!SERIAL! / <b>Tombo: !TOMBO!</b>"

set "OBS="
set /p "OBS=  Digite a OBS tecnica (ou aperte ENTER para deixar em branco): "
if defined OBS set "OBS=!OBS:&=&amp;!"
if defined OBS set "OBS=!OBS:<=&lt;!"
if defined OBS set "OBS=!OBS:>=&gt;!"
if not defined OBS set "OBS=Nenhuma observacao registrada."

set "MEIA="
set /p "MEIA=  Imprimir na parte de BAIXO da OS (meia folha)? [S/N] (ENTER = N): "
set "PAG_MARGIN=12mm"
set "MARGEM_BODY=0"
set "LINE_H=1.4"
set "PAD_TOPO=12px 18px"
set "H1_SIZE=20px"
set "P_SIZE=12px"
set "LOGO_H=52px"
set "MT_TAB=14px"
set "PAD_TD=8px 12px"
set "FONT_TD=13px"
set "MIN_OBS=60px"
set "SUFIXO="
if /i "!MEIA!"=="S" (
  set "PAG_MARGIN=8mm 12mm"
  set "MARGEM_BODY=155mm 0 0 0"
  set "LINE_H=1.15"
  set "PAD_TOPO=5px 12px"
  set "H1_SIZE=14px"
  set "P_SIZE=10px"
  set "LOGO_H=34px"
  set "MT_TAB=6px"
  set "PAD_TD=2px 8px"
  set "FONT_TD=10.5px"
  set "MIN_OBS=22px"
  set "SUFIXO=_MeiaFolha"
)

rem ---------- Busca a Logo na pasta do script ----------
set "LOGO_HTML=<div class=\"badge\">DC Informatica</div>"
for %%f in ("%~dp0logo.jpg" "%~dp0logo.png" "%~dp0logo.jpeg" "%~dp0logo.bmp") do (
  if exist "%%~f" (
    set "LOGO_PATH=%%~f"
    set "LOGO_HTML=<img src=\"file:///!LOGO_PATH:\=/!\" alt=\"Logo\" style=\"max-height:!LOGO_H!; max-width:160px; background:#fff; padding:2px;\" />"
  )
)

rem ---------- Encontra pasta gravavel ----------
set "DEST=%~dp0!SUB!\"
mkdir "!DEST!" >nul 2>&1
echo ok > "!DEST!.wtest" 2>nul
if exist "!DEST!.wtest" (
  del /f /q "!DEST!.wtest" >nul 2>&1
) else (
  set "DEST="
  for %%d in (D E F G H I J K L M N O P Q R S T U V W Y Z) do (
    if not defined DEST if exist "%%d:\" (
      mkdir "%%d:\Relatorios_DanteOs\!SUB!" >nul 2>&1
      echo ok > "%%d:\Relatorios_DanteOs\!SUB!\.wtest" 2>nul
      if exist "%%d:\Relatorios_DanteOs\!SUB!\.wtest" (
        del /f /q "%%d:\Relatorios_DanteOs\!SUB!\.wtest" >nul 2>&1
        set "DEST=%%d:\Relatorios_DanteOs\!SUB!\"
      )
    )
  )
  if not defined DEST set "DEST=%TEMP%\"
)

set "OUT=!DEST!Relatorio_!NOME!_!DATAARQ!!SUFIXO!.html"

> "!OUT!" (
echo ^<^^!DOCTYPE html^>
echo ^<html lang="pt-BR"^>^<head^>^<meta charset="utf-8"^>
echo ^<meta http-equiv="X-UA-Compatible" content="IE=edge"^>
echo ^<title^>Relatorio - !NOME!^</title^>
echo ^<style^>
echo   @page { size: A4; margin: !PAG_MARGIN!; }
echo   body { font-family: 'Segoe UI', Arial, sans-serif; color:#222; margin:!MARGEM_BODY!; line-height:!LINE_H!; }
echo   table.topo { width:100%%; background:#1f2a44; color:#fff; border-collapse:collapse; margin-top:0; }
echo   table.topo td { border:none; padding:!PAD_TOPO!; vertical-align:middle; color:#fff; }
echo   table.topo h1 { margin:0; font-size:!H1_SIZE!; color:#fff; }
echo   table.topo p { margin:2px 0 0; font-size:!P_SIZE!; color:#d0d7e5; }
echo   .badge { background:#3d4968; padding:5px 10px; font-size:12px; font-weight:bold; display:inline-block; }
echo   table.dados { width:100%%; border-collapse:collapse; margin-top:!MT_TAB!; }
echo   table.dados td { padding:!PAD_TD!; border-bottom:1px solid #e2e6ee; font-size:!FONT_TD!; vertical-align:top; }
echo   table.dados td.l { width:28%%; font-weight:bold; color:#1f2a44; background:#f4f6fa; }
echo   .obs { margin-top:!MT_TAB!; }
echo   .obs h2 { font-size:!FONT_TD!; color:#1f2a44; margin:0 0 4px; text-transform:uppercase; }
echo   .obs div { border:1px solid #cfd6e3; background:#fafbfd; padding:!PAD_TD!; min-height:!MIN_OBS!; white-space:pre-wrap; font-size:!FONT_TD!; }
echo   .rodape { margin-top:!MT_TAB!; text-align:center; font-size:10px; color:#666; border-top:1px solid #ddd; padding-top:6px; }
echo   .rodape b { color:#1f2a44; }
echo ^</style^>^</head^>^<body^>
echo   ^<table class="topo"^>^<tr^>
echo     ^<td^>^<h1^>Laudo de Especificacoes Tecnicas^</h1^>^<p^>Diagnostico de Hardware e Sistema^</p^>^</td^>
echo     ^<td style="text-align:right;"^>!LOGO_HTML!^</td^>
echo   ^</tr^>^</table^>
echo   ^<table class="dados"^>
echo     ^<tr^>^<td class="l"^>Computador / Hostname^</td^>^<td^>!NOME!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Fabricante / Modelo^</td^>^<td^>!MODELO!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Numero de Serie / Tombo^</td^>^<td^>!SERIETOMBO!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Placa-mae^</td^>^<td^>!PLACAMAE!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Processador^</td^>^<td^>!CPU!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Memoria RAM^</td^>^<td^>!RAM!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Placa de video^</td^>^<td^>!GPU!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Armazenamento^</td^>^<td^>!DISCOS!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Sistema operacional^</td^>^<td^>!SISTEMA!^</td^>^</tr^>
echo     ^<tr^>^<td class="l"^>Endereco Fisico / MAC^</td^>^<td^>!MAC!^</td^>^</tr^>
echo   ^</table^>
echo   ^<div class="obs"^>^<h2^>Observacoes Tecnicas:^</h2^>^<div^>!OBS!^</div^>^</div^>
echo   ^<div class="rodape"^>Desenvolvido por ^<b^>Guilherme Fernandes^</b^> - Emitido em !DATA!^</div^>
echo ^</body^>^</html^>
)

rem ---------- Procura navegador portatil no pendrive ----------
set "NAV="
for %%d in (D E F G H I J K L M N O P Q R S T U V W Y Z) do (
  if not defined NAV if exist "%%d:\" (
    for /f "delims=" %%f in ('dir /b /s "%%d:\chrome.exe" "%%d:\firefox.exe" "%%d:\ChromePortable.exe" "%%d:\FirefoxPortable.exe" 2^>nul') do (
      if not defined NAV set "NAV=%%f"
    )
  )
)

echo.
if exist "!OUT!" (
  echo   [OK] Relatorio criado em:
  echo   !OUT!
) else (
  echo   [ERRO] Nao foi possivel salvar o arquivo em !OUT!
)
echo.
if defined NAV (
  start "" "!NAV!" "!OUT!"
) else if exist "%SystemRoot%\System32\mshta.exe" (
  start "" "%SystemRoot%\System32\mshta.exe" "!OUT!"
) else if exist "%SystemRoot%\explorer.exe" (
  start "" "%SystemRoot%\explorer.exe" /select,"!OUT!"
)
pause
goto :eof

:wm
set "%~1="
for /f "delims=" %%x in ('%~2 /value 2^>nul') do for /f "tokens=1,* delims==" %%a in ("%%x") do if /i "%%a"=="%~3" if not defined %~1 set "%~1=%%b"
exit /b

:addgpu
set "G=%~1"
echo !G!| find /i "Basic" >nul && exit /b
echo !G!| find /i "Virtual" >nul && exit /b
echo !G!| find /i "Remote" >nul && exit /b
if defined GPU (set "GPU=!GPU! / !G!") else set "GPU=!G!"
exit /b

:memline
set "K=%~1"
set "V=%~2"
if /i "!K!"=="Capacity" if defined V call :addcap
if /i "!K!"=="SMBIOSMemoryType" if not defined CODE if defined V if not "!V!"=="0" set "CODE=!V!"
if /i "!K!"=="Speed" if not defined SPD if defined V set "SPD=!V!"
if /i "!K!"=="PartNumber" if defined V set "PN=!PN! !V!"
exit /b

:addcap
set "CM=!V:~0,-6!"
if not defined CM exit /b
set /a QTD+=1
set /a TOTM+=CM
set /a GBP=(CM*931+500000)/1000000
if defined TAMS (set "TAMS=!TAMS! + !GBP! GB") else set "TAMS=!GBP! GB"
exit /b

:diskline
set "K=%~1"
set "V=%~2"
if /i "!K!"=="InterfaceType" set "IT=!V!"
if /i "!K!"=="Model" set "DM=!V!"
if /i "!K!"=="Size" call :adddisk
exit /b

:adddisk
if /i "!IT!"=="USB" exit /b
set "SM=!V:~0,-6!"
if not defined SM exit /b
set /a G1=(SM+500)/1000
set /a T1=SM/1000000
set /a F1=SM%%1000000/100000
set "TAMD=!G1! GB"
if !SM! GEQ 900000 set "TAMD=!T1!.!F1! TB"
set "TIPO=Disco"
echo !DM!| find /i "SSD" >nul && set "TIPO=SSD"
echo !DM!| find /i "NVMe" >nul && set "TIPO=SSD NVMe"
set "LINHA=!TIPO! - !DM! - !TAMD!"
if defined DISCOS (set "DISCOS=!DISCOS!!BR!!LINHA!") else set "DISCOS=!LINHA!"
exit /b

:rg
set "%~1="
for /f "tokens=2,*" %%a in ('reg query "%~2" /v %~3 2^>nul ^| find /i "%~3"') do set "%~1=%%b"
exit /b

:osoff
reg load HKLM\DanteOsOff "%~1:\Windows\System32\config\SOFTWARE" >nul 2>&1
if errorlevel 1 exit /b
set "O1="
set "O2="
call :rg O1 "HKLM\DanteOsOff\Microsoft\Windows NT\CurrentVersion" ProductName
call :rg O2 "HKLM\DanteOsOff\Microsoft\Windows NT\CurrentVersion" CurrentBuild
if not defined O1 (
  reg unload HKLM\DanteOsOff >nul 2>&1
  exit /b
)
set "O3=32 bits"
if exist "%~1:\Windows\SysWOW64" set "O3=64 bits"
if defined O2 if !O2! GEQ 22000 set "O1=!O1:Windows 10=Windows 11!"
set "LINHA=!O1! (!O3!) - Build !O2! - em %~1:"
if defined SISTEMA (set "SISTEMA=!SISTEMA!!BR!!LINHA!") else set "SISTEMA=!LINHA!"
reg unload HKLM\DanteOsOff >nul 2>&1
exit /b

:nicline
set "K=%~1"
set "V=%~2"
if /i "!K!"=="MACAddress" set "MC="
if /i "!K!"=="MACAddress" if defined V set "MC=!V::=-!"
if /i "!K!"=="Name" if defined MC call :addmacline "!MC!" "!V!"
exit /b

:getmacline
echo %~3| find "-" >nul || exit /b
call :addmacline "%~3" "%~2"
exit /b

:addmacline
set "NN=%~2"
for %%t in (Bluetooth Virtual VMware Hyper-V TAP Miniport Loopback) do echo !NN!| find /i "%%t" >nul && exit /b
set "LINHA=%~1 (%~2)"
if defined MAC (set "MAC=!MAC!!BR!!LINHA!") else set "MAC=!LINHA!"
exit /b