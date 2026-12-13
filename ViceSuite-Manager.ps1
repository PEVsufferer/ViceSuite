# SPDX-License-Identifier: GPL-3.0-or-later
<#
ViceSuite Manager: install, update, enable/disable and configure the ViceSuite mods.

  ViceSuite-Manager.bat                       # interactive menu
  .\ViceSuite-Manager.ps1 -Status -Target <plugin folder> [-GameRoot <game folder>]
  .\ViceSuite-Manager.ps1 -Install -Target <plugin folder> [-Proxy winmm|dinput8|version -GameRoot <game folder>]
  .\ViceSuite-Manager.ps1 -Toggle ViceCam,ViceMon -Target <plugin folder>
  .\ViceSuite-Manager.ps1 -Set ViceDrive.show_dash=0,ViceMon.HudCorner=1

Plugins are disabled by renaming <Mod>.asi to <Mod>.asi.disabled, the same convention ViceASI Setup uses.
Settings live in %LOCALAPPDATA%\ViceSuite\<Mod>\<Mod>.ini; each .ini is backed up once per session before
the first change. Run it from the extracted ViceSuite-AllInOne folder so it finds plugins\ and ViceASI\dlls\.
#>
[CmdletBinding()]
param(
    [string]$Target,
    [string]$GameRoot,
    [string]$BundleDir,
    [string]$ConfigRoot = (Join-Path $env:LOCALAPPDATA "ViceSuite"),
    [switch]$Install,
    [ValidateSet("winmm", "dinput8", "version")][string]$Proxy,
    [string[]]$Toggle,
    [string[]]$Set,
    [switch]$Status
)
$ErrorActionPreference = "Stop"
Set-StrictMode -Version 2
# $PSScriptRoot is empty in parameter defaults on PowerShell 5.1.
if (-not $BundleDir) { $BundleDir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$Plugins = "VImenu", "ViceCam", "ViceMon", "ViceDrive", "ViceCrash"
$Extras = @{ ViceCrash = @("ViceCrashUI.exe") }   # copied with the plugin, never renamed
$ProxyNames = "winmm", "dinput8", "version"
$Settings = @(
    @{ Mod = "ViceDrive"; Section = "ViceDrive"; Key = "show_dash"; Values = @("0", "1"); Default = "1"; Label = "Dash shown at start"; Names = @{ "0" = "hidden"; "1" = "shown" } },
    @{ Mod = "ViceDrive"; Section = "radio"; Key = "spotify_car_sync"; Values = @("0", "1"); Default = "0"; Label = "Spotify car sync"; Names = @{ "0" = "off"; "1" = "on" } },
    @{ Mod = "ViceDrive"; Section = "radio"; Key = "spotify_cabin_eq"; Values = @("0", "1"); Default = "0"; Label = "Spotify cabin EQ"; Names = @{ "0" = "off"; "1" = "on" } },
    @{ Mod = "ViceDrive"; Section = "telemetry"; Key = "demo_mode"; Values = @("auto", "0", "1"); Default = "auto"; Label = "Telemetry demo mode"; Names = @{ "auto" = "auto"; "0" = "never"; "1" = "always" } },
    @{ Mod = "ViceMon"; Section = "ViceMon"; Key = "HudCorner"; Values = @("0", "1", "2", "3"); Default = "3"; Label = "HUD corner (Ctrl+Shift+C)"; Names = @{ "0" = "top-left"; "1" = "top-right"; "2" = "bottom-left"; "3" = "bottom-right" } },
    @{ Mod = "ViceMon"; Section = "ViceMon"; Key = "HudMode"; Values = @("0", "1", "2"); Default = "0"; Label = "HUD at start (Ctrl+Shift+M)"; Names = @{ "0" = "full"; "1" = "minimal"; "2" = "hidden" } }
)
$script:BackedUp = @{}
$script:Failed = $false

function Say([string]$Text, [string]$Color = "Gray") { Write-Host $Text -ForegroundColor $Color }
function Fail([string]$Text) { $script:Failed = $true; Say "  ! $Text" "Red" }
function Ok([string]$Text) { Say "  + $Text" "Green" }

# ---------- input (keys when interactive, lines when piped; end of input means quit) ----------
function Read-Key([string]$Prompt) {
    Write-Host -NoNewline $Prompt
    if ([Console]::IsInputRedirected) {
        $line = [Console]::In.ReadLine()
        if ($null -eq $line) { Write-Host ""; return "q" }
        Write-Host $line
        return $line.Trim().ToLowerInvariant()
    }
    $key = [Console]::ReadKey($true)
    Write-Host $key.KeyChar
    return ([string]$key.KeyChar).ToLowerInvariant()
}
function Read-Line([string]$Prompt) {
    Write-Host -NoNewline $Prompt
    $line = [Console]::In.ReadLine()
    if ([Console]::IsInputRedirected -and $null -ne $line) { Write-Host $line }
    if ($null -eq $line) { return "" }
    return $line.Trim().Trim('"')
}

# ---------- files ----------
function Get-Sha([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Get-Version([string]$Path) {
    $v = (Get-Item -LiteralPath $Path).VersionInfo.FileVersion
    if ($v) { return $v.Trim() } else { return "?" }
}
function Test-ViceAsi([string]$Path) {
    # Reads the version resource only; none of the DLL's code runs.
    (Get-Item -LiteralPath $Path).VersionInfo.ProductName -in @("ViceASI", "ViceASI (ViceSuite)")
}
function Get-BundlePlugins { Join-Path $BundleDir "plugins" }
function Get-BundleProxy([string]$Name) { Join-Path $BundleDir "ViceASI\dlls\$Name.dll" }
function Test-Bundle { Test-Path -LiteralPath (Join-Path (Get-BundlePlugins) "ViceDrive.asi") }

# ---------- folder detection ----------
function Test-HasViceSuite([string]$Dir) {
    foreach ($p in $Plugins) {
        if ((Test-Path -LiteralPath (Join-Path $Dir "$p.asi")) -or (Test-Path -LiteralPath (Join-Path $Dir "$p.asi.disabled"))) { return $true }
    }
    return $false
}
function Find-Targets {
    $loaderDirs = "mods", "plugins", "scripts"
    $cands = New-Object System.Collections.Generic.List[string]
    $here = (Get-Location).Path
    $cands.Add($here)
    foreach ($d in $loaderDirs) { $cands.Add((Join-Path $here $d)) }
    $up = Split-Path $BundleDir -Parent
    if ($up) { foreach ($d in $loaderDirs) { $cands.Add((Join-Path $up $d)) } }
    $desk = [Environment]::GetFolderPath("Desktop")
    if ($desk -and (Test-Path -LiteralPath $desk)) {
        foreach ($sub in Get-ChildItem -LiteralPath $desk -Directory -ErrorAction SilentlyContinue) {
            foreach ($d in $loaderDirs) { $cands.Add((Join-Path $sub.FullName $d)) }
        }
    }
    $seen = @{}
    $found = foreach ($c in $cands) {
        if (-not (Test-Path -LiteralPath $c -PathType Container)) { continue }
        $full = (Resolve-Path -LiteralPath $c).Path
        if ($seen.ContainsKey($full.ToLowerInvariant())) { continue }
        $seen[$full.ToLowerInvariant()] = $true
        $leaf = (Split-Path $full -Leaf).ToLowerInvariant()
        $vice = Test-HasViceSuite $full
        if ($vice -or $leaf -in $loaderDirs) { [pscustomobject]@{ Path = $full; ViceSuite = $vice } }
    }
    # Folders that already hold a ViceSuite plugin first, then in search order (current folder, bundle's parent, Desktop).
    @($found | Where-Object { $_.ViceSuite }) + @($found | Where-Object { -not $_.ViceSuite })
}
function Guess-GameRoot([string]$Dir) {
    if (-not $Dir) { return "" }
    $leaf = (Split-Path $Dir -Leaf).ToLowerInvariant()
    if ($leaf -in @("plugins", "scripts")) { return (Split-Path $Dir -Parent) }
    return ""
}

# ---------- status ----------
function Get-PluginState([string]$Mod) {
    $r = [pscustomobject]@{ Mod = $Mod; State = "not installed"; File = $null; Version = "-"; Bundle = "-" }
    if (-not $Target) { $r.State = "no folder"; return $r }
    $on = Join-Path $Target "$Mod.asi"; $off = "$on.disabled"
    $hasOn = Test-Path -LiteralPath $on; $hasOff = Test-Path -LiteralPath $off
    if ($hasOn -and $hasOff) { $r.State = "CONFLICT"; $r.File = $on }
    elseif ($hasOn) { $r.State = "enabled"; $r.File = $on }
    elseif ($hasOff) { $r.State = "disabled"; $r.File = $off }
    if ($r.File) {
        $r.Version = Get-Version $r.File
        $src = Join-Path (Get-BundlePlugins) "$Mod.asi"
        if (Test-Path -LiteralPath $src) { $r.Bundle = if ((Get-Sha $src) -eq (Get-Sha $r.File)) { "up to date" } else { "differs" } }
    }
    return $r
}
function Get-ProxyState {
    $r = [pscustomobject]@{ Mod = "ViceASI"; State = "not installed"; File = $null; Version = "-"; Bundle = "-"; Name = $null }
    if (-not $GameRoot) { $r.State = "no game folder"; return $r }
    foreach ($n in $ProxyNames) {
        foreach ($f in @((Join-Path $GameRoot "$n.dll"), (Join-Path $GameRoot "$n.dll.disabled"))) {
            if ((Test-Path -LiteralPath $f) -and (Test-ViceAsi $f)) {
                $r.File = $f; $r.Name = $n
                $r.State = if ($f.EndsWith(".disabled")) { "disabled ($n)" } else { "enabled ($n)" }
                $r.Version = Get-Version $f
                $src = Get-BundleProxy $n
                if (Test-Path -LiteralPath $src) { $r.Bundle = if ((Get-Sha $src) -eq (Get-Sha $f)) { "up to date" } else { "differs" } }
                return $r
            }
        }
    }
    return $r
}
function Get-AllStates { @($Plugins | ForEach-Object { Get-PluginState $_ }) + @(Get-ProxyState) }
function Show-Status {
    $i = 0
    Say ("  {0,-2} {1,-10} {2,-18} {3,-9} {4}" -f "#", "Mod", "State", "Version", "vs bundle") "DarkGray"
    foreach ($s in Get-AllStates) {
        $i++
        $color = switch -Wildcard ($s.State) { "enabled*" { "Green" } "disabled*" { "Yellow" } "CONFLICT" { "Red" } default { "DarkGray" } }
        Say ("  {0,-2} {1,-10} {2,-18} {3,-9} {4}" -f $i, $s.Mod, $s.State, $s.Version, $s.Bundle) $color
    }
}

# ---------- actions ----------
function Invoke-Toggle([string]$Mod) {
    try {
        if ($Mod -eq "ViceASI") {
            $p = Get-ProxyState
            if (-not $p.File) { Fail "ViceASI isn't installed in the game folder"; return }
            if ($p.File.EndsWith(".disabled")) {
                $dest = $p.File.Substring(0, $p.File.Length - ".disabled".Length)
                if (Test-Path -LiteralPath $dest) { Fail "$(Split-Path $dest -Leaf) already exists; left alone"; return }
                Rename-Item -LiteralPath $p.File -NewName (Split-Path $dest -Leaf); Ok "ViceASI enabled ($($p.Name).dll)"
            } else {
                Rename-Item -LiteralPath $p.File -NewName "$($p.Name).dll.disabled"; Ok "ViceASI disabled: no plugins load until you enable it"
            }
            return
        }
        if ($Plugins -notcontains $Mod) { Fail "Unknown mod: $Mod"; return }
        $s = Get-PluginState $Mod
        switch ($s.State) {
            "enabled" { Rename-Item -LiteralPath $s.File -NewName "$Mod.asi.disabled"; Ok "$Mod disabled" }
            "disabled" { Rename-Item -LiteralPath $s.File -NewName "$Mod.asi"; Ok "$Mod enabled" }
            "CONFLICT" { Fail "$Mod has both .asi and .asi.disabled; delete the one you don't want" }
            default { Fail "$Mod isn't installed in $Target" }
        }
    } catch { Fail "$Mod : $($_.Exception.Message) (is the game running?)" }
}

function Invoke-Install {
    if (-not (Test-Bundle)) { Fail "No plugins\ folder next to the manager: run it from the extracted ViceSuite-AllInOne folder"; return }
    if (-not $Target) { Fail "Choose a plugin folder first"; return }
    if (-not (Test-Path -LiteralPath $Target -PathType Container)) { New-Item -ItemType Directory -Path $Target | Out-Null; Ok "Created $Target" }
    $src = Get-BundlePlugins
    foreach ($mod in $Plugins) {
        $from = Join-Path $src "$mod.asi"
        if (-not (Test-Path -LiteralPath $from)) { Fail "$mod.asi is missing from the bundle"; continue }
        $s = Get-PluginState $mod
        if ($s.State -eq "CONFLICT") { Fail "$mod has both .asi and .asi.disabled; skipped"; continue }
        # A disabled plugin is updated in place and stays disabled.
        $to = if ($s.State -eq "disabled") { $s.File } else { Join-Path $Target "$mod.asi" }
        $files = @(@{ From = $from; To = $to })
        foreach ($x in @($Extras[$mod]) | Where-Object { $_ }) { $files += @{ From = (Join-Path $src $x); To = (Join-Path $Target $x) } }
        $ini = Join-Path $src "$mod.ini"
        if ((Test-Path -LiteralPath $ini) -and -not (Test-Path -LiteralPath (Join-Path $Target "$mod.ini"))) { $files += @{ From = $ini; To = (Join-Path $Target "$mod.ini") } }
        try {
            $changed = $false
            foreach ($f in $files) {
                if ((Test-Path -LiteralPath $f.To) -and (Get-Sha $f.From) -eq (Get-Sha $f.To)) { continue }
                Copy-Item -LiteralPath $f.From -Destination $f.To -Force; $changed = $true
            }
            $how = if ($s.State -eq "not installed") { "installed" } elseif ($changed) { "updated" } else { "already up to date" }
            Ok ("{0,-10} {1}{2}" -f $mod, $how, $(if ($s.State -eq "disabled") { " (stays disabled)" } else { "" }))
        } catch { Fail "$mod : $($_.Exception.Message) (is the game running?)" }
    }
}

function Invoke-InstallProxy([string]$Name) {
    if (-not $GameRoot -or -not (Test-Path -LiteralPath $GameRoot -PathType Container)) { Fail "Choose the game folder (the one with the game .exe) first"; return }
    $from = Get-BundleProxy $Name
    if (-not (Test-Path -LiteralPath $from)) { Fail "ViceASI\dlls\$Name.dll is missing next to the manager"; return }
    $p = Get-ProxyState
    if ($p.File -and $p.Name -ne $Name) { Fail "ViceASI is already installed as $($p.Name).dll; only one proxy DLL may be used"; return }
    $to = if ($p.File) { $p.File } else { Join-Path $GameRoot "$Name.dll" }
    if (-not $p.File -and (Test-Path -LiteralPath $to)) {
        Fail "$Name.dll belongs to another mod. Pick another name, or chain-load it with ViceASI\ViceASI-Setup.exe"; return
    }
    try {
        Copy-Item -LiteralPath $from -Destination $to -Force
        $plug = Join-Path $GameRoot "plugins"
        if (-not (Test-Path -LiteralPath $plug)) { New-Item -ItemType Directory -Path $plug | Out-Null }
        Ok "ViceASI $(if ($p.File) { 'updated' } else { 'installed' }) as $(Split-Path $to -Leaf) in $GameRoot"
        if ($Target) {
            $t = (Resolve-Path -LiteralPath $Target -ErrorAction SilentlyContinue)
            $scan = @($GameRoot, $plug, (Join-Path $GameRoot "scripts")) | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() }
            if ($t -and $scan -notcontains $t.Path.TrimEnd('\').ToLowerInvariant()) {
                Say "  i ViceASI loads plugins from the game folder, plugins\ and scripts\, not from $Target" "Yellow"
            }
        }
    } catch { Fail "$Name.dll : $($_.Exception.Message) (is the game running?)" }
}

# ---------- ini ----------
function Get-IniPath([string]$Mod) { Join-Path $ConfigRoot "$Mod\$Mod.ini" }
function Get-IniValue([string]$Path, [string]$Section, [string]$Key) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $in = $false
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        if ($line -match '^\s*\[\s*(.+?)\s*\]\s*$') { $in = ($Matches[1] -eq $Section); continue }
        if ($in -and $line -match ('^\s*' + [regex]::Escape($Key) + '\s*=([^;]*)')) { return $Matches[1].Trim() }
    }
    return $null
}
function Set-IniValue([string]$Path, [string]$Section, [string]$Key, [string]$Value) {
    $text = ""; $enc = New-Object System.Text.UTF8Encoding($false); $nl = "`r`n"
    if (Test-Path -LiteralPath $Path) {
        $bytes = [IO.File]::ReadAllBytes($Path)
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = New-Object System.Text.UnicodeEncoding($false, $true) }
        elseif ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $enc = New-Object System.Text.UTF8Encoding($true) }
        $text = [IO.File]::ReadAllText($Path, $enc)
        if ($text -notmatch "`r`n" -and $text -match "`n") { $nl = "`n" }
        if (-not $script:BackedUp.ContainsKey($Path)) {
            $bak = "$Path.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
            Copy-Item -LiteralPath $Path -Destination $bak -Force
            $script:BackedUp[$Path] = $bak
            Say "  i backup: $bak" "DarkGray"
        }
    } else {
        New-Item -ItemType Directory -Force -Path (Split-Path $Path -Parent) | Out-Null
    }
    $lines = New-Object System.Collections.Generic.List[string]
    if ($text.Length) { $lines.AddRange([string[]]($text -split "\r?\n")) }
    if ($lines.Count -and $lines[$lines.Count - 1] -eq "") { $lines.RemoveAt($lines.Count - 1) }
    $start = -1; $end = $lines.Count; $hit = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*\[\s*(.+?)\s*\]\s*$') {
            if ($start -ge 0) { $end = $i; break }
            if ($Matches[1] -eq $Section) { $start = $i }
        } elseif ($start -ge 0 -and $hit -lt 0 -and $lines[$i] -match ('^\s*' + [regex]::Escape($Key) + '\s*=')) { $hit = $i }
    }
    if ($hit -ge 0) {
        # Keep an inline "; comment" and its column.
        if ($lines[$hit] -match '^(\s*[^=]+=)([^;]*)(;.*)?$') {
            $old = $Matches[2]; $comment = $Matches[3]
            $lines[$hit] = if ($comment) { $Matches[1] + $Value.PadRight([Math]::Max($old.Length, $Value.Length + 1)) + $comment } else { $Matches[1] + $Value }
        }
    } elseif ($start -ge 0) {
        $at = $end
        while ($at - 1 -gt $start -and $lines[$at - 1].Trim() -eq "") { $at-- }
        $lines.Insert($at, "$Key=$Value")
    } else {
        if ($lines.Count -and $lines[$lines.Count - 1].Trim() -ne "") { $lines.Add("") }
        $lines.Add("[$Section]"); $lines.Add("$Key=$Value")
    }
    [IO.File]::WriteAllText($Path, (($lines -join $nl) + $nl), $enc)
}
function Get-SettingValue($S) {
    $v = Get-IniValue (Get-IniPath $S.Mod) $S.Section $S.Key
    if ($null -eq $v -or $v -eq "") { return $S.Default } else { return $v.ToLowerInvariant() }
}
function Format-Setting($S, [string]$V) { if ($S.Names.ContainsKey($V)) { "$V ($($S.Names[$V]))" } else { $V } }
function Invoke-Set([string]$Spec) {
    if ($Spec -notmatch '^\s*(\w+)\.(\w+)\s*=\s*(\S+)\s*$') { Fail "Expected Mod.key=value, got '$Spec'"; return }
    $mod = $Matches[1]; $key = $Matches[2]; $val = $Matches[3].ToLowerInvariant()
    $s = $Settings | Where-Object { $_.Mod -eq $mod -and $_.Key -eq $key } | Select-Object -First 1
    if (-not $s) { Fail "Unknown setting $mod.$key (known: $(($Settings | ForEach-Object { "$($_.Mod).$($_.Key)" }) -join ', '))"; return }
    if ($s.Values -notcontains $val) { Fail "$mod.$key must be one of: $($s.Values -join ', ')"; return }
    try { Set-IniValue (Get-IniPath $mod) $s.Section $s.Key $val; Ok "$mod.$key = $(Format-Setting $s $val)" }
    catch { Fail "$mod.$key : $($_.Exception.Message)" }
}

# ---------- menus ----------
function Show-Header {
    if (-not [Console]::IsOutputRedirected) { Clear-Host }
    Say "ViceSuite Manager" "Magenta"
    Say "  Plugin folder: $(if ($Target) { $Target } else { '(not set)' })"
    Say "  Game folder:   $(if ($GameRoot) { $GameRoot } else { '(not set, only needed for the ViceASI proxy)' })"
    Say "  Settings:      $ConfigRoot"
    Say "  Bundle:        $(if (Test-Bundle) { $BundleDir } else { '(not found: install is unavailable)' })"
    Say ""
}
function Select-Folder([string]$What, [object[]]$Choices) {
    Say ""
    $i = 0
    foreach ($c in $Choices) { $i++; Say ("  {0}  {1}{2}" -f $i, $c.Path, $(if ($c.ViceSuite) { "  (has ViceSuite)" } else { "" })) }
    $line = Read-Line "  Number, or paste the $What path (Enter = keep): "
    if ($line -match '^\d+$' -and [int]$line -ge 1 -and [int]$line -le $Choices.Count) { return $Choices[[int]$line - 1].Path }
    if ($line -and (Test-Path -LiteralPath $line -PathType Container)) { return (Resolve-Path -LiteralPath $line).Path }
    if ($line) { Fail "Folder not found: $line" }
    return $null
}
function Show-Config {
    while ($true) {
        Show-Header
        Say "  Quick config (applies at the next game start)" "Cyan"
        $i = 0
        foreach ($s in $Settings) { $i++; Say ("  {0}  {1,-10} {2,-28} {3}" -f $i, $s.Mod, $s.Label, (Format-Setting $s (Get-SettingValue $s))) }
        Say ""
        $k = Read-Key "  [1-$i] change   [B] back : "
        if ($k -in @("b", "q", "")) { return }
        if ($k -match '^\d$' -and [int]$k -ge 1 -and [int]$k -le $Settings.Count) {
            $s = $Settings[[int]$k - 1]
            $cur = Get-SettingValue $s
            $next = $s.Values[([Array]::IndexOf($s.Values, $cur) + 1) % $s.Values.Count]
            Invoke-Set "$($s.Mod).$($s.Key)=$next"
        }
    }
}
function Show-Menu {
    while ($true) {
        Show-Header
        Show-Status
        Say ""
        Say "  [1-6] enable/disable   [I] install/update plugins   [P] install ViceASI proxy" "Cyan"
        Say "  [C] quick config   [T] plugin folder   [G] game folder   [Q] quit" "Cyan"
        $k = Read-Key "  > "
        switch -Regex ($k) {
            '^[1-6]$' { Invoke-Toggle (@($Plugins) + "ViceASI")[[int]$k - 1] }
            '^i$' { Invoke-Install }
            '^p$' {
                $n = Read-Key "  Proxy name: [1] winmm (default)  [2] dinput8  [3] version  [B] back : "
                if ($n -match '^[123]$') { Invoke-InstallProxy $ProxyNames[[int]$n - 1] }
            }
            '^c$' { Show-Config; continue }
            '^t$' { $d = Select-Folder "plugin" (Find-Targets); if ($d) { $script:Target = $d; if (-not $GameRoot) { $script:GameRoot = Guess-GameRoot $d } } }
            '^g$' { $d = Select-Folder "game" @(); if ($d) { $script:GameRoot = $d } }
            '^q$' { return }
        }
        if ($k -match '^[1-6ip]$') { [void](Read-Key "  Press a key to continue ") }
    }
}

# ---------- main ----------
if (-not $Target) {
    $first = @(Find-Targets | Where-Object { $_.ViceSuite }) | Select-Object -First 1
    if ($first) { $Target = $first.Path }
}
if ($Target -and (Test-Path -LiteralPath $Target)) { $Target = (Resolve-Path -LiteralPath $Target).Path }
if (-not $GameRoot) { $GameRoot = Guess-GameRoot $Target }

$scripted = $Install -or $Proxy -or $Toggle -or $Set -or $Status
if (-not $scripted) { Show-Menu; Say "Bye."; exit 0 }
if ($Install) { Invoke-Install }
if ($Proxy) { Invoke-InstallProxy $Proxy }
foreach ($t in @($Toggle) | Where-Object { $_ }) { foreach ($m in $t -split ",") { Invoke-Toggle $m.Trim() } }
foreach ($s in @($Set) | Where-Object { $_ }) { foreach ($x in $s -split ",") { Invoke-Set $x.Trim() } }
if ($Status) { Show-Header; Show-Status }
exit $(if ($script:Failed) { 1 } else { 0 })
