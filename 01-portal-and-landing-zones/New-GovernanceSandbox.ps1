[CmdletBinding(SupportsShouldProcess)]
param([string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'))
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$null = Assert-WorkshopAzureContext $config
Assert-WorkshopSandboxName $config
$existing = @(Get-AzResourceGroup -ErrorAction Stop |
    Where-Object ResourceGroupName -EQ $config.DemoResourceGroup)
if ($existing.Count -gt 0) {
    throw 'The sandbox RG already exists. Inspect it and run scoped cleanup before creating a new demo.'
}
$suffix = [guid]::NewGuid().ToString('N').Substring(0, 14)
$tags = @{ Workshop = 'AzureLocalDisconnectedDemo'; Purpose = 'Disposable' }
if ($PSCmdlet.ShouldProcess($config.DemoResourceGroup, 'Create disposable RG and two empty cloud storage accounts')) {
    New-AzResourceGroup -Name $config.DemoResourceGroup -Location $config.Location -Tag $tags -ErrorAction Stop
    foreach ($number in 1, 2) {
        New-AzResource -ResourceGroupName $config.DemoResourceGroup `
            -ResourceType 'Microsoft.Storage/storageAccounts' -ApiVersion '2023-05-01' `
            -ResourceName "azldemo$suffix$number" -Location $config.Location `
            -Sku @{ name = 'Standard_LRS' } -Kind 'StorageV2' -Tag $tags `
            -Properties @{
                supportsHttpsTrafficOnly = $true
                minimumTlsVersion = 'TLS1_2'
                allowBlobPublicAccess = $false
                allowSharedKeyAccess = $false
                publicNetworkAccess = 'Disabled'
            } -Force -ErrorAction Stop
    }
    Get-AzResource -ResourceGroupName $config.DemoResourceGroup -ErrorAction Stop |
        Select-Object Name, ResourceType, ResourceId
}
