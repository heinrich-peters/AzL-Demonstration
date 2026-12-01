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
        # Existing shared workload cluster: read-only infrastructure inspection only.
        Name = 'localbox-aks'
        ResourceGroup = 'REPLACE-WITH-AZURE-LOCAL-CLUSTER-RG'
        # Uses ControlPlane.SubscriptionId. Never put this cluster in DemoResourceGroup.
    }

    # See 05-local-kubernetes/README.md: "Find the Kubernetes and image values".
    # Existing AKS workload cluster: direct API by default.
    # Opt in only for an ONLINE LocalBox demo using a running localhost proxy.
    # Not supported with ControlPlane.Mode = 'Disconnected'.
    AllowLocalKubeProxy = $false
    # Path on the computer running these scripts; obtain an approved kubeconfig first.
    KubeconfigPath = 'C:\LocalBox\workshop.kubeconfig'
    # Exact NAME from: kubectl --kubeconfig <path> config get-contexts
    KubeContext = 'REPLACE-WITH-EXPLICIT-WORKLOAD-CONTEXT'
    # Optional browser access through the cluster's existing load-balancer integration.
    # ClusterIP preserves the default. LoadBalancer needs an approved, reachable VIP pool.
    KubernetesServiceType = 'ClusterIP' # Or 'LoadBalancer'; never installs a controller/pool.
    # Existing registry hostname[:port], without https:// or a repository path.
    # Example only: LocalBox/AKS does not automatically provide this registry.
    LocalRegistry = 'registry.lab.example:5000'
    # Approved nginx-compatible Linux image already available in that registry.
    # Use its destination RepoDigest; Copy-WorkshopImage.ps1 is optional operator preparation.
    ContainerImage = 'registry.lab.example:5000/azldemo/web@sha256:REPLACE-WITH-DIGEST'
}
