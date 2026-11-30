[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateSet('Reader', 'Contributor')][string]$ExpectedRole,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$context = Assert-WorkshopAzureContext $config
Write-Host "Account: $($context.Account.Id); expected effective role: $ExpectedRole"
$rg = Get-AzResourceGroup -Name $config.DemoResourceGroup -ErrorAction Stop
Assert-WorkshopSandbox $config $rg
Get-AzResource -ResourceGroupName $config.DemoResourceGroup -ErrorAction Stop |
    Select-Object Name, ResourceType
if ($PSCmdlet.ShouldProcess($rg.ResourceId, "Test tag write as $ExpectedRole")) {
    $denied = $false
    try {
        $null = Update-AzTag -ResourceId $rg.ResourceId -Operation Merge `
            -Tag @{ AccessCheck = $ExpectedRole } -ErrorAction Stop
    }
    catch {
        $details = $_.ToString()
        if ($_.ErrorDetails) { $details += "`n$($_.ErrorDetails.Message)" }
        if ($ExpectedRole -eq 'Reader' -and $details -match '\bAuthorizationFailed\b') {
            $denied = $true
            Write-Host 'PASS: Azure explicitly denied the Reader tag write (AuthorizationFailed).'
        }
        else {
            throw
        }
    }
    if ($ExpectedRole -eq 'Reader' -and -not $denied) {
        throw 'FAIL: Reader could write. Check inherited roles, memberships and the signed-in identity.'
    }
    if ($ExpectedRole -eq 'Contributor') {
        Write-Host 'PASS: Contributor tag write succeeded.'
    }
}
