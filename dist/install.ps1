# install.ps1 — install the prebuilt Windows symc + sigil, rustup-style: copies
# the binaries and (unless -NoModifyPath) adds them to your user PATH so sigil
# works in every new terminal.
#   powershell -ExecutionPolicy Bypass -File install.ps1 [-Prefix $HOME\.local] [-NoModifyPath]
param([string]$Prefix = "$env:USERPROFILE\.local", [switch]$NoModifyPath)
$dist = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $dist 'x64-windows'
if (-not (Test-Path $src)) { Write-Error "missing x64-windows build"; exit 1 }
$bin = Join-Path $Prefix 'bin'
New-Item -ItemType Directory -Force -Path $bin | Out-Null
foreach ($b in 'symc.exe','sigil.exe') {
  $p = Join-Path $src $b
  if (Test-Path $p) { Copy-Item $p (Join-Path $bin $b) -Force; Write-Host "installed $b -> $bin\$b" }
}

if ($NoModifyPath -or $env:SIGIL_NO_MODIFY_PATH) {
  Write-Host "add to PATH:  `$env:Path = '$bin;' + `$env:Path"
} else {
  # Persist to the user PATH (registry) so new terminals pick it up, idempotently.
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  $parts = @()
  if ($userPath) { $parts = $userPath -split ';' | Where-Object { $_ -ne '' } }
  if ($parts -notcontains $bin) {
    $newPath = (@($bin) + $parts) -join ';'
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    $env:Path = "$bin;$env:Path"   # also affect this session
    Write-Host "added sigil to your user PATH: $bin"
    Write-Host "open a new terminal to pick it up (this session is already set)."
  } else {
    Write-Host "PATH already configured: $bin"
  }
}
