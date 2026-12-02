# 03 - Azure Local cluster and LocalBox portal tour (20 minutes)

## Goal and preparation

Show **what the platform operator must provide before a VM or AKS deployment**,
and where those resources appear in Azure Portal. This is a read-only tour:
no images, networks, NSGs, infrastructure VMs or clusters are changed.
No additional scripts are required.

Use the presenter's separate admin session, not the sandbox-only RBAC demo user.
Open [Azure Portal](https://portal.azure.com/) in the configured tenant and
subscription. Bookmark the existing Azure Local instance and infrastructure RG.
Portal menu labels vary by release; use the resource list/type if a blade is
absent. Verify the actual configured resources before presenting.

**LocalBox uses public Azure management.** An actual disconnected deployment uses
its installed local portal/ARM; the screenshots here do not establish local
portal feature parity. Do not disconnect the hosting VM to simulate that product.

## 1. Explain the Jumpstart LocalBox layers (3 minutes)

```text
Public Azure subscription
  LocalBox hosting resources: outer Azure VM, disks, VNet, subnet, Azure NSG
    Nested lab inside the hosting VM
      AD / DNS and routing services
      Azure Local cluster: two nested hosts in this workshop
        Shared platform services: resource bridge / custom location
        Prepared SDN and AKS infrastructure (confirm actual deployment)
        Workload VMs and AKS workload clusters

Public portal / ARM -> Azure Local management -> nested workloads
```

Walk from the outer hosting VM to the Azure Local cluster resource. Explain:

- The **outer Azure VM** hosts the simulation; a production Azure Local cluster
  uses on-premises servers. Its Azure VM size is not a nested workload VM size.
- AD/DNS/router services support the lab. They are not disposable application VMs.
- The resource bridge/custom location connects management requests to the
  intended Azure Local deployment. A custom location is not the RG's region.
- An Azure resource visible in the portal is not necessarily running in an
  Azure datacenter: Azure Local VMs and AKS nodes execute on the nested hosts.
- Not every internal VM appears as a customer-managed workload. Never modify
  hidden/system resources to make the inventory resemble the diagram.

**Screenshot to capture:** outer LocalBox VM overview plus a labelled architecture
view identifying the two nested hosts and shared services. Use the
[Jumpstart architecture](https://jumpstart.azure.com/azure_jumpstart_localbox/getting_started)
as a reference, but explain the actual deployed configuration rather than
assuming every Jumpstart option is enabled.

### Recorded view of the nested runtime

![Hyper-V Manager showing nested Azure Local hosts and backing VMs](../_images/VM%20create%20-%20bicep%20result%20in%20Hyper-V.png)

**Architecture evidence only:** this Hyper-V Manager capture shows the two nested
host entries and backing VMs, including the Bicep demo VM and AKS-named guests.
It helps explain where the workloads execute; it is **not the customer management
interface** for this workshop. Do not operate these VMs from Hyper-V Manager.
Names alone do not identify an AKS cluster's role, ownership or health.

<details>
<summary>Recorded AD infrastructure and OU policy context (read-only)</summary>

![Existing Azure Local host and cluster computer objects in the lab AD](../_images/AzL%20in%20AD.png)

The selected infrastructure OU contains host/cluster computer objects and a
deployment user. These are **shared lab dependencies**, not the disposable
Bicep guest. Preserve them during cleanup; the guest's separate OU placement is
shown in [the AD join chapter](../04-bicep-automation/README.md#recorded-guest-computer-placement).

![Group Policy Management showing no directly linked GPOs on the selected infrastructure OU](../_images/AzL%20-%20no%20GPOs.png)

The selected OU's **Linked Group Policy Objects** list is empty. This does
**not** prove that no policies apply: domain/site/parent inheritance and other
effective-policy settings must be checked separately. Do not remove inherited
policies, change GPO links or interpret the filename as an instruction to disable
GPOs for Azure Local.

</details>

## 2. Open the Azure Local cluster resource (3 minutes)

1. Search for **Azure Local**, select the existing cluster
   (`Microsoft.AzureStackHCI/clusters`) and open **Overview**.
2. Show its subscription, infrastructure RG, ARM region, installed solution
   version and reported connection/health status. Explain that status has a
   reporting timestamp; a connected icon alone is not a complete health audit.
3. Open the available machine/server inventory and show the **two cluster
   hosts**, their reported state and capacity. These hosts are not the application
   VM inventory. Show storage/capacity views if exposed by this release.
4. Locate the associated resource bridge and custom location. Open their resource
   IDs and identify the existing custom location used in workshop configuration.
5. Contrast the shared infrastructure RG with the disposable `rg-azldemo-...`
   workload RG. Reader/Contributor assigned only to the latter does not
   automatically grant access to this cluster or permission to use shared assets.

**Screenshots to capture:** cluster overview, host inventory/capacity and custom
location/resource bridge overview. Record the solution release and capture date.

## 3. VM images and storage are provisioning prerequisites (4 minutes)

1. From the cluster's **Resources > VM images** (or the matching image inventory),
   show the **currently configured image list**. Capture this actual list before
   the workshop; do not substitute a generic Marketplace catalogue screenshot.
2. Open the Windows image selected for the demo. Show its name, OS, source,
   provisioning status and resource ID. Explain whether it is a
   `galleryImages` or `marketplaceGalleryImages` resource.
3. Explain that the platform operator must **provide a supported, prepared image
   before VM deployment**. The workshop Bicep template references an existing
   image; it does not download Windows or create an image automatically.
4. For domain join, the Windows guest must support the required agent/bootstrap
   workflow and reach AD/DNS. An available image does not prove a running guest's
   agent or extension connectivity.
5. Show **Storage paths**, the selected existing storage container/path and its
   resource ID. Confirm available capacity for the guest disk and VM configuration.
   Keep the shared image and storage-path resources outside the disposable RG.

**Disconnected comparison:** stage images from an approved **local share** through
the release-supported image workflow, not a public Marketplace download during
the demo. Image versioning, licensing, trust and update preparation remain operator
responsibilities.

### Recorded configured image inventory

![Configured Azure Local VM images with Windows and Ubuntu entries marked Available](../_images/VM%20-%20VM%20images.png)

This is the actual **configured inventory**, not a generic Marketplace search:
Windows 11, Windows Server 2025 and Ubuntu Server 24.04 LTS entries are marked
**Available**. Their source is **Azure Marketplace** in this connected capture;
it does not demonstrate disconnected image import or provide the selected
Windows image's ARM ID/agent-readiness evidence. Still capture its detail page
and the selected storage path, and use your configured supported image.

## 4. Logical networks, NICs and NSGs (4 minutes)

1. Open **Resources > Logical networks** on the Azure Local instance. Select the
   actual demo logical network and show its subnet/address prefix, allocation
   method, IP pool where applicable, gateway, DNS and VLAN where configured.
   Do not assume the deployed network uses an overlay or static allocation.
2. Explain the dependency: **VM -> managed NIC -> logical network**. Show an
   existing workload NIC and its actual logical-network reference.
3. Show the selected logical network's **Network security groups** view and/or
   a workload NIC's associated Azure Local NSG. Inspect existing rules:
   direction, priority, protocol, source/destination, ports and allow/deny.
4. Distinguish three layers: **outer Azure VNet/NSG**, **nested Azure Local
   logical-network/NIC policy**, and **guest OS firewall**. Azure RBAC controls
   management operations; an NSG controls network traffic.
5. If the deployed release supports Azure-managed Local NSGs, verify the required
   SDN/Network Controller setup and supported network/NIC allocation first.
   Do not assume a visible NSG selector means an NSG is associated or enforced.
   If no Local NSG is configured, explicitly show that fact and explain the
   intended design using the prepared screenshots; do not claim isolation.

**Do not create/associate an empty NSG live:** it can deny inbound traffic.
Do not change AD/DNS, routing, management access or shared network policy.
The [networking chapter](../06-local-networking/README.md) later traces the
specific demo VM's NIC/network and tests application reachability.

The [networking inventory captures](../06-local-networking/README.md#recorded-logical-networks-and-managed-nics)
now show logical networks and the demo NIC-to-network mapping. Still capture the
selected network's IP/DNS/gateway details and exact NSG association properties.
The [networking chapter's configured-rule and probe captures](../06-local-networking/README.md#recorded-nsg-rules-and-connectivity-probes)
are distinct from the None/Basic/Advanced creation forms; compare each source
and target carefully before claiming an effective-policy result.

## 5. Machines and AKS: infrastructure versus workloads (4 minutes)

1. Open the cluster's **Virtual machines** inventory. Identify existing managed
   workload VMs and their status; do not start, stop or delete shared lab services.
2. Open **Azure Arc > Machines**, filter to the relevant subscription/RGs and
   compare a managed HCI VM's resource with guest-management status. The Arc
   inventory is not simply a list of the cluster's physical/nested hosts.
3. Open **Kubernetes services / Azure Arc > Kubernetes clusters** as available.
   Select existing **`localbox-aks`** in the Azure Local cluster RG.
   Show its custom location, logical network, Kubernetes version, provisioning
   status and node pools. Verify its resource/provider identity instead of
   inferring "AKS on Azure Local" from its name alone.
4. Separate AKS-enabled infrastructure from an actual workload cluster, and AKS
   control-plane/worker VMs from application pods. They run on Azure Local even
   though LocalBox is managed through public ARM; this is not regular cloud AKS.
5. Explain that [section 09](../09-local-kubernetes/README.md) reuses this workload
   cluster but changes only an isolated application namespace. Do not scale its
   pools or delete the service. If it is unavailable, stop and resolve access/
   health with the operator; no replacement cluster is created by the workshop.

![Azure Local cluster Kubernetes inventory showing existing localbox-aks](../_images/AKS%20-%20AzL%20Overview.png)

**Recorded online cluster inventory:** the Azure Local resource lists
`localbox-aks` as a connected Arc Kubernetes resource. This is the cluster's
Kubernetes inventory blade, not its main host/capacity Overview. The
[AKS chapter](../09-local-kubernetes/README.md#recorded-existing-cluster-and-node-pools)
shows the workload cluster details and existing pool without changing them.

The managed VM inventory below and the linked AKS overview/node-pool captures
are already supplied. The
[VM chapter's newer portal/SSH capture](../05-local-vm-lifecycle/README.md#recorded-portal-and-guest-ssh-session)
also shows the Bicep VM **Running**, its selected Windows image and guest agent
version. These do not replace the missing main Azure Local cluster
health/version, host/capacity, custom-location/resource-bridge and storage-path
detail captures.

![Azure Local managed VM inventory in Azure Portal](../_images/VM%20-%20Overview%20AzL%20in%20AzPortal.png)

**Recorded online VM inventory:** two entries show Running, while the Bicep VM
shows **Accepted**, not confirmed Running. The banner explains that only VMs
created through the Arc resource bridge appear here; this is not a complete host
VM inventory. Refresh and verify current provisioning/power state before any live
lifecycle operation. This capture is not the cluster overview or VM image list.

## Handoff and acceptance (2 minutes)

Before provisioning, point to the existing resources that populate
[workshop configuration](../Workshop.example.psd1):

| Configuration | Evidence from the tour |
| --- | --- |
| `BicepVM.CustomLocationId` | Intended cluster's custom location |
| `BicepVM.Location` | Azure Local ARM registration region, not RG metadata location |
| `BicepVM.ImageId` | Supported, successfully provisioned Windows image |
| `BicepVM.StoragePathId` | Existing storage path with available capacity |
| `BicepVM.LogicalNetworkId` / `DnsServers` | Intended network, guest addressing and reachable AD DNS |
| `AKS.Name` / `ResourceGroup` | Existing localbox-aks in the Azure Local cluster RG; inspect actual placement/network read-only |

- Audience can identify outer hosting resources, cluster hosts, shared platform
  resources, managed guests and Kubernetes workloads without confusing them.
- Missing images, capacity, networks or permissions are explicit provisioning
  blockers, not a reason to fall back to unmanaged Hyper-V creation.
- All screenshots are dated and labelled **LocalBox/public Azure management**.
  Redact sensitive identifiers before sharing; do not capture passwords.
- No shared resources were modified. Continue to
  [Bicep deployment](../04-bicep-automation/README.md), then
  [VM lifecycle](../05-local-vm-lifecycle/README.md).

For the 15-minute short version: architecture/cluster 4, images/storage 4,
network/NSG 3, VM/AKS inventory 3 and prerequisite handoff 1 minute.

## References

- [Jumpstart LocalBox](https://jumpstart.azure.com/azure_jumpstart_localbox)
- [Azure Local VM creation and prerequisites](https://learn.microsoft.com/en-us/azure/azure-local/manage/create-arc-virtual-machines)
- [Create logical networks](https://learn.microsoft.com/en-us/azure/azure-local/manage/create-logical-networks)
- [Azure Local NSG prerequisites and rules](https://learn.microsoft.com/en-us/azure/azure-local/manage/create-network-security-groups)
- [Inspect NSGs and logical-network/NIC associations](https://learn.microsoft.com/en-us/azure/azure-local/manage/manage-network-security-groups)
- [Disconnected VM capabilities and portal limitations](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm)
