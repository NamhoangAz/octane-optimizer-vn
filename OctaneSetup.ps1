# OctaneSetup.ps1 - bootstrap + takeover cho Octane Optimizer (ban Viet hoa / Ultra)
#
#   1. kiem tra Windows x64 + WebView2 Runtime + VC++ 2015-2022 x64, cai thieu
#   2. tim ban Octane da cai (registry NSIS -> %LOCALAPPDATA% -> canh script)
#   3. OctanePatch.exe va octane.exe tai cho  -> mo khoa Ultra + tieng Viet
#   4. chay app
#   5. bat watcher: khi app tu cap nhat len ban moi, watcher va lai ban moi do
#
# Chay: chuot phai -> Run with PowerShell, hoac nhap doi run.cmd
# Khong muon watcher tu khoi dong cung Windows: them -NoTakeover

param([switch]$NoTakeover)

$ErrorActionPreference = 'Stop'
$AppName     = 'Octane Optimizer'
$SeedSha     = '978e1bd68684667aefcd2d79e3e61a96fd77d7b196ec93f0afa32ac6e40b6d1b'
$PatcherSha  = 'b89321d81e834aceeca17232d266db94e63d2082271986148bcf2951fbce4cb3'
$SeedName    = 'octane.cracked.exe'
$PatcherName = 'OctanePatch.exe'
$Here        = Split-Path -Parent $MyInvocation.MyCommand.Path
$Seed        = Join-Path $Here $SeedName
$PatcherSrc  = Join-Path $Here $PatcherName
$Deps        = Join-Path $Here 'deps'
$WvUrl       = 'https://go.microsoft.com/fwlink/p/?LinkId=2124703'
$VcUrl       = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'
$PatchUrl    = 'https://github.com/mizuhoang422-coder/octane-optimizer-vn/releases/latest/download/OctanePatch.exe'

function Say($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Ok($m)  { Say "  [ok]    $m" 'Green' }
function Fix($m) { Say "  [cai]   $m" 'Yellow' }
function Bad($m) { Say "  [thieu] $m" 'Red' }
function Step($m) { Say '' ; Say "== $m" 'Cyan' }

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Resolve-Install {
    # registry entry the official NSIS installer writes
    $roots = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    foreach ($r in $roots) {
        Get-ChildItem $r -ErrorAction SilentlyContinue | ForEach-Object {
            $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if ($p.DisplayName -match 'Octane' -and $p.InstallLocation) {
                $loc = $p.InstallLocation.Trim('"')
                $exe = Join-Path $loc 'octane.exe'
                if (Test-Path $exe) { return $exe }
            }
        }
    }
    foreach ($base in @($env:LOCALAPPDATA, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $base) { continue }
        foreach ($sub in @('Octane Optimizer', 'Programs\Octane Optimizer')) {
            $exe = Join-Path (Join-Path $base $sub) 'octane.exe'
            if (Test-Path $exe) { return $exe }
        }
    }
    foreach ($c in @('octane.exe', $SeedName)) {
        $exe = Join-Path $Here $c
        if (Test-Path $exe) { return $exe }
    }
    return $null
}

if (-not (Test-Admin)) {
    Say 'Can quyen Administrator, dang mo lai...' 'Yellow'
    $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    if ($NoTakeover) { $args2 += '-NoTakeover' }
    try { Start-Process powershell -Verb RunAs -ArgumentList $args2 }
    catch { Say 'Ban da huy hop thoai UAC. Chay lai va bam Yes.' 'Red'; Read-Host 'Enter de thoat' }
    exit
}

Say ''
Say "==== $AppName - bootstrap + takeover ====" 'Cyan'

# ---------------------------------------------------------------- 1. he thong
Step 'He thong'
if ([Environment]::Is64BitOperatingSystem) { Ok 'Windows x64' }
else { Bad 'Chi ho tro Windows x64'; Read-Host 'Enter de thoat'; exit 1 }

$build = [Environment]::OSVersion.Version.Build
if ($build -ge 10240) { Ok "Windows build $build" }
else { Bad "Windows qua cu (build $build). Can Windows 10 1507 tro len."; Read-Host 'Enter de thoat'; exit 1 }

# ------------------------------------------------------ 2. WebView2 / VC++ x64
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

Step 'Phu thuoc'
$wv = Get-Wv2Version
if ($wv) { Ok "WebView2 Runtime $wv" }
else {
    Bad 'WebView2 Runtime'
    $local = Join-Path $Deps 'MicrosoftEdgeWebview2Setup.exe'
    $dst = Join-Path $env:TEMP 'MicrosoftEdgeWebview2Setup.exe'
    try {
        if (Test-Path $local) { Copy-Item $local $dst -Force; Say '  dung bo cai offline trong deps\' }
        else {
            Say '  dang tai WebView2 Runtime (~150 MB)...'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $WvUrl -OutFile $dst -UseBasicParsing
        }
        Fix 'dang cai WebView2 Runtime...'
        $p = Start-Process $dst -ArgumentList '/silent', '/install' -PassThru -Wait
        if ($p.ExitCode -eq 0 -or $p.ExitCode -eq 3010) { Ok 'WebView2 Runtime da cai' }
        else { Bad "WebView2 tra ma $($p.ExitCode). Tai tay: $WvUrl" }
    } catch {
        Bad "Khong cai duoc WebView2: $($_.Exception.Message)"
        Say "  Tai tay: $WvUrl" 'Yellow'
    }
}

function Test-VcRuntime {
    try {
        $i = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction Stop
        return ($i.Installed -eq 1)
    } catch { return $false }
}

if (Test-VcRuntime) { Ok 'Visual C++ 2015-2022 x64' }
else {
    Bad 'Visual C++ 2015-2022 x64'
    $local = Join-Path $Deps 'VC_redist.x64.exe'
    $dst = Join-Path $env:TEMP 'VC_redist.x64.exe'
    try {
        if (Test-Path $local) { Copy-Item $local $dst -Force; Say '  dung bo cai offline trong deps\' }
        else {
            Say '  dang tai VC++ Redistributable (~25 MB)...'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $VcUrl -OutFile $dst -UseBasicParsing
        }
        Fix 'dang cai VC++ Redistributable...'
        $p = Start-Process $dst -ArgumentList '/install', '/quiet', '/norestart' -PassThru -Wait
        if ($p.ExitCode -in 0, 3010, 1638) { Ok 'VC++ Runtime da cai' }
        else { Bad "VC++ tra ma $($p.ExitCode). Tai tay: $VcUrl" }
    } catch {
        Bad "Khong cai duoc VC++: $($_.Exception.Message)"
        Say "  Tai tay: $VcUrl" 'Yellow'
    }
}

# ------------------------------------------------------------ 3. tim ban cai
Step 'Tim Octane Optimizer'
$Target = Resolve-Install
if ($Target) {
    Ok "ban cai: $Target"
} else {
    if (-not (Test-Path $Seed)) {
        Bad "Khong thay octane.exe da cai, cung khong co $SeedName canh script."
        Say '  Tai octane.cracked.exe trong muc Releases, dat cung thu muc voi script nay.' 'Yellow'
        Read-Host 'Enter de thoat'
        exit 1
    }
    # chua cai gi: seed thanh mot ban cai rieng
    $dir = Join-Path $env:LOCALAPPDATA 'Octane Optimizer'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $Target = Join-Path $dir 'octane.exe'
    Copy-Item $Seed $Target -Force
    Ok "chua co ban cai -> tao ban cai tai $dir"
}

$InstallDir = Split-Path -Parent $Target
if ($Target -like '*octane.cracked.exe') { $InstallDir = $Here }

# --------------------------------------------------------- 4. lay patcher
Step 'Chuan bi crack'
if (-not (Test-Path $PatcherSrc)) {
    $dst = Join-Path $InstallDir $PatcherName
    try {
        Say '  khong thay OctanePatch.exe canh script, dang tai tu Releases...'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $PatchUrl -OutFile $dst -UseBasicParsing
        $PatcherSrc = $dst
        Ok 'da tai OctanePatch.exe'
    } catch {
        Bad "Khong tai duoc OctanePatch.exe: $($_.Exception.Message)"
        Say "  Tai tay: $PatchUrl" 'Yellow'
        Read-Host 'Enter de thoat'
        exit 1
    }
}

$ph = (Get-FileHash $PatcherSrc -Algorithm SHA256).Hash.ToLower()
if ($ph -eq $PatcherSha) { Ok "OctanePatch.exe SHA-256 khop" }
else {
    Say "  [canh bao] OctanePatch.exe la ban khac: $ph" 'Yellow'
    Say "             mong doi: $PatcherSha" 'DarkYellow'
}

# patcher phai nam trong thu muc cai de watcher con dung duoc sau nay
$Patcher = $PatcherSrc
if ((Split-Path -Parent $PatcherSrc) -ne $InstallDir) {
    $Patcher = Join-Path $InstallDir $PatcherName
    Copy-Item $PatcherSrc $Patcher -Force
    Unblock-File $Patcher -ErrorAction SilentlyContinue
}

$vs = & $Patcher --target $Target --status --json | Out-String
try { $vj = $vs | ConvertFrom-Json } catch { $vj = $null }
if ($vj -and $vj.version) { Ok "phien ban dang co: $($vj.version)" }

# ------------------------------------------------------- 5. va + chay app
Step 'Kich hoat Ultra + tieng Viet'
if ($vj -and $vj.patched) {
    Ok 'ban cai da duoc va truoc do, khong can va lai'
    $p = Start-Process -FilePath $Target -WorkingDirectory $InstallDir -PassThru
    Ok "da chay app (pid $($p.Id))"
} else {
    if ($vj -and $vj.state -and -not $vj.state.forged) {
        Say '  dang va ban moi: license state + bundle JS' 'Yellow'
    }
    & $Patcher --target $Target --auto
    if ($LASTEXITCODE -eq 0) { Ok 'da va va chay app' }
    elseif ($LASTEXITCODE -eq 2) { Say '  [canh bao] vai anchor JS doi so voi ban nay - license van mo khoa, mot vai chuoi có the con tieng Anh' 'Yellow' }
    else { Bad "patcher tra ma $LASTEXITCODE"; Read-Host 'Enter de thoat'; exit 1 }
}

# ------------------------------------------------------- 6. takeover watcher
Step 'Tu dong va lai sau moi ban cap nhat'
if ($NoTakeover) {
    Say '  bo qua (ban chay voi -NoTakeover). Sau khi app cap nhat, chay lai run.cmd.' 'Yellow'
} else {
    $wArgs = "--target `"$Target`" --watch --quiet"
    try {
        Start-Process -FilePath $Patcher -ArgumentList $wArgs -WindowStyle Hidden | Out-Null
        Ok 'watcher dang chay: ban moi roi vao la duoc va lai trong ~3 giay'
    } catch {
        Say "  [canh bao] khong chay duoc watcher: $($_.Exception.Message)" 'Yellow'
    }
    $runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    try {
        New-Item -Path $runKey -Force | Out-Null
        Set-ItemProperty -Path $runKey -Name 'OctanePatchWatch' -Value "`"$Patcher`" $wArgs"
        Ok 'watcher se tu chay lai moi lan dang nhap Windows'
        Say '  go bo: xoa gia tri OctanePatchWatch trong HKCU\...\Run' 'DarkGray'
    } catch {
        Say "  [canh bao] khong ghi duoc Run key: $($_.Exception.Message)" 'Yellow'
    }
}

Say ''
Say 'Xong. Lan sau chi can chay run.cmd (hoac loi tat toi run.cmd).' 'Green'
Say 'App tu cap nhat binh thuong; watcher va lai ban moi ngay sau do.' 'Gray'
Start-Sleep -Seconds 3
