#Requires -Version 7.0
[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'),
    [switch]$SkipKubernetes,
    [switch]$SkipVM
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
if (-not (Get-Command bicep -ErrorAction SilentlyContinue)) {
    throw 'Standalone Bicep CLI missing from PATH. Install with winget install --id Microsoft.Bicep --exact, then open a new PowerShell 7 session.'
}
$PSNativeCommandUseErrorActionPreference = $false
& bicep build (Join-Path $PSScriptRoot '..\03a-bicep-automation\main.bicep') --stdout --no-restore | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw 'Bicep prerequisite check failed: the workshop template did not compile. Review compiler errors and prepare a working standalone Bicep CLI.'
}
Write-Host 'PASS: Bicep CLI compiled the workshop template locally; no deployment was performed.'
if ($config.ControlPlane.Mode -eq 'LocalBoxConnected') {
    foreach ($module in 'Az.Accounts', 'Az.Resources') {
        if (-not (Get-Module -ListAvailable -Name $module)) {
            throw "Missing $module. In PowerShell 7, run Install-Module $module -Scope CurrentUser -Repository PSGallery."
        }
        Write-Host "PASS: $module is installed for the LocalBox Bicep deployment wrapper."
    }
}
$cp = Assert-WorkshopControlPlane $config
if (-not $SkipVM -or -not $SkipKubernetes) {
    $null = Assert-WorkshopControlPlaneSandbox $config
}
else {
    Write-Host 'Pre-provisioning check: sandbox RG and workload probes skipped. Create the tagged RG before workload validation.'
}
foreach ($extension in 'stack-hci-vm', 'aksarc') {
    Invoke-WorkshopAz @('extension', 'show', '--name', $extension) | Select-Object name, version
}
if (-not $SkipVM) {
    $machine = Get-WorkshopManagedVM $config
    Invoke-WorkshopAz @(
        'stack-hci-vm', 'show', '--name', $config.BicepVM.Name,
        '--resource-group', $cp.ResourceGroup, '--subscription', $cp.SubscriptionId
    ) | ConvertTo-Json -Depth 20
}
if (-not $SkipKubernetes) {
    $cluster = Invoke-WorkshopAz @(
        'aksarc', 'show', '--name', $config.AKS.Name,
        '--resource-group', $cp.ResourceGroup, '--subscription', $cp.SubscriptionId
    )
    $cluster | ConvertTo-Json -Depth 20
    Get-Command kubectl -ErrorAction Stop | Out-Null
    Assert-WorkshopKubeTarget $config
    Invoke-WorkshopKubectl $config @('get', '--raw=/readyz', '--request-timeout=15s')
    Invoke-WorkshopKubectl $config @('get', 'nodes', '-o', 'wide', '--request-timeout=15s')
}
Write-Host 'Control-plane probes completed. Review reported provisioning states and finish the readiness checklist.'
