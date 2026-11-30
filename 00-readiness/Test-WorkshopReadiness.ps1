[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'),
    [switch]$SkipKubernetes,
    [switch]$SkipVM
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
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
