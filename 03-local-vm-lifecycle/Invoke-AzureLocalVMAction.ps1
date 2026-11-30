[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('Inspect', 'Start', 'Stop', 'Restart')][string]$Action,
    [ValidateRange(1, 120)][int]$VerificationAttempts = 24,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$cp = Assert-WorkshopControlPlane $config
$null = Assert-WorkshopControlPlaneSandbox $config
$machine = Get-WorkshopManagedVM $config
$instanceId = "$($machine.id)/providers/Microsoft.AzureStackHCI/virtualMachineInstances/default"
if ($Action -eq 'Inspect') {
    Invoke-WorkshopAz @('resource', 'show', '--ids', $instanceId, '--api-version', '2024-01-01')
    return
}
if ($Action -eq 'Stop' -and -not $cp.GracefulStopSupported) {
    throw 'Verify Azure Local release >= 2604 and set ControlPlane.GracefulStopSupported before demonstrating a graceful stop.'
}
if ($PSCmdlet.ShouldProcess($machine.id, "$Action VM through Azure Local control plane")) {
    $null = Invoke-WorkshopAz @(
        'stack-hci-vm', $Action.ToLowerInvariant(), '--name', $config.BicepVM.Name,
        '--resource-group', $cp.ResourceGroup, '--subscription', $cp.SubscriptionId
    )
    $expected = if ($Action -eq 'Stop') { 'Stopped' } else { 'Running' }
    for ($attempt = 1; $attempt -le $VerificationAttempts; $attempt++) {
        $instance = Invoke-WorkshopAz @('resource', 'show', '--ids', $instanceId, '--api-version', '2024-01-01')
        $properties = $instance['properties']
        if ($properties['provisioningState'] -eq 'Failed') { throw 'Azure Local VM provisioning state is Failed.' }
        if ($properties['status'] -and $properties['status']['powerState'] -ieq $expected) {
            Write-Host "VERIFIED: management API reports $($config.BicepVM.Name) $expected."
            return
        }
        if ($attempt -lt $VerificationAttempts) { Start-Sleep -Seconds 5 }
    }
    throw "VM action returned, but the management API did not report $expected within the verification window."
}
