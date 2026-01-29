<# 
BrandDebloat-Win11_FINAL_SAFE.ps1  (Windows PowerShell 5.1 compatible)

Finalized for your use-case:
- Auto Admin (self-elevation / UAC prompt)
- Logs + Preview CSV saved to Desktop (forces Desktop/OneDrive Desktop)
- OEM Win32 + OEM Appx removal (brand-aware)
- Windows 11 Appx "recommended" removal (expanded to include apps you requested: To Do, Paint, Quick Assist, Web Media Extensions)
- Optional Provisioned removal (-IncludeProvisioned) so apps don't return for new users
- Special handling: "WebAdvisor by McAfee" (launches McAfee uninstaller; may require a YES click)

Usage examples:
  .\BrandDebloat-Win11_FINAL_SAFE.ps1
  .\BrandDebloat-Win11_FINAL_SAFE.ps1 -DryRun -ExportPreview
  .\BrandDebloat-Win11_FINAL_SAFE.ps1 -IncludeProvisioned -ExportPreview
#>

[CmdletBinding()]
param(
  [switch]$DryRun,
  [switch]$IncludeProvisioned,
  [switch]$NoRestorePoint,
  [switch]$ExportPreview,
  [string]$LogPath
)

# -------------------- Self-elevate (Admin) --------------------
$IsAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")

if (-not $IsAdmin) {
  $argList = @("-NoProfile","-ExecutionPolicy","Bypass","-File",$PSCommandPath)
  foreach ($k in $PSBoundParameters.Keys) {
    $v = $PSBoundParameters[$k]
    if ($v -is [switch]) { if ($v.IsPresent) { $argList += "-$k" } }
    elseif ($null -ne $v -and ("$v").Length -gt 0) { $argList += "-$k"; $argList += "$v" }
  }
  Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList $argList
  exit
}

# -------------------- Desktop path (force Desktop) --------------------
function Resolve-DesktopPath {
  $candidates = @(
    (Join-Path $env:USERPROFILE "Desktop"),
    (Join-Path $env:USERPROFILE "OneDrive\Desktop")
  )
  foreach ($p in $candidates) {
    if (Test-Path $p) { return $p }
  }
  $fallback = (Join-Path $env:USERPROFILE "Desktop")
  New-Item -ItemType Directory -Path $fallback -Force | Out-Null
  return $fallback
}
$DesktopPath = Resolve-DesktopPath

# -------------------- Resolve log path --------------------
if (-not $LogPath -or $LogPath.Trim().Length -eq 0) {
  $LogPath = Join-Path $DesktopPath ("BrandDebloat_{0}.log" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
}
$logDir = Split-Path -Parent $LogPath
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

# -------------------- Logging --------------------
function Write-Log([string]$Message) {
  $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message
  Write-Host $line
  try { Add-Content -Path $LogPath -Value $line } catch {}
}
"Brand Debloat Log - $(Get-Date)" | Set-Content -Path $LogPath
Write-Log "Desktop: $DesktopPath"
Write-Log "Log: $LogPath"
Write-Log "SAFE mode | DryRun=$DryRun | IncludeProvisioned=$IncludeProvisioned | NoRestorePoint=$NoRestorePoint | ExportPreview=$ExportPreview"

# -------------------- Restore Point --------------------
function Try-CreateRestorePoint {
  if ($NoRestorePoint) { Write-Log "Restore point skipped (NoRestorePoint set)."; return }
  try {
    Write-Log "Attempting to create restore point..."
    Enable-ComputerRestore -Drive "$($env:SystemDrive)\" -ErrorAction SilentlyContinue | Out-Null
    if ($DryRun) {
      Write-Log "DRY RUN: Would create restore point 'Before Brand Debloat'"
    } else {
      Checkpoint-Computer -Description "Before Brand Debloat" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop | Out-Null
      Write-Log "Restore point created successfully."
    }
  } catch {
    Write-Log "WARNING: Restore point failed: $($_.Exception.Message)"
    Write-Log "TIP: Ensure System Protection is ON (System Properties > System Protection)."
  }
}

# -------------------- Prompts --------------------
function Prompt-Brand {
  Write-Host ""
  Write-Host "Select laptop brand:" -ForegroundColor Cyan
  Write-Host "  1) Lenovo"
  Write-Host "  2) HP"
  Write-Host "  3) Dell"
  Write-Host "  4) Acer"
  Write-Host "  5) ASUS"
  Write-Host "  6) MSI"
  Write-Host "  7) Microsoft (Surface)"
  Write-Host "  8) Other / Custom"
  Write-Host ""
  $c = Read-Host "Enter 1-8"
  switch ($c) {
    '1' { 'Lenovo' }
    '2' { 'HP' }
    '3' { 'Dell' }
    '4' { 'Acer' }
    '5' { 'ASUS' }
    '6' { 'MSI' }
    '7' { 'Microsoft' }
    default { 'Other' }
  }
}

function Prompt-YesNo([string]$Question, [bool]$DefaultYes = $false) {
  $suffix = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
  while ($true) {
    $ans = Read-Host "$Question $suffix"
    if (-not $ans -or $ans.Trim().Length -eq 0) { return $DefaultYes }
    switch ($ans.Trim().ToLower()) {
      'y' { return $true }
      'yes' { return $true }
      'n' { return $false }
      'no' { return $false }
      default { Write-Host "Please enter Y or N." -ForegroundColor Yellow }
    }
  }
}

$Brand = Prompt-Brand
$ModelText = Read-Host "Optional: type model (e.g., ROG/TUF/ZenBook/VivoBook) or press Enter"
Write-Log "Brand selected: $Brand"
if ($ModelText) { Write-Log "Model text: $ModelText" }

$RemoveXbox = Prompt-YesNo -Question "Remove Xbox stack (Xbox app, Game Bar, Gaming App)?" -DefaultYes:$false
Write-Log "RemoveXbox selected: $RemoveXbox"

$extra = Read-Host "Optional: add OEM app keywords to target (comma-separated) or press Enter"
$ExtraKeywords = @()
if ($extra -and $extra.Trim().Length -gt 0) {
  $ExtraKeywords = $extra.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }
  Write-Log "Extra OEM keywords: $($ExtraKeywords -join ', ')"
}

# -------------------- Never remove these (dependencies) --------------------
$BlockPatterns = @(
  '^Microsoft\.WindowsStore$',
  '^Microsoft\.StorePurchaseApp$',
  '^Microsoft\.DesktopAppInstaller$',
  '^Microsoft\.VCLibs\..*',
  '^Microsoft\.NET\.Native\..*',
  '^Microsoft\.UI\.Xaml\..*',
  '^Microsoft\.WindowsAppRuntime\..*',
  '^Microsoft\.Services\.Store\.Engagement$'
)

function IsMatchAny([string]$name, [string[]]$patterns) {
  foreach ($p in $patterns) { if ($name -match $p) { return $true } }
  return $false
}

# -------------------- SAFE targets (expanded) --------------------
$Win32SafeRules = @{
  "Lenovo" = @("McAfee","Norton","WildTangent","Lenovo App Explorer","Lenovo Welcome")
  "HP"     = @("McAfee","Norton","WildTangent","HP JumpStart","HP Documentation")
  "Dell"   = @("McAfee","Norton","WildTangent","Dell Digital Delivery")
  "Acer"   = @("McAfee","Norton","WildTangent","Acer Jumpstart","Acer Collection")
  "ASUS"   = @(
      "McAfee","Norton","WildTangent",
      "AI ExpertMeet","AI ExpertMeet Plugin",
      "ASUS ExpertPanel","ExpertPanel",
      "Dirac Audio Manager","Dirac Audio","Dirac",
      "Intel Graphics Command Center","Intel Graphics",
      "Intel Management and Security Status","Intel(R) Management and Security Status"
    )
  "MSI"    = @("McAfee","Norton","WildTangent")
  "Microsoft" = @("McAfee","Norton","WildTangent")
  "Other"  = @("McAfee","Norton","WildTangent")
}

$OemAppxSafe = @{
  "Lenovo" = @('Lenovo\.AppExplorer','Lenovo\.Welcome')
  "HP"     = @('HPInc\.HPJumpStart','HPInc\.HPDocumentation')
  "Dell"   = @('DellInc\.DigitalDelivery')
  "Acer"   = @('AcerIncorporated\.AcerCollection','AcerIncorporated\.AcerJumpstart')
  "ASUS"   = @(
      'B9ECED6F\.ASUSGiftBox','ASUS\.Promotion','ASUSTeKCOMPUTERINC\.ASUSPromotion',
      'AppUp\.IntelGraphicsCommandCenter',
      'Intel.*Graphics',
      'Intel.*Management.*Security.*Status',
      'Dirac.*Audio.*Manager',
      'ASUS.*ExpertMeet.*','ASUS.*ExpertPanel.*'
    )
  "MSI"    = @()
  "Microsoft" = @()
  "Other"  = @()
}

$Win11RecommendedPatterns = @(
  'Microsoft\.BingNews','Microsoft\.BingWeather','Microsoft\.BingSports','Microsoft\.BingFinance',
  'Microsoft\.MicrosoftSolitaireCollection',
  'Microsoft\.ZuneMusic','Microsoft\.ZuneVideo',
  'Microsoft\.GetHelp','Microsoft\.Getstarted','Microsoft\.WindowsFeedbackHub','Microsoft\.YourPhone',
  'Microsoft\.People','Microsoft\.MixedReality\.Portal','Clipchamp\.Clipchamp',
  'MicrosoftCorporationII\.MicrosoftFamily',
  # Requested removals
  'Microsoft\.Todos',
  'Microsoft\.Paint',
  'MicrosoftCorporationII\.QuickAssist',
  'Microsoft\.WebMediaExtensions',
  # Intel (often Store app)
  'AppUp\.IntelGraphicsCommandCenter',
      'Intel.*Graphics',
  'Microsoft\.MicrosoftStickyNotes',
  'MicrosoftWindows\.Client\.WebExperience',
  # Audio / OEM utilities sometimes installed via Store
  'Dirac.*Audio.*Manager',
  'Intel.*Management.*Security.*Status'
)

# -------------------- Cache Appx once (speed) --------------------
Write-Log "Caching Appx packages..."
$AppxCurrentUser = @()
$AppxAllUsers    = @()
$ProvOnline      = @()

try { $AppxCurrentUser = Get-AppxPackage -ErrorAction SilentlyContinue } catch {}
try { $AppxAllUsers    = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue } catch {}
if ($IncludeProvisioned) { try { $ProvOnline = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue } catch {} }

Write-Log ("Cached: Appx(CurrentUser)={0} | Appx(AllUsers)={1} | Provisioned={2}" -f `
  ($AppxCurrentUser.Count), ($AppxAllUsers.Count), ($ProvOnline.Count))

# -------------------- Win32 detection --------------------
function Get-Win32Programs {
  $paths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
  )
  $progs = foreach ($p in $paths) {
    Get-ItemProperty $p -ErrorAction SilentlyContinue |
      Where-Object { $_.DisplayName -and ($_.QuietUninstallString -or $_.UninstallString) } |
      Select-Object DisplayName, Publisher, UninstallString, QuietUninstallString, PSChildName
  }
  $progs | Sort-Object DisplayName -Unique
}

function Get-OemWin32Targets([string]$brand, [string[]]$extraKeywords) {
  $rules = $Win32SafeRules[$brand]
  if (-not $rules) { $rules = $Win32SafeRules["Other"] }
  if ($extraKeywords -and $extraKeywords.Count -gt 0) { $rules = $rules + $extraKeywords }

  $progs = Get-Win32Programs
  $targets = @()

  foreach ($prog in $progs) {
    foreach ($kw in $rules) {
      if ($prog.DisplayName -like "*$kw*") {
        $uninst = if ($prog.QuietUninstallString) { $prog.QuietUninstallString } else { $prog.UninstallString }
        $targets += [pscustomobject]@{
          AppName   = $prog.DisplayName
          Publisher = $prog.Publisher
          Uninstall = $uninst
          KeyName   = $prog.PSChildName
        }
        break
      }
    }
  }
  $targets | Sort-Object AppName -Unique
}

# -------------------- OEM Appx targets --------------------
function Get-OemAppxTargets([string]$brand, [string[]]$extraKeywords) {
  $patterns = $OemAppxSafe[$brand]
  if (-not $patterns) { $patterns = @() }

  $extraPatterns = @()
  if ($extraKeywords -and $extraKeywords.Count -gt 0) {
    foreach ($k in $extraKeywords) {
      if ($k) { $extraPatterns += (".*" + [regex]::Escape($k) + ".*") }
    }
  }

  $all = @()
  $all += $patterns
  $all += $extraPatterns
  if ($all.Count -eq 0) { return @() }

  $targets = @()

  foreach ($pkg in $AppxCurrentUser) {
    foreach ($p in $all) {
      if ($pkg.Name -match $p) {
        $targets += [pscustomobject]@{ Scope="CurrentUser"; AppName=$pkg.Name; Id=$pkg.PackageFullName }
        break
      }
    }
  }

  foreach ($pkg in $AppxAllUsers) {
    foreach ($p in $all) {
      if ($pkg.Name -match $p) {
        $targets += [pscustomobject]@{ Scope="AllUsers"; AppName=$pkg.Name; Id=$pkg.PackageFullName }
        break
      }
    }
  }

  $targets | Sort-Object Scope, AppName, Id -Unique
}

# -------------------- Win11 Appx targets --------------------
function Get-Win11AppxTargets {
  $targets = @()

  foreach ($pkg in $AppxCurrentUser) {
    $targets += [pscustomobject]@{
      Scope       = "CurrentUser"
      AppName     = $pkg.Name
      Id          = $pkg.PackageFullName
      Blocked     = (IsMatchAny $pkg.Name $BlockPatterns)
      Recommended = (IsMatchAny $pkg.Name $Win11RecommendedPatterns)
    }
  }

  foreach ($pkg in $AppxAllUsers) {
    $targets += [pscustomobject]@{
      Scope       = "AllUsers"
      AppName     = $pkg.Name
      Id          = $pkg.PackageFullName
      Blocked     = (IsMatchAny $pkg.Name $BlockPatterns)
      Recommended = (IsMatchAny $pkg.Name $Win11RecommendedPatterns)
    }
  }

  if ($IncludeProvisioned) {
    foreach ($p in $ProvOnline) {
      $targets += [pscustomobject]@{
        Scope       = "Provisioned"
        AppName     = $p.DisplayName
        Id          = $p.PackageName
        Blocked     = (IsMatchAny $p.DisplayName $BlockPatterns)
        Recommended = (IsMatchAny $p.DisplayName $Win11RecommendedPatterns)
      }
    }
  }

  $targets | Sort-Object AppName, Scope -Unique
}

# -------------------- Preview export (CSV) --------------------
function Export-PreviewCsv {
  param($Win32Targets,$OemAppxTargets,$Win11Targets)

  $base = Join-Path $DesktopPath ("Preview_{0}" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
  $win32Csv = "${base}_OEM_Win32.csv"
  $oemAppxCsv = "${base}_OEM_Appx.csv"
  $win11Csv = "${base}_Win11_Appx.csv"

  try {
    $Win32Targets | Select-Object AppName, Publisher, Uninstall, KeyName | Export-Csv -NoTypeInformation -Encoding UTF8 -Path $win32Csv
    $OemAppxTargets | Select-Object Scope, AppName, Id | Export-Csv -NoTypeInformation -Encoding UTF8 -Path $oemAppxCsv
    $Win11Targets | Select-Object Scope, AppName, Recommended, Blocked, Id | Export-Csv -NoTypeInformation -Encoding UTF8 -Path $win11Csv
    Write-Log "Preview exported:"
    Write-Log "  $win32Csv"
    Write-Log "  $oemAppxCsv"
    Write-Log "  $win11Csv"
  } catch {
    Write-Log "WARNING: Preview export failed: $($_.Exception.Message)"
  }
}

# -------------------- Win32 uninstall helpers --------------------
function Normalize-MsiArgs([string]$cmd) {
  if (-not $cmd) { return $null }
  $t = $cmd.Trim()

  if ($t -match '^\{[0-9A-Fa-f\-]{36}\}$') {
    return @{ File="msiexec.exe"; Args="/x $t /qn /norestart" }
  }

  if ($t -match '(?i)msiexec(\.exe)?') {
    $args = $t
    $args = $args -replace '(?i)^.*?msiexec(\.exe)?\s*', ''
    $args = $args -replace '(?i)\s/ i\s', ' /x '
    $args = $args -replace '(?i)\s/ I\s', ' /x '
    if ($args -notmatch '(?i)\s/qn(\s|$)') { $args += ' /qn' }
    if ($args -notmatch '(?i)\s/norestart(\s|$)') { $args += ' /norestart' }
    return @{ File="msiexec.exe"; Args=$args.Trim() }
  }

  return $null
}

function Test-Win32StillInstalledLike([string]$pattern) {
  $all = Get-Win32Programs
  return [bool]($all | Where-Object { $_.DisplayName -like $pattern })
}

function Split-ExeAndArgs([string]$cmd) {
  if (-not $cmd) { return $null }
  $t = $cmd.Trim()

  # Remove leading "cmd /c" if present
  if ($t -match '^(?i)cmd(\.exe)?\s+/c\s+') {
    $t = ($t -replace '^(?i)cmd(\.exe)?\s+/c\s+', '').Trim()
  }

  if ($t.StartsWith('"')) {
    $second = $t.IndexOf('"', 1)
    if ($second -gt 1) {
      $exe = $t.Substring(1, $second - 1)
      $args = $t.Substring($second + 1).Trim()
      return @{ File=$exe; Args=$args }
    }
  }

  $parts = $t.Split(@(' '), 2, [System.StringSplitOptions]::RemoveEmptyEntries)
  if ($parts.Count -eq 0) { return $null }
  $exe = $parts[0]
  $args = if ($parts.Count -gt 1) { $parts[1].Trim() } else { "" }
  return @{ File=$exe; Args=$args }
}

function Uninstall-McAfeeWebAdvisorInteractive {
  # Prefer uninstall string from registry if present; fallback to common path
  $reg = Get-Win32Programs | Where-Object { $_.DisplayName -like "*WebAdvisor*McAfee*" } | Select-Object -First 1
  $candidate = $null
  if ($reg) {
    $candidate = if ($reg.QuietUninstallString) { $reg.QuietUninstallString } else { $reg.UninstallString }
  }

  $path = "C:\Program Files\McAfee\WebAdvisor\Uninstaller.exe"
  $args = "/S"

  if ($candidate) {
    $split = Split-ExeAndArgs $candidate
    if ($split -and (Test-Path $split.File)) {
      $path = $split.File
      if ($split.Args -and $split.Args.Length -gt 0) { $args = $split.Args }
      # If no args, use /S to trigger uninstall flow
      if (-not $args -or $args.Trim().Length -eq 0) { $args = "/S" }
    }
  }

  if (-not (Test-Path $path)) {
    Write-Log "WebAdvisor uninstaller not found at: $path"
    return
  }

  if ($DryRun) {
    Write-Log "DRY RUN: Would launch WebAdvisor uninstaller (may prompt): `"$path`" $args"
    return
  }

  Write-Log "Launching WebAdvisor uninstaller: `"$path`" $args"
  Write-Host "ACTION NEEDED: If a McAfee WebAdvisor Yes/No prompt appears, click YES to uninstall." -ForegroundColor Yellow

  try {
    # Do NOT hide window; user may need to click YES
    $p = Start-Process -FilePath $path -ArgumentList $args -Wait -PassThru
    Write-Log "WebAdvisor uninstaller exit code: $($p.ExitCode)"
  } catch {
    Write-Log "ERROR launching WebAdvisor uninstaller: $($_.Exception.Message)"
  }
}

function Uninstall-Win32($targets) {
  foreach ($t in $targets) {
    if (-not $($t.Uninstall)) { Write-Log "SKIP (no uninstall string): $($t.AppName)"; continue }

# Special-case: MSI apps where we know the ProductCode (PSChildName) and want a guaranteed silent uninstall
# ASUS ExpertPanel / Dirac utilities sometimes ship as MSI and their UninstallString may be /I (modify) instead of /X (uninstall)
if ($t.KeyName -match '^\{[0-9A-Fa-f-]{36}\}$' -and ($t.AppName -match '(?i)ExpertPanel')) {
  Write-Log "MSI silent uninstall (forced) for: $($t.AppName) using ProductCode $($t.KeyName)"
  if ($DryRun) { Write-Log "DRY RUN: Would run: msiexec.exe /x $($t.KeyName) /qn /norestart"; continue }
  $p0 = Start-Process -FilePath "msiexec.exe" -ArgumentList "/x $($t.KeyName) /qn /norestart" -Wait -PassThru
  Write-Log "msiexec exit: $($p0.ExitCode)"
  Start-Sleep -Seconds 2
}
if ($t.KeyName -match '^\{[0-9A-Fa-f-]{36}\}$' -and ($t.AppName -match '(?i)Dirac')) {
  Write-Log "MSI silent uninstall (forced) for: $($t.AppName) using ProductCode $($t.KeyName)"
  if ($DryRun) { Write-Log "DRY RUN: Would run: msiexec.exe /x $($t.KeyName) /qn /norestart"; continue }
  $p0 = Start-Process -FilePath "msiexec.exe" -ArgumentList "/x $($t.KeyName) /qn /norestart" -Wait -PassThru
  Write-Log "msiexec exit: $($p0.ExitCode)"
  Start-Sleep -Seconds 2
}

    # Special-case: McAfee WebAdvisor commonly requires interactive confirmation
    if ($t.AppName -like "*WebAdvisor*McAfee*" -or $t.AppName -like "*McAfee*WebAdvisor*") {
      Uninstall-McAfeeWebAdvisorInteractive
      Start-Sleep -Seconds 2
      if (Test-Win32StillInstalledLike "*WebAdvisor*McAfee*") {
        Write-Log "WARNING: WebAdvisor still installed (it may have needed a YES click and/or reboot)."
      } else {
        Write-Log "OK: WebAdvisor removed."
      }
      continue
    }

    if ($DryRun) {
      Write-Log "DRY RUN: Would uninstall Win32: $($t.AppName)"
      continue
    }

    Write-Log "Uninstalling Win32: $($t.AppName)"
    $cmd = $t.Uninstall.Trim()
    $msi = Normalize-MsiArgs $cmd

    try {
      $exit = $null

      if ($msi) {
        $p = Start-Process -FilePath $msi.File -ArgumentList $msi.Args -Wait -PassThru -WindowStyle Hidden
        $exit = $p.ExitCode
        Write-Log "MSI exit code: $exit"
      } else {
        $split = Split-ExeAndArgs $cmd
        if ($split -and $split.File) {
          $file = $split.File
          $args = $split.Args

          # If it is a McAfee product and there's no quiet string, try common silent flags first
          if (($t.AppName -like "*McAfee*") -and ($t.Uninstall -notmatch '(?i)quiet|silent|/qn|/s')) {
            $tryArgs = @("/S","/silent","/verysilent","/qn")
            $worked = $false

            foreach ($a in $tryArgs) {
              Write-Log "Trying McAfee uninstall with args: $a"
              $p2 = Start-Process -FilePath $file -ArgumentList $a -Wait -PassThru
              $exit = $p2.ExitCode
              Start-Sleep -Seconds 2
              if (-not (Test-Win32StillInstalledLike $t.AppName)) { $worked = $true; break }
            }

            if (-not $worked) {
              # Fall back to the original uninstall string (may be interactive)
              Write-Log "Falling back to original McAfee uninstall (may prompt): `"$file`" $args"
              $p3 = Start-Process -FilePath $file -ArgumentList $args -Wait -PassThru
              $exit = $p3.ExitCode
            }
          } else {
            $p = Start-Process -FilePath $file -ArgumentList $args -Wait -PassThru
            $exit = $p.ExitCode
          }

          Write-Log "Uninstall exit code: $exit"
        } else {
          # Last resort
          $p = Start-Process -FilePath "cmd.exe" -ArgumentList "/c", $cmd -Wait -PassThru -WindowStyle Hidden
          $exit = $p.ExitCode
          Write-Log "cmd.exe uninstall exit code: $exit"
        }
      }

      # Verify removal by exact name match if possible, else like-match
      Start-Sleep -Seconds 2
      if (Test-Win32StillInstalledLike $t.AppName) {
        Write-Log "WARNING: Still installed after uninstall attempt: $($t.AppName)"
      } else {
        Write-Log "OK: Removed: $($t.AppName)"
      }
    } catch {
      Write-Log "ERROR uninstalling $($t.AppName): $($_.Exception.Message)"
    }
  }
}
# -------------------- Appx removal helpers --------------------
function Remove-AppxSafe {
  param([string]$Scope,[string]$AppName,[string]$Id,[string]$Label)

  if (IsMatchAny $AppName $BlockPatterns) {
    Write-Log "SKIP (blocked dependency): $AppName [$Scope]"
    return
  }

  if ($DryRun) {
    Write-Log "DRY RUN: Would remove Appx ($Label): $AppName [$Scope]"
    return
  }

  try {
    if ($Scope -eq "Provisioned") {
      Write-Log "Removing Provisioned Appx ($Label): $AppName"
      Remove-AppxProvisionedPackage -Online -PackageName $Id -ErrorAction Stop | Out-Null
      Write-Log "OK: $AppName"
      return
    }

    Write-Log "Removing Appx ($Label): $AppName [$Scope]"

# Some built-in packages (notably Web Experience Pack / Start experiences) can fail to remove if related processes are running
if ($AppName -match '(?i)MicrosoftWindows\.Client\.WebExperience|WebExperience') {
  try {
    $procNames = @("Widgets","WidgetService","WebExperienceHost","MicrosoftEdgeWebView2","msedgewebview2")
    foreach ($pn in $procNames) {
      Get-Process -Name $pn -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Write-Log "Stopped related processes for WebExperience before removal."
  } catch {}
}

    # First attempt
    try {
      if ($Scope -eq "AllUsers") {
        Remove-AppxPackage -Package $Id -AllUsers -ErrorAction SilentlyContinue
      } else {
        Remove-AppxPackage -Package $Id -ErrorAction SilentlyContinue
      }
    } catch {}

    # Verify removal and retry with per-package removal if needed
    $still = @()
    if ($Scope -eq "AllUsers") {
      $still = @(Get-AppxPackage -AllUsers -Name $AppName -ErrorAction SilentlyContinue)
    } else {
      $still = @(Get-AppxPackage -Name $AppName -ErrorAction SilentlyContinue)
    }

    if ($still -and $still.Count -gt 0) {
      Write-Log "WARN: $AppName still installed after first attempt. Retrying per-package removal..."

      foreach ($pkg in $still) {
        try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction SilentlyContinue } catch {}
      }

      if ($Scope -eq "AllUsers") {
        $still = @(Get-AppxPackage -AllUsers -Name $AppName -ErrorAction SilentlyContinue)
      } else {
        $still = @(Get-AppxPackage -Name $AppName -ErrorAction SilentlyContinue)
      }
    }

    if ($still -and $still.Count -gt 0) {
      Write-Log "WARN: $AppName still present (some Store apps require reboot/sign-out or are protected)."
    } else {
      Write-Log "OK: $AppName"
    }
  } catch {
    Write-Log "ERROR removing Appx $AppName [$Scope]: $($_.Exception.Message)"
  }
}



function Remove-AppxList($targets, [string]$label) {
  foreach ($t in $targets) { Remove-AppxSafe -Scope $t.Scope -AppName $t.AppName -Id $t.Id -Label $label }
}

# -------------------- Xbox removal (optional) --------------------
function Remove-XboxStack {
  Write-Log "Xbox removal requested."

  $services = @("GamingServices","GamingServicesNet","XboxGipSvc","XblAuthManager","XblGameSave","XboxNetApiSvc")
  foreach ($svc in $services) {
    try { Stop-Service $svc -Force -ErrorAction SilentlyContinue; Write-Log "Stopped service: $svc" } catch {}
  }

  $xboxNames = @(
    "Microsoft.GamingApp",
    "Microsoft.XboxApp",
    "Microsoft.XboxGamingOverlay",
    "Microsoft.XboxGameOverlay",
    "Microsoft.Xbox.TCUI",
    "Microsoft.XboxIdentityProvider",
    "Microsoft.XboxSpeechToTextOverlay"
  )

  $allPkgs = @()
  $allPkgs += $AppxCurrentUser
  $allPkgs += $AppxAllUsers

  foreach ($n in $xboxNames) {
    foreach ($p in ($allPkgs | Where-Object { $_.Name -eq $n })) {
      Remove-AppxSafe -Scope "AllUsers" -AppName $p.Name -Id $p.PackageFullName -Label "Xbox"
    }
  }

  if ($IncludeProvisioned) {
    try {
      $provTargets = $ProvOnline | Where-Object { $_.DisplayName -like "Microsoft.Xbox*" -or $_.DisplayName -eq "Microsoft.GamingApp" }
      foreach ($p in $provTargets) {
        Remove-AppxSafe -Scope "Provisioned" -AppName $p.DisplayName -Id $p.PackageName -Label "Xbox(Provisioned)"
      }
    } catch {
      Write-Log "WARN: Provisioned Xbox removal failed: $($_.Exception.Message)"
    }
  }

  Write-Log "Xbox removal completed."
}

# -------------------- Main flow --------------------
Try-CreateRestorePoint

$oemWin32Targets = Get-OemWin32Targets -brand $Brand -extraKeywords $ExtraKeywords
$oemAppxTargets  = Get-OemAppxTargets  -brand $Brand -extraKeywords $ExtraKeywords
$win11Targets    = Get-Win11AppxTargets

$win11RecAll  = $win11Targets | Where-Object { $_.Recommended -eq $true }
$win11RecSafe = $win11RecAll  | Where-Object { $_.Blocked -eq $false }

Write-Host ""
Write-Host "==================== PREVIEW ====================" -ForegroundColor Cyan
Write-Host "Mode: SAFE" -ForegroundColor Cyan

Write-Host "`nOEM ($Brand) Win32 programs to target:" -ForegroundColor Yellow
if (-not $oemWin32Targets -or $oemWin32Targets.Count -eq 0) {
  Write-Host "  (No OEM Win32 targets detected.)" -ForegroundColor DarkYellow
} else {
  foreach ($t in $oemWin32Targets) {
    $pub = if ($t.Publisher) { $t.Publisher } else { "Unknown" }
    Write-Host ("  - {0} ({1})" -f $t.AppName, $pub)
  }
}

Write-Host "`nOEM ($Brand) Appx (Store/UWP) apps to target:" -ForegroundColor Yellow
if (-not $oemAppxTargets -or $oemAppxTargets.Count -eq 0) {
  Write-Host "  (No OEM Appx targets detected.)" -ForegroundColor DarkYellow
} else {
  foreach ($t in $oemAppxTargets) { Write-Host ("  - {0} [{1}]" -f $t.AppName, $t.Scope) }
}

Write-Host "`nWindows 11 Appx bloat (Recommended list):" -ForegroundColor Yellow
if (-not $win11RecAll -or $win11RecAll.Count -eq 0) {
  Write-Host "  (No recommended Windows 11 Appx targets found.)" -ForegroundColor DarkYellow
} else {
  foreach ($t in $win11RecAll) { Write-Host ("  - {0} [{1}] Blocked={2}" -f $t.AppName, $t.Scope, $t.Blocked) }
}
if ($win11RecAll | Where-Object { $_.Blocked -eq $true }) {
  Write-Host "`nNOTE: Blocked=True items are Store/runtime dependencies. This script will NOT remove them." -ForegroundColor Red
}

Write-Host "`nXbox removal toggle selected: $RemoveXbox" -ForegroundColor Cyan
Write-Host "=================================================" -ForegroundColor Cyan

Write-Log "Preview OEM Win32 targets: $($oemWin32Targets.Count)"
Write-Log "Preview OEM Appx targets: $($oemAppxTargets.Count)"
Write-Log "Preview Win11 Appx recommended targets: $($win11RecAll.Count)"
Write-Log "Preview Win11 Appx recommended (safe) targets: $($win11RecSafe.Count)"

if ($ExportPreview) {
  Export-PreviewCsv -Win32Targets $oemWin32Targets -OemAppxTargets $oemAppxTargets -Win11Targets $win11Targets
}

Write-Host ""
Write-Host "Choose action:" -ForegroundColor Cyan
Write-Host "  1) OEM debloat only (Win32 + OEM Appx)"
Write-Host "  2) Windows 11 Appx debloat only (recommended, non-blocked)"
Write-Host "  3) Both OEM + Windows 11 Appx"
Write-Host "  4) Exit"
$action = Read-Host "Enter 1-4"

if ($action -eq '4') { Write-Log "Exit by user."; exit 0 }

$confirm = Read-Host "Proceed? Type YES to confirm"
if ($confirm -ne "YES") { Write-Log "Canceled by user."; exit 0 }

Write-Log "Action selected: $action"

if ($action -eq '1' -or $action -eq '3') {
  Write-Log "Starting OEM debloat (SAFE)..."
  if ($oemWin32Targets.Count -gt 0) { Uninstall-Win32 $oemWin32Targets }
  if ($oemAppxTargets.Count -gt 0) { Remove-AppxList $oemAppxTargets "OEM/SAFE" }
}

if ($action -eq '2' -or $action -eq '3') {
  Write-Log "Starting Windows 11 Appx debloat (recommended, non-blocked)..."
  $toRemove = $win11Targets | Where-Object { $_.Recommended -eq $true -and $_.Blocked -eq $false }
  Remove-AppxList $toRemove "Win11/SAFE"
  if ($RemoveXbox) { Remove-XboxStack }
} else {
  if ($RemoveXbox) { Remove-XboxStack }
}

Write-Host ""
Write-Host "DONE. Log saved to: $LogPath" -ForegroundColor Green
Write-Log "Completed."
