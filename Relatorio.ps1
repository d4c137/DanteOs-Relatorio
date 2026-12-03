# DanteOs - Gerador de Relatorio de Especificacoes (v4.1 - AB Multiboot / WinPE)
$ErrorActionPreference = 'SilentlyContinue'
$pasta = if ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path } else { [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\') }
$unidadeScript = if ($pasta) { Split-Path -Qualifier $pasta } else { $null }

# Mostra o erro em vez de fechar a janela sozinha (e devolve codigo 1 ao .bat)
trap {
  Write-Host ""
  Write-Host "  [ERRO] $($_.Exception.Message)" -ForegroundColor Red
  Write-Host "  Linha: $($_.InvocationInfo.ScriptLineNumber)" -ForegroundColor Red
  Read-Host "  Aperte ENTER para fechar"
  exit 1
}

function EscaparHtml($texto) {
  if ([string]::IsNullOrWhiteSpace([string]$texto)) { return '' }
  $str = [string]$texto
  if ([Type]::GetType('System.Net.WebUtility')) {
    return [System.Net.WebUtility]::HtmlEncode($str)
  }
  return $str.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;').Replace('"','&quot;')
}

function Get-DadosCim {
  param([string]$Classe, [string]$Namespace = 'root\cimv2')
  $res = $null
  if (Get-Command Get-CimInstance -ErrorAction SilentlyContinue) {
    $res = Get-CimInstance -Namespace $Namespace -ClassName $Classe -ErrorAction SilentlyContinue
  }
  if (-not $res -and (Get-Command Get-WmiObject -ErrorAction SilentlyContinue)) {
    $res = Get-WmiObject -Namespace $Namespace -Class $Classe -ErrorAction SilentlyContinue
  }
  return ,@($res | Where-Object { $_ })
}

Write-Host ""
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host "       DanteOs - Diagnostico e Especificacoes     " -ForegroundColor Cyan
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  [1/5] Coletando dados do sistema e placa-mae..." -ForegroundColor Yellow

$regBios = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\BIOS' -ErrorAction SilentlyContinue

# ---------- Computador & BIOS ----------
$csList   = Get-DadosCim 'Win32_ComputerSystem'
$cs       = if ($csList.Count -gt 0) { $csList[0] } else { $null }

$biosList = Get-DadosCim 'Win32_BIOS'
$bios     = if ($biosList.Count -gt 0) { $biosList[0] } else { $null }

$nomePC = "$env:COMPUTERNAME".Trim()
if (-not $nomePC -and $cs) { $nomePC = "$($cs.Name)".Trim() }
if (-not $nomePC) { $nomePC = "PC_Diagnostico" }
$nomeArquivoPC = ($nomePC -replace '[\\/:*?"<>|\s]+', '_')

$fab = if ($cs -and $cs.Manufacturer) { "$($cs.Manufacturer)".Trim() } elseif ($regBios) { "$($regBios.SystemManufacturer)".Trim() } else { '' }
$mod = if ($cs -and $cs.Model) { "$($cs.Model)".Trim() } elseif ($regBios) { "$($regBios.SystemProductName)".Trim() } else { '' }
$modelo = ("$fab $mod").Trim()
if (-not $modelo -or $modelo -match 'System Product Name' -or $modelo -match 'To Be Filled' -or $modelo -match 'O\.E\.M') {
  $modelo = 'Desktop Montado / Nao identificado'
}

$serial = if ($bios) { "$($bios.SerialNumber)".Trim() } else { '' }
if (-not $serial -or $serial -match 'O\.E\.M' -or $serial -match 'To Be Filled' -or $serial -match 'Default' -or $serial -match 'None' -or $serial -match '0123456789' -or $serial -match 'System Serial') {
  $serial = ''
}

# ---------- Placa-mae ----------
$mbList   = Get-DadosCim 'Win32_BaseBoard'
$mb       = if ($mbList.Count -gt 0) { $mbList[0] } else { $null }
$mbFab    = if ($mb -and $mb.Manufacturer) { "$($mb.Manufacturer)".Trim() } elseif ($regBios) { "$($regBios.BaseBoardManufacturer)".Trim() } else { '' }
$mbProd   = if ($mb -and $mb.Product) { "$($mb.Product)".Trim() } elseif ($regBios) { "$($regBios.BaseBoardProduct)".Trim() } else { '' }
$placaMae = ("$mbFab $mbProd").Trim()
if (-not $placaMae -or $placaMae -match 'To Be Filled' -or $placaMae -match 'O\.E\.M') {
  $placaMae = 'Nao identificada'
}

# ---------- Processador ----------
Write-Host "  [2/5] Coletando processador e memoria RAM..." -ForegroundColor Yellow
$cpuList = Get-DadosCim 'Win32_Processor'
$cpuObj  = if ($cpuList.Count -gt 0) { $cpuList[0] } else { $null }
$cpu     = if ($cpuObj) { ("$($cpuObj.Name)" -replace '\s+', ' ').Trim() } else { '' }

if (-not $cpu) {
  $regCpu = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction SilentlyContinue
  if ($regCpu) { $cpu = ("$($regCpu.ProcessorNameString)" -replace '\s+', ' ').Trim() }
}

$threads = 0
$nucleos = 0
foreach ($p in $cpuList) {
  if ($p.NumberOfLogicalProcessors) { $threads += [int]$p.NumberOfLogicalProcessors }
  if ($p.NumberOfCores) { $nucleos += [int]$p.NumberOfCores }
}
if ($threads -le 0) { $threads = [Environment]::ProcessorCount }
if ($nucleos -le 0 -and $threads -gt 0) { $nucleos = $threads }

if ($cpu -and $threads -gt 0) {
  $cpu += " ($nucleos nucleos / $threads threads)"
}
if (-not $cpu) { $cpu = 'Nao identificado' }

# ---------- Memoria RAM ----------
$pentes = Get-DadosCim 'Win32_PhysicalMemory'
$totalBytes = 0
$freqs = @()
$tams  = @()

foreach ($p in $pentes) {
  if ($p.Capacity) {
    $totalBytes += [double]$p.Capacity
    $gbPente = [math]::Round([double]$p.Capacity / 1GB)
    $tams += "${gbPente}GB"
  }
  $fAtual = if ($p.ConfiguredClockSpeed) { $p.ConfiguredClockSpeed } else { $p.Speed }
  if ($fAtual -and $fAtual -gt 0 -and ($freqs -notcontains $fAtual)) {
    $freqs += $fAtual
  }
}

if ($totalBytes -le 0 -and $cs -and $cs.TotalPhysicalMemory) {
  $totalBytes = [double]$cs.TotalPhysicalMemory
}
$totalGB = if ($totalBytes -gt 0) { [math]::Round($totalBytes / 1GB) } else { 0 }

$tipos = @{
  20='DDR'; 21='DDR2'; 22='DDR2 FB-DIMM'; 24='DDR3'; 26='DDR4';
  27='LPDDR'; 28='LPDDR2'; 29='LPDDR3'; 30='LPDDR4'; 34='DDR5'; 35='LPDDR5'
}

$p1 = if ($pentes.Count -gt 0) { $pentes[0] } else { $null }
$freqStr = if ($freqs.Count -gt 0) { ($freqs -join '/') + ' MHz' } else { '' }
$ddr = $null

if ($p1) {
  foreach ($c in @($p1.SMBIOSMemoryType, $p1.MemoryType)) {
    if (-not $ddr -and $c -and $tipos.ContainsKey([int]$c)) {
      $ddr = $tipos[[int]$c]
    }
  }
}
if (-not $ddr) {
  foreach ($p in $pentes) {
    if ("$($p.PartNumber) $($p.Name)" -match '(LP)?DDR[2-5]') {
      $ddr = $Matches[0].ToUpper()
      break
    }
  }
}
if (-not $ddr -and $freqs.Count -gt 0) {
  $fRef = $freqs[0]
  if     ($fRef -ge 4000) { $ddr = 'DDR5 (estimado)' }
  elseif ($fRef -ge 2133) { $ddr = 'DDR4 (estimado)' }
  elseif ($fRef -ge 1333) { $ddr = 'DDR3 (estimado)' }
  elseif ($fRef -ge 667)  { $ddr = 'DDR2/DDR3 (estimado)' }
  else                    { $ddr = 'DDR/DDR2 (estimado)' }
}
if (-not $ddr) { $ddr = 'Tipo nao informado' }

if ($totalGB -gt 0) {
  $ram = "$totalGB GB $ddr"
  if ($freqStr) { $ram += " ($freqStr)" }
  if ($tams.Count -gt 0) {
    $tamTexto = $tams -join ' + '
    $ram += " - $($tams.Count) slot(s): [$tamTexto]"
  }
} else {
  $ram = 'Nao identificada'
}

# ---------- Placa de video ----------
Write-Host "  [3/5] Verificando graficos, armazenamento e bateria..." -ForegroundColor Yellow
$gpusRaw = Get-DadosCim 'Win32_VideoController'
$listaGpu = @()
foreach ($g in $gpusRaw) {
  if ($g.Name -and $g.Name -notmatch 'Basic' -and $g.Name -notmatch 'Remote' -and $g.Name -notmatch 'Virtual' -and $g.Name -notmatch 'Parsec' -and $g.Name -notmatch 'Citrix') {
    $vram = if ($g.AdapterRAM -and $g.AdapterRAM -gt 0) { " ($([math]::Round([double]$g.AdapterRAM / 1MB)) MB)" } else { "" }
    $nomeGpuEsc = EscaparHtml $g.Name.Trim()
    $listaGpu += "${nomeGpuEsc}${vram}"
  }
}
$gpu = if ($listaGpu.Count -gt 0) { $listaGpu -join '<br>' } else { 'Nao identificada' }

# ---------- Armazenamento ----------
function FmtTam($bytes) {
  $gb = [double]$bytes / 1e9
  if ($gb -ge 900) { return ('{0:N1} TB' -f ($gb / 1000)) }
  return ('{0:N0} GB' -f $gb)
}

$discoScriptNum = -1
if ($unidadeScript) {
  $letra = $unidadeScript.Replace(':','')
  $part = Get-Partition -DriveLetter $letra -ErrorAction SilentlyContinue
  if ($part) { $discoScriptNum = $part.DiskNumber }
}

$listaDiscos = @()
$fisAll = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
$fis = @()
foreach ($d in $fisAll) {
  if ($d.BusType -ne 'USB' -and "$($d.DeviceId)" -ne "$discoScriptNum") {
    $fis += $d
  }
}

if ($fis.Count -gt 0) {
  foreach ($d in $fis) {
    $tipo = switch ("$($d.MediaType)") { 'SSD' {'SSD'} 'HDD' {'HD'} default {'Disco'} }
    if ($d.BusType -eq 'NVMe') { $tipo = 'SSD NVMe' }
    $saude = switch ("$($d.HealthStatus)") {
      'Healthy'   { '<span class="ok">Saudavel</span>' }
      'Warning'   { '<span class="warn">Alerta</span>' }
      'Unhealthy' { '<span class="err">Critico</span>' }
      default     { '' }
    }
    $nomeDisco = EscaparHtml ("$($d.FriendlyName)".Trim())
    $item = if ($nomeDisco) { "<b>$tipo</b> - $nomeDisco ($(FmtTam $d.Size))" } else { "<b>$tipo</b> ($(FmtTam $d.Size))" }
    if ($saude) { $item += " - $saude" }
    $listaDiscos += $item
  }
} else {
  $diskDrives = Get-DadosCim 'Win32_DiskDrive'
  foreach ($d in $diskDrives) {
    if ($d.InterfaceType -ne 'USB' -and $d.Index -ne $discoScriptNum) {
      $status = if ($d.Status -eq 'OK') { '<span class="ok">OK</span>' } else { EscaparHtml $d.Status }
      $nomeMod = EscaparHtml ("$($d.Model)".Trim())
      $listaDiscos += "$nomeMod ($(FmtTam $d.Size)) - $status"
    }
  }
}
if ($listaDiscos.Count -eq 0) { $listaDiscos = @('Nenhum disco interno identificado') }
$discosHtml = $listaDiscos -join '<br>'

# ---------- Particoes Locais ----------
$volumesAll = Get-DadosCim 'Win32_LogicalDisk'
if ($volumesAll.Count -eq 0) {
  $volumesAll = @()
  foreach ($di in [System.IO.DriveInfo]::GetDrives()) {
    try {
      if ($di.IsReady) {
        $tipoDrv = 0
        if ("$($di.DriveType)" -eq 'Fixed') { $tipoDrv = 3 }
        elseif ("$($di.DriveType)" -eq 'Removable') { $tipoDrv = 2 }
        $volumesAll += New-Object PSObject -Property @{
          DeviceID  = $di.Name.TrimEnd('\')
          DriveType = $tipoDrv
          Size      = $di.TotalSize
          FreeSpace = $di.AvailableFreeSpace
        }
      }
    } catch {}
  }
}

$listaVols = @()
foreach ($v in $volumesAll) {
  if ($v.DriveType -eq 3 -and $v.DeviceID -ne $unidadeScript -and $v.DeviceID -ne 'X:' -and $v.Size -gt 0) {
    $livreGB  = [math]::Round([double]$v.FreeSpace / 1GB, 1)
    $totGB    = [math]::Round([double]$v.Size / 1GB, 1)
    $pctLivre = [math]::Round(([double]$v.FreeSpace / [double]$v.Size) * 100)
    $listaVols += "<b>$($v.DeviceID)</b> $livreGB GB livres de $totGB GB ($pctLivre% livre)"
  }
}
$volsHtml = if ($listaVols.Count -gt 0) { $listaVols -join ' &nbsp;|&nbsp; ' } else { 'Nao disponivel' }

# ---------- Bateria ----------
$batList = Get-DadosCim 'Win32_Battery'
$bat = if ($batList.Count -gt 0) { $batList[0] } else { $null }
$batHtml = $null
if ($bat) {
  $carga = "$($bat.EstimatedChargeRemaining)%"
  $batStaticList = Get-DadosCim -Classe BatteryStaticData -Namespace 'root\wmi'
  $batFullList   = Get-DadosCim -Classe BatteryFullChargedCapacity -Namespace 'root\wmi'
  $batStatic = if ($batStaticList.Count -gt 0) { $batStaticList[0] } else { $null }
  $batFull   = if ($batFullList.Count -gt 0) { $batFullList[0] } else { $null }
  if ($batStatic -and $batFull -and $batStatic.DesignedCapacity -gt 0 -and $batFull.FullChargedCapacity -gt 0) {
    $saudeBat = [math]::Min(100, [math]::Round(($batFull.FullChargedCapacity / $batStatic.DesignedCapacity) * 100))
    $corBat = if ($saudeBat -ge 75) { 'ok' } elseif ($saudeBat -ge 50) { 'warn' } else { 'err' }
    $batHtml = "Carga atual: $carga &nbsp;|&nbsp; Saude/Capacidade: <span class=`"$corBat`">$saudeBat%</span> ($($batFull.FullChargedCapacity) / $($batStatic.DesignedCapacity) mWh)"
  } else {
    $batHtml = "Detectada (Carga atual: $carga)"
  }
}

# ---------- Sistema Operacional ----------
Write-Host "  [4/5] Verificando sistema operacional e rede..." -ForegroundColor Yellow
$soList = Get-DadosCim 'Win32_OperatingSystem'
$so     = if ($soList.Count -gt 0) { $soList[0] } else { $null }
$soNome = if ($so) { "$($so.Caption)".Trim() } else { '' }
$soArq   = if ($so -and $so.OSArchitecture) { $so.OSArchitecture } else { $env:PROCESSOR_ARCHITECTURE }
$soBuild = if ($so -and $so.BuildNumber) { $so.BuildNumber } else { '' }
$emWinPE = (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\MiniNT') -or ($env:SystemDrive -eq 'X:') -or ("$soNome" -match 'Preinstallation|Windows PE|WinPE')

$sistemaPE = $null
if ($emWinPE) {
  $listaSO = @()
  foreach ($v in $volumesAll) {
    $drv = $v.DeviceID
    if (-not $drv -or $drv -eq 'X:' -or $drv -eq $unidadeScript -or $drv -eq $env:SystemDrive) { continue }
    $hiveSoft = "$drv\Windows\System32\config\SOFTWARE"
    if (-not (Test-Path $hiveSoft)) { continue }
    $chaveTemp = 'HKLM\DanteOsOfflineSoft'
    & reg.exe load $chaveTemp "$hiveSoft" >$null 2>&1
    if ($LASTEXITCODE -ne 0) { continue }
    $regOff = Get-ItemProperty 'HKLM:\DanteOsOfflineSoft\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    if ($regOff -and $regOff.ProductName) {
      $nomeOff  = "$($regOff.ProductName)".Trim()
      $buildOff = "$($regOff.CurrentBuild)".Trim()
      if ($buildOff -and [int]$buildOff -ge 22000 -and $nomeOff -match 'Windows 10') {
        $nomeOff = $nomeOff -replace 'Windows 10', 'Windows 11'
      }
      $verOff = "$($regOff.DisplayVersion)".Trim()
      $arqOff = if (Test-Path "$drv\Windows\SysWOW64") { '64 bits' } else { '32 bits' }
      $txtOff = "$(EscaparHtml $nomeOff) ($arqOff) - Build $buildOff"
      if ($verOff) { $txtOff += " - Versao $verOff" }
      $listaSO += "$txtOff - em $drv"
    }
    $regOff = $null
    [gc]::Collect()
    Start-Sleep -Milliseconds 150
    & reg.exe unload $chaveTemp >$null 2>&1
  }
  if ($listaSO.Count -gt 0) {
    $sistemaPE = $listaSO -join '<br>'
  } else {
    $sistemaPE = 'Nenhum Windows instalado no disco (Boot via Pendrive)'
  }
} else {
  $regWin = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
  if (-not $soNome -and $regWin) { $soNome = "$($regWin.ProductName)".Trim() }
  if (-not $soBuild -and $regWin) { $soBuild = $regWin.CurrentBuild }
  if ($soBuild -and [int]$soBuild -ge 22000 -and $soNome -match 'Windows 10') {
    $soNome = $soNome -replace 'Windows 10', 'Windows 11'
  }
}

$hSoNome = EscaparHtml $soNome
if ($sistemaPE) {
  $sistema = $sistemaPE
} elseif ($soBuild) {
  $sistema = "$hSoNome ($soArq) - Build $soBuild"
} else {
  $sistema = "$hSoNome"
}

# ---------- Endereco Fisico (MAC) ----------
$listaMac = @()
try {
  foreach ($nic in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    $tipoNic = "$($nic.NetworkInterfaceType)"
    if ($tipoNic -notmatch 'Ethernet|Wireless80211') { continue }
    if ("$($nic.Description) $($nic.Name)" -match 'Virtual|VMware|VirtualBox|Hyper-V|vEthernet|Bluetooth|TAP-|Pseudo|Loopback|Miniport|VPN|Npcap') { continue }
    $macBruto = "$($nic.GetPhysicalAddress())"
    if ($macBruto.Length -ne 12) { continue }
    $macFmt = $macBruto -replace '(.{2})(?!$)', '$1-'
    $rotuloNic = if ($tipoNic -match 'Wireless') { 'Wi-Fi' } else { 'Ethernet' }
    $listaMac += "<b>$rotuloNic</b>: $macFmt - $(EscaparHtml $nic.Description)"
  }
} catch {}
$macHtml = if ($listaMac.Count -gt 0) { $listaMac -join '<br>' } else { 'Nao identificado' }

# ---------- Busca Automatica da Logo ----------
$logoHtml = '<div class="badge">DC Informatica</div>'
$arquivosPasta = Get-ChildItem -Path $pasta -File -ErrorAction SilentlyContinue
foreach ($arq in $arquivosPasta) {
  if ($arq.Extension -match '^\.(png|jpg|jpeg|webp|bmp|svg)$') {
    $ext = $arq.Extension.ToLower().TrimStart('.')
    if ($ext -eq 'jpg') { $ext = 'jpeg' }
    if ($ext -eq 'svg') { $ext = 'svg+xml' }
    $bytesLogo = [System.IO.File]::ReadAllBytes($arq.FullName)
    $b64Logo = [Convert]::ToBase64String($bytesLogo)
    $logoHtml = "<img src=`"data:image/$ext;base64,$b64Logo`" alt=`"Logo`" class=`"logo-img`" />"
    Write-Host "  [INFO] Logo carregada: $($arq.Name)" -ForegroundColor Cyan
    break
  }
}

# ---------- Entradas Manuais (Tombo, OBS e Layout) ----------
Write-Host ""
$tombo = Read-Host "  Digite o numero do TOMBO / Patrimonio (ou ENTER se nao houver)"
$tomboLimpo = "$tombo".Trim()

if ($serial -and $tomboLimpo) {
  $serieTomboHtml = "$(EscaparHtml $serial) &nbsp;/&nbsp; <b>Tombo: $(EscaparHtml $tomboLimpo)</b>"
} elseif ($tomboLimpo) {
  $serieTomboHtml = "<b>$(EscaparHtml $tomboLimpo)</b>"
} elseif ($serial) {
  $serieTomboHtml = EscaparHtml $serial
} else {
  $serieTomboHtml = 'Nao informado'
}

$obs = Read-Host "  Digite a OBS tecnica (ou aperte ENTER para deixar em branco)"
$obsHtml = EscaparHtml $obs
if (-not $obsHtml) { $obsHtml = 'Nenhuma observacao registrada.' }

$modoMeiaFolha = Read-Host "  Imprimir na parte de BAIXO da OS (meia folha)? [S/N] (ENTER = N)"
$isMeiaFolha = ($modoMeiaFolha -match '^[sS]')

$data = Get-Date -Format 'dd/MM/yyyy HH:mm'
$dataArq = Get-Date -Format 'yyyy-MM-dd_HH-mm'
$linhaBateria = if ($batHtml) { "<tr><td class=`"l`">Bateria</td><td>$batHtml</td></tr>" } else { "" }

$hNomePC   = EscaparHtml $nomePC
$hModelo   = EscaparHtml $modelo
$hPlacaMae = EscaparHtml $placaMae
$hCpu      = EscaparHtml $cpu
$hRam      = EscaparHtml $ram

if ($isMeiaFolha) {
  $cssLayout = @"
  @page { size: A4; margin: 8mm 12mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color:#222; margin: 155mm 0 0 0; line-height: 1.15; }
  .topo { background:#1f2a44; color:#fff; padding: 6px 14px; border-radius: 5px; display:flex; justify-content:space-between; align-items:center; }
  .topo h1 { margin:0; font-size: 14px; }
  .topo p { margin: 1px 0 0; font-size: 10px; opacity:.85; }
  .badge { background:rgba(255,255,255,0.15); padding: 4px 8px; border-radius:4px; font-size: 11px; font-weight:600; }
  .logo-img { max-height: 36px; max-width: 140px; object-fit:contain; border-radius:4px; border:1px solid rgba(255,255,255,0.18); background:#fff; padding:2px; }
  table { width:100%; border-collapse:collapse; margin-top: 6px; }
  td { padding: 3px 8px; border-bottom:1px solid #e2e6ee; font-size: 10.5px; vertical-align:top; }
  td.l { width:28%; font-weight:600; color:#1f2a44; background:#f4f6fa; }
  .ok { color:#157347; font-weight:600; }
  .warn { color:#b45309; font-weight:600; }
  .err { color:#b91c1c; font-weight:600; }
  .obs { margin-top: 6px; }
  .obs h2 { font-size: 10.5px; color:#1f2a44; margin: 0 0 3px; text-transform:uppercase; letter-spacing:0.5px; }
  .obs div { border:1px solid #cfd6e3; background:#fafbfd; border-radius:4px; padding: 5px 8px; min-height: 28px; white-space:pre-wrap; font-size: 10.5px; }
  .rodape { margin-top: 6px; text-align:center; font-size: 9.5px; color:#666; border-top:1px solid #ddd; padding-top: 4px; }
  .rodape b { color:#1f2a44; }
"@
} else {
  $cssLayout = @"
  @page { size: A4; margin: 12mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color:#222; margin:0; line-height:1.4; }
  .topo { background:#1f2a44; color:#fff; padding:14px 22px; border-radius:6px; display:flex; justify-content:space-between; align-items:center; }
  .topo h1 { margin:0; font-size:20px; }
  .topo p { margin:3px 0 0; font-size:12px; opacity:.85; }
  .badge { background:rgba(255,255,255,0.15); padding:6px 12px; border-radius:4px; font-size:13px; font-weight:600; }
  .logo-img { max-height:66px; max-width:210px; object-fit:contain; border-radius:6px; border:1px solid rgba(255,255,255,0.18); background:#fff; padding:3px; }
  table { width:100%; border-collapse:collapse; margin-top:14px; }
  td { padding:8px 12px; border-bottom:1px solid #e2e6ee; font-size:13px; vertical-align:top; }
  td.l { width:28%; font-weight:600; color:#1f2a44; background:#f4f6fa; }
  .ok { color:#157347; font-weight:600; }
  .warn { color:#b45309; font-weight:600; }
  .err { color:#b91c1c; font-weight:600; }
  .obs { margin-top:14px; }
  .obs h2 { font-size:13px; color:#1f2a44; margin:0 0 6px; text-transform:uppercase; letter-spacing:0.5px; }
  .obs div { border:1px solid #cfd6e3; background:#fafbfd; border-radius:6px; padding:10px 12px; min-height:60px; white-space:pre-wrap; font-size:13px; }
  .rodape { margin-top:16px; text-align:center; font-size:11px; color:#666; border-top:1px solid #ddd; padding-top:8px; }
  .rodape b { color:#1f2a44; }
"@
}

$html = @"
<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8">
<title>Relatorio - $hNomePC</title>
<style>
$cssLayout
</style></head><body>
  <div class="topo">
    <div><h1>Laudo de Especificacoes Tecnicas</h1><p>Diagnostico de Hardware e Sistema</p></div>
    $logoHtml
  </div>
  <table>
    <tr><td class="l">Computador / Hostname</td><td>$hNomePC</td></tr>
    <tr><td class="l">Fabricante / Modelo</td><td>$hModelo</td></tr>
    <tr><td class="l">Numero de Serie / Tombo</td><td>$serieTomboHtml</td></tr>
    <tr><td class="l">Placa-mae</td><td>$hPlacaMae</td></tr>
    <tr><td class="l">Processador</td><td>$hCpu</td></tr>
    <tr><td class="l">Memoria RAM</td><td>$hRam</td></tr>
    <tr><td class="l">Placa de Video</td><td>$gpu</td></tr>
    <tr><td class="l">Armazenamento</td><td>$discosHtml</td></tr>
    <tr><td class="l">Particoes Locais</td><td>$volsHtml</td></tr>
    $linhaBateria
    <tr><td class="l">Sistema Operacional</td><td>$sistema</td></tr>
    <tr><td class="l">Endereco Fisico (MAC)</td><td>$macHtml</td></tr>
  </table>
  <div class="obs"><h2>Observacoes Tecnicas:</h2><div>$obsHtml</div></div>
  <div class="rodape">Desenvolvido por <b>Guilherme Fernandes</b> &nbsp;|&nbsp; Data de emissao: $data</div>
</body></html>
"@

# ---------- Escolha da Pasta Gravavel (Resolve ISO/Drive Virtual do AB Multiboot) ----------
function Test-PastaGravavel($dir) {
  if (-not $dir) { return $false }
  try {
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $teste = Join-Path $dir (".wtest_" + [guid]::NewGuid().ToString("N").Substring(0,6))
    [System.IO.File]::WriteAllText($teste, "ok")
    Remove-Item $teste -Force -ErrorAction SilentlyContinue
    return $true
  } catch {
    return $false
  }
}

# Pastas separadas: PDF_PE (WinPE / AB Multiboot) e PDF (Windows normal)
$subPasta = if ($emWinPE) { 'PDF_PE' } else { 'PDF' }
$pastaDestino = $null
$pastaLocal = Join-Path $pasta $subPasta
if (Test-PastaGravavel $pastaLocal) {
  $pastaDestino = $pastaLocal
} else {
  foreach ($v in @($volumesAll | Sort-Object { if ($_.DriveType -eq 2) { 0 } else { 1 } })) {
    $drv = $v.DeviceID
    if ($drv -and $drv -ne 'X:' -and $drv -ne 'C:') {
      $cand = "$drv\Relatorios_DanteOs\$subPasta"
      if (Test-PastaGravavel $cand) {
        $pastaDestino = $cand
        break
      }
    }
  }
  if (-not $pastaDestino) {
    $desk = [Environment]::GetFolderPath('Desktop')
    if (-not $desk -or -not (Test-Path $desk)) { $desk = "X:\Users\Default\Desktop" }
    if (Test-PastaGravavel $desk) { $pastaDestino = $desk } else { $pastaDestino = $env:TEMP }
  }
}

$sufixoArq = if ($isMeiaFolha) { '_MeiaFolha' } else { '' }
$htmlPath = Join-Path $pastaDestino "Relatorio_${nomeArquivoPC}_${dataArq}${sufixoArq}.html"
$pdfPath  = Join-Path $pastaDestino "Relatorio_${nomeArquivoPC}_${dataArq}${sufixoArq}.pdf"

try {
  [System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding($true)))
} catch {
  $html | Out-File -FilePath $htmlPath -Encoding UTF8 -Force
}

if (-not (Test-Path $htmlPath)) {
  Write-Host "  [ERRO] Falha critica ao salvar o relatorio em: $pastaDestino" -ForegroundColor Red
  Read-Host "  Aperte ENTER para fechar"
  exit 1
}

function Find-Navegador {
  foreach ($v in $volumesAll) {
    $drv = $v.DeviceID
    if ($drv -and $drv -ne 'X:' -and ($emWinPE -or $drv -eq $unidadeScript)) {
      $portateis = Get-ChildItem -Path "$drv\" -Filter "*.exe" -Recurse -Depth 3 -ErrorAction SilentlyContinue
      foreach ($exe in $portateis) {
        if ($exe.Name -match '^(ChromePortable|FirefoxPortable|OperaPortable|chrome|msedge|opera|firefox|brave)\.exe$') {
          return $exe.FullName
        }
      }
    }
  }
  $rel = @(
    'Program Files\Microsoft\Edge\Application\msedge.exe',
    'Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
    'Program Files\Google\Chrome\Application\chrome.exe',
    'Program Files (x86)\Google\Chrome\Application\chrome.exe',
    'Program Files\Opera\opera.exe',
    'Program Files (x86)\Opera\opera.exe'
  )
  if ($env:LocalAppData -and (Test-Path "$env:LocalAppData\Programs\Opera\opera.exe")) {
    return "$env:LocalAppData\Programs\Opera\opera.exe"
  }
  foreach ($l in [char[]]'CDEFGHIJKLMNOPQRSTUVWXYZ') {
    foreach ($r in $rel) {
      $c = "${l}:\$r"
      if (Test-Path $c) { return $c }
    }
  }
  return $null
}

Write-Host "  Procurando navegador..." -ForegroundColor Yellow
$nav = Find-Navegador
$url = (New-Object System.Uri $htmlPath).AbsoluteUri

Write-Host "  [5/5] Gerando relatorio..." -ForegroundColor Yellow
if ($nav -and ($nav -notmatch 'Portable\.exe$')) {
  $perfil = Join-Path $env:TEMP ("danteos_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  try {
    $proc = Start-Process -FilePath $nav -PassThru -WindowStyle Hidden -ArgumentList @(
      '--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
      '--disable-extensions', '--no-pdf-header-footer', '--no-sandbox',
      "--user-data-dir=`"$perfil`"", "--print-to-pdf=`"$pdfPath`"", "`"$url`""
    )
    if (-not $proc.WaitForExit(20000)) { try { $proc.Kill() } catch {} }
    for ($i = 0; $i -lt 20 -and -not (Test-Path $pdfPath); $i++) { Start-Sleep -Milliseconds 300 }
  } catch {}
  finally {
    if (Test-Path $perfil) { Remove-Item $perfil -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

if (Test-Path $pdfPath) {
  Remove-Item $htmlPath -Force
  Write-Host ""
  Write-Host "  [OK] PDF gerado com sucesso:" -ForegroundColor Green
  Write-Host "  $pdfPath"
  Start-Process -FilePath $nav -ArgumentList "`"$pdfPath`""
} else {
  Write-Host ""
  Write-Host "  [OK] Relatorio HTML salvo em:" -ForegroundColor Green
  Write-Host "  $htmlPath"
  if ($nav) {
    Start-Process -FilePath $nav -ArgumentList "`"$htmlPath`""
  } elseif (Test-Path "$env:SystemRoot\System32\mshta.exe") {
    Start-Process -FilePath "$env:SystemRoot\System32\mshta.exe" -ArgumentList "`"$htmlPath`""
  } elseif (Test-Path "$env:SystemRoot\explorer.exe") {
    Start-Process "$env:SystemRoot\explorer.exe" -ArgumentList "/select,`"$htmlPath`""
  }
}

Write-Host ""
Read-Host "  Aperte ENTER para fechar"
exit 0