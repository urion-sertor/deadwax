# Installs the locally built Windows Release bundle into `%LOCALAPPDATA%\Programs\Deadwax`
# and creates Start Menu + Desktop shortcuts with the official Run-Out Groove icon.
# Matches the exact install directory used by `deadwax.iss` (Inno Setup), so future
# GitHub Release installers upgrade cleanly in place without touching `%LOCALAPPDATA%\Deadwax`.

param(
  [switch]$NoDesktopShortcut
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$sourceDir = Join-Path $repoRoot "build\windows\x64\runner\Release"
$exeSource = Join-Path $sourceDir "deadwax.exe"

if (-not (Test-Path $exeSource)) {
  throw "Release build not found at $exeSource. Run 'flutter build windows --release' first."
}

$targetDir = Join-Path $env:LOCALAPPDATA "Programs\Deadwax"
New-Item -ItemType Directory -Force -Path $targetDir | Out-Null

# Close any currently running installed copy cleanly before replacing binaries.
Get-Process -Name "deadwax" -ErrorAction SilentlyContinue |
  Where-Object { $_.Path -eq (Join-Path $targetDir "deadwax.exe") } |
  Stop-Process -Force -ErrorAction SilentlyContinue

Copy-Item -Path (Join-Path $sourceDir "*") -Destination $targetDir -Recurse -Force

$installedExe = Join-Path $targetDir "deadwax.exe"
$wsh = New-Object -ComObject WScript.Shell

$startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
$startShortcut = $wsh.CreateShortcut((Join-Path $startMenuDir "Deadwax.lnk"))
$startShortcut.TargetPath = $installedExe
$startShortcut.WorkingDirectory = $targetDir
$startShortcut.IconLocation = "$installedExe,0"
$startShortcut.Description = "Deadwax — Local-First Music Player"
$startShortcut.Save()

if (-not $NoDesktopShortcut) {
  $desktopDir = [Environment]::GetFolderPath("Desktop")
  $desktopShortcut = $wsh.CreateShortcut((Join-Path $desktopDir "Deadwax.lnk"))
  $desktopShortcut.TargetPath = $installedExe
  $desktopShortcut.WorkingDirectory = $targetDir
  $desktopShortcut.IconLocation = "$installedExe,0"
  $desktopShortcut.Description = "Deadwax — Local-First Music Player"
  $desktopShortcut.Save()
}

Write-Output "Installed Deadwax to: $targetDir"
Write-Output "Start Menu shortcut:  $(Join-Path $startMenuDir 'Deadwax.lnk')"
if (-not $NoDesktopShortcut) {
  Write-Output "Desktop shortcut:     $(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Deadwax.lnk')"
}
