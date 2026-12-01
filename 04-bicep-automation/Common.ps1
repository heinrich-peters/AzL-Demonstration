function Assert-BicepVMConfig {
    param([Parameter(Mandatory)][hashtable]$Config, [switch]$Deployment)
    if (-not $Config.ContainsKey('BicepVM') -or $Config.BicepVM -isnot [hashtable]) {
        throw 'Add the BicepVM section from Workshop.example.psd1 to your private configuration.'
    }
    $vm = $Config.BicepVM
    if ($vm.Name -notmatch '^azldemo-[a-zA-Z0-9-]+$' -or
        $vm.ComputerName -notmatch '^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,13}[a-zA-Z0-9])?$' -or
        $vm.ComputerName -match '^\d+$') {
        throw 'Use an azldemo- VM name and a valid Windows computer name of at most 15 characters.'
    }
    if ($vm.AdminUsername -notmatch '^[a-zA-Z][a-zA-Z0-9_-]{0,19}$') {
        throw 'BicepVM.AdminUsername must be a simple local account name, not a domain-qualified name.'
    }
    if ($Deployment) {
        if (-not $vm.ContainsKey('Location') -or $vm.Location -isnot [string] -or
            $vm.Location -notmatch '^[a-z0-9]+$') {
            throw 'Set BicepVM.Location to the Azure Local custom location ARM region, not the sandbox RG location.'
        }
        $subscription = [regex]::Escape($Config.SubscriptionId)
        $prefix = "^/subscriptions/$subscription/resourceGroups/[^/]+/providers/"
        $types = @{
            CustomLocationId = 'Microsoft\.ExtendedLocation/customLocations'
            ImageId = 'Microsoft\.AzureStackHCI/(galleryImages|marketplaceGalleryImages)'
            LogicalNetworkId = 'Microsoft\.AzureStackHCI/logicalNetworks'
            StoragePathId = 'Microsoft\.AzureStackHCI/storageContainers'
        }
        foreach ($key in $types.Keys) {
            if ($vm[$key] -notmatch "$prefix$($types[$key])/[^/]+$") {
                throw "BicepVM.$key must be an existing resource ID of the correct type in the configured subscription."
            }
        }
        if (@($vm.DnsServers).Count -eq 0) { throw 'Set BicepVM.DnsServers to local AD DNS server IPs.' }
        foreach ($address in $vm.DnsServers) {
            $parsed = $null
            if (-not [Net.IPAddress]::TryParse($address, [ref]$parsed)) {
                throw 'BicepVM.DnsServers must contain valid local AD DNS server IPs.'
            }
        }
    }
}

function Assert-DomainJoinConfig {
    param([Parameter(Mandatory)][hashtable]$Config)
    if (-not $Config.ContainsKey('DomainJoin') -or $Config.DomainJoin -isnot [hashtable]) {
        throw 'Add the DomainJoin section from Workshop.example.psd1 to your private configuration.'
    }
    $ad = $Config.DomainJoin
    if ([uri]::CheckHostName($ad.DomainName) -ne [UriHostNameType]::Dns -or
        $ad.DomainName -notlike '*.*') {
        throw 'DomainJoin.DomainName must be the local AD DNS domain name.'
    }
    $domainDn = ($ad.DomainName.Split('.') | ForEach-Object { "DC=$_" }) -join ','
    if (-not $ad.OUPath.StartsWith('OU=', [StringComparison]::OrdinalIgnoreCase) -or
        -not $ad.OUPath.EndsWith(",$domainDn", [StringComparison]::OrdinalIgnoreCase)) {
        throw 'DomainJoin.OUPath must be an OU distinguished name in the configured AD domain.'
    }
    if ($ad.Username -notmatch '^([^\\@\s]+\\[^\\@\s]+|[^\\@\s]+@[^\\@\s]+)$') {
        throw 'DomainJoin.Username must be DOMAIN\joiner or a UPN.'
    }
}
