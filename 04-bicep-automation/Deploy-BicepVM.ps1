[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Preview', 'Deploy')][string]$Action = 'Preview',
    [pscredential]$LocalAdminCredential,
    [switch]$JoinDomain,
    [pscredential]$DomainCredential,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
. (Join-Path $PSScriptRoot 'Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
if (-not $config.ContainsKey('ControlPlane') -or $config.ControlPlane.Mode -ne 'LocalBoxConnected' -or
    $config.ControlPlane.CloudName -ne 'AzureCloud' -or
    $config.ControlPlane.ResourceManagerEndpoint.TrimEnd('/') -ine 'https://management.azure.com' -or
    $config.ControlPlane.SubscriptionId -ine $config.SubscriptionId -or
    $config.ControlPlane.TenantId -ine $config.TenantId -or
    $config.ControlPlane.ResourceGroup -ine $config.DemoResourceGroup) {
    throw 'This Bicep wrapper is the LocalBox public-ARM stand-in only. For disconnected ARM, use the appliance-validated deployment workflow in the runbook.'
}
$null = Assert-WorkshopAzureContext $config
Assert-BicepVMConfig $config -Deployment
if ($JoinDomain) {
    Assert-DomainJoinConfig $config
}
elseif ($DomainCredential) {
    throw 'DomainCredential requires -JoinDomain. No domain credentials will be forwarded without explicit opt-in.'
}
$rg = Get-AzResourceGroup -Name $config.DemoResourceGroup -ErrorAction Stop
Assert-WorkshopSandbox $config $rg
$vm = $config.BicepVM
$existing = @(Get-AzResource -ResourceGroupName $config.DemoResourceGroup -ErrorAction Stop |
    Where-Object { $_.Name -in @($vm.Name, "$($vm.Name)-nic") })
foreach ($resource in $existing) {
    if (-not $resource.Tags -or $resource.Tags['Workshop'] -ne 'AzureLocalDisconnectedDemo' -or
        $resource.Tags['Purpose'] -ne 'Disposable' -or $resource.Tags['UseCase'] -ne 'BicepVM') {
        throw 'A VM/NIC name collides with a resource not owned by this Bicep demo.'
    }
    if ($JoinDomain -and $resource.Name -eq $vm.Name) {
        throw 'Deployment-time domain join is a VM creation workflow. This VM already exists; use a new disposable VM name/computer name or the documented guest workflow. No resources were deleted.'
    }
}
if (-not $PSCmdlet.ShouldProcess("$($rg.ResourceId)/$($vm.Name)", "ONLINE: $Action Bicep Arc-VM deployment")) {
    return
}
Get-Command bicep -ErrorAction Stop | Out-Null
$PSNativeCommandUseErrorActionPreference = $false
$compiled = & bicep build (Join-Path $PSScriptRoot 'main.bicep') --stdout --no-restore
if ($LASTEXITCODE -ne 0) { throw 'Bicep compilation failed. Prepare a working compiler before the workshop.' }
$template = ($compiled | Out-String) | ConvertFrom-Json -AsHashtable
if (-not $LocalAdminCredential) {
    $LocalAdminCredential = Get-Credential -UserName $vm.AdminUsername -Message 'Local administrator for the NEW Windows demo VM'
}
if (-not $LocalAdminCredential -or $LocalAdminCredential.UserName -cne $vm.AdminUsername) {
    throw 'Supply LocalAdminCredential for the configured BicepVM.AdminUsername.'
}
if ($JoinDomain) {
    if (-not $DomainCredential) {
        $DomainCredential = Get-Credential -UserName $config.DomainJoin.Username -Message 'Delegated AD joiner for the deployment-time domain join extension'
    }
    if (-not $DomainCredential -or $DomainCredential.UserName -ine $config.DomainJoin.Username) {
        throw 'Supply DomainCredential for the configured DomainJoin.Username.'
    }
}
$parameters = @{
    location = $vm.Location
    vmName = $vm.Name
    computerName = $vm.ComputerName
    adminUsername = $vm.AdminUsername
    adminPassword = $LocalAdminCredential.Password
    customLocationId = $vm.CustomLocationId
    imageId = $vm.ImageId
    logicalNetworkId = $vm.LogicalNetworkId
    storagePathId = $vm.StoragePathId
    dnsServers = $vm.DnsServers
}
if ($JoinDomain) {
    $parameters.joinDomain = $true
    $parameters.domainName = $config.DomainJoin.DomainName
    $parameters.domainOuPath = $config.DomainJoin.OUPath
    $parameters.domainJoinUsername = $DomainCredential.UserName
    $parameters.domainJoinPassword = $DomainCredential.Password
}
$deploymentParameters = @{
    ResourceGroupName = $config.DemoResourceGroup
    Name = 'azldemo-bicep-vm'
    TemplateObject = $template
    TemplateParameterObject = $parameters
    Mode = 'Incremental'
    ErrorAction = 'Stop'
}
if ($Action -eq 'Preview') {
    Get-AzResourceGroupDeploymentWhatIfResult @deploymentParameters
}
else {
    $deployment = New-AzResourceGroupDeployment @deploymentParameters
    if ($deployment.ProvisioningState -ne 'Succeeded') {
        throw "VM deployment did not succeed: $($deployment.ProvisioningState)"
    }
    $outputValues = [ordered]@{}
    foreach ($name in 'machineResourceId', 'vmInstanceResourceId', 'networkInterfaceId', 'guestComputerName') {
        if (-not $deployment.Outputs -or $deployment.Outputs.Keys -notcontains $name) {
            throw "ARM deployment succeeded, but expected output '$name' is missing. Inspect deployment azldemo-bicep-vm in the portal."
        }
        $value = $deployment.Outputs[$name].Value
        if ($value -isnot [string] -or [string]::IsNullOrWhiteSpace($value)) {
            throw "ARM deployment succeeded, but expected output '$name' is empty or invalid. Inspect deployment azldemo-bicep-vm in the portal."
        }
        $outputValues[$name] = $value
    }
    Write-Host 'ARM deployment succeeded. Use the VM resource in the portal/CLI for lifecycle.'
    Write-Host 'BGInfo is installed and registered for each interactive desktop logon. Verify wallpaper refresh in a guest desktop session; SSH logon does not start the desktop hook.'
    if ($JoinDomain) {
        Write-Host 'Domain join extension provisioning succeeded as part of deployment; it can reboot the guest. Verify guest domain membership, secure channel and OU placement after recovery.'
    }
    foreach ($name in $outputValues.Keys) {
        Write-Host "${name}: $($outputValues[$name])"
    }
    $deployment.Outputs
}
