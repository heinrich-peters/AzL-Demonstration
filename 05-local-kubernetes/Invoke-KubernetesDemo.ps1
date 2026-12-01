[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)][ValidateSet('Deploy', 'Verify', 'Scale', 'Remove')][string]$Action,
    [ValidateRange(1, 3)][int]$Replicas = 1,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
Assert-WorkshopKubeTarget $config
$namespace = 'azldemo-workload'
$json = (Invoke-WorkshopKubectl $config @(
    'get', 'namespace', $namespace, '--ignore-not-found', '-o', 'json', '--request-timeout=15s'
) | Out-String).Trim()
if ($json) {
    $ns = $json | ConvertFrom-Json -AsHashtable
    $labels = $ns['metadata']['labels']
    if (-not $labels -or $labels['workshop'] -cne 'AzureLocalDisconnectedDemo') {
        throw 'Refusing to use a namespace without the exact workshop ownership label.'
    }
}
elseif ($Action -ne 'Deploy') {
    if ($Action -eq 'Remove') {
        Write-Host 'VERIFIED: demo namespace is already absent. The shared AKS cluster was not changed.'
        return
    }
    throw 'The demo namespace does not exist. Deploy it first.'
}
if ($Action -eq 'Deploy') {
    $image = $config.ContainerImage
    if ($config.LocalRegistry -notmatch '^[a-zA-Z0-9][a-zA-Z0-9.:-]*$' -or
        -not $image.StartsWith("$($config.LocalRegistry)/", [StringComparison]::Ordinal) -or
        $image -notmatch '^[a-zA-Z0-9][a-zA-Z0-9./:_-]*@sha256:[a-f0-9]{64}$') {
        throw 'ContainerImage must be a digest-pinned reference in the configured local registry.'
    }
    if ($PSCmdlet.ShouldProcess("$($config.KubeContext)/$namespace", "Deploy local image $image")) {
        $manifest = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'workload.yaml') -Raw).
            Replace('__WORKSHOP_IMAGE__', $image)
        Invoke-WorkshopKubectl -Config $config -Arguments @('apply', '-f', '-') -InputText $manifest
    }
    else { return }
}
elseif ($Action -eq 'Scale') {
    if ($PSCmdlet.ShouldProcess("$($config.KubeContext)/$namespace", "Scale web to $Replicas replicas")) {
        Invoke-WorkshopKubectl $config @('-n', $namespace, 'scale', 'deployment/web', "--replicas=$Replicas")
    }
    else { return }
}
elseif ($Action -eq 'Remove') {
    if ($PSCmdlet.ShouldProcess("$($config.KubeContext)/$namespace", 'Delete labelled demo namespace and all its contents')) {
        Invoke-WorkshopKubectl $config @('delete', 'namespace', $namespace, '--wait=true', '--timeout=120s')
        $remaining = (Invoke-WorkshopKubectl $config @(
            'get', 'namespace', $namespace, '--ignore-not-found', '-o', 'json', '--request-timeout=15s'
        ) | Out-String).Trim()
        if ($remaining) {
            throw 'Namespace cleanup returned, but the demo namespace still exists. Do not remove finalizers or claim cleanup succeeded.'
        }
        Write-Host 'VERIFIED: demo namespace and its contents are absent. Existing AKS infrastructure was preserved.'
    }
    return
}
if (-not $WhatIfPreference) {
    Invoke-WorkshopKubectl $config @('-n', $namespace, 'rollout', 'status', 'deployment/web', '--timeout=120s')
    $deployment = (Invoke-WorkshopKubectl $config @('-n', $namespace, 'get', 'deployment/web', '-o', 'json') |
        Out-String) | ConvertFrom-Json -AsHashtable
    $desired = [int]$deployment['spec']['replicas']
    if (($Action -eq 'Scale' -and $desired -ne $Replicas) -or
        [int]$deployment['status']['availableReplicas'] -ne $desired -or $desired -lt 1 -or
        $deployment['spec']['template']['spec']['containers'][0]['image'] -cne $config.ContainerImage) {
        throw 'Verification failed: replica count, availability or the local image does not match the demo.'
    }
    Invoke-WorkshopKubectl $config @('get', 'nodes', '-o', 'wide', '--request-timeout=15s')
    Invoke-WorkshopKubectl $config @('-n', $namespace, 'get', 'deployment,pods,service', '-o', 'wide')
    Invoke-WorkshopKubectl $config @('-n', $namespace, 'get', 'pods', '-o', 'jsonpath={.items[*].spec.containers[*].image}')
}
