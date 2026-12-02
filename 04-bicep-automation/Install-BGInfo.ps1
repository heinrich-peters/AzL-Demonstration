[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExpectedComputerName
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:COMPUTERNAME -ine $ExpectedComputerName) {
    throw 'BGInfo installation target does not match the configured guest computer name.'
}
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'This BGInfo deployment requires an x64 Windows guest.'
}
$windows = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
if ($windows.InstallationType -in 'Server Core', 'Nano Server') {
    throw 'BGInfo requires a Windows image with Desktop Experience, not Server Core.'
}
$installPath = Join-Path $env:ProgramFiles 'AzLDemo\BGInfo'
$marker = Join-Path $installPath '.azldemo-bginfo'
if ((Test-Path -LiteralPath $installPath) -and -not (Test-Path -LiteralPath $marker)) {
    throw 'The BGInfo installation directory already exists without the workshop ownership marker.'
}
$null = New-Item -ItemType Directory -Path $installPath -Force
Set-Content -LiteralPath $marker -Value 'AzureLocalDisconnectedDemo' -Encoding ASCII
$stage = Join-Path $installPath "stage-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $stage
try {
    $archive = Join-Path $stage 'BGInfo.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/BGInfo.zip' `
        -OutFile $archive -UseBasicParsing -TimeoutSec 120
    $expanded = Join-Path $stage 'expanded'
    Expand-Archive -LiteralPath $archive -DestinationPath $expanded
    $binary = Join-Path $expanded 'Bginfo64.exe'
    $signature = Get-AuthenticodeSignature -FilePath $binary
    if ($signature.Status -ne 'Valid' -or
        $signature.SignerCertificate.Subject -notmatch '(^|,\s*)O=Microsoft Corporation(,|$)') {
        throw 'BGInfo must have a valid Microsoft Authenticode signature.'
    }
    Copy-Item -LiteralPath $binary -Destination (Join-Path $installPath 'Bginfo64.exe') -Force
}
finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}

$logonScript = @'
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$userPath = Join-Path $env:LOCALAPPDATA 'AzLDemo\BGInfo'
$null = New-Item -ItemType Directory -Path $userPath -Force
$log = Join-Path $userPath 'Update-BGInfo.log'
$errors = Join-Path $userPath 'BGInfo-errors.log'
try {
    if (Test-Path -LiteralPath $errors) { Remove-Item -LiteralPath $errors -Force }
    # BGInfo's default bitmap belongs in this user's writable temporary directory.
    $env:TEMP = $userPath
    $env:TMP = $userPath
    $started = [DateTime]::UtcNow
    $process = Start-Process -FilePath (Join-Path $PSScriptRoot 'Bginfo64.exe') `
        -ArgumentList @('/timer:0', '/nolicprompt', "/log:`"$errors`"") `
        -WorkingDirectory $userPath -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "BGInfo exited with code $($process.ExitCode)." }
    if ((Test-Path -LiteralPath $errors) -and
        -not [string]::IsNullOrWhiteSpace((Get-Content -LiteralPath $errors -Raw))) {
        throw "BGInfo reported errors. See $errors"
    }
    $wallpaper = (Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name WallPaper).WallPaper
    $bitmap = Get-Item -LiteralPath $wallpaper
    if ($bitmap.LastWriteTimeUtc -lt $started.AddSeconds(-2)) {
        throw 'BGInfo did not generate a fresh desktop wallpaper.'
    }
    Add-Content -LiteralPath $log -Value "$([DateTime]::UtcNow.ToString('o')) Updated $wallpaper"
}
catch adv{
    Add-Content -LiteralPath $log -Value "$([DateTime]::UtcNow.ToString('o')) ERROR: $_"
    throw
}
'@
$scriptPath = Join-Path $installPath 'Update-BGInfo.ps1'
Set-Content -LiteralPath $scriptPath -Value $logonScript -Encoding UTF8
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$command = "`"$powershell`" -NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File `"$scriptPath`""
$null = New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' `
    -Name 'AzLDemoBGInfo' -Value $command -PropertyType String -Force
Write-Output 'BGInfo installed. AzLDemoBGInfo refreshes the wallpaper at each interactive desktop logon.'
