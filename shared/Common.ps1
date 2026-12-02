Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Read-WorkshopConfig {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing configuration '$Path'. Copy Workshop.example.psd1 to Workshop.local.psd1 and edit it."
    }
    Import-PowerShellDataFile -LiteralPath $Path
}

function Assert-WorkshopGuid {
    param([Parameter(Mandatory)][string]$Value, [Parameter(Mandatory)][string]$Name)
    $parsed = [guid]::Empty
    if (-not [guid]::TryParse($Value, [ref]$parsed) -or $parsed -eq [guid]::Empty) {
        throw "$Name must be a non-empty GUID."
    }
}

function Assert-WorkshopAzureContext {
    param([Parameter(Mandatory)][hashtable]$Config)
    Assert-WorkshopGuid $Config.SubscriptionId 'SubscriptionId'
    Assert-WorkshopGuid $Config.TenantId 'TenantId'
    $context = Get-AzContext -ErrorAction Stop
    if (-not $context -or $context.Environment.Name -ne 'AzureCloud' -or
        $context.Subscription.Id -ne $Config.SubscriptionId -or
        $context.Tenant.Id -ne $Config.TenantId) {
        throw 'Wrong/missing public Azure context. Connect explicitly to the configured tenant and subscription.'
    }
    $context
}

function Assert-WorkshopSandboxName {
    param([Parameter(Mandatory)][hashtable]$Config)
    if ([string]::IsNullOrWhiteSpace($Config.LocalBoxResourceGroup) -or
        $Config.LocalBoxResourceGroup -like 'REPLACE-*') {
        throw 'Set LocalBoxResourceGroup so the existing deployment can be protected.'
    }
    if ($Config.DemoResourceGroup -notmatch '^rg-azldemo-[a-zA-Z0-9-]+$' -or
        $Config.DemoResourceGroup -ieq $Config.LocalBoxResourceGroup) {
        throw 'The demo RG must start with rg-azldemo- and must not be the LocalBox RG.'
    }
    if ($Config.ContainsKey('AKS') -and $Config.AKS.ContainsKey('ResourceGroup') -and
        $Config.DemoResourceGroup -ieq $Config.AKS.ResourceGroup) {
        throw 'The demo RG must not be the existing AKS resource group. Shared AKS infrastructure is protected.'
    }
}

function Assert-WorkshopSandbox {
    param([Parameter(Mandatory)][hashtable]$Config, [Parameter(Mandatory)]$ResourceGroup)
    Assert-WorkshopSandboxName $Config
    $expectedId = "/subscriptions/$($Config.SubscriptionId)/resourceGroups/$($Config.DemoResourceGroup)"
    if ($ResourceGroup.ResourceId -ine $expectedId -or
        -not $ResourceGroup.Tags -or
        $ResourceGroup.Tags['Workshop'] -ne 'AzureLocalDisconnectedDemo' -or
        $ResourceGroup.Tags['Purpose'] -ne 'Disposable') {
        throw 'Sandbox ID/tags do not match. Refusing to modify an unrecognized resource group.'
    }
}

function Invoke-WorkshopKubectl {
    param(
        [Parameter(Mandatory)][hashtable]$Config,
        [Parameter(Mandatory)][string[]]$Arguments,
        [string]$InputText
    )
    if ([string]::IsNullOrWhiteSpace($Config.KubeContext) -or $Config.KubeContext -like 'REPLACE-*') {
        throw 'Set an explicit workload KubeContext.'
    }
    if (-not (Test-Path -LiteralPath $Config.KubeconfigPath -PathType Leaf)) {
        throw "Missing kubeconfig: $($Config.KubeconfigPath)"
    }
    $PSNativeCommandUseErrorActionPreference = $false
    if ($PSBoundParameters.ContainsKey('InputText')) {
        $output = $InputText | & kubectl --kubeconfig $Config.KubeconfigPath --context $Config.KubeContext @Arguments 2>&1
    }
    else {
        $output = & kubectl --kubeconfig $Config.KubeconfigPath --context $Config.KubeContext @Arguments 2>&1
    }
    if ($LASTEXITCODE -ne 0) {
        throw "kubectl failed ($LASTEXITCODE): $($output -join [Environment]::NewLine)"
    }
    $output
}

function Assert-WorkshopKubeTarget {
    param([Parameter(Mandatory)][hashtable]$Config)
    $view = (Invoke-WorkshopKubectl $Config @('config', 'view', '--minify', '-o', 'json') |
        Out-String) | ConvertFrom-Json -AsHashtable
    if (@($view['clusters']).Count -ne 1 -or @($view['users']).Count -ne 1) {
        throw 'Expected one cluster and user in the explicitly selected Kubernetes context.'
    }
    $allowLocalProxy = $false
    if ($Config.ContainsKey('AllowLocalKubeProxy')) {
        if ($Config.AllowLocalKubeProxy -isnot [bool]) {
            throw 'AllowLocalKubeProxy must be a Boolean ($true or $false).'
        }
        $allowLocalProxy = $Config.AllowLocalKubeProxy
    }
    if ($allowLocalProxy -and $Config.ControlPlane.Mode -ne 'LocalBoxConnected') {
        throw 'AllowLocalKubeProxy is only supported in LocalBoxConnected mode, not Disconnected mode.'
    }
    $server = [uri]$view['clusters'][0]['cluster']['server']
    $usingLocalProxy = $allowLocalProxy -and $server.IsLoopback -and $server.Scheme -in @('http', 'https')
    if (-not $usingLocalProxy -and ($server.Scheme -ne 'https' -or $server.IsLoopback)) {
        throw 'Use the direct local HTTPS API endpoint, not a localhost Arc proxy. For an ONLINE LocalBox proxy demo only, set AllowLocalKubeProxy = $true.'
    }
    $user = $view['users'][0]['user']
    if (-not $usingLocalProxy -and ($user.ContainsKey('exec') -or $user.ContainsKey('auth-provider'))) {
        throw 'This demo requires pre-provisioned offline credentials, not an external authentication plugin.'
    }
    if ($usingLocalProxy) {
        Write-Warning 'ONLINE LocalBox Kubernetes access through a loopback proxy. Keep the authenticated proxy running; this is not proof of disconnected access.'
    }
    Write-Host "Explicit Kubernetes target: $($Config.KubeContext) -> $server"
}

function Invoke-WorkshopAz {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $PSNativeCommandUseErrorActionPreference = $false
    $previousInstall = $env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL
    $env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL = 'no'
    try {
        $output = & az @Arguments --output json --only-show-errors 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "Azure CLI failed ($LASTEXITCODE): $($output -join [Environment]::NewLine)"
        }
        $json = ($output | Out-String).Trim()
        if ($json) {
            $result = $json | ConvertFrom-Json -AsHashtable
            if ($null -ne $result) { $result }
        }
    }
    finally {
        $env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL = $previousInstall
    }
}

function Assert-WorkshopControlPlane {
    param([Parameter(Mandatory)][hashtable]$Config)
    if (-not $Config.ContainsKey('ControlPlane')) {
        throw 'Add ControlPlane from Workshop.example.psd1; an explicit management endpoint is required.'
    }
    $cp = $Config.ControlPlane
    Assert-WorkshopGuid $cp.SubscriptionId 'ControlPlane.SubscriptionId'
    Assert-WorkshopGuid $cp.TenantId 'ControlPlane.TenantId'
    $endpoint = $null
    if (-not [uri]::TryCreate($cp.ResourceManagerEndpoint, [UriKind]::Absolute, [ref]$endpoint) -or
        $endpoint.Scheme -ne 'https' -or $endpoint.IsLoopback -or $endpoint.UserInfo -or
        $endpoint.AbsolutePath -ne '/' -or $endpoint.Query -or $endpoint.Fragment) {
        throw 'ControlPlane.ResourceManagerEndpoint must be an explicit HTTPS ARM base endpoint.'
    }
    switch ($cp.Mode) {
        'LocalBoxConnected' {
            if ($cp.CloudName -ne 'AzureCloud' -or $endpoint.AbsoluteUri -ine 'https://management.azure.com/') {
                throw 'LocalBoxConnected must explicitly target AzureCloud public ARM.'
            }
        }
        'Disconnected' {
            if ($cp.CloudName -in @('AzureCloud', 'AzureChinaCloud', 'AzureUSGovernment') -or
                $endpoint.Host -in @('management.azure.com', 'management.chinacloudapi.cn', 'management.usgovcloudapi.net')) {
                throw 'Disconnected mode requires a registered local cloud and local ARM, not a public Azure endpoint.'
            }
        }
        default { throw 'ControlPlane.Mode must be LocalBoxConnected or Disconnected.' }
    }
    $cloud = Invoke-WorkshopAz @('cloud', 'show')
    $account = Invoke-WorkshopAz @('account', 'show')
    if ($cloud.name -ine $cp.CloudName -or
        $cloud.endpoints.resourceManager.TrimEnd('/') -ine $endpoint.AbsoluteUri.TrimEnd('/') -or
        $account.environmentName -ine $cp.CloudName -or
        $account.id -ine $cp.SubscriptionId -or $account.tenantId -ine $cp.TenantId) {
        throw 'Wrong CLI cloud, ARM endpoint, tenant or subscription. Select and authenticate the intended control plane explicitly.'
    }
    Write-Host "Management target: $($cp.Mode) | $($cp.CloudName) | $endpoint | $($cp.SubscriptionId)"
    $cp
}

function Assert-WorkshopControlPlaneSandbox {
    param([Parameter(Mandatory)][hashtable]$Config)
    $cp = $Config.ControlPlane
    $sandboxConfig = @{
        SubscriptionId = $cp.SubscriptionId
        DemoResourceGroup = $cp.ResourceGroup
        LocalBoxResourceGroup = $Config.LocalBoxResourceGroup
    }
    Assert-WorkshopSandboxName $sandboxConfig
    $rg = Invoke-WorkshopAz @('group', 'show', '--name', $cp.ResourceGroup, '--subscription', $cp.SubscriptionId)
    Assert-WorkshopSandbox $sandboxConfig ([pscustomobject]@{ ResourceId = $rg.id; Tags = $rg.tags })
    $rg
}

function Get-WorkshopManagedVM {
    param([Parameter(Mandatory)][hashtable]$Config)
    if ($Config.BicepVM.Name -notmatch '^azldemo-[a-zA-Z0-9-]+$') {
        throw 'The Azure Local demo VM must have an azldemo- name.'
    }
    $cp = $Config.ControlPlane
    $id = "/subscriptions/$($cp.SubscriptionId)/resourceGroups/$($cp.ResourceGroup)/providers/Microsoft.HybridCompute/machines/$($Config.BicepVM.Name)"
    $machine = Invoke-WorkshopAz @('resource', 'show', '--ids', $id, '--api-version', '2024-07-10')
    if ($machine.id -ine $id -or $machine.kind -ine 'HCI' -or
        -not $machine.tags -or $machine.tags['Workshop'] -ne 'AzureLocalDisconnectedDemo' -or
        $machine.tags['Purpose'] -ne 'Disposable' -or $machine.tags['UseCase'] -ne 'BicepVM') {
        throw 'Refusing to manage a machine without the exact Azure Local ID, HCI kind and disposable-demo tags.'
    }
    $machine
}

function Get-WorkshopExistingAKS {
    param([Parameter(Mandatory)][hashtable]$Config)
    if (-not $Config.ContainsKey('AKS') -or
        -not $Config.AKS.ContainsKey('ResourceGroup') -or
        [string]::IsNullOrWhiteSpace($Config.AKS.ResourceGroup) -or
        $Config.AKS.ResourceGroup -like 'REPLACE-*') {
        throw 'Set AKS.ResourceGroup to the existing Azure Local cluster RG, not the disposable sandbox RG.'
    }
    $aks = $Config.AKS
    $cp = $Config.ControlPlane
    if ($aks.Name -notmatch '^[a-zA-Z0-9][a-zA-Z0-9-]*$' -or
        $aks.ResourceGroup -ieq $cp.ResourceGroup -or $aks.ResourceGroup -ieq $Config.DemoResourceGroup) {
        throw 'The existing AKS name must be valid and its RG must be separate from the disposable sandbox RG.'
    }
    $id = "/subscriptions/$($cp.SubscriptionId)/resourceGroups/$($aks.ResourceGroup)/providers/Microsoft.Kubernetes/connectedClusters/$($aks.Name)"
    $connected = Invoke-WorkshopAz @('resource', 'show', '--ids', $id, '--api-version', '2024-01-01')
    if (-not $connected -or $connected.id -ine $id) {
        throw 'Existing AKS resource identity does not match the configured cluster.'
    }
    $cluster = Invoke-WorkshopAz @(
        'aksarc', 'show', '--name', $aks.Name,
        '--resource-group', $aks.ResourceGroup, '--subscription', $cp.SubscriptionId
    )
    $provisioningState = $null
    if ($cluster -is [System.Collections.IDictionary]) {
        $properties = $cluster['properties']
        if ($properties -is [System.Collections.IDictionary] -and $properties.Contains('provisioningState')) {
            $provisioningState = $properties['provisioningState']
        }
        elseif ($cluster.Contains('provisioningState')) {
            $provisioningState = $cluster['provisioningState']
        }
    }
    if ([string]::IsNullOrWhiteSpace($provisioningState)) {
        throw 'AKS response has no provisioning state at properties.provisioningState or provisioningState. Inspect az aksarc show for the configured cluster and check the installed aksarc extension version. No infrastructure changes were attempted.'
    }
    if ($provisioningState -ne 'Succeeded') {
        throw "Existing AKS cluster is not successfully provisioned (reported state: $provisioningState). No infrastructure changes were attempted."
    }
    $cluster
}
