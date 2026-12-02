[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
. (Join-Path $root 'shared\Common.ps1')
$temporary = Join-Path ([IO.Path]::GetTempPath()) "azldemo-tests-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $temporary
$configPath = Join-Path $temporary 'Workshop.test.psd1'
$kubePath = Join-Path $temporary 'test.kubeconfig'
Set-Content -LiteralPath $kubePath -Value '# Dummy file; every kubectl call is mocked.'
$template = @'
@{
    TenantId = '11111111-1111-1111-1111-111111111111'
    SubscriptionId = '22222222-2222-2222-2222-222222222222'
    DemoResourceGroup = 'rg-azldemo-test'
    LocalBoxResourceGroup = 'rg-localbox-KEEP'
    Location = 'westeurope'
    ReaderGroupObjectId = '33333333-3333-3333-3333-333333333333'
    ContributorGroupObjectId = '44444444-4444-4444-4444-444444444444'
    ControlPlane = @{
        Mode = 'LocalBoxConnected'
        CloudName = 'AzureCloud'
        ResourceManagerEndpoint = 'https://management.azure.com/'
        TenantId = '11111111-1111-1111-1111-111111111111'
        SubscriptionId = '22222222-2222-2222-2222-222222222222'
        ResourceGroup = 'rg-azldemo-test'
        GracefulStopSupported = $true
    }
    BicepVM = @{
        Name = 'azldemo-bicep'
        Location = 'westeurope'
        ComputerName = 'azlbicep01'
        AdminUsername = 'workshopadmin'
        CustomLocationId = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-localbox-KEEP/providers/Microsoft.ExtendedLocation/customLocations/test'
        ImageId = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-localbox-KEEP/providers/Microsoft.AzureStackHCI/galleryImages/windows'
        LogicalNetworkId = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-localbox-KEEP/providers/Microsoft.AzureStackHCI/logicalNetworks/test'
        StoragePathId = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-localbox-KEEP/providers/Microsoft.AzureStackHCI/storageContainers/test'
        DnsServers = @('192.168.1.254')
    }
    DomainJoin = @{
        DomainName = 'lab.example'
        OUPath = 'OU=Workshop,DC=lab,DC=example'
        Username = 'LAB\joiner'
        GuestConnectionUri = 'https://azlbicep01.lab.example:5986/wsman'
    }
    AKS = @{
        Name = 'localbox-aks'
        ResourceGroup = 'rg-azurelocal-cluster-KEEP'
    }
    KubeContext = 'local-workload'
    KubeconfigPath = '__KUBE_PATH__'
    LocalRegistry = 'registry.lab.example:5000'
    ContainerImage = 'registry.lab.example:5000/azldemo/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
}
'@
$template = $template.Replace('__KUBE_PATH__', $kubePath.Replace("'", "''"))
$state = @{}
$results = [Collections.Generic.List[object]]::new()
$localAdmin = [pscredential]::new('workshopadmin', [securestring]::new())
$domainJoiner = [pscredential]::new('LAB\joiner', [securestring]::new())

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}
function Assert-Throws {
    param([scriptblock]$Body, [string]$Contains)
    $caught = $null
    try { & $Body | Out-Null } catch { $caught = $_ }
    if (-not $caught) { throw "Expected an exception containing '$Contains'." }
    if (-not $caught.ToString().Contains($Contains)) { throw "Unexpected exception: $caught" }
}
function Invoke-Case {
    param([string]$Name, [scriptblock]$Body)
    $state.Clear()
    $state['Writes'] = [Collections.Generic.List[string]]::new()
    $state['Calls'] = [Collections.Generic.List[object]]::new()
    $state['InputText'] = ''
    $state['Deleted'] = $false
    $state['CloudMode'] = 'Correct'
    $state['ExistingBicepVM'] = $false
    $state['TagMode'] = 'Allow'
    $state['Locks'] = @()
    $state['Namespace'] = '{"metadata":{"labels":{"workshop":"AzureLocalDisconnectedDemo"}}}'
    $state['KubeFail'] = $false
    $state['Server'] = 'https://10.10.0.10:6443'
    $state['ExternalAuth'] = $false
    $state['Replicas'] = 1
    $state['Available'] = 1
    $state['ServiceType'] = 'LoadBalancer'
    $state['ServiceIngress'] = @(@{ ip = '10.10.0.200' })
    $state['ServiceWaitFails'] = $false
    $state['AzCalls'] = [Collections.Generic.List[object]]::new()
    $state['CliMode'] = 'Correct'
    $state['CliGroupMissing'] = $false
    $state['PowerState'] = 'Running'
    $state['PowerStuck'] = $false
    $state['ManagedTags'] = $true
    $state['AKSState'] = 'Succeeded'
    $state['AKSShape'] = 'Nested'
    $state['WrongAKSId'] = $false
    $state['NamespaceDeleteStuck'] = $false
    $state['SessionClosed'] = $false
    $state['BicepBuilds'] = 0
    $state['MissingBicep'] = $false
    $state['BicepFails'] = $false
    $state['MissingModule'] = ''
    $state['MissingADCommand'] = ''
    $state['ADLookupBlocked'] = $false
    $state['PreviewCount'] = 0
    $state['DeploymentState'] = 'Succeeded'
    $state['DeploymentOutputs'] = @{
        machineResourceId = @{ type = 'String'; value = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-azldemo-test/providers/Microsoft.HybridCompute/machines/azldemo-bicep' }
        vmInstanceResourceId = @{ type = 'String'; value = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-azldemo-test/providers/Microsoft.HybridCompute/machines/azldemo-bicep/providers/Microsoft.AzureStackHCI/virtualMachineInstances/default' }
        networkInterfaceId = @{ type = 'String'; value = '/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-azldemo-test/providers/Microsoft.AzureStackHCI/networkInterfaces/azldemo-bicep-nic' }
        guestComputerName = @{ type = 'String'; value = 'azlbicep01' }
    }
    $state['JoinSucceeded'] = $true
    $state['RebootExitCode'] = 0
    $state['SecureChannel'] = $true
    $state['ADComputerDn'] = 'CN=azlbicep01,OU=Workshop,DC=lab,DC=example'
    $state['Guest'] = [pscustomobject]@{
        Name = 'azlbicep01'; Domain = 'WORKGROUP'; PartOfDomain = $false; DomainRole = 0
    }
    Set-Content -LiteralPath $configPath -Value $template
    try {
        & $Body | Out-Null
        $results.Add([pscustomobject]@{ Test = $Name; Result = 'PASS' })
    }
    catch {
        $results.Add([pscustomobject]@{ Test = $Name; Result = "FAIL: $_" })
    }
}

# All external calls below are in-process fakes; no credentials or lab access.
function Get-AzContext {
    if ($state.CloudMode -eq 'Missing') { return $null }
    [pscustomobject]@{
        Environment = @{ Name = $(if ($state.CloudMode -eq 'WrongEnvironment') { 'AzureChinaCloud' } else { 'AzureCloud' }) }
        Tenant = @{ Id = $(if ($state.CloudMode -eq 'WrongTenant') { '99999999-9999-9999-9999-999999999999' } else { '11111111-1111-1111-1111-111111111111' }) }
        Subscription = @{ Id = $(if ($state.CloudMode -eq 'WrongSubscription') { '99999999-9999-9999-9999-999999999999' } else { '22222222-2222-2222-2222-222222222222' }) }
        Account = @{ Id = 'mock-presenter' }
    }
}
function Get-AzResourceGroup {
    param($Name, $ErrorAction)
    if ($state.Deleted -or $state.CloudMode -eq 'NoGroup') { return }
    $c = Import-PowerShellDataFile -LiteralPath $configPath
    [pscustomobject]@{
        ResourceId = "/subscriptions/$($c.SubscriptionId)/resourceGroups/$($c.DemoResourceGroup)"
        ResourceGroupName = $c.DemoResourceGroup
        Tags = $(if ($state.CloudMode -eq 'Untagged') { @{} } else {
            @{ Workshop = 'AzureLocalDisconnectedDemo'; Purpose = 'Disposable' }
        })
    }
}
function Get-AzResource {
    param($ResourceGroupName, $ErrorAction)
    if ($state.CloudMode -eq 'ClusterInSandbox') {
        [pscustomobject]@{ Name = 'localbox-aks'; ResourceType = 'Microsoft.Kubernetes/connectedClusters' }
        return
    }
    if ($state.ExistingBicepVM) {
        [pscustomobject]@{
            Name = 'azldemo-bicep'
            Tags = @{ Workshop = 'AzureLocalDisconnectedDemo'; Purpose = 'Disposable'; UseCase = 'BicepVM' }
        }
        return
    }
    if ($state.CloudMode -eq 'Collision') {
        [pscustomobject]@{ Name = 'azldemo-bicep'; Tags = @{} }
        return
    }
    [pscustomobject]@{ Name = 'azldemo-empty'; ResourceType = 'Microsoft.Storage/storageAccounts'; ResourceId = 'mock-resource-id' }
}
function Get-AzResourceLock {
    param($Scope, [switch]$AtScope, $ErrorAction)
    $state.Locks
}
function Remove-AzResourceGroup {
    param($Id, [switch]$Force, $ErrorAction)
    $state.Writes.Add("Delete:$Id")
    $state.Deleted = $state.CloudMode -ne 'DeletionStillListed'
    $true
}
function Update-AzTag {
    param($ResourceId, $Operation, $Tag, $ErrorAction)
    if ($state.TagMode -eq 'Deny') { throw 'AuthorizationFailed: test denied' }
    if ($state.TagMode -eq 'DetailsOnly') {
        $record = [Management.Automation.ErrorRecord]::new(
            [InvalidOperationException]::new('Forbidden'), 'Forbidden',
            [Management.Automation.ErrorCategory]::PermissionDenied, $ResourceId)
        $record.ErrorDetails = [Management.Automation.ErrorDetails]::new('{"error":{"code":"AuthorizationFailed"}}')
        throw $record
    }
    if ($state.TagMode -eq 'Policy') { throw 'RequestDisallowedByPolicy: not an RBAC denial' }
    $state.Writes.Add('Tag')
}
function Get-AzRoleAssignment {
    param($ObjectId, $RoleDefinitionName, $Scope, $ErrorAction)
    if ($state.CloudMode -eq 'Assigned') { [pscustomobject]@{ Scope = $Scope } }
}
function New-AzRoleAssignment {
    param($ObjectId, $RoleDefinitionName, $Scope, $ObjectType, $ErrorAction)
    Assert-True ($ObjectType -eq 'Group') 'Expected a group principal.'
    $state.Writes.Add("Role:$RoleDefinitionName")
}
function New-AzResourceGroup {
    param($Name, $Location, $Tag, $ErrorAction)
    $state.Writes.Add("NewRG:$Name")
}
function New-AzResource {
    param($ResourceGroupName, $ResourceType, $ApiVersion, $ResourceName, $Location, $Sku, $Kind, $Tag, $Properties, [switch]$Force, $ErrorAction)
    Assert-True ($ResourceName.Length -le 24 -and $ResourceName -cmatch '^[a-z0-9]+$') 'Invalid storage account name.'
    Assert-True ($Properties.publicNetworkAccess -eq 'Disabled') 'Sandbox storage must not expose public access.'
    $state.Writes.Add("Storage:$ResourceName")
}
function kubectl {
    $arguments = @($args)
    $state.Calls.Add($arguments)
    $state.InputText += ($input | Out-String)
    Assert-True ($arguments[0] -eq '--kubeconfig' -and $arguments[1] -eq $kubePath -and
        $arguments[2] -eq '--context' -and $arguments[3] -eq 'local-workload') 'Missing explicit Kubernetes target.'
    Set-Variable -Name LASTEXITCODE -Value 0 -Scope 1 -WhatIf:$false -Confirm:$false
    if ($state.KubeFail) {
        Set-Variable -Name LASTEXITCODE -Value 7 -Scope 1 -WhatIf:$false -Confirm:$false
        'simulated kubectl failure'
        return
    }
    $tail = ($arguments | Select-Object -Skip 4) -join ' '
    if ($tail -eq 'config view --minify -o json') {
        $user = @{ 'client-certificate-data' = 'DUMMY' }
        if ($state.ExternalAuth) { $user['exec'] = @{ command = 'kubelogin' } }
        @{
            clusters = @(@{ cluster = @{ server = $state.Server } })
            users = @(@{ user = $user })
        } | ConvertTo-Json -Depth 10 -Compress
    }
    elseif ($tail -like 'get namespace *') { $state.Namespace }
    elseif ($tail -like 'delete namespace *') {
        if (-not $state.NamespaceDeleteStuck) { $state.Namespace = '' }
    }
    elseif ($tail -like '*wait service/web *') {
        if ($state.ServiceWaitFails) {
            Set-Variable -Name LASTEXITCODE -Value 1 -Scope 1 -WhatIf:$false -Confirm:$false
            'error: timed out waiting for the condition on services/web'
        }
        else { 'service/web condition met' }
    }
    elseif ($tail -eq '-n azldemo-workload get service/web -o json') {
        @{
            spec = @{ type = $state.ServiceType }
            status = @{ loadBalancer = @{ ingress = $state.ServiceIngress } }
        } | ConvertTo-Json -Depth 10 -Compress
    }
    elseif ($tail -like '*get deployment/web -o json') {
        @{
            spec = @{
                replicas = $state.Replicas
                template = @{ spec = @{ containers = @(@{
                    image = 'registry.lab.example:5000/azldemo/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
                }) } }
            }
            status = @{ availableReplicas = $state.Available }
        } | ConvertTo-Json -Depth 15 -Compress
    }
    else { 'mock kubectl OK' }
}
function Invoke-Command {
    param($Session, [scriptblock]$ScriptBlock, [object[]]$ArgumentList, $ErrorAction)
    Assert-True ($Session -eq 'mock-guest-session') 'Guest operation must use the guest HTTPS session.'
    & $ScriptBlock @ArgumentList
}
function New-PSSession {
    param($ConnectionUri, $Credential, $Authentication, $ErrorAction)
    Assert-True ($ConnectionUri.AbsoluteUri -eq 'https://azlbicep01.lab.example:5986/wsman' -and
        $Credential.UserName -eq 'azlbicep01\workshopadmin') 'Guest must use HTTPS and an explicitly local guest account.'
    'mock-guest-session'
}
function Remove-PSSession {
    param($Session, $ErrorAction)
    $state.SessionClosed = $true
}
function az {
    $arguments = @($args)
    $state.AzCalls.Add($arguments)
    Assert-True ($env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL -eq 'no') 'CLI must not dynamically install extensions.'
    Set-Variable -Name LASTEXITCODE -Value 0 -Scope 1 -WhatIf:$false -Confirm:$false
    if ($state.CliMode -eq 'Failure') {
        Set-Variable -Name LASTEXITCODE -Value 9 -Scope 1 -WhatIf:$false -Confirm:$false
        'simulated ARM connectivity failure'
        return
    }
    $c = Import-PowerShellDataFile -LiteralPath $configPath
    $cp = $c.ControlPlane
    $route = ($arguments | Select-Object -First 3) -join ' '
    $idIndex = [array]::IndexOf($arguments, '--ids')
    $id = if ($idIndex -ge 0) { $arguments[$idIndex + 1] } else { '' }
    $result = switch -Wildcard ($route) {
        'cloud show *' {
            @{
                name = $(if ($state.CliMode -eq 'WrongCloud') { 'unexpected-cloud' } else { $cp.CloudName })
                endpoints = @{ resourceManager = $(if ($state.CliMode -eq 'WrongEndpoint') { 'https://other.example/' } else { $cp.ResourceManagerEndpoint }) }
            }
        }
        'account show *' {
            @{
                id = $(if ($state.CliMode -eq 'WrongSubscription') { '99999999-9999-9999-9999-999999999999' } else { $cp.SubscriptionId })
                tenantId = $(if ($state.CliMode -eq 'WrongTenant') { '99999999-9999-9999-9999-999999999999' } else { $cp.TenantId })
                environmentName = $cp.CloudName
            }
        }
        'group show *' {
            if ($state.CliGroupMissing) {
                Set-Variable -Name LASTEXITCODE -Value 3 -Scope 1 -WhatIf:$false -Confirm:$false
                'ResourceGroupNotFound: sandbox RG has not been created'
                return
            }
            @{
                id = "/subscriptions/$($cp.SubscriptionId)/resourceGroups/$($cp.ResourceGroup)"
                tags = @{ Workshop = 'AzureLocalDisconnectedDemo'; Purpose = 'Disposable' }
            }
        }
        'extension show *' {
            $nameIndex = [array]::IndexOf($arguments, '--name')
            @{ name = $arguments[$nameIndex + 1]; version = 'mock-version' }
        }
        'resource show *' {
            if ($id.EndsWith('/virtualMachineInstances/default')) {
                @{
                    id = $id
                    properties = @{
                        status = @{ powerState = $state.PowerState }
                        provisioningState = 'Succeeded'
                        networkProfile = @{ networkInterfaces = @() }
                    }
                }
            }
            else {
                $useCase = if ($id.Contains('/connectedClusters/')) { 'AKS' } else { 'BicepVM' }
                @{
                    id = $(if ($state.WrongAKSId -and $id.Contains('/connectedClusters/')) { 'wrong-cluster-id' } else { $id }); kind = 'HCI'
                    tags = $(if ($state.ManagedTags) {
                        @{ Workshop = 'AzureLocalDisconnectedDemo'; Purpose = 'Disposable'; UseCase = $useCase }
                    } else { @{} })
                }
            }
        }
        'stack-hci-vm start *' {
            $state.Writes.Add('ManagedVM:Start')
            if (-not $state.PowerStuck) { $state.PowerState = 'Running' }
            @{}
        }
        'stack-hci-vm stop *' {
            $state.Writes.Add('ManagedVM:Stop')
            if (-not $state.PowerStuck) { $state.PowerState = 'Stopped' }
            @{}
        }
        'stack-hci-vm restart *' { $state.Writes.Add('ManagedVM:Restart'); @{} }
        'aksarc show *' {
            switch ($state.AKSShape) {
                'Nested' { @{ properties = @{ provisioningState = $state.AKSState } } }
                'Flat' { @{ provisioningState = $state.AKSState } }
                'Missing' { @{ properties = @{ kubernetesVersion = '1.34.4' } } }
                'NullProperties' { @{ properties = $null } }
                'EmptyResponse' { $null }
                default { throw "Unexpected AKS mock shape: $($state.AKSShape)" }
            }
        }
        'aksarc nodepool list' { @(@{ name = 'nodepool1' }) }
        default { throw "Unexpected Azure CLI route: $route" }
    }
    ConvertTo-Json -InputObject $result -Depth 20 -Compress
}
function Get-Command {
    param($Name, $ErrorAction)
    if ($Name -eq 'bicep' -and $state.MissingBicep) { return }
    if ($Name -eq $state.MissingADCommand) { return }
    Microsoft.PowerShell.Core\Get-Command @PSBoundParameters
}
function Get-Module {
    param($Name, [switch]$ListAvailable)
    if ($Name -ne $state.MissingModule) { [pscustomobject]@{ Name = $Name } }
}
function bicep {
    $state.BicepBuilds++
    $state['BicepArguments'] = @($args)
    Set-Variable -Name LASTEXITCODE -Value 0 -Scope 1 -WhatIf:$false -Confirm:$false
    if ($state.BicepFails) {
        Set-Variable -Name LASTEXITCODE -Value 1 -Scope 1 -WhatIf:$false -Confirm:$false
        return
    }
    '{"parameters":{"adminPassword":{"type":"secureString"}},"resources":[]}'
}
function Get-Credential { throw 'Unexpected credential prompt in isolated tests.' }
function Get-AzResourceGroupDeploymentWhatIfResult {
    param($ResourceGroupName, $Name, $TemplateObject, $TemplateParameterObject, $Mode, $ErrorAction)
    $state.PreviewCount++
    $state['DeploymentParameters'] = $TemplateParameterObject
    Assert-True ($Mode -eq 'Incremental') 'ARM preview used unsafe deployment mode.'
}
function New-AzResourceGroupDeployment {
    param($ResourceGroupName, $Name, $TemplateObject, $TemplateParameterObject, $Mode, $ErrorAction)
    Assert-True ($Mode -eq 'Incremental') 'ARM deployment must not delete unrelated RG resources.'
    $state['DeploymentParameters'] = $TemplateParameterObject
    $state.Writes.Add("BicepDeploy:$ResourceGroupName")
    [pscustomobject]@{ ProvisioningState = $state.DeploymentState; Outputs = $state.DeploymentOutputs }
}
function Get-ADOrganizationalUnit {
    param($Identity, $Server, $Credential, $ErrorAction)
    if ($state.ADLookupBlocked) { throw 'Client has no AD connectivity.' }
    Assert-True ($Identity -eq 'OU=Workshop,DC=lab,DC=example' -and $Server -eq 'lab.example') 'Wrong OU/domain lookup.'
    [pscustomobject]@{ DistinguishedName = $Identity }
}
function Get-ADComputer {
    param($Identity, $Server, $Credential, $ErrorAction)
    if ($state.ADLookupBlocked) { throw 'Client has no AD connectivity.' }
    Assert-True ($Identity -eq 'azlbicep01' -and $Server -eq 'lab.example') 'Wrong AD computer lookup.'
    [pscustomobject]@{ DistinguishedName = $state.ADComputerDn }
}
function Get-CimInstance {
    param($ClassName, $ErrorAction)
    Assert-True ($ClassName -eq 'Win32_ComputerSystem') 'Unexpected guest CIM query.'
    $state.Guest
}
function Test-ComputerSecureChannel {
    param($ErrorAction)
    $state.SecureChannel
}
function Add-Computer {
    param($DomainName, $OUPath, $Credential, [switch]$PassThru, $ErrorAction)
    Assert-True ($DomainName -eq 'lab.example' -and $OUPath -eq 'OU=Workshop,DC=lab,DC=example' -and
        $Credential.UserName -eq 'LAB\joiner') 'AD join did not receive configured domain, OU and joiner.'
    $state.Writes.Add('JoinAD')
    [pscustomobject]@{ HasSucceeded = $state.JoinSucceeded }
}
function Start-Process {
    param($FilePath, $ArgumentList, [switch]$Wait, [switch]$PassThru, [switch]$NoNewWindow, $ErrorAction)
    Assert-True ($FilePath.EndsWith('\System32\shutdown.exe') -and
        $ArgumentList.Contains('/r /t 15')) 'Unexpected guest restart command.'
    $state.Writes.Add('ScheduleGuestReboot')
    [pscustomobject]@{ ExitCode = $state.RebootExitCode }
}

$cleanup = Join-Path $root '10-scoped-cleanup\Remove-WorkshopResourceGroup.ps1'
$access = Join-Path $root '02-entra-rbac\Test-WorkshopAccess.ps1'
$rbac = Join-Path $root '02-entra-rbac\Set-WorkshopRbac.ps1'
$create = Join-Path $root '01-portal-and-landing-zones\New-GovernanceSandbox.ps1'
$kubernetes = Join-Path $root '09-local-kubernetes\Invoke-KubernetesDemo.ps1'
$vmAction = Join-Path $root '05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1'
$aksAction = Join-Path $root '09-local-kubernetes\Invoke-AzureLocalAKS.ps1'
$bicepDeploy = Join-Path $root '04-bicep-automation\Deploy-BicepVM.ps1'
$adJoin = Join-Path $root '04-bicep-automation\Join-BicepVMDomain.ps1'
$readiness = Join-Path $root '00-readiness\Test-WorkshopReadiness.ps1'

try {
    Invoke-Case 'All PowerShell files parse' {
        foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -File |
            Where-Object Extension -In '.ps1', '.psd1') {
            $tokens = $null
            $errors = $null
            $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
            if ($errors.Count -gt 0) { throw "$($file.FullName): $($errors.Message -join '; ')" }
        }
        $null = Import-PowerShellDataFile -LiteralPath (Join-Path $root 'Workshop.example.psd1')
    }
    Invoke-Case 'Workshop automation never provisions/manages native Hyper-V or legacy host Kubernetes' {
        $forbidden = @(
            'New-VM', 'Get-VM', 'Start-VM', 'Stop-VM', 'Remove-VM', 'Set-VM',
            'Get-VMSwitch', 'Get-VMNetworkAdapter', 'Set-AksHciCluster', 'New-AksHciCluster'
        )
        foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -Filter *.ps1 -File |
            Where-Object DirectoryName -NE $PSScriptRoot) {
            $tokens = $null
            $errors = $null
            $ast = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
            $commands = $ast.FindAll({
                param($node)
                $node -is [Management.Automation.Language.CommandAst]
            }, $true)
            foreach ($command in $commands) {
                Assert-True ($command.GetCommandName() -notin $forbidden) "Native host provisioning/management in $($file.FullName)."
            }
        }
    }
    Invoke-Case 'Missing configuration is explicit' {
        Assert-Throws { Read-WorkshopConfig (Join-Path $temporary 'missing.psd1') } 'Missing configuration'
    }
    Invoke-Case 'Pre-provisioning readiness works before the sandbox RG exists' {
        $state.CliGroupMissing = $true
        & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes
        Assert-True ($state.BicepBuilds -eq 1 -and $state.Writes.Count -eq 0 -and
            $state.BicepArguments[0] -eq 'build' -and
            $state.BicepArguments[1] -eq (Join-Path $root '00-readiness\..\04-bicep-automation\main.bicep') -and
            $state.BicepArguments -contains '--stdout' -and
            $state.BicepArguments -contains '--no-restore') 'Readiness did not compile the workshop template without deploying.'
        Assert-True (@($state.AzCalls | Where-Object { $_[0] -eq 'extension' }).Count -eq 2) 'Extension checks were skipped.'
        Assert-True (@($state.AzCalls | Where-Object {
            $_[0] -notin 'cloud', 'account', 'extension'
        }).Count -eq 0) 'Pre-provisioning readiness queried a missing RG or workload.'
    }
    Invoke-Case 'Readiness reports the missing standalone Bicep CLI' {
        $state.MissingBicep = $true
        Assert-Throws { & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes } 'Standalone Bicep CLI missing'
        Assert-True ($state.BicepBuilds -eq 0 -and $state.AzCalls.Count -eq 0) 'Missing compiler allowed further probes.'
    }
    Invoke-Case 'Readiness fails when the workshop Bicep template cannot compile' {
        $state.BicepFails = $true
        Assert-Throws { & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes } 'template did not compile'
        Assert-True ($state.AzCalls.Count -eq 0 -and $state.Writes.Count -eq 0) 'Failed compilation allowed remote probes or deployment.'
    }
    foreach ($module in 'Az.Accounts', 'Az.Resources') {
        Invoke-Case "LocalBox readiness reports missing module: $module" {
            $state.MissingModule = $module
            Assert-Throws { & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes } "Missing $module"
        }
    }
    Invoke-Case 'Disconnected readiness does not require public-wrapper Az modules' {
        Set-Content $configPath -Value ($template.Replace("Mode = 'LocalBoxConnected'", "Mode = 'Disconnected'").
            Replace("CloudName = 'AzureCloud'", "CloudName = 'local-appliance'").
            Replace('https://management.azure.com/', 'https://arm.lab.example/'))
        $state.MissingModule = 'Az.Accounts'
        & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes
        Assert-True ($state.BicepBuilds -eq 1 -and $state.Writes.Count -eq 0) 'Disconnected readiness skipped compilation or deployed.'
    }
    Invoke-Case 'Pre-provisioning readiness still rejects the wrong CLI target' {
        $state.CliMode = 'WrongSubscription'
        Assert-Throws { & $readiness -ConfigPath $configPath -SkipVM -SkipKubernetes } 'Wrong CLI cloud'
    }
    foreach ($skip in @(@{}, @{ SkipKubernetes = $true })) {
        Invoke-Case "Workload readiness requires the RG with switches: $($skip.Keys -join ',')" {
            $state.CliGroupMissing = $true
            Assert-Throws { & $readiness -ConfigPath $configPath @skip } 'ResourceGroupNotFound'
            Assert-True (@($state.AzCalls | Where-Object {
                $_[0] -in 'stack-hci-vm', 'aksarc'
            }).Count -eq 0) 'Missing RG allowed workload probes.'
        }
    }
    Invoke-Case 'AKS readiness uses the existing cluster RG before the sandbox RG exists' {
        $state.CliGroupMissing = $true
        $state.ManagedTags = $false
        & $readiness -ConfigPath $configPath -SkipVM
        $shows = @($state.AzCalls | Where-Object { $_[0] -eq 'aksarc' -and $_[1] -eq 'show' })
        Assert-True ($shows.Count -eq 1 -and $shows[0] -contains 'rg-azurelocal-cluster-KEEP' -and
            $shows[0] -contains 'localbox-aks') 'Readiness targeted the sandbox or a new cluster.'
        Assert-True (@($state.AzCalls | Where-Object { $_[0] -eq 'group' }).Count -eq 0) 'AKS readiness requires the sandbox RG.'
    }
    Invoke-Case 'RG cleanup WhatIf never writes' {
        & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -WhatIf
        Assert-True ($state.Writes.Count -eq 0) 'WhatIf performed a write.'
    }
    Invoke-Case 'RG cleanup deletes exact ID and verifies absence' {
        & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false
        Assert-True ($state.Deleted -and $state.Writes.Count -eq 1) 'Expected exactly one RG deletion.'
        Assert-True ($state.Writes[0] -eq 'Delete:/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-azldemo-test') 'Wrong deletion scope.'
    }
    foreach ($mode in 'Missing', 'WrongEnvironment', 'WrongSubscription', 'WrongTenant') {
        Invoke-Case "RG cleanup rejects context: $mode" {
            $state.CloudMode = $mode
            Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'Wrong/missing public Azure context'
            Assert-True ($state.Writes.Count -eq 0) 'Invalid context reached deletion.'
        }
    }
    Invoke-Case 'RG cleanup rejects untagged RG' {
        $state.CloudMode = 'Untagged'
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'Sandbox ID/tags'
        Assert-True ($state.Writes.Count -eq 0) 'Untagged group was deleted.'
    }
    Invoke-Case 'RG cleanup never claims success when group remains' {
        $state.CloudMode = 'DeletionStillListed'
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'sandbox RG still exists'
    }
    Invoke-Case 'RG cleanup protects LocalBox even with valid prefix' {
        Set-Content $configPath -Value ($template.Replace("'rg-localbox-KEEP'", "'rg-azldemo-test'"))
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'must not be the LocalBox RG'
        Assert-True ($state.Writes.Count -eq 0) 'Protected LocalBox group was deleted.'
    }
    Invoke-Case 'RG cleanup rejects mismatched confirmation' {
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'another-group' -Confirm:$false } 'confirmation name'
        Assert-True ($state.Writes.Count -eq 0) 'Wrong confirmation reached deletion.'
    }
    Invoke-Case 'RG cleanup never removes locks' {
        $state.Locks = @([pscustomobject]@{ Name = 'Keep'; LockId = 'mock-lock'; Properties = @{} })
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'Locks were found'
        Assert-True ($state.Writes.Count -eq 0) 'Locked group reached deletion.'
    }
    Invoke-Case 'Sandbox creation refuses existing RG' {
        Assert-Throws { & $create -ConfigPath $configPath -Confirm:$false } 'already exists'
        Assert-True ($state.Writes.Count -eq 0) 'Existing group was adopted.'
    }
    Invoke-Case 'Sandbox creation creates RG and two private empty accounts' {
        $state.CloudMode = 'NoGroup'
        & $create -ConfigPath $configPath -Confirm:$false
        Assert-True ($state.Writes.Count -eq 3) 'Expected one RG and two storage account creations.'
    }
    Invoke-Case 'RBAC creates only Reader and Contributor group roles' {
        & $rbac -ConfigPath $configPath -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'Role:Reader,Role:Contributor') 'Unexpected role writes.'
    }
    Invoke-Case 'RBAC exact assignments are reused' {
        $state.CloudMode = 'Assigned'
        & $rbac -ConfigPath $configPath -Confirm:$false
        Assert-True ($state.Writes.Count -eq 0) 'Existing roles were duplicated.'
    }
    Invoke-Case 'Reader passes only for explicit authorization denial' {
        $state.TagMode = 'Deny'
        & $access -ConfigPath $configPath -ExpectedRole Reader -Confirm:$false
        Assert-True ($state.Writes.Count -eq 0) 'Reader changed tags.'
    }
    Invoke-Case 'Reader recognizes structured Azure authorization error details' {
        $state.TagMode = 'DetailsOnly'
        & $access -ConfigPath $configPath -ExpectedRole Reader -Confirm:$false
        Assert-True ($state.Writes.Count -eq 0) 'Reader changed tags.'
    }
    Invoke-Case 'Reader with inherited write permissions fails the demo' {
        Assert-Throws { & $access -ConfigPath $configPath -ExpectedRole Reader -Confirm:$false } 'Reader could write'
    }
    Invoke-Case 'Policy failure is not accepted as Reader RBAC proof' {
        $state.TagMode = 'Policy'
        Assert-Throws { & $access -ConfigPath $configPath -ExpectedRole Reader -Confirm:$false } 'RequestDisallowedByPolicy'
    }
    Invoke-Case 'Contributor can perform the harmless tag write' {
        & $access -ConfigPath $configPath -ExpectedRole Contributor -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'Tag') 'Contributor tag test did not write.'
    }
    Invoke-Case 'Managed VM WhatIf performs no power operation' {
        & $vmAction -ConfigPath $configPath -Action Start -WhatIf
        Assert-True ($state.Writes.Count -eq 0) 'VM WhatIf changed power state.'
    }
    foreach ($mode in 'WrongCloud', 'WrongEndpoint', 'WrongSubscription', 'WrongTenant') {
        Invoke-Case "Managed VM rejects CLI target: $mode" {
            $state.CliMode = $mode
            Assert-Throws { & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false } 'Wrong CLI cloud'
            Assert-True ($state.Writes.Count -eq 0) 'Wrong control-plane target reached a write.'
        }
    }
    Invoke-Case 'Disconnected mode cannot silently target public Azure' {
        Set-Content $configPath -Value ($template.Replace("Mode = 'LocalBoxConnected'", "Mode = 'Disconnected'"))
        Assert-Throws { & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false } 'requires a registered local cloud'
        Assert-True ($state.AzCalls.Count -eq 0) 'Invalid disconnected target was contacted.'
    }
    Invoke-Case 'Managed VM requires ownership tags before lifecycle writes' {
        $state.ManagedTags = $false
        Assert-Throws { & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false } 'disposable-demo tags'
        Assert-True ($state.Writes.Count -eq 0) 'Unknown managed VM was changed.'
    }
    Invoke-Case 'Managed VM invokes Azure Local lifecycle and verifies API state' {
        & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false
        & $vmAction -ConfigPath $configPath -Action Stop -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'ManagedVM:Start,ManagedVM:Stop') 'VM lifecycle bypassed the management API.'
        $writes = @($state.AzCalls | Where-Object { $_[0] -eq 'stack-hci-vm' })
        Assert-True ($writes.Count -eq 2 -and $writes[0] -contains 'azldemo-bicep' -and
            $writes[0] -contains 'rg-azldemo-test' -and $writes[0] -contains '22222222-2222-2222-2222-222222222222') 'Wrong VM API scope.'
    }
    Invoke-Case 'Managed VM rejects an unverified graceful-stop release' {
        Set-Content $configPath -Value ($template.Replace('GracefulStopSupported = $true', 'GracefulStopSupported = $false'))
        Assert-Throws { & $vmAction -ConfigPath $configPath -Action Stop -Confirm:$false } 'GracefulStopSupported'
        Assert-True ($state.Writes.Count -eq 0) 'Unsupported Stop could force power-off.'
    }
    Invoke-Case 'Managed VM action is not successful until the requested state is reported' {
        $state.PowerStuck = $true
        Assert-Throws { & $vmAction -ConfigPath $configPath -Action Stop -VerificationAttempts 1 -Confirm:$false } 'did not report Stopped'
    }
    Invoke-Case 'Management connectivity failure does not fall back to host commands' {
        $state.CliMode = 'Failure'
        Assert-Throws { & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false } 'Azure CLI failed (9)'
        Assert-True ($state.Writes.Count -eq 0) 'Connectivity failure resulted in an infrastructure change.'
    }
    Invoke-Case 'Disconnected VM lifecycle uses only the explicitly selected local ARM endpoint' {
        Set-Content $configPath -Value ($template.Replace("Mode = 'LocalBoxConnected'", "Mode = 'Disconnected'").
            Replace("CloudName = 'AzureCloud'", "CloudName = 'local-appliance'").
            Replace('https://management.azure.com/', 'https://arm.lab.example/'))
        & $vmAction -ConfigPath $configPath -Action Start -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'ManagedVM:Start') 'Local control-plane lifecycle did not execute.'
    }
    Invoke-Case 'Existing AKS inspection is read-only and needs no disposable tags or sandbox RG' {
        $state.ManagedTags = $false
        $state.CliGroupMissing = $true
        & $aksAction -ConfigPath $configPath -Action Inspect
        Assert-True ($state.Writes.Count -eq 0) 'Existing cluster was changed.'
        $reads = @($state.AzCalls | Where-Object { $_[0] -eq 'aksarc' })
        Assert-True ($reads.Count -eq 2) 'Expected cluster and node pool inspection.'
        foreach ($read in $reads) {
            Assert-True ($read -contains 'rg-azurelocal-cluster-KEEP' -and $read -contains 'localbox-aks') 'Wrong existing AKS scope.'
        }
    }
    foreach ($action in 'Create', 'ScaleNodePool', 'Remove') {
        Invoke-Case "Existing AKS refuses former infrastructure action: $action" {
            Assert-Throws { & $aksAction -ConfigPath $configPath -Action $action } 'ValidateSet'
            Assert-True ($state.AzCalls.Count -eq 0 -and $state.Writes.Count -eq 0) 'Rejected action contacted or changed the cluster.'
        }
    }
    Invoke-Case 'Existing AKS inspection rejects a mismatched ARM identity' {
        $state.WrongAKSId = $true
        Assert-Throws { & $aksAction -ConfigPath $configPath } 'identity does not match'
    }
    Invoke-Case 'Existing AKS does not accept a failed provisioning state' {
        $state.AKSState = 'Failed'
        Assert-Throws { & $aksAction -ConfigPath $configPath } 'not successfully provisioned'
    }
    Invoke-Case 'Existing AKS accepts the flattened CLI provisioning state layout' {
        $state.AKSShape = 'Flat'
        $cluster = Get-WorkshopExistingAKS (Read-WorkshopConfig $configPath)
        Assert-True ($cluster['provisioningState'] -eq 'Succeeded') 'Flattened cluster response was not preserved.'
        Assert-True ($state.Writes.Count -eq 0) 'Status inspection changed the cluster.'
    }
    foreach ($shape in 'Missing', 'NullProperties', 'EmptyResponse') {
        Invoke-Case "Existing AKS reports absent provisioning state: $shape" {
            $state.AKSShape = $shape
            Assert-Throws { & $readiness -ConfigPath $configPath -SkipVM } 'AKS response has no provisioning state'
            Assert-True ($state.Calls.Count -eq 0 -and $state.Writes.Count -eq 0) 'Unknown provisioning state allowed Kubernetes probes or writes.'
        }
    }
    foreach ($status in @($null, '')) {
        Invoke-Case "Existing AKS rejects an empty nested provisioning state: '$status'" {
            $state.AKSState = $status
            Assert-Throws { & $aksAction -ConfigPath $configPath } 'AKS response has no provisioning state'
        }
    }
    Invoke-Case 'Existing AKS requires its explicit infrastructure RG' {
        Set-Content $configPath -Value ($template.Replace("        ResourceGroup = 'rg-azurelocal-cluster-KEEP'", ''))
        Assert-Throws { & $aksAction -ConfigPath $configPath } 'Set AKS.ResourceGroup'
    }
    Invoke-Case 'Existing AKS rejects placement in the disposable RG' {
        Set-Content $configPath -Value ($template.Replace("ResourceGroup = 'rg-azurelocal-cluster-KEEP'", "ResourceGroup = 'rg-azldemo-test'"))
        Assert-Throws { & $aksAction -ConfigPath $configPath } 'separate from the disposable sandbox'
    }
    Invoke-Case 'RG cleanup protects the configured AKS RG even with sandbox tags and prefix' {
        Set-Content $configPath -Value ($template.Replace("ResourceGroup = 'rg-azurelocal-cluster-KEEP'", "ResourceGroup = 'rg-azldemo-test'"))
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'must not be the existing AKS resource group'
        Assert-True ($state.Writes.Count -eq 0) 'Shared cluster RG was deleted.'
    }
    Invoke-Case 'RG cleanup refuses unexpected Kubernetes resources in the sandbox' {
        $state.CloudMode = 'ClusterInSandbox'
        Assert-Throws { & $cleanup -ConfigPath $configPath -ConfirmResourceGroupName 'rg-azldemo-test' -Confirm:$false } 'Kubernetes cluster resources are present'
        Assert-True ($state.Writes.Count -eq 0) 'Sandbox containing a cluster was deleted.'
    }
    Invoke-Case 'Bicep WhatIf does not compile, prompt or deploy' {
        & $bicepDeploy -ConfigPath $configPath -Action Deploy -WhatIf
        & $bicepDeploy -ConfigPath $configPath -Action Deploy -JoinDomain -WhatIf
        Assert-True ($state.BicepBuilds -eq 0 -and $state.Writes.Count -eq 0) 'Bicep WhatIf performed work beyond preview.'
    }
    Invoke-Case 'Bicep rejects foreign resource name collisions' {
        $state.CloudMode = 'Collision'
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } 'not owned'
        Assert-True ($state.Writes.Count -eq 0) 'Foreign VM was adopted by Bicep.'
    }
    Invoke-Case 'Bicep ARM preview uses secure password without deploying or sending AD credentials' {
        & $bicepDeploy -ConfigPath $configPath -Action Preview -LocalAdminCredential $localAdmin
        Assert-True ($state.PreviewCount -eq 1 -and $state.Writes.Count -eq 0) 'ARM preview performed a deployment.'
        Assert-True ($state.DeploymentParameters.adminPassword -is [securestring]) 'VM password was converted to plaintext.'
        Assert-True ($state.DeploymentParameters.adminUsername -eq 'workshopadmin' -and
            @($state.DeploymentParameters.Keys | Where-Object { $_ -match 'domain|join|oupath' }).Count -eq 0) 'AD data in ARM parameters.'
    }
    Invoke-Case 'Bicep deploy passes configured local assets and succeeds incrementally' {
        & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin
        Assert-True (($state.Writes -join ',') -eq 'BicepDeploy:rg-azldemo-test') 'Wrong Bicep deployment scope.'
        Assert-True ($state.DeploymentParameters.dnsServers[0] -eq '192.168.1.254') 'AD DNS was not passed to the template.'
    }
    Invoke-Case 'Deployment-time AD join forwards secure credentials without client AD or remoting' {
        $state.ADLookupBlocked = $true
        $state.MissingADCommand = 'Get-ADOrganizationalUnit'
        foreach ($action in 'Preview', 'Deploy') {
            & $bicepDeploy -ConfigPath $configPath -Action $action -JoinDomain `
                -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner
            Assert-True ($state.DeploymentParameters.joinDomain -eq $true -and
                $state.DeploymentParameters.domainName -eq 'lab.example' -and
                $state.DeploymentParameters.domainOuPath -eq 'OU=Workshop,DC=lab,DC=example' -and
                $state.DeploymentParameters.domainJoinUsername -eq 'LAB\joiner' -and
                $state.DeploymentParameters.domainJoinPassword -is [securestring]) 'Domain join inputs were missing, changed or insecure.'
        }
        Assert-True (($state.Writes -join ',') -eq 'BicepDeploy:rg-azldemo-test' -and
            -not $state.SessionClosed) 'Deployment join invoked the legacy guest workflow.'
    }
    Invoke-Case 'Deployment-time AD join rejects an unexpected joiner before ARM deployment' {
        $wrongJoiner = [pscredential]::new('LAB\other', [securestring]::new())
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -JoinDomain `
            -LocalAdminCredential $localAdmin -DomainCredential $wrongJoiner } 'configured DomainJoin.Username'
        Assert-True ($state.Writes.Count -eq 0) 'Wrong joiner reached deployment.'
    }
    Invoke-Case 'Domain credentials require explicit deployment-time join opt-in' {
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy `
            -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'requires -JoinDomain'
        Assert-True ($state.Writes.Count -eq 0) 'Unrequested domain credentials reached deployment.'
    }
    Invoke-Case 'Deployment-time AD join refuses an existing VM without mutation' {
        $state.ExistingBicepVM = $true
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -JoinDomain `
            -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'VM already exists'
        Assert-True ($state.Writes.Count -eq 0 -and $state.BicepBuilds -eq 0) 'Existing VM was changed for a creation-only join.'
    }
    Invoke-Case 'Bicep preview and deploy use the Azure Local region independently of the RG region' {
        Set-Content $configPath -Value ($template -replace
            "(?m)^    Location = 'westeurope'", "    Location = 'swedencentral'")
        foreach ($action in 'Preview', 'Deploy') {
            & $bicepDeploy -ConfigPath $configPath -Action $action -LocalAdminCredential $localAdmin
            Assert-True ($state.DeploymentParameters.location -eq 'westeurope') 'Bicep used the RG location rather than the Azure Local region.'
        }
    }
    foreach ($location in @('', "        Location = ''")) {
        Invoke-Case 'Bicep requires an explicit nonempty Azure Local region' {
            Set-Content $configPath -Value ($template.Replace("        Location = 'westeurope'", $location))
            Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } 'Set BicepVM.Location'
            Assert-True ($state.BicepBuilds -eq 0 -and $state.Writes.Count -eq 0) 'Missing Azure Local region reached deployment.'
        }
    }
    Invoke-Case 'Bicep failed ARM provisioning never reports success' {
        $state.DeploymentState = 'Failed'
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } 'did not succeed'
    }
    Invoke-Case 'Bicep prints complete nested output values and preserves returned ARM outputs' {
        $result = @(& $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin 6>&1)
        $messages = @($result | Where-Object { $_ -is [Management.Automation.InformationRecord] } |
            ForEach-Object { $_.ToString() })
        foreach ($name in $state.DeploymentOutputs.Keys) {
            Assert-True ($messages -contains "${name}: $($state.DeploymentOutputs[$name].value)") "Output $name was empty, nested or truncated."
        }
        $returned = @($result | Where-Object { $_ -is [Collections.IDictionary] })
        Assert-True ($returned.Count -eq 1 -and
            $returned[0].machineResourceId.value -eq $state.DeploymentOutputs.machineResourceId.value) 'ARM output dictionary was not preserved.'
    }
    Invoke-Case 'Bicep reports missing outputs even after successful ARM provisioning' {
        $state.DeploymentOutputs.Remove('machineResourceId')
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } "output 'machineResourceId' is missing"
    }
    Invoke-Case 'Bicep reports genuinely empty output values' {
        $state.DeploymentOutputs.guestComputerName.value = ''
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } "output 'guestComputerName' is empty or invalid"
    }
    Invoke-Case 'Bicep public wrapper refuses disconnected mode instead of redirecting' {
        Set-Content $configPath -Value ($template.Replace("Mode = 'LocalBoxConnected'", "Mode = 'Disconnected'"))
        Assert-Throws { & $bicepDeploy -ConfigPath $configPath -Action Deploy -LocalAdminCredential $localAdmin } 'public-ARM stand-in only'
        Assert-True ($state.Writes.Count -eq 0) 'Public wrapper wrote despite disconnected selection.'
    }
    Invoke-Case 'AD join WhatIf requires no credentials and performs no guest mutation' {
        & $adJoin -ConfigPath $configPath -Action Join -WhatIf
        Assert-True ($state.Writes.Count -eq 0) 'AD WhatIf changed the guest.'
    }
    foreach ($command in 'Get-ADOrganizationalUnit', 'Get-ADComputer') {
        Invoke-Case "AD join reports missing client RSAT cmdlet: $command" {
            $state.MissingADCommand = $command
            Assert-Throws { & $adJoin -ConfigPath $configPath -Action Join -Confirm:$false } "Missing $command on the client"
            Assert-True ($state.Writes.Count -eq 0 -and -not $state.SessionClosed) 'Missing RSAT allowed a guest session or mutation.'
        }
    }
    Invoke-Case 'AD guest remoting refuses insecure HTTP rather than bypassing TLS' {
        Set-Content $configPath -Value ($template.Replace('https://azlbicep01.lab.example:5986/wsman', 'http://azlbicep01.lab.example:5985/wsman'))
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Join -Confirm:$false } 'expected guest HTTPS'
        Assert-True ($state.Writes.Count -eq 0) 'Insecure guest endpoint was used.'
    }
    Invoke-Case 'AD join can skip all client directory checks without RSAT or AD connectivity' {
        $state.MissingADCommand = 'Get-ADOrganizationalUnit'
        $state.ADLookupBlocked = $true
        & $adJoin -ConfigPath $configPath -Action Join -SkipDirectoryChecks `
            -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'JoinAD,ScheduleGuestReboot') 'Optional directory checks prevented guest join.'
    }
    Invoke-Case 'AD verify without directory access reports membership and trust but not OU placement' {
        $state.MissingADCommand = 'Get-ADComputer'
        $state.ADLookupBlocked = $true
        $state.Guest.PartOfDomain = $true
        $state.Guest.Domain = 'lab.example'
        $result = @(& $adJoin -ConfigPath $configPath -Action Verify -SkipDirectoryChecks `
            -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner 6>&1)
        Assert-True (($result | Out-String) -match 'OU placement was NOT verified') 'Limited verification claimed OU validation.'
        Assert-True ($state.Writes.Count -eq 0 -and $state.SessionClosed) 'Verify wrote or left a guest session open.'
    }
    Invoke-Case 'Skipping client directory checks does not bypass guest trust verification' {
        $state.ADLookupBlocked = $true
        $state.Guest.PartOfDomain = $true
        $state.Guest.Domain = 'lab.example'
        $state.SecureChannel = $false
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Verify -SkipDirectoryChecks `
            -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'secure channel is unhealthy'
    }
    Invoke-Case 'AD join uses configured OU/account and schedules only a guest reboot without Azure' {
        $state.CloudMode = 'Missing'
        & $adJoin -ConfigPath $configPath -Action Join -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner -Confirm:$false
        Assert-True (($state.Writes -join ',') -eq 'JoinAD,ScheduleGuestReboot') 'Join/reboot sequence did not match.'
    }
    Invoke-Case 'AD join refuses to act inside a domain controller' {
        $state.Guest.DomainRole = 5
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Join -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner -Confirm:$false } 'domain-controller role'
        Assert-True ($state.Writes.Count -eq 0) 'AD join modified a domain controller.'
    }
    Invoke-Case 'AD failed join never schedules reboot' {
        $state.JoinSucceeded = $false
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Join -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner -Confirm:$false } 'did not report success'
        Assert-True (-not $state.Writes.Contains('ScheduleGuestReboot')) 'Failed AD join rebooted the guest.'
    }
    Invoke-Case 'AD verify requires real domain membership, not only an accepted join' {
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Verify -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'not domain joined'
        Assert-True ($state.Writes.Count -eq 0) 'AD Verify performed a write.'
    }
    Invoke-Case 'AD join rerun is idempotent for correct domain, OU and trust' {
        $state.Guest.PartOfDomain = $true
        $state.Guest.Domain = 'lab.example'
        & $adJoin -ConfigPath $configPath -Action Join -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner -Confirm:$false
        Assert-True ($state.Writes.Count -eq 0) 'Already correctly joined guest was rejoined/rebooted.'
    }
    Invoke-Case 'AD verify rejects incorrect OU placement' {
        $state.Guest.PartOfDomain = $true
        $state.Guest.Domain = 'lab.example'
        $state.ADComputerDn = 'CN=azlbicep01,OU=Other,DC=lab,DC=example'
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Verify -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'not in the configured OU'
    }
    Invoke-Case 'AD verify rejects an unhealthy secure channel without repair' {
        $state.Guest.PartOfDomain = $true
        $state.Guest.Domain = 'lab.example'
        $state.SecureChannel = $false
        Assert-Throws { & $adJoin -ConfigPath $configPath -Action Verify -LocalAdminCredential $localAdmin -DomainCredential $domainJoiner } 'secure channel is unhealthy'
        Assert-True ($state.Writes.Count -eq 0) 'AD Verify attempted trust repair.'
        Assert-True $state.SessionClosed 'Guest session was not cleaned up after an error.'
    }
    Invoke-Case 'Kubernetes rejects an unowned namespace' {
        $state.Namespace = '{"metadata":{"labels":{"workshop":"other"}}}'
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false } 'ownership label'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'delete' }).Count -eq 0) 'Unowned namespace was deleted.'
    }
    Invoke-Case 'Kubernetes rejects Arc loopback proxy' {
        $state.Server = 'https://127.0.0.1:47011'
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'not a localhost Arc proxy'
    }
    Invoke-Case 'Kubernetes rejects external authentication plugins' {
        $state.ExternalAuth = $true
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'external authentication plugin'
    }
    foreach ($server in 'http://127.0.0.1:47011', 'https://localhost:47011', 'https://[::1]:47011') {
        Invoke-Case "LocalBox Kubernetes permits an explicitly enabled loopback proxy: $server" {
            Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    AllowLocalKubeProxy = `$true`n    KubeContext ="))
            $state.Server = $server
            $state.ExternalAuth = $true
            & $readiness -ConfigPath $configPath -SkipVM -WarningVariable proxyWarnings
            Assert-True (($proxyWarnings -join ' ') -like '*ONLINE LocalBox*') 'Proxy access was not labelled as online.'
            Assert-True (@($state.Calls | Where-Object { $_ -contains 'get' -and $_ -contains 'nodes' }).Count -eq 1) 'Proxy readiness did not probe the cluster.'
            Assert-True ($state.Writes.Count -eq 0) 'Proxy readiness changed infrastructure.'
        }
    }
    Invoke-Case 'Disconnected Kubernetes rejects the proxy opt-in' {
        Set-Content $configPath -Value ($template.Replace("Mode = 'LocalBoxConnected'", "Mode = 'Disconnected'").
            Replace("    KubeContext =", "    AllowLocalKubeProxy = `$true`n    KubeContext ="))
        $state.Server = 'http://127.0.0.1:47011'
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Deploy } 'only supported in LocalBoxConnected'
        Assert-True ($state.Calls.Count -eq 1) 'Disconnected proxy opt-in allowed workload access.'
    }
    Invoke-Case 'Proxy opt-in does not allow remote plain HTTP endpoints' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    AllowLocalKubeProxy = `$true`n    KubeContext ="))
        $state.Server = 'http://10.10.0.10:47011'
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Deploy } 'direct local HTTPS'
    }
    Invoke-Case 'Proxy opt-in does not relax direct API authentication requirements' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    AllowLocalKubeProxy = `$true`n    KubeContext ="))
        $state.ExternalAuth = $true
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'external authentication plugin'
    }
    Invoke-Case 'Proxy opt-in rejects a string instead of a Boolean' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    AllowLocalKubeProxy = 'false'`n    KubeContext ="))
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'must be a Boolean'
    }
    Invoke-Case 'Proxy cleanup verifies namespace absence without changing AKS infrastructure' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    AllowLocalKubeProxy = `$true`n    KubeContext ="))
        $state.Server = 'http://127.0.0.1:47011'
        & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false
        Assert-True ($state.Namespace -eq '' -and $state.AzCalls.Count -eq 0) 'Proxy cleanup failed or contacted infrastructure management.'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'delete' }).Count -eq 1) 'Expected only namespace deletion.'
    }
    Invoke-Case 'Kubernetes propagates native command failures' {
        $state.KubeFail = $true
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'kubectl failed (7)'
    }
    Invoke-Case 'Kubernetes Deploy WhatIf does not apply or scale' {
        & $kubernetes -ConfigPath $configPath -Action Deploy -WhatIf
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'apply' -or $_ -contains 'scale' }).Count -eq 0) 'WhatIf changed Kubernetes resources.'
    }
    Invoke-Case 'Kubernetes creates missing namespace and forwards rendered manifest stdin' {
        $state.Namespace = ''
        & $kubernetes -ConfigPath $configPath -Action Deploy -Confirm:$false
        Assert-True ($state.InputText.Contains('image: registry.lab.example:5000/azldemo/web@sha256:')) 'Manifest was not forwarded to kubectl stdin.'
        Assert-True (-not $state.InputText.Contains('__WORKSHOP_IMAGE__')) 'Manifest placeholder was not rendered.'
        Assert-True ($state.InputText.Contains('type: ClusterIP') -and
            -not $state.InputText.Contains('__WORKSHOP_SERVICE_TYPE__')) 'Default Service behavior changed or was not rendered.'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'service/web' }).Count -eq 0) 'Default deployment waited for a load balancer.'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'apply' }).Count -eq 1) 'Expected one apply.'
    }
    foreach ($ingress in @(@{ ip = '10.10.0.200' }, @{ hostname = 'web.lab.example' }, @{ ip = 'fd00::200' })) {
        Invoke-Case "LoadBalancer deployment renders the Service and reports its assigned endpoint: $($ingress.Values)" {
            Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
            $state.ServiceIngress = @($ingress)
            $output = (& $kubernetes -ConfigPath $configPath -Action Deploy -Confirm:$false 6>&1 | Out-String)
            Assert-True ($state.InputText.Contains('type: LoadBalancer')) 'LoadBalancer Service was not rendered.'
            $expectedHost = if ($ingress['ip']) { $ingress['ip'] } else { $ingress['hostname'] }
            if ($expectedHost.Contains(':')) { $expectedHost = "[$expectedHost]" }
            Assert-True ($output.Contains("http://$expectedHost/")) 'Assigned browser URL was not reported.'
            $waits = @($state.Calls | Where-Object { $_ -contains 'wait' })
            Assert-True ($waits.Count -eq 1 -and $waits[0] -contains 'service/web' -and
                $waits[0] -contains '--for=jsonpath={.status.loadBalancer.ingress}') 'LoadBalancer address assignment was not verified.'
            Assert-True ($state.AzCalls.Count -eq 0) 'Application deployment changed Azure infrastructure.'
        }
    }
    Invoke-Case 'LoadBalancer timeout is a deployment failure' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
        $state.ServiceWaitFails = $true
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Deploy -Confirm:$false } 'timed out waiting'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'service/web' -and $_ -contains 'get' }).Count -eq 0) 'Failed address wait was ignored.'
    }
    Invoke-Case 'LoadBalancer verification rejects an ingress without an address' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
        $state.ServiceIngress = @(@{})
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'no load-balancer IP or hostname'
    }
    Invoke-Case 'LoadBalancer verification rejects a different Service type' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
        $state.ServiceType = 'ClusterIP'
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Verify } 'not a LoadBalancer Service'
    }
    Invoke-Case 'LoadBalancer WhatIf does not apply or wait for an address' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
        & $kubernetes -ConfigPath $configPath -Action Deploy -WhatIf
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'apply' -or $_ -contains 'wait' }).Count -eq 0) 'WhatIf applied a Service or waited for allocation.'
    }
    Invoke-Case 'LoadBalancer cleanup deletes only the owned namespace without waiting for allocation' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'LoadBalancer'`n    KubeContext ="))
        $state.ServiceWaitFails = $true
        & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false
        $deletes = @($state.Calls | Where-Object { $_ -contains 'delete' })
        Assert-True ($deletes.Count -eq 1 -and $deletes[0] -contains 'namespace' -and
            $deletes[0] -contains 'azldemo-workload' -and $state.Namespace -eq '') 'LoadBalancer cleanup did not remove only the demo namespace.'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'wait' }).Count -eq 0 -and
            $state.AzCalls.Count -eq 0) 'Cleanup attempted allocation or infrastructure changes.'
    }
    Invoke-Case 'Invalid Service type is rejected before Kubernetes access' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'NodePort'`n    KubeContext ="))
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Deploy } 'KubernetesServiceType must be'
        Assert-True ($state.Calls.Count -eq 0) 'Invalid Service type contacted Kubernetes.'
    }
    Invoke-Case 'Namespace cleanup remains available with an invalid Service setting' {
        Set-Content $configPath -Value ($template.Replace("    KubeContext =", "    KubernetesServiceType = 'invalid'`n    KubeContext ="))
        & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false
        Assert-True ($state.Namespace -eq '') 'Invalid Service setting blocked cleanup.'
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'wait' }).Count -eq 0) 'Cleanup waited for a new address.'
    }
    Invoke-Case 'Kubernetes requires image from configured local registry' {
        Set-Content $configPath -Value ($template.Replace("ContainerImage = 'registry.lab.example:5000/", "ContainerImage = 'docker.io/"))
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Deploy -Confirm:$false } 'configured local registry'
    }
    Invoke-Case 'Kubernetes scales and verifies exact requested availability' {
        $state.Replicas = 3
        $state.Available = 3
        & $kubernetes -ConfigPath $configPath -Action Scale -Replicas 3 -Confirm:$false
        Assert-True (@($state.Calls | Where-Object { $_ -contains '--replicas=3' }).Count -eq 1) 'Wrong scale command.'
    }
    Invoke-Case 'Kubernetes fails when available replicas differ' {
        $state.Replicas = 3
        $state.Available = 2
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Scale -Replicas 3 -Confirm:$false } 'Verification failed'
    }
    Invoke-Case 'Kubernetes removes only its owned namespace and waits' {
        & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false
        $deletes = @($state.Calls | Where-Object { $_ -contains 'delete' })
        Assert-True ($deletes.Count -eq 1 -and $deletes[0] -contains 'azldemo-workload' -and
            $deletes[0] -contains '--wait=true') 'Wrong namespace cleanup command.'
        Assert-True ($state.Namespace -eq '' -and $state.AzCalls.Count -eq 0 -and
            $state.Writes.Count -eq 0) 'Cleanup changed AKS infrastructure or left the namespace.'
    }
    Invoke-Case 'Kubernetes cleanup is idempotent when the namespace is absent' {
        $state.Namespace = ''
        & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'delete' }).Count -eq 0) 'Absent namespace caused a deletion.'
    }
    Invoke-Case 'Kubernetes cleanup fails explicitly if the namespace remains' {
        $state.NamespaceDeleteStuck = $true
        Assert-Throws { & $kubernetes -ConfigPath $configPath -Action Remove -Confirm:$false } 'demo namespace still exists'
    }
    Invoke-Case 'Kubernetes cleanup WhatIf never deletes the namespace' {
        & $kubernetes -ConfigPath $configPath -Action Remove -WhatIf
        Assert-True (@($state.Calls | Where-Object { $_ -contains 'delete' }).Count -eq 0) 'Cleanup WhatIf deleted the namespace.'
    }
    Invoke-Case 'BGInfo installation and per-user wallpaper updates pass isolated regression tests' {
        & (Join-Path $PSScriptRoot 'Test-BGInfo.ps1')
    }
    $results | Format-Table -AutoSize -Wrap
    $failures = @($results | Where-Object Result -NE 'PASS')
    if ($failures.Count -gt 0) { throw "$($failures.Count) of $($results.Count) workshop tests failed." }
    Write-Host "PASS: $($results.Count) repository tests. No Azure, Hyper-V or Kubernetes services were contacted."
}
finally {
    Remove-Item -LiteralPath $configPath, $kubePath -Force -ErrorAction Stop
    Remove-Item -LiteralPath $temporary -Force -ErrorAction Stop
}
