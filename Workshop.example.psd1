@{
    # Public Azure comparison and LocalBox Bicep deployment context.
    TenantId = 'REPLACE-WITH-ENTRA-TENANT-GUID'
    SubscriptionId = 'REPLACE-WITH-AZURE-SUBSCRIPTION-GUID'
    LocalBoxResourceGroup = 'REPLACE-WITH-EXISTING-LOCALBOX-RG'
    DemoResourceGroup = 'rg-azldemo-workshop'
    Location = 'westeurope' # Sandbox RG/storage location, not necessarily the Azure Local region.
    ReaderGroupObjectId = 'REPLACE-WITH-ENTRA-GROUP-OBJECT-GUID'
    ContributorGroupObjectId = 'REPLACE-WITH-ENTRA-GROUP-OBJECT-GUID'

    # CLI target for Azure Local VM/AKS/network management. Never auto-switches clouds.
    # LocalBox: public ARM stands in for the disconnected control plane.
    # Real disconnected deployment: use its registered custom cloud, local ARM
    # endpoint, tenant and workload subscription. Changing this does NOT deploy it.
    ControlPlane = @{
        Mode = 'LocalBoxConnected' # Or 'Disconnected'
        CloudName = 'AzureCloud'
        ResourceManagerEndpoint = 'https://management.azure.com/'
        TenantId = 'REPLACE-WITH-ENTRA-TENANT-GUID'
        SubscriptionId = 'REPLACE-WITH-AZURE-SUBSCRIPTION-GUID'
        ResourceGroup = 'rg-azldemo-workshop'
        # Set true only after verifying release >= 2604 for graceful VM stop.
        GracefulStopSupported = $false
    }
    DemoGuestAddress = 'REPLACE-WITH-LOCAL-GUEST-IP-OR-DNS'
    DemoGuestPort = 80

    # ONE Arc-managed VM for creation, Bicep automation, lifecycle and AD join.
    # This Bicep wrapper targets public ARM in LocalBox; shared assets stay outside the demo RG.
    BicepVM = @{
        Name = 'azldemo-bicep'
        Location = 'REPLACE-WITH-AZURE-LOCAL-ARM-REGION'
        ComputerName = 'azlbicep01'
        AdminUsername = 'workshopadmin'
        CustomLocationId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.ExtendedLocation/customLocations/REPLACE'
        ImageId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.AzureStackHCI/galleryImages/REPLACE'
        LogicalNetworkId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.AzureStackHCI/logicalNetworks/REPLACE'
        StoragePathId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.AzureStackHCI/storageContainers/REPLACE'
        # Local AD DNS servers reachable from the VM's logical network.
        DnsServers = @('REPLACE-WITH-LOCAL-AD-DNS-IP')
    }
    DomainJoin = @{
        # Used by Deploy-BicepVM.ps1 -JoinDomain; passwords are secure runtime parameters.
        DomainName = 'REPLACE-WITH-LOCAL-AD-DNS-DOMAIN'
        OUPath = 'OU=Workshop,DC=REPLACE,DC=local'
        Username = 'REPLACE-WITH-DOMAIN\joiner'
        # Optional legacy guest workflow/verification only; extension deployment does not use WinRM.
        GuestConnectionUri = 'https://azlbicep01.lab.example:5986/wsman'
        # No passwords here. Scripts prompt or accept PSCredential parameters.
    }

    AKS = @{
        # Dedicated disposable cluster in ControlPlane.ResourceGroup, NOT LocalBox's system cluster.
        Name = 'azldemo-aks'
        CustomLocationId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.ExtendedLocation/customLocations/REPLACE'
        LogicalNetworkId = '/subscriptions/REPLACE/resourceGroups/REPLACE/providers/Microsoft.AzureStackHCI/logicalNetworks/REPLACE'
        Location = 'westeurope' # Use the appliance's advertised location when disconnected.
        KubernetesVersion = 'REPLACE-WITH-SUPPORTED-STAGED-VERSION'
        SshPublicKeyPath = 'C:\LocalBox\workshop-aks.pub'
        NodeCount = 1
        NodePoolName = 'REPLACE-WITH-ACTUAL-NODEPOOL-NAME'
        # Used only in LocalBoxConnected mode, never passed for Disconnected.
        EntraAdminGroupObjectId = 'REPLACE-WITH-ENTRA-GROUP-GUID'
    }

    # Existing AKS workload cluster: direct API, not an Arc proxy context.
    KubeconfigPath = 'C:\LocalBox\workshop.kubeconfig'
    KubeContext = 'REPLACE-WITH-EXPLICIT-WORKLOAD-CONTEXT'
    LocalRegistry = 'registry.lab.example:5000'
    # Copy the digest reference printed by Copy-WorkshopImage.ps1.
    ContainerImage = 'registry.lab.example:5000/azldemo/web@sha256:REPLACE-WITH-DIGEST'
}
