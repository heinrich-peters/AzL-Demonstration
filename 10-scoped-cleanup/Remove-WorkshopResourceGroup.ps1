[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][string]$ConfirmResourceGroupName,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$context = Assert-WorkshopAzureContext $config
Assert-WorkshopSandboxName $config
if ($ConfirmResourceGroupName -cne $config.DemoResourceGroup) {
    throw 'The confirmation name must exactly match DemoResourceGroup in the configuration.'
}
$rg = Get-AzResourceGroup -Name $config.DemoResourceGroup -ErrorAction Stop
Assert-WorkshopSandbox $config $rg
Write-Host "Account: $($context.Account.Id)"
Write-Host "Deletion scope: $($rg.ResourceId)"
$resources = @(Get-AzResource -ResourceGroupName $config.DemoResourceGroup -ErrorAction Stop)
if (@($resources | Where-Object {
    $_.ResourceType -in 'Microsoft.Kubernetes/connectedClusters',
        'Microsoft.ContainerService/managedClusters', 'Microsoft.HybridContainerService/provisionedClusters'
}).Count -gt 0) {
    throw 'Refusing RG deletion: Kubernetes cluster resources are present. This workshop preserves existing AKS infrastructure.'
}
$resources | Select-Object Name, ResourceType, ResourceId | Format-Table -AutoSize
Write-Host "Listed ARM resources: $($resources.Count). RG deletion also removes contained child resources/data."
$locks = @(
    Get-AzResourceLock -Scope "/subscriptions/$($config.SubscriptionId)" -AtScope -ErrorAction Stop
    Get-AzResourceLock -Scope $rg.ResourceId -ErrorAction Stop
)
if ($locks.Count -gt 0) {
    $locks | Format-Table Name, LockId, Properties -AutoSize
    throw 'Locks were found at subscription/RG/resource scope. Review them manually; no protection was removed.'
}
if ($PSCmdlet.ShouldProcess($rg.ResourceId, 'PERMANENTLY delete sandbox RG and ALL contained resources')) {
    $removed = Remove-AzResourceGroup -Id $rg.ResourceId -Force -ErrorAction Stop
    if (-not $removed) { throw 'Azure did not report successful RG deletion.' }
    $remaining = @(Get-AzResourceGroup -ErrorAction Stop |
        Where-Object ResourceGroupName -EQ $config.DemoResourceGroup)
    if ($remaining.Count -gt 0) { throw 'Verification failed: the sandbox RG still exists.' }
    Write-Host "VERIFIED: $($rg.ResourceId) no longer exists in the configured subscription."
}
