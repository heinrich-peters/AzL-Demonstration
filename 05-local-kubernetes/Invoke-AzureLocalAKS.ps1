[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('Create', 'Inspect', 'ScaleNodePool', 'Remove')][string]$Action,
    [ValidateRange(1, 3)][int]$NodeCount = 1,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
$cp = Assert-WorkshopControlPlane $config
$null = Assert-WorkshopControlPlaneSandbox $config
$aks = $config.AKS
if ($aks.Name -notmatch '^azldemo-[a-zA-Z0-9-]+$') {
    throw 'Use an azldemo- name for a dedicated disposable AKS workload cluster.'
}
$scope = @('--resource-group', $cp.ResourceGroup, '--subscription', $cp.SubscriptionId)
$connectedId = "/subscriptions/$($cp.SubscriptionId)/resourceGroups/$($cp.ResourceGroup)/providers/Microsoft.Kubernetes/connectedClusters/$($aks.Name)"
if ($Action -eq 'Create') {
    $existing = @(Invoke-WorkshopAz (@('resource', 'list') + $scope) |
        Where-Object { $_.name -ieq $aks.Name })
    if ($existing.Count -gt 0) { throw 'The AKS name already exists. Inspect it instead of adopting or recreating a cluster.' }
    $prefix = "^/subscriptions/$([regex]::Escape($cp.SubscriptionId))/resourceGroups/[^/]+/providers/"
    if ($aks.CustomLocationId -notmatch "${prefix}Microsoft\.ExtendedLocation/customLocations/[^/]+$" -or
        $aks.LogicalNetworkId -notmatch "${prefix}Microsoft\.AzureStackHCI/logicalNetworks/[^/]+$" -or
        $aks.KubernetesVersion -notmatch '^\d+\.\d+\.\d+$' -or
        $aks.NodeCount -notin 1, 2, 3 -or -not (Test-Path -LiteralPath $aks.SshPublicKeyPath -PathType Leaf)) {
        throw 'Configure existing custom location/logical network IDs, a supported staged Kubernetes version, 1-3 nodes and an existing SSH public key.'
    }
    $arguments = @(
        'aksarc', 'create', '--name', $aks.Name, '--custom-location', $aks.CustomLocationId,
        '--vnet-ids', $aks.LogicalNetworkId, '--location', $aks.Location,
        '--kubernetes-version', $aks.KubernetesVersion, '--node-count', [string]$aks.NodeCount,
        '--ssh-key-value', $aks.SshPublicKeyPath,
        '--tags', 'Workshop=AzureLocalDisconnectedDemo', 'Purpose=Disposable', 'UseCase=AKS'
    ) + $scope
    if ($cp.Mode -eq 'LocalBoxConnected') {
        Assert-WorkshopGuid $aks.EntraAdminGroupObjectId 'AKS.EntraAdminGroupObjectId'
        $arguments += @('--aad-admin-group-object-ids', $aks.EntraAdminGroupObjectId)
    }
    if (-not $PSCmdlet.ShouldProcess("$connectedId via $($cp.ResourceManagerEndpoint)", 'Create AKS on Azure Local through the selected control plane')) {
        return
    }
    $null = Invoke-WorkshopAz $arguments
}
$connected = Invoke-WorkshopAz @('resource', 'show', '--ids', $connectedId, '--api-version', '2024-01-01')
if ($connected.id -ine $connectedId -or -not $connected.tags -or
    $connected.tags['Workshop'] -ne 'AzureLocalDisconnectedDemo' -or
    $connected.tags['Purpose'] -ne 'Disposable' -or $connected.tags['UseCase'] -ne 'AKS') {
    throw 'Refusing to manage an AKS cluster without the exact ID and disposable AKS tags.'
}
if ($Action -eq 'Remove') {
    if ($PSCmdlet.ShouldProcess($connectedId, 'Delete the disposable AKS workload cluster through its control plane')) {
        $null = Invoke-WorkshopAz (@('aksarc', 'delete', '--name', $aks.Name, '--yes') + $scope)
        $remaining = @(Invoke-WorkshopAz (@('aksarc', 'list') + $scope) |
            Where-Object { $_.name -ieq $aks.Name })
        if ($remaining.Count -gt 0) { throw 'AKS deletion returned, but the managed workload cluster is still listed.' }
        Write-Host "VERIFIED: AKS workload cluster $($aks.Name) is no longer listed in the workload RG."
    }
    return
}
if ($Action -eq 'ScaleNodePool') {
    if ($aks.NodePoolName -notmatch '^[a-z][a-z0-9]{0,11}$') {
        throw 'Set AKS.NodePoolName to the actual dedicated demo node pool name.'
    }
    if (-not $PSCmdlet.ShouldProcess("$connectedId / $($aks.NodePoolName)", "Scale managed AKS node pool to $NodeCount nodes")) {
        return
    }
    $null = Invoke-WorkshopAz (@(
        'aksarc', 'nodepool', 'scale', '--cluster-name', $aks.Name, '--name', $aks.NodePoolName,
        '--node-count', [string]$NodeCount, '--yes'
    ) + $scope)
    $pool = Invoke-WorkshopAz (@(
        'aksarc', 'nodepool', 'show', '--cluster-name', $aks.Name, '--name', $aks.NodePoolName
    ) + $scope)
    $ready = 0
    foreach ($replica in $pool.status.readyReplicas) { $ready += [int]$replica.count }
    if ($pool.provisioningState -ne 'Succeeded' -or [int]$pool.count -ne $NodeCount -or $ready -ne $NodeCount) {
        throw 'AKS node-pool verification failed: requested count, readiness or provisioning state does not match.'
    }
    Write-Host "VERIFIED: managed AKS node pool reports $NodeCount ready nodes."
}
$cluster = Invoke-WorkshopAz (@('aksarc', 'show', '--name', $aks.Name) + $scope)
if ($cluster.provisioningState -ne 'Succeeded') {
    throw "AKS is not successfully provisioned: $($cluster.provisioningState)"
}
$cluster | ConvertTo-Json -Depth 30
Invoke-WorkshopAz (@('aksarc', 'nodepool', 'list', '--cluster-name', $aks.Name) + $scope) |
    ConvertTo-Json -Depth 20
if ($Action -eq 'Create') {
    Write-Host 'Management API reports successful AKS provisioning. Retrieve credentials and verify Kubernetes node Ready status before deploying the application.'
}
