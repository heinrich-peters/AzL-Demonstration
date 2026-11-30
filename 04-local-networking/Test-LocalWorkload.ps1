[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'),
    [switch]$ProbeHttp
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
if ($config.DemoGuestAddress -like 'REPLACE-*' -or
    [string]::IsNullOrWhiteSpace($config.DemoGuestAddress)) {
    throw 'Set DemoGuestAddress to the local workload IP or DNS name.'
}
$result = Test-NetConnection -ComputerName $config.DemoGuestAddress `
    -Port $config.DemoGuestPort -InformationLevel Detailed -WarningAction Continue
$result | Select-Object ComputerName, RemoteAddress, RemotePort, TcpTestSucceeded
if (-not $result.TcpTestSucceeded) {
    throw 'The local workload TCP probe failed. Check guest state, service, firewall and local routing.'
}
if ($ProbeHttp) {
    $uri = 'http://{0}:{1}/' -f $config.DemoGuestAddress, $config.DemoGuestPort
    $response = Invoke-WebRequest -Uri $uri -TimeoutSec 15 -MaximumRedirection 0 -NoProxy -ErrorAction Stop
    if ($response.StatusCode -ne 200) { throw "Unexpected HTTP status $($response.StatusCode)." }
    Write-Host "PASS: $uri returned HTTP 200 without a web proxy."
    $response.Content
}
