using System.Diagnostics;
using System.Globalization;
using System.Net;
using System.Net.NetworkInformation;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;

Console.OutputEncoding = Encoding.UTF8;

string pastaBase = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);

Console.WriteLine();
Console.ForegroundColor = ConsoleColor.Cyan;
Console.WriteLine("  ================================================");
Console.WriteLine("       DanteOs - Diagnostico e Especificacoes     ");
Console.WriteLine("  ================================================");
Console.ResetColor();
Console.WriteLine();

// ---------- [1/5] Sistema, Fabricante, Serial e Placa-mae ----------
Console.ForegroundColor = ConsoleColor.Yellow;
Console.WriteLine("  [1/5] Coletando dados do sistema e placa-mae...");
Console.ResetColor();

string nomePC = Environment.MachineName;
if (string.IsNullOrWhiteSpace(nomePC)) nomePC = LerArquivo("/etc/hostname");
if (string.IsNullOrWhiteSpace(nomePC)) nomePC = "PC_Linux";
string nomeArquivoPC = Regex.Replace(nomePC, @"[\\/:*?""<>|\s]+", "_");

string fab = LerDmi("sys_vendor");
string mod = LerDmi("product_name");
string modelo = $"{fab} {mod}".Trim();
if (string.IsNullOrWhiteSpace(modelo) || Regex.IsMatch(modelo, @"System Product Name|To Be Filled|O\.E\.M|Default", RegexOptions.IgnoreCase))
    modelo = "Desktop Montado / Nao identificado";

string serial = LerDmi("product_serial");
if (string.IsNullOrWhiteSpace(serial) || Regex.IsMatch(serial, @"O\.E\.M|To Be Filled|Default|None|0123456789|System Serial|Not Specified", RegexOptions.IgnoreCase))
    serial = "";

string mbFab = LerDmi("board_vendor");
string mbProd = LerDmi("board_name");
string placaMae = $"{mbFab} {mbProd}".Trim();
if (string.IsNullOrWhiteSpace(placaMae) || Regex.IsMatch(placaMae, @"To Be Filled|O\.E\.M|Default", RegexOptions.IgnoreCase))
    placaMae = "Nao identificada";

// ---------- [2/5] Processador e Memoria RAM ----------
Console.ForegroundColor = ConsoleColor.Yellow;
Console.WriteLine("  [2/5] Coletando processador e memoria RAM...");
Console.ResetColor();

string cpu = ColetarCpu();
string ram = ColetarRam();

// ---------- [3/5] Graficos, Armazenamento, Particoes e Bateria ----------
Console.ForegroundColor = ConsoleColor.Yellow;
Console.WriteLine("  [3/5] Verificando graficos, armazenamento e bateria...");
Console.ResetColor();

string gpu = ColetarGpu();
string discosHtml = ColetarDiscos();
string volsHtml = ColetarParticoes();
string? batHtml = ColetarBateria();

// ---------- [4/5] Sistema Operacional e MAC ----------
Console.ForegroundColor = ConsoleColor.Yellow;
Console.WriteLine("  [4/5] Verificando sistema operacional e rede...");
Console.ResetColor();

string sistema = ColetarSO();
string macHtml = ColetarMac();
string logoHtml = CarregarLogo(pastaBase);

// ---------- Entradas Manuais ----------
Console.WriteLine();
Console.Write("  Digite o numero do TOMBO / Patrimonio (ou ENTER se nao houver): ");
string tomboLimpo = (Console.ReadLine() ?? "").Trim();

string serieTomboHtml;
if (!string.IsNullOrEmpty(serial) && !string.IsNullOrEmpty(tomboLimpo))
    serieTomboHtml = $"{Esc(serial)} &nbsp;/&nbsp; <b>Tombo: {Esc(tomboLimpo)}</b>";
else if (!string.IsNullOrEmpty(tomboLimpo))
    serieTomboHtml = $"<b>{Esc(tomboLimpo)}</b>";
else if (!string.IsNullOrEmpty(serial))
    serieTomboHtml = Esc(serial);
else
    serieTomboHtml = "Nao informado";

Console.Write("  Digite a OBS tecnica (ou aperte ENTER para deixar em branco): ");
string obs = (Console.ReadLine() ?? "").Trim();
string obsHtml = string.IsNullOrEmpty(obs) ? "Nenhuma observacao registrada." : Esc(obs);

Console.Write("  Imprimir na parte de BAIXO da OS (meia folha)? [S/N] (ENTER = N): ");
string respMeia = (Console.ReadLine() ?? "").Trim();
bool isMeiaFolha = respMeia.StartsWith("s", StringComparison.OrdinalIgnoreCase);

string data = DateTime.Now.ToString("dd/MM/yyyy HH:mm");
string dataArq = DateTime.Now.ToString("yyyy-MM-dd_HH-mm");
string linhaBateria = batHtml != null ? $"<tr><td class=\"l\">Bateria</td><td>{batHtml}</td></tr>" : "";

string cssLayout = isMeiaFolha
    ? @"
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
  .rodape b { color:#1f2a44; }"
    : @"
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
  .rodape b { color:#1f2a44; }";

string html = $@"<!DOCTYPE html>
<html lang=""pt-BR""><head><meta charset=""utf-8"">
<title>Relatorio - {Esc(nomePC)}</title>
<style>
{cssLayout}
</style></head><body>
  <div class=""topo"">
    <div><h1>Laudo de Especificacoes Tecnicas</h1><p>Diagnostico de Hardware e Sistema</p></div>
    {logoHtml}
  </div>
  <table>
    <tr><td class=""l"">Computador / Hostname</td><td>{Esc(nomePC)}</td></tr>
    <tr><td class=""l"">Fabricante / Modelo</td><td>{Esc(modelo)}</td></tr>
    <tr><td class=""l"">Numero de Serie / Tombo</td><td>{serieTomboHtml}</td></tr>
    <tr><td class=""l"">Placa-mae</td><td>{Esc(placaMae)}</td></tr>
    <tr><td class=""l"">Processador</td><td>{Esc(cpu)}</td></tr>
    <tr><td class=""l"">Memoria RAM</td><td>{Esc(ram)}</td></tr>
    <tr><td class=""l"">Placa de Video</td><td>{gpu}</td></tr>
    <tr><td class=""l"">Armazenamento</td><td>{discosHtml}</td></tr>
    <tr><td class=""l"">Particoes Locais</td><td>{volsHtml}</td></tr>
    {linhaBateria}
    <tr><td class=""l"">Sistema Operacional</td><td>{sistema}</td></tr>
    <tr><td class=""l"">Endereco Fisico (MAC)</td><td>{macHtml}</td></tr>
  </table>
  <div class=""obs""><h2>Observacoes Tecnicas:</h2><div>{obsHtml}</div></div>
  <div class=""rodape"">Desenvolvido por <b>Guilherme Fernandes</b> &nbsp;|&nbsp; Data de emissao: {data}</div>
</body></html>";

// ---------- [5/5] Salvar e gerar PDF ----------
Console.ForegroundColor = ConsoleColor.Yellow;
Console.WriteLine("  [5/5] Gerando relatorio...");
Console.ResetColor();

bool emLive = File.Exists("/run/live/medium") || Directory.Exists("/cdrom") || Directory.Exists("/lib/live/mount");
string subPasta = emLive ? "PDF_Live" : "PDF";
string pastaDestino = EscolherPastaGravavel(Path.Combine(pastaBase, subPasta), subPasta);

string sufixoArq = isMeiaFolha ? "_MeiaFolha" : "";
string htmlPath = Path.Combine(pastaDestino, $"Relatorio_{nomeArquivoPC}_{dataArq}{sufixoArq}.html");
string pdfPath = Path.Combine(pastaDestino, $"Relatorio_{nomeArquivoPC}_{dataArq}{sufixoArq}.pdf");

File.WriteAllText(htmlPath, html, new UTF8Encoding(true));

string? nav = EncontrarNavegador();
if (nav != null)
{
    string perfil = Path.Combine(Path.GetTempPath(), "danteos_" + Guid.NewGuid().ToString("N")[..8]);
    try
    {
        string url = new Uri(htmlPath).AbsoluteUri;
        var psi = new ProcessStartInfo
        {
            FileName = nav,
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        psi.ArgumentList.Add("--headless");
        psi.ArgumentList.Add("--disable-gpu");
        psi.ArgumentList.Add("--no-first-run");
        psi.ArgumentList.Add("--no-default-browser-check");
        psi.ArgumentList.Add("--disable-extensions");
        psi.ArgumentList.Add("--no-pdf-header-footer");
        psi.ArgumentList.Add("--no-sandbox");
        psi.ArgumentList.Add($"--user-data-dir={perfil}");
        psi.ArgumentList.Add($"--print-to-pdf={pdfPath}");
        psi.ArgumentList.Add(url);

        using var proc = Process.Start(psi);
        proc?.WaitForExit(20000);
    }
    catch { }
    finally
    {
        try { if (Directory.Exists(perfil)) Directory.Delete(perfil, true); } catch { }
    }
}

Console.WriteLine();
if (File.Exists(pdfPath))
{
    try { File.Delete(htmlPath); } catch { }
    Console.ForegroundColor = ConsoleColor.Green;
    Console.WriteLine("  [OK] PDF gerado com sucesso:");
    Console.ResetColor();
    Console.WriteLine($"  {pdfPath}");
    AbrirArquivo(pdfPath);
}
else
{
    Console.ForegroundColor = ConsoleColor.Green;
    Console.WriteLine("  [OK] Relatorio HTML salvo em:");
    Console.ResetColor();
    Console.WriteLine($"  {htmlPath}");
    AbrirArquivo(htmlPath);
}

Console.WriteLine();
Console.Write("  Aperte ENTER para fechar...");
Console.ReadLine();

// ================= FUNCOES AUXILIARES =================

static string Esc(string? s) => string.IsNullOrWhiteSpace(s) ? "" : WebUtility.HtmlEncode(s);

static string LerArquivo(string path)
{
    try { return File.Exists(path) ? File.ReadAllText(path).Trim() : ""; }
    catch { return ""; }
}

static string LerDmi(string campo) => LerArquivo($"/sys/class/dmi/id/{campo}");

static string ExecutarComando(string cmd, string args)
{
    try
    {
        var psi = new ProcessStartInfo
        {
            FileName = cmd,
            Arguments = args,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            UseShellExecute = false
        };
        using var p = Process.Start(psi);
        if (p == null) return "";
        string outStr = p.StandardOutput.ReadToEnd();
        p.WaitForExit(5000);
        return outStr.Trim();
    }
    catch { return ""; }
}

static string ColetarCpu()
{
    string modelo = "";
    int threads = Environment.ProcessorCount;
    var coreIds = new HashSet<string>();

    try
    {
        if (File.Exists("/proc/cpuinfo"))
        {
            string physId = "0";
            foreach (var linha in File.ReadLines("/proc/cpuinfo"))
            {
                if (linha.StartsWith("model name") && string.IsNullOrEmpty(modelo))
                    modelo = Regex.Replace(linha.Split(':', 2)[1].Trim(), @"\s+", " ");
                else if (linha.StartsWith("physical id"))
                    physId = linha.Split(':', 2)[1].Trim();
                else if (linha.StartsWith("core id"))
                    coreIds.Add($"{physId}:{linha.Split(':', 2)[1].Trim()}");
            }
        }
    }
    catch { }

    int nucleos = coreIds.Count > 0 ? coreIds.Count : threads;
    if (string.IsNullOrEmpty(modelo)) return "Nao identificado";
    return $"{modelo} ({nucleos} nucleos / {threads} threads)";
}

static string ColetarRam()
{
    long memKb = 0;
    try
    {
        if (File.Exists("/proc/meminfo"))
        {
            foreach (var linha in File.ReadLines("/proc/meminfo"))
            {
                if (linha.StartsWith("MemTotal:"))
                {
                    var m = Regex.Match(linha, @"\d+");
                    if (m.Success) memKb = long.Parse(m.Value);
                    break;
                }
            }
        }
    }
    catch { }

    int totalGB = memKb > 0 ? (int)Math.Round(memKb / 1024.0 / 1024.0) : 0;

    // Tenta ler detalhes dos pentes via dmidecode (se executado com sudo/root)
    string dmiMem = ExecutarComando("dmidecode", "-t memory");
    if (!string.IsNullOrEmpty(dmiMem))
    {
        var tams = new List<string>();
        string tipo = "";
        string speed = "";
        int curSize = 0;

        foreach (var raw in dmiMem.Split('\n'))
        {
            string l = raw.Trim();
            if (l.StartsWith("Size:"))
            {
                var m = Regex.Match(l, @"(\d+)\s*(MB|GB)");
                if (m.Success)
                {
                    int val = int.Parse(m.Groups[1].Value);
                    curSize = m.Groups[2].Value == "MB" ? (int)Math.Round(val / 1024.0) : val;
                    if (curSize > 0) tams.Add($"{curSize}GB");
                }
                else curSize = 0;
            }
            else if (curSize > 0 && l.StartsWith("Type:") && !l.Contains("Unknown") && string.IsNullOrEmpty(tipo))
                tipo = l.Split(':', 2)[1].Trim();
            else if (curSize > 0 && (l.StartsWith("Configured Memory Speed:") || l.StartsWith("Speed:")) && l.Contains("MT/s"))
            {
                var m = Regex.Match(l, @"(\d+)\s*MT/s");
                if (m.Success && string.IsNullOrEmpty(speed)) speed = $"{m.Groups[1].Value} MHz";
            }
        }

        if (tams.Count > 0)
        {
            int soma = tams.Sum(x => int.Parse(x.Replace("GB", "")));
            string str = $"{soma} GB {(string.IsNullOrEmpty(tipo) ? "RAM" : tipo)}";
            if (!string.IsNullOrEmpty(speed)) str += $" ({speed})";
            str += $" - {tams.Count} slot(s): [{string.Join(" + ", tams)}]";
            return str;
        }
    }

    return totalGB > 0 ? $"{totalGB} GB RAM" : "Nao identificada";
}

static string ColetarGpu()
{
    var gpus = new List<string>();
    string lspci = ExecutarComando("lspci", "");
    if (!string.IsNullOrEmpty(lspci))
    {
        foreach (var l in lspci.Split('\n'))
        {
            if (Regex.IsMatch(l, @"VGA compatible controller|3D controller|Display controller", RegexOptions.IgnoreCase))
            {
                var partes = l.Split(':', 3);
                string nome = partes.Length == 3 ? partes[2].Trim() : l.Trim();
                nome = Regex.Replace(nome, @"\s*\(rev [^)]+\)$", "");
                if (!string.IsNullOrEmpty(nome)) gpus.Add(Esc(nome));
            }
        }
    }
    return gpus.Count > 0 ? string.Join("<br>", gpus) : "Nao identificada";
}

static string ColetarDiscos()
{
    var lista = new List<string>();
    try
    {
        if (Directory.Exists("/sys/block"))
        {
            foreach (var dir in Directory.GetDirectories("/sys/block"))
            {
                string dev = Path.GetFileName(dir);
                if (Regex.IsMatch(dev, @"^(loop|ram|sr|fd|zram|dm-)")) continue;

                string removable = LerArquivo(Path.Combine(dir, "removable"));
                if (removable == "1") continue; // Ignora pendrives

                string sizeStr = LerArquivo(Path.Combine(dir, "size"));
                if (!long.TryParse(sizeStr, out long setores) || setores <= 0) continue;

                double bytes = setores * 512.0;
                double gb = bytes / 1e9;
                string tamFmt = gb >= 900 ? $"{gb / 1000.0:N1} TB" : $"{gb:N0} GB";

                string rot = LerArquivo(Path.Combine(dir, "queue/rotational"));
                string tipo = dev.StartsWith("nvme") ? "SSD NVMe" : (rot == "0" ? "SSD" : "HD");
                string modelo = LerArquivo(Path.Combine(dir, "device/model"));
                if (string.IsNullOrEmpty(modelo)) modelo = dev;

                lista.Add($"<b>{tipo}</b> - {Esc(modelo)} ({tamFmt})");
            }
        }
    }
    catch { }

    return lista.Count > 0 ? string.Join("<br>", lista) : "Nenhum disco interno identificado";
}

static string ColetarParticoes()
{
    var lista = new List<string>();
    try
    {
        foreach (var d in DriveInfo.GetDrives())
        {
            if (!d.IsReady || d.DriveType != DriveType.Fixed) continue;
            if (Regex.IsMatch(d.Name, @"^/(boot|snap|run|dev|sys|proc|var/lib/docker)")) continue;
            if (d.TotalSize < 1_000_000_000) continue;

            double livreGB = Math.Round(d.AvailableFreeSpace / 1073741824.0, 1);
            double totGB = Math.Round(d.TotalSize / 1073741824.0, 1);
            int pct = (int)Math.Round((double)d.AvailableFreeSpace / d.TotalSize * 100);

            lista.Add($"<b>{Esc(d.Name)}</b> {livreGB.ToString("0.0", CultureInfo.InvariantCulture)} GB livres de {totGB.ToString("0.0", CultureInfo.InvariantCulture)} GB ({pct}% livre)");
        }
    }
    catch { }

    return lista.Count > 0 ? string.Join(" &nbsp;|&nbsp; ", lista) : "Nao disponivel";
}

static string? ColetarBateria()
{
    try
    {
        if (!Directory.Exists("/sys/class/power_supply")) return null;
        foreach (var dir in Directory.GetDirectories("/sys/class/power_supply"))
        {
            if (LerArquivo(Path.Combine(dir, "type")) != "Battery") continue;

            string cap = LerArquivo(Path.Combine(dir, "capacity"));
            string fullStr = LerArquivo(Path.Combine(dir, "energy_full"));
            string designStr = LerArquivo(Path.Combine(dir, "energy_full_design"));

            if (string.IsNullOrEmpty(fullStr)) fullStr = LerArquivo(Path.Combine(dir, "charge_full"));
            if (string.IsNullOrEmpty(designStr)) designStr = LerArquivo(Path.Combine(dir, "charge_full_design"));

            if (double.TryParse(fullStr, out double full) && double.TryParse(designStr, out double design) && design > 0)
            {
                int saude = Math.Min(100, (int)Math.Round(full / design * 100));
                string cor = saude >= 75 ? "ok" : (saude >= 50 ? "warn" : "err");
                return $"Carga atual: {cap}% &nbsp;|&nbsp; Saude/Capacidade: <span class=\"{cor}\">{saude}%</span>";
            }
            return $"Detectada (Carga atual: {cap}%)";
        }
    }
    catch { }
    return null;
}

static string ColetarSO()
{
    string pretty = "";
    try
    {
        if (File.Exists("/etc/os-release"))
        {
            foreach (var l in File.ReadLines("/etc/os-release"))
            {
                if (l.StartsWith("PRETTY_NAME="))
                {
                    pretty = l.Split('=', 2)[1].Trim().Trim('"');
                    break;
                }
            }
        }
    }
    catch { }

    string kernel = ExecutarComando("uname", "-r");
    string arq = Environment.Is64BitOperatingSystem ? "64 bits" : "32 bits";

    if (!string.IsNullOrEmpty(pretty))
        return $"{Esc(pretty)} ({arq})" + (!string.IsNullOrEmpty(kernel) ? $" - Kernel {Esc(kernel)}" : "");

    return $"Linux ({arq}) - Kernel {Esc(kernel)}";
}

static string ColetarMac()
{
    var lista = new List<string>();
    try
    {
        foreach (var nic in NetworkInterface.GetAllNetworkInterfaces())
        {
            if (nic.NetworkInterfaceType != NetworkInterfaceType.Ethernet &&
                nic.NetworkInterfaceType != NetworkInterfaceType.Wireless80211)
                continue;

            if (Regex.IsMatch(nic.Name, @"^(lo|docker|veth|br-|virbr|tun|tap|vmnet|wg)"))
                continue;

            byte[] bytes = nic.GetPhysicalAddress().GetAddressBytes();
            if (bytes.Length != 6) continue;

            string macFmt = string.Join("-", bytes.Select(b => b.ToString("X2")));
            bool isWifi = Directory.Exists($"/sys/class/net/{nic.Name}/wireless") ||
                          nic.NetworkInterfaceType == NetworkInterfaceType.Wireless80211;
            string tipo = isWifi ? "Wi-Fi" : "Ethernet";

            lista.Add($"<b>{tipo}</b>: {macFmt} - {Esc(nic.Name)}");
        }
    }
    catch { }

    return lista.Count > 0 ? string.Join("<br>", lista) : "Nao identificado";
}

static string CarregarLogo(string pastaBase)
{
    // 1. Tenta carregar imagem externa na pasta do executavel
    try
    {
        foreach (var arq in Directory.GetFiles(pastaBase))
        {
            string ext = Path.GetExtension(arq).ToLowerInvariant();
            if (ext is ".png" or ".jpg" or ".jpeg" or ".webp" or ".svg")
            {
                string mime = ext.TrimStart('.');
                if (mime == "jpg") mime = "jpeg";
                if (mime == "svg") mime = "svg+xml";
                string b64 = Convert.ToBase64String(File.ReadAllBytes(arq));
                return $"<img src=\"data:image/{mime};base64,{b64}\" alt=\"Logo\" class=\"logo-img\" />";
            }
        }
    }
    catch { }

    // 2. Tenta carregar a logo embutida dentro do binario compilado
    try
    {
        var asm = Assembly.GetExecutingAssembly();
        string? resName = asm.GetManifestResourceNames().FirstOrDefault(n => n.EndsWith("logo.jpg", StringComparison.OrdinalIgnoreCase));
        if (resName != null)
        {
            using var stream = asm.GetManifestResourceStream(resName);
            if (stream != null)
            {
                using var ms = new MemoryStream();
                stream.CopyTo(ms);
                string b64 = Convert.ToBase64String(ms.ToArray());
                return $"<img src=\"data:image/jpeg;base64,{b64}\" alt=\"Logo\" class=\"logo-img\" />";
            }
        }
    }
    catch { }

    return "<div class=\"badge\">DC Informatica</div>";
}

static string EscolherPastaGravavel(string dirPreferencial, string subPasta)
{
    if (TestarGravacao(dirPreferencial)) return dirPreferencial;

    string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
    if (!string.IsNullOrEmpty(home))
    {
        string candHome = Path.Combine(home, "Relatorios_DanteOs", subPasta);
        if (TestarGravacao(candHome)) return candHome;
    }

    return Path.GetTempPath();
}

static bool TestarGravacao(string dir)
{
    try
    {
        Directory.CreateDirectory(dir);
        string teste = Path.Combine(dir, ".wtest_" + Guid.NewGuid().ToString("N")[..6]);
        File.WriteAllText(teste, "ok");
        File.Delete(teste);
        return true;
    }
    catch { return false; }
}

static string? EncontrarNavegador()
{
    string[] candidatos = {
        "/usr/bin/google-chrome",
        "/usr/bin/google-chrome-stable",
        "/usr/bin/chromium",
        "/usr/bin/chromium-browser",
        "/usr/bin/microsoft-edge",
        "/usr/bin/brave-browser",
        "/snap/bin/chromium"
    };
    return candidatos.FirstOrDefault(File.Exists);
}

static void AbrirArquivo(string path)
{
    try
    {
        Process.Start(new ProcessStartInfo
        {
            FileName = "xdg-open",
            Arguments = $"\"{path}\"",
            UseShellExecute = false
        });
    }
    catch { }
}