[CmdletBinding()]
param(
    [ValidateSet('Inspect')][string]$Action = 'Inspect',
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$cp = Assert-WorkshopControlPlane $config
Get-WorkshopExistingAKS $config | ConvertTo-Json -Depth 30
Invoke-WorkshopAz @(
    'aksarc', 'nodepool', 'list', '--cluster-name', $config.AKS.Name,
    '--resource-group', $config.AKS.ResourceGroup, '--subscription', $cp.SubscriptionId
) | ConvertTo-Json -Depth 20
Write-Host 'Read-only inspection completed. Existing AKS infrastructure is shared: creation, node scaling and deletion are not supported by this workshop.'
