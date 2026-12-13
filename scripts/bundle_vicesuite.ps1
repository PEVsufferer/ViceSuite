# SPDX-License-Identifier: GPL-3.0-or-later
# Builds dist/ViceSuite-AllInOne.zip from the latest release zip of each ViceSuite mod.
#
#   .\scripts\bundle_vicesuite.ps1          # download each repo's latest GitHub release (needs gh)
#   .\scripts\bundle_vicesuite.ps1 -Local   # use ..\<Repo>\dist\<Repo>-v*-win64.zip from sibling checkouts
#   .\scripts\bundle_vicesuite.ps1 -FromBuild VImenu,ViceCam   # those plugins from ..\<Repo>\build\Release (clean main)
#
# Layout (one proxy DLL is picked by the user, so they stay in their own folder, never next to the plugins):
#   ViceASI\ViceASI-Setup.exe, ViceASI\dlls\{winmm,dinput8,version}.dll
#   plugins\ *.asi, ViceCrashUI.exe, default *.ini   -> copy into <game>\plugins\
#   docs\<Repo>\ README / LICENSE / notices of each mod
#   ViceSuite-Manager.bat / .ps1 at the root: install, enable/disable and quick config
param(
    [switch]$Local,
    [string[]]$FromBuild = @(),
    [string]$Owner = "PEVsufferer"
)
$ErrorActionPreference = "Stop"
$FromBuild = @($FromBuild | ForEach-Object { $_ -split "," } | Where-Object { $_ })  # "-File" passes A,B as one string
$root = Split-Path $PSScriptRoot -Parent
$repos = "ViceASI", "VImenu", "ViceCam", "ViceMon", "ViceDrive", "ViceCrash"
$work = Join-Path $root "dist\work"
$stage = Join-Path $root "dist\ViceSuite-AllInOne"
Remove-Item -Recurse -Force $work, $stage -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $work, "$stage\plugins" | Out-Null

$versions = @()
foreach ($r in $repos) {
    $dl = Join-Path $work "zip\$r"
    New-Item -ItemType Directory -Force $dl | Out-Null
    if ($Local) {
        $zip = Get-ChildItem (Join-Path $root "..\$r\dist") -Filter "$r-v*-win64.zip" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime | Select-Object -Last 1
        if (-not $zip) { throw "$r : no dist\$r-v*-win64.zip in the sibling checkout (run its package_release.ps1)" }
        Copy-Item $zip.FullName $dl
    } else {
        gh release download -R "$Owner/$r" -p "$r-v*-win64.zip" -D $dl --clobber
        if ($LASTEXITCODE -ne 0) { throw "$r : gh release download failed" }
    }
    $zip = Get-ChildItem $dl -Filter *.zip | Select-Object -First 1
    $versions += "$r $($zip.Name -replace "^$r-(v[^-]+(-[a-z]+\.[0-9]+)?)-win64\.zip$", '$1')"
    $x = Join-Path $work "x\$r"
    Expand-Archive $zip.FullName $x

    $docs = Join-Path $stage "docs\$r"
    New-Item -ItemType Directory -Force $docs | Out-Null
    Get-ChildItem $x -File | Where-Object { $_.Extension -in ".md", ".txt", "" } | Copy-Item -Destination $docs
    if ($r -eq "ViceASI") {
        New-Item -ItemType Directory -Force "$stage\ViceASI\dlls" | Out-Null
        Copy-Item (Join-Path $x "ViceASI-Setup.exe") "$stage\ViceASI"
        Copy-Item (Join-Path $x "dlls\*.dll") "$stage\ViceASI\dlls"
    } else {
        Get-ChildItem $x -Recurse -File | Where-Object { $_.Extension -in ".asi", ".exe", ".ini" } |
            Copy-Item -Destination "$stage\plugins"
    }
}

# Plugins built from a sibling checkout's current main replace the release copy. With no uncommitted changes,
# a build newer than every tracked source file was built from HEAD.
foreach ($r in $FromBuild) {
    $repo = Join-Path $root "..\$r"
    $asi = Join-Path $repo "build\Release\$r.asi"
    if (-not (Test-Path $asi)) { throw "$r : no build\Release\$r.asi (build it first)" }
    if (git -C $repo status --porcelain --untracked-files=no) { throw "$r : uncommitted changes, commit before bundling" }
    $head = git -C $repo log -1 --format=%h
    $newest = git -C $repo ls-files -- src third_party CMakeLists.txt | ForEach-Object { (Get-Item (Join-Path $repo $_)).LastWriteTime } |
        Sort-Object | Select-Object -Last 1
    if ((Get-Item $asi).LastWriteTime -lt $newest) { throw "$r : build\Release\$r.asi is older than its sources, rebuild it" }
    Copy-Item $asi "$stage\plugins" -Force
    $versions = $versions | ForEach-Object { if ($_ -like "$r *") { "$_+main.$head" } else { $_ } }
}
Copy-Item (Join-Path $root "ViceSuite-Manager.ps1"), (Join-Path $root "ViceSuite-Manager.bat") $stage

@"
ViceSuite All-in-One  -  https://github.com/$Owner/ViceSuite

$($versions -join "`r`n")

Quickest: double-click ViceSuite-Manager.bat. It finds your plugin folder, installs or updates
every plugin, can add the ViceASI proxy DLL, enables/disables single mods (.asi <-> .asi.disabled)
and changes the most used settings (it backs up each .ini first). Or do it by hand:

1. Run ViceASI\ViceASI-Setup.exe, pick the game folder and install ONE proxy DLL
   (winmm.dll is the default; dinput8.dll / version.dll only if winmm.dll is taken).
   Never copy all three: the files in ViceASI\dlls\ are alternatives.
2. Copy everything in plugins\ into <game folder>\plugins\ (or add the .asi files in Setup).
   Leave out any mod you don't want.
3. Settings and logs are written to %LOCALAPPDATA%\ViceSuite\<Mod>\, never the game folder.

Licensed GPL-3.0-or-later; see docs\<Mod>\ for each mod's README, LICENSE and notices.
"@ | Out-File -Encoding ascii (Join-Path $stage "README.txt")

# Self-check: proxy DLLs only under ViceASI\dlls, every plugin present, no file name shipped twice.
$files = Get-ChildItem $stage -Recurse -File
$strayDll = $files | Where-Object { $_.Extension -eq ".dll" -and $_.DirectoryName -ne "$stage\ViceASI\dlls" }
if ($strayDll) { throw "proxy DLL outside ViceASI\dlls: $($strayDll.FullName -join ', ')" }
foreach ($need in "VImenu.asi", "ViceCam.asi", "ViceMon.asi", "ViceDrive.asi", "ViceCrash.asi", "ViceCrashUI.exe") {
    if (-not (Test-Path "$stage\plugins\$need")) { throw "missing plugins\$need" }
}
foreach ($need in "ViceSuite-Manager.ps1", "ViceSuite-Manager.bat") {
    if (-not (Test-Path "$stage\$need")) { throw "missing $need" }
}
$dupes = $files | Where-Object { $_.DirectoryName -notlike "$stage\docs*" } | Group-Object Name | Where-Object Count -gt 1
if ($dupes) { throw "duplicate files: $($dupes.Name -join ', ')" }

$out = Join-Path $root "dist\ViceSuite-AllInOne.zip"
Remove-Item $out -ErrorAction SilentlyContinue
Compress-Archive -Path "$stage\*" -DestinationPath $out
$hash = (Get-FileHash $out -Algorithm SHA256).Hash.ToLower()
"$hash  ViceSuite-AllInOne.zip" | Out-File -Encoding ascii (Join-Path $root "dist\SHA256SUMS.txt")
Remove-Item -Recurse -Force $work
Write-Host "Created $out"
Write-Host ($versions -join "`n")
Write-Host "$hash  ViceSuite-AllInOne.zip"
