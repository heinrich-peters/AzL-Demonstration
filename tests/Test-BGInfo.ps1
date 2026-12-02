[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot '..\04-bicep-automation\Install-BGInfo.ps1'
$temporary = Join-Path ([IO.Path]::GetTempPath()) "azldemo-bginfo-tests-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $temporary
$savedEnvironment = @{}
foreach ($name in 'ProgramFiles', 'LOCALAPPDATA', 'TEMP', 'TMP', 'COMPUTERNAME', 'PROCESSOR_ARCHITECTURE') {
    $savedEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
$bgState = @{
    RunEntries = @{}
    RunWrites = 0
    Signature = 'Valid'
    DownloadFails = $false
    Mode = 'Success'
    Launches = 0
    Wallpaper = ''
}
function Assert-BGInfo {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}
function Assert-BGInfoFailure {
    param([scriptblock]$Body, [string]$Message)
    $caught = $null
    try { & $Body | Out-Null } catch { $caught = $_ }
    Assert-BGInfo ($null -ne $caught -and $caught.ToString().Contains($Message)) "Expected failure containing '$Message'; got '$caught'."
}
function Get-ItemProperty {
    param($LiteralPath, $Name)
    switch ($LiteralPath) {
        'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' { @{ InstallationType = 'Server' } }
        'HKCU:\Control Panel\Desktop' { @{ WallPaper = $bgState.Wallpaper } }
        default { throw "Unexpected registry read: $LiteralPath" }
    }
}
function New-ItemProperty {
    param($Path, $Name, $Value, $PropertyType, [switch]$Force)
    Assert-BGInfo ($Path -eq 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run') 'BGInfo must register for all users, not SYSTEM-only execution.'
    $bgState.RunEntries[$Name] = $Value
    $bgState.RunWrites++
}
function Invoke-WebRequest {
    param($Uri, $OutFile, [switch]$UseBasicParsing, $TimeoutSec)
    Assert-BGInfo ($Uri -eq 'https://download.sysinternals.com/files/BGInfo.zip') 'Unexpected BGInfo source.'
    if ($bgState.DownloadFails) { throw 'Mock download failed.' }
    Set-Content -LiteralPath $OutFile -Value 'Not a real archive; extraction is mocked.'
}
function Expand-Archive {
    param($LiteralPath, $DestinationPath)
    $null = New-Item -ItemType Directory -Path $DestinationPath
    Set-Content -LiteralPath (Join-Path $DestinationPath 'Bginfo64.exe') -Value 'Never executed.'
}
function Get-AuthenticodeSignature {
    param($FilePath)
    @{ Status = $bgState.Signature; SignerCertificate = @{ Subject = 'CN=Microsoft Corporation, O=Microsoft Corporation, C=US' } }
}
function Start-Process {
    param($FilePath, $ArgumentList, $WorkingDirectory, [switch]$Wait, [switch]$PassThru)
    Assert-BGInfo ($FilePath.EndsWith('\Bginfo64.exe') -and
        $ArgumentList -contains '/timer:0' -and $ArgumentList -contains '/nolicprompt' -and
        $ArgumentList -notcontains '/silent' -and $Wait -and $PassThru) 'BGInfo must apply the wallpaper, wait and expose errors.'
    Assert-BGInfo ($WorkingDirectory -eq $env:TEMP -and
        $WorkingDirectory.StartsWith($env:LOCALAPPDATA)) 'The bitmap must use the interactive user workspace.'
    $bgState.Launches++
    $bgState.Wallpaper = Join-Path $WorkingDirectory 'BGInfo.bmp'
    Set-Content -LiteralPath $bgState.Wallpaper -Value 'Mock bitmap.'
    if ($bgState.Mode -eq 'Stale') {
        (Get-Item -LiteralPath $bgState.Wallpaper).LastWriteTimeUtc = [DateTime]::UtcNow.AddMinutes(-5)
    }
    if ($bgState.Mode -eq 'ErrorLog') {
        Set-Content -LiteralPath (Join-Path $WorkingDirectory 'BGInfo-errors.log') -Value 'Mock wallpaper error.'
    }
    @{ ExitCode = $(if ($bgState.Mode -eq 'ExitFailure') { 2 } else { 0 }) }
}
try {
    $env:ProgramFiles = Join-Path $temporary 'Program Files'
    $env:COMPUTERNAME = 'AZL-BGINFO-TEST'
    $env:PROCESSOR_ARCHITECTURE = 'AMD64'
    & $installer -ExpectedComputerName $env:COMPUTERNAME | Out-Null
    $installPath = Join-Path $env:ProgramFiles 'AzLDemo\BGInfo'
    $logonScript = Join-Path $installPath 'Update-BGInfo.ps1'
    Assert-BGInfo ((Test-Path -LiteralPath $logonScript) -and $bgState.Launches -eq 0) 'Installation must not update SYSTEM wallpaper.'
    $entry = $bgState.RunEntries['AzLDemoBGInfo']
    Assert-BGInfo ($entry.Contains("-File `"$logonScript`"") -and $entry.Contains('-WindowStyle Hidden')) 'The logon hook does not invoke the installed updater.'
    & $installer -ExpectedComputerName $env:COMPUTERNAME | Out-Null
    Assert-BGInfo ($bgState.RunEntries.Count -eq 1 -and $bgState.RunWrites -eq 2) 'Reinstallation duplicated the all-user logon entry.'

    $bgState.Signature = 'NotSigned'
    Assert-BGInfoFailure { & $installer -ExpectedComputerName $env:COMPUTERNAME } 'valid Microsoft Authenticode signature'
    Assert-BGInfo ($bgState.RunWrites -eq 2) 'An untrusted download changed the logon hook.'
    $bgState.Signature = 'Valid'
    $bgState.DownloadFails = $true
    Assert-BGInfoFailure { & $installer -ExpectedComputerName $env:COMPUTERNAME } 'Mock download failed'
    Assert-BGInfo ($bgState.RunWrites -eq 2 -and
        @(Get-ChildItem -LiteralPath $installPath -Directory).Count -eq 0) 'Download failure changed the hook or left staging files.'
    $bgState.DownloadFails = $false

    $wallpapers = @()
    foreach ($user in 'UserA', 'UserB') {
        $env:LOCALAPPDATA = Join-Path $temporary $user
        & $logonScript
        $wallpapers += $bgState.Wallpaper
        $log = Join-Path $env:LOCALAPPDATA 'AzLDemo\BGInfo\Update-BGInfo.log'
        Assert-BGInfo ((Get-Content -LiteralPath $log -Raw).Contains('Updated ')) 'A successful login refresh was not recorded.'
    }
    Assert-BGInfo ($wallpapers[0] -ne $wallpapers[1] -and $bgState.Launches -eq 2) 'Different users shared a wallpaper output or did not run BGInfo.'
    foreach ($case in @(
        @{ Mode = 'Stale'; Error = 'fresh desktop wallpaper' },
        @{ Mode = 'ExitFailure'; Error = 'exited with code 2' },
        @{ Mode = 'ErrorLog'; Error = 'BGInfo reported errors' }
    )) {
        $bgState.Mode = $case.Mode
        Assert-BGInfoFailure { & $logonScript } $case.Error
        Assert-BGInfo ((Get-Content -LiteralPath $log -Tail 1).Contains('ERROR:')) 'A wallpaper failure was not logged.'
    }
    Write-Host 'PASS: BGInfo installation/reinstallation, signature/download failures, two user profiles and three wallpaper failure modes. No binary or desktop was executed.'
}
finally {
    foreach ($name in $savedEnvironment.Keys) {
        [Environment]::SetEnvironmentVariable($name, $savedEnvironment[$name], 'Process')
    }
    Remove-Item -LiteralPath $temporary -Recurse -Force
}
