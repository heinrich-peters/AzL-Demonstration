[CmdletBinding(SupportsShouldProcess)]
param([string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1'))
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$null = Assert-WorkshopAzureContext $config
Assert-WorkshopGuid $config.ReaderGroupObjectId 'ReaderGroupObjectId'
Assert-WorkshopGuid $config.ContributorGroupObjectId 'ContributorGroupObjectId'
if ($config.ReaderGroupObjectId -eq $config.ContributorGroupObjectId) {
    throw 'Reader and Contributor must be different groups.'
}
$rg = Get-AzResourceGroup -Name $config.DemoResourceGroup -ErrorAction Stop
Assert-WorkshopSandbox $config $rg
foreach ($entry in @(
    @{ ObjectId = $config.ReaderGroupObjectId; Role = 'Reader' },
    @{ ObjectId = $config.ContributorGroupObjectId; Role = 'Contributor' }
)) {
    $existing = @(Get-AzRoleAssignment -ObjectId $entry.ObjectId `
        -RoleDefinitionName $entry.Role -Scope $rg.ResourceId -ErrorAction Stop |
        Where-Object Scope -EQ $rg.ResourceId)
    if ($existing.Count -gt 0) {
        Write-Host "$($entry.Role) already assigned at the sandbox scope."
    }
    elseif ($PSCmdlet.ShouldProcess("$($entry.ObjectId) at $($rg.ResourceId)", "Assign $($entry.Role)")) {
        New-AzRoleAssignment -ObjectId $entry.ObjectId -RoleDefinitionName $entry.Role `
            -Scope $rg.ResourceId -ObjectType Group -ErrorAction Stop
    }
}
