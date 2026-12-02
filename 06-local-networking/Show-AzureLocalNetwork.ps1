[CmdletBinding()]
param([string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'))
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$null = Assert-WorkshopControlPlane $config
$null = Assert-WorkshopControlPlaneSandbox $config
$machine = Get-WorkshopManagedVM $config
$instance = Invoke-WorkshopAz @(
    'resource', 'show', '--ids', "$($machine.id)/providers/Microsoft.AzureStackHCI/virtualMachineInstances/default",
    '--api-version', '2024-01-01'
)
$network = Invoke-WorkshopAz @(
    'resource', 'show', '--ids', $config.BicepVM.LogicalNetworkId, '--api-version', '2024-01-01'
)
$network | ConvertTo-Json -Depth 20
foreach ($nic in $instance.properties.networkProfile.networkInterfaces) {
    Invoke-WorkshopAz @('resource', 'show', '--ids', $nic.id, '--api-version', '2024-01-01') |
        ConvertTo-Json -Depth 20
}
