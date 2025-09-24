<#
File: Make_Manifest_With_Contents.ps1
Function: Concatenate the contents of only these text file types (recursive)
  .ps1, .bat, .cmd, .reg, .xml, .json, .log
Output: Manifest_With_Contents_YYYYMMDD_HHMMSS.txt in the chosen root
No admin required. Shows simple progress and pauses at the end. Called by Run-Manifest.cmd use the cmd file rather than the ps1 file to run the tool.
Author: Cheyenne Rama
Version: 1.0.0 Stable
#>

param(
  [string]$Root,
  [string[]]$AllowedExts = @('.ps1','.bat','.cmd','.reg','.xml','.json','.log'),
  [switch]$NoPause
)

$ErrorActionPreference = 'Stop'

# --- Resolve Root (default: script folder; then current folder if unknown); sanitize quotes ---
if ([string]::IsNullOrWhiteSpace($Root)) {
  if ($PSCommandPath) {
    $Root = Split-Path -Parent $PSCommandPath
  } else {
    $Root = (Get-Location).Path
  }
}
$Root = $Root.Trim().Trim('"')
try {
  $Root = (Get-Item -LiteralPath $Root -ErrorAction Stop).FullName
} catch {
  Write-Host "Root normalization failed for: [$Root]" -ForegroundColor Red
  throw
}

# Ensure trailing backslash for simple relative path math (string ops only)
$rootFull = $Root
if ($rootFull[-1] -ne '\') { $rootFull = $rootFull + '\' }

$ts  = Get-Date -Format 'yyyyMMdd_HHmmss'
$out = Join-Path $Root ("Manifest_With_Contents_{0}.txt" -f $ts)

Write-Host "Scanning: $Root" -ForegroundColor Cyan
Write-Host "Allowed extensions: $($AllowedExts -join ', ')" -ForegroundColor DarkGray

# Gather only allowed extensions; exclude prior manifests to avoid self-inclusion
$files = Get-ChildItem -LiteralPath $Root -Recurse -File -Force |
  Where-Object {
    $ext = $_.Extension.ToLower()
    ($AllowedExts -contains $ext) -and
    ($_.Name -notmatch '^Manifest_With_Contents_.*\.txt$')
  } |
  Sort-Object FullName

Write-Host "Matched files: $($files.Count)" -ForegroundColor Green

# Initialize the output file (UTF-8) using Out-File (not Add-Content)
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue }
@(
  "# Manifest With Contents"
  ("# Root: {0}" -f $Root)
  ("# Generated: {0:O}" -f (Get-Date))
  ("# AllowedExts: {0}" -f ([string]::Join(', ',$AllowedExts)))
  ("# Total matched files: {0}" -f $files.Count)
) | Out-File -FilePath $out -Encoding utf8

# Helper to append lines safely (no Add-Content)
function Append-Lines([object[]]$Lines) {
  if ($Lines -and $Lines.Count -gt 0) {
    $Lines | Out-File -FilePath $out -Append -Encoding utf8
  }
}

# --- Process files ---
$idx = 0
foreach ($f in $files) {
  $idx++
  $full = (Resolve-Path -LiteralPath $f.FullName).Path
  # Simple relative path calculation
  $rel = if ($full.ToLower().StartsWith($rootFull.ToLower())) { $full.Substring($rootFull.Length) } else { $full }

  # Lightweight progress
  Write-Host ("[{0}/{1}] {2}" -f $idx, $files.Count, $rel)

  # Try to compute SHA256; continue gracefully on error
  $hashValue = $null
  try { $hashValue = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash } catch {}

  Append-Lines @(
    ""
    ("===== BEGIN FILE: {0} =====" -f $rel)
    ("SizeBytes: {0}" -f $f.Length)
    ("LastWriteUtc: {0:O}" -f $f.LastWriteTimeUtc)
    $(if ($hashValue) { "SHA256: $hashValue" } else { $null })
    "---- CONTENT (text) ----"
  )

  try {
    # Get-Content -Raw handles common BOMs; streaming via pipeline to Out-File avoids Add-Content
    Get-Content -LiteralPath $f.FullName -Raw -ErrorAction Stop |
      Out-File -FilePath $out -Append -Encoding utf8
  } catch {
    Append-Lines @("ERROR: {0}" -f $_.Exception.Message)
  }

  Append-Lines @(
    ""
    ("===== END FILE: {0} =====" -f $rel)
  )
}

Write-Host ""
Write-Host "✅ Manifest created:" -ForegroundColor Green
Write-Host "   $out"
Write-Host ""

if (-not $NoPause) {
  Write-Host "Press Enter to close..." -ForegroundColor Yellow
  [void][Console]::ReadLine()
}
