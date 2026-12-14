# OctaneSetup.ps1 - bootstrap cho Octane Optimizer 1.30.1 (ban Viet hoa / Ultra)
# Kiem tra Windows x64, WebView2 Runtime, VC++ 2015-2022 x64; cai thieu; roi chay app bang quyen admin.
# Chay: chuot phai -> Run with PowerShell, hoac nhap doi run.cmd

$ErrorActionPreference = 'Stop'
$AppName  = 'Octane Optimizer'
$Expected = 'a0cfdb698b06db2dbbc1d564d0ce3c62c5a5c6504256176229f86a647293b8c2'
$Here     = Split-Path -Parent $MyInvocation.MyCommand.Path
$Exe      = Join-Path $Here 'octane.cracked.exe'
$Deps     = Join-Path $Here 'deps'
$WvUrl    = 'https://go.microsoft.com/fwlink/p/?LinkId=2124703'
$VcUrl    = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Ok($m)  { Say "  [ok]   $m" 'Green' }
function Fix($m) { Say "  [cai]  $m" 'Yellow' }
function Bad($m) { Say "  [thieu] $m" 'Red' }

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    Say 'Can quyen Administrator, dang mo lai...' 'Yellow'
    try {
        Start-Process powershell -Verb RunAs -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    } catch {
        Say 'Ban da huy hop thoai UAC. Chay lai va bam Yes.' 'Red'
        Read-Host 'Enter de thoat'
    }
    exit
}

Say ''
Say "==== $AppName - bootstrap ====" 'Cyan'
Say ''

# --- 1. Windows x64 ---------------------------------------------------------
if ([Environment]::Is64BitOperatingSystem) { Ok 'Windows x64' }
else { Bad 'Chi ho tro Windows x64'; Read-Host 'Enter de thoat'; exit 1 }

$build = [Environment]::OSVersion.Version.Build
if ($build -ge 10240) { Ok "Windows build $build" }
else { Bad "Windows qua cu (build $build). Can Windows 10 1507 tro len."; Read-Host 'Enter de thoat'; exit 1 }

# --- 2. WebView2 Runtime ----------------------------------------------------
function Get-Wv2Version {
    $keys = @(
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
        'HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}',
        'HKCU:\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    )
    foreach ($k in $keys) {
        try {
            $pv = (Get-ItemProperty -Path $k -Name pv -ErrorAction Stop).pv
            if ($pv -and $pv -ne '0.0.0.0') { return $pv }
        } catch { }
    }
    return $null
}

$wv = Get-Wv2Version
if ($wv) { Ok "WebView2 Runtime $wv" }
else {
    Bad 'WebView2 Runtime'
    $localWv = Join-Path $Deps 'MicrosoftEdgeWebview2Setup.exe'
    $dst = Join-Path $env:TEMP 'MicrosoftEdgeWebview2Setup.exe'
    try {
        if (Test-Path $localWv) { Copy-Item $localWv $dst -Force; Say '  dung bo cai offline trong deps\' }
        else {
            Say '  dang tai WebView2 Runtime (~150 MB)...'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $WvUrl -OutFile $dst -UseBasicParsing
        }
        Fix 'dang cai WebView2 Runtime...'
        $p = Start-Process $dst -ArgumentList '/silent','/install' -PassThru -Wait
        if ($p.ExitCode -eq 0 -or $p.ExitCode -eq 3010) { Ok 'WebView2 Runtime da cai' }
        else { Bad "WebView2 tra ma $($p.ExitCode). Tai bo cai thu cong: $WvUrl" }
    } catch {
        Bad "Khong cai duoc WebView2: $($_.Exception.Message)"
        Say "  Tai tay: $WvUrl" 'Yellow'
    }
}

# --- 3. VC++ 2015-2022 x64 --------------------------------------------------
function Test-VcRuntime {
    $k = 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64'
    try {
        $i = (Get-ItemProperty -Path $k -ErrorAction Stop)
        return ($i.Installed -eq 1)
    } catch { return $false }
}

if (Test-VcRuntime) { Ok 'Visual C++ 2015-2022 x64' }
else {
    Bad 'Visual C++ 2015-2022 x64'
    $localVc = Join-Path $Deps 'VC_redist.x64.exe'
    $dst = Join-Path $env:TEMP 'VC_redist.x64.exe'
    try {
        if (Test-Path $localVc) { Copy-Item $localVc $dst -Force; Say '  dung bo cai offline trong deps\' }
        else {
            Say '  dang tai VC++ Redistributable (~25 MB)...'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $VcUrl -OutFile $dst -UseBasicParsing
        }
        Fix 'dang cai VC++ Redistributable...'
        $p = Start-Process $dst -ArgumentList '/install','/quiet','/norestart' -PassThru -Wait
        if ($p.ExitCode -eq 0 -or $p.ExitCode -eq 3010 -or $p.ExitCode -eq 1638) { Ok 'VC++ Runtime da cai' }
        else { Bad "VC++ tra ma $($p.ExitCode). Tai tay: $VcUrl" }
    } catch {
        Bad "Khong cai duoc VC++: $($_.Exception.Message)"
        Say "  Tai tay: $VcUrl" 'Yellow'
    }
}

# --- 4. Kiem tra file app ---------------------------------------------------
if (-not (Test-Path $Exe)) {
    Bad "Khong thay octane.cracked.exe canh script ($Here)"
    Say '  Tai file exe trong muc Releases cua repo, dat cung thu muc voi script nay.' 'Yellow'
    Read-Host 'Enter de thoat'
    exit 1
}
$fi = Get-Item $Exe
Ok ("octane.cracked.exe ({0:N0} bytes)" -f $fi.Length)

$h = (Get-FileHash $Exe -Algorithm SHA256).Hash.ToLower()
if ($h -eq $Expected) { Ok 'SHA-256 khop' }
else {
    Say "  [canh bao] SHA-256 khac ban phat hanh:" 'Yellow'
    Say "             thuc te: $h" 'DarkYellow'
    Say "             mong doi: $Expected" 'DarkYellow'
    $go = Read-Host '  Van tiep tuc? (y/N)'
    if ($go -ne 'y') { exit 1 }
}

# --- 5. Chay app ------------------------------------------------------------
Unblock-File $Exe -ErrorAction SilentlyContinue
Say ''
Say 'Dang khoi chay Octane Optimizer...' 'Cyan'
try {
    Start-Process -FilePath $Exe -Verb RunAs -WorkingDirectory $Here
} catch {
    # app co the da chay san voi quyen admin
    Say "Khong khoi chay duoc: $($_.Exception.Message)" 'Red'
    Say 'Thu mo truc tiep octane.cracked.exe bang quyen Administrator.' 'Yellow'
}
Start-Sleep -Seconds 2
