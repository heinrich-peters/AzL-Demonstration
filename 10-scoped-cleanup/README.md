# 10 - Delete a resource group and everything inside it (15 minutes; ONLINE)

## Explain lifecycle and blast radius (3 minutes)

Delete the **sandbox RG itself**, rather than looping over resources in arbitrary
order. ARM orchestrates deletion of the group's resources and their dependencies.
RG deletion also removes its scoped role assignments and deployment history.
It is not a recycle bin or a backup strategy. **RG absence alone does not mean
the whole workshop is cleaned up**: complete the local/external checklist below.

This demonstration uses the public-Azure sandbox from section 01, **not the
LocalBox RG**. Deleting LocalBox's hosting RG could remove your entire lab.
Do not delete an RG containing an Arc-managed production VM either: provider
delete operations may affect the real infrastructure.

If you ran [Bicep automation](../04-bicep-automation/README.md), the sandbox also
contains its **disposable Arc-managed guest**. Deleting the sandbox intentionally
removes that real nested VM and its NIC/provider-owned disks, not just cloud
metadata. Section 05 uses this same managed VM, not a separate native guest.

Boundaries:

- Deleting a resource deletes its data according to that service's retention/
  soft-delete semantics. Do not use any customer data in this demo.
- References across RGs do not imply shared lifecycle or automatic cleanup.
- External resources, Entra groups/users, AD computer accounts, registry images
  and existing credentials are not removed here. Kubernetes demo objects on
  `localbox-aks` must be removed through their namespace; this cluster is preserved
  and its application objects are not independent ARM resources in the sandbox RG.
- Local disconnected ARM has a similar resource-group concept, but service/
  provider support must be verified there; this is not a live disconnected delete.

## Preview, then delete (8 minutes)

Return to the **presenter's** PowerShell process and verify its account/context.
Confirm [chapter 08's demo Policy assignment and storage probe](../08-azure-policy/README.md#5-reset-and-hand-off-to-kubernetes-3-minutes)
were removed; do not remove inherited or operational policies.
The recorded Policy screenshots use **`rg-azldemo-policy-workshop`**, a separate
RG from the default VM sandbox. If you used that variant, verify its exact
assignment/probe removal separately; the configured sandbox deletion below
cannot remove resources in another RG.
First complete [AKS application cleanup](../09-local-kubernetes/README.md): delete
the workshop-owned `azldemo-workload` namespace and verify absence. Confirm
`localbox-aks` still exists with its existing node pools. **Never delete this
cluster, its workers or its Azure Local cluster RG.**
The cleanup script checks public Azure environment, tenant and subscription,
protects the configured LocalBox RG, requires the sandbox prefix and both
workshop tags, displays inventory, and refuses to auto-remove any locks.
It also protects the configured `AKS.ResourceGroup` even if it has a sandbox-like
name/tags, and refuses deletion of any sandbox containing Kubernetes cluster
resources. These checks do not replace reviewing the full inventory.

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
.\10-scoped-cleanup\Remove-WorkshopResourceGroup.ps1 `
    -ConfirmResourceGroupName $c.DemoResourceGroup -WhatIf

# Read the displayed inventory, then execute and accept the confirmation prompt:
.\10-scoped-cleanup\Remove-WorkshopResourceGroup.ps1 `
    -ConfirmResourceGroupName $c.DemoResourceGroup
```

The mandatory confirmation name must exactly match the configured sandbox name.
An existing RG must have both `Workshop=AzureLocalDisconnectedDemo` and
`Purpose=Disposable`. Missing tags cause refusal, not automatic retagging.
Never add those tags to an unknown RG merely to pass this check.

Expect two empty storage accounts plus the Bicep VM resources if section 04 ran.
Shared LocalBox assets must not be in this RG. The inventory is a
management-plane listing; it does not list every blob/child object, secret,
retained backup or soft-deleted record. Review any unexpected resource before
confirming; do not treat resource counts as the complete data inventory.

## Verify and discuss (4 minutes)

The command waits synchronously for ARM deletion and then lists RGs again to
verify that the exact sandbox RG is absent. Any API/deletion/verification failure
is surfaced as an error. Refresh the portal and show that the group and its contained
resources no longer appear. Ask Reader/Contributor to refresh their views too.

If blocked by locks, deny assignments, policy or cross-resource dependencies,
investigate the explicit error. The script does not remove protection, use forced
provider deletion, or retry forever. Do not escalate privileges during the demo.
Long-running deletion may exceed the live slot: use labelled pre-recorded evidence,
but do not announce success until the script has verified completion.

Before declaring cleanup complete, finish the
[local and external resource checklist](#local-and-external-cleanup-checklist).
These operator tasks can outlast the live 15-minute RG demonstration.

Reset: rerun section 01 to make a fresh RG, then section 02 for fresh scoped role
assignments. AKS namespace cleanup and removal of any demo-only local credential
file are described in its own folder; existing cluster infrastructure/credentials
remain untouched. Remove the managed guest's stale AD computer account only after
confirming its VM is gone, as described in section 04. Keep the LocalBox Azure RG until the entire lab is no longer needed;
it continues to incur Azure costs while retained.

## Local and external cleanup checklist

Use the **actual configuration and recorded creation evidence**, not screenshot
names or a prefix-wide search/delete. Before deleting the RG, record the VM/NIC/
disk IDs, guest AD object GUID and DNS name/IP, optional load-balancer allocation,
and any demo-only files/images/identities created during preparation. Record
identifiers, not credentials. If an item was preexisting/reused, preserve it and
undo only the demo's recorded changes.

Resolve the main targets from the private configuration:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
[pscustomobject]@{
    SandboxRG              = $c.DemoResourceGroup
    ManagedVM              = $c.BicepVM.Name
    ManagedNIC             = "$($c.BicepVM.Name)-nic"
    ADComputerName         = $c.BicepVM.ComputerName
    ADComputerSamAccount   = "$($c.BicepVM.ComputerName)`$"
    ExpectedADComputerDN   = "CN=$($c.BicepVM.ComputerName),$($c.DomainJoin.OUPath)"
    ADDomain               = $c.DomainJoin.DomainName
    GuestAddressToCheck    = $c.DemoGuestAddress
    KubeconfigToReview     = $c.KubeconfigPath
    ReaderGroupObjectId    = $c.ReaderGroupObjectId
    ContributorGroupObjectId = $c.ContributorGroupObjectId
    ConfiguredImage        = $c.ContainerImage
} | Format-List
```

The AD name comes from **`BicepVM.ComputerName`**, not `BicepVM.Name`.
With the example configuration, these are **`azlbicep01`** versus
**`azldemo-bicep`**. The expected computer object is
`CN=azlbicep01,<DomainJoin.OUPath>` with sAMAccountName **`azlbicep01$`**.
Use your configured domain/OU, not the example's placeholder domain.

### A. Automated deletions that still need verification

| Target | Cleanup and verification |
| --- | --- |
| Kubernetes namespace **`azldemo-workload`** | Run chapter 09 Remove before stopping the proxy. Verify namespace absence with a successful API call; shared `localbox-aks` and its node pools must remain |
| Namespace contents | Namespace deletion includes Deployment/Service **`web`**, ConfigMap **`web-content`**, generated `web-*` ReplicaSets/pods, optional Secret **`registry-pull`**, and the namespace's default service account/pull-secret patch. A manually selected NodePort is released with the Service |
| Optional LoadBalancer VIP | Record the actual `web` Service ingress IP/hostname/allocation before Remove. The existing controller should release its per-Service VIP/backend allocation. Have the operator verify release in that controller/pool; namespace absence alone is not independent proof of external release |
| Sandbox RG **`DemoResourceGroup`** | Run the guarded RG cleanup above and verify exact RG absence |
| Managed VM **`BicepVM.Name`**, instance **`default`**, NIC **`<BicepVM.Name>-nic`**, extension **`domainJoinExtension`** | RG/provider deletion should remove the actual Azure Local guest and its provider-owned disks. Verify absence in Azure Local managed VM/NIC inventory and have the platform operator check the recorded backing disk/IP allocations if necessary. Do not delete the shared storage path/image or remove VHDX files/backing VMs manually |
| Bicep-deployed guest extension **`WindowsOpenSSH`** and optional Arc SSH resources **`<machine-ID>/providers/Microsoft.HybridConnectivity/endpoints/default`**, **`.../serviceconfigurations/SSH`** | The extension is deployed in chapter 04; record whether connectivity resources existed before chapter 05. Final machine/RG deletion should remove the machine-scoped resources; verify no recorded demo endpoint remains. If the guest is retained, have the operator remove only the demo-created SSH service configuration/extension and restore its settings; preserve a preexisting/shared endpoint and any other services using it |
| Policy assignment **`azldemo-require-policy-tag`** and the recorded storage probe (recommended **`azldemopol...`**; screenshot example **`sa2work`**) | Complete chapter 08's exact-ID cleanup in the actual Policy scope and verify both absent. The screenshots use the separate **`rg-azldemo-policy-workshop`** RG; deleting the VM sandbox does not clean it. Do not infer ownership/assignment ID from screenshot names, delete every resource matching a prefix, or remove required tags as an uninstall step |

If a controller/provider leaves an allocation or disk behind, treat it as
**unresolved cleanup**. Give the operator its exact recorded ID for supported
cleanup; do not remove finalizers, shared pool entries or host files to force
a success result.

### B. AD computer object: manual, after the VM is gone

The RG/domain-join extension does **not** delete the AD DS computer object.
Only after verifying the managed guest is deleted and will not be restarted:

1. On a domain-connected AD administration machine, open **Active Directory Users
   and Computers** against `DomainJoin.DomainName`.
2. Navigate to the exact **`DomainJoin.OUPath`** and inspect the computer named
   **`BicepVM.ComputerName`** (`azlbicep01` with the defaults).
3. Match its distinguished name and **object GUID** to the join/rehearsal record.
   Record its actual `dNSHostName` before deletion for DNS cleanup. If the
   account existed before the demo or was reused, **do not delete it**; have the
   AD owner restore only documented demo-specific changes. Do not delete an
   account merely because its name matches.
4. If it is confirmed newly created solely for the deleted demo VM, delete
   **only that computer object**. Refresh the exact OU and verify its absence.
   AD access/replication errors are not evidence of deletion.

An AD admin can alternatively inspect and preview deletion with RSAT
PowerShell; run this on the AD-connected administration machine, not necessarily
the workshop client:

```powershell
$c = Import-PowerShellDataFile '<path-to-approved-workshop-config>'
Import-Module ActiveDirectory -ErrorAction Stop
$expectedDN = "CN=$($c.BicepVM.ComputerName),$($c.DomainJoin.OUPath)"
$computer = Get-ADComputer -Identity $expectedDN -Server $c.DomainJoin.DomainName `
    -Properties dNSHostName -ErrorAction Stop
$computer | Select-Object Name, DistinguishedName, ObjectGUID, DNSHostName, SamAccountName
# Confirm the recorded GUID, demo-only ownership and VM deletion before proceeding:
Remove-ADComputer -Identity $computer.ObjectGUID -Server $c.DomainJoin.DomainName -WhatIf
# Execute only after the preview has been reviewed:
Remove-ADComputer -Identity $computer.ObjectGUID -Server $c.DomainJoin.DomainName -Confirm
```

Use the approved admin session/delegation; the domain joiner is not assumed to
have deletion permission. Verify the GUID/object is absent on the selected DC
and allow normal replication. No automated AD access is added to the RG script,
because the workshop shell may be outside the AD network.

### C. Remaining manual targets, if created for this demo

| Exact target to identify | Required manual action / completion evidence |
| --- | --- |
| Guest **A/AAAA record** for the recorded AD `dNSHostName`, and **PTR record** for its recorded guest IP | In the authoritative DNS server/zone, match name **and** IP to the deleted guest. Remove only stale demo-owned records and verify absence. Use the actual record/suffix: `GuestConnectionUri` can be a different alias, and `DemoGuestAddress` can be an IP. Do not delete shared aliases, AD SRV records, whole zones or a record/IP now used by another machine |
| Any separately created alias for **`GuestConnectionUri`** / **`DemoGuestAddress`** | Remove that exact recorded demo-only CNAME/A/AAAA entry, if one was manually created; preserve preexisting names |
| Guest's recorded **DHCP reservation/lease** or manually reserved IP | Have the network owner release only the demo-created reservation/allocation after VM deletion. Preserve shared DHCP scopes, Azure Local logical networks and their pools; provider-managed addresses must be released through their provider |
| Local proxy and port-forward sessions started for this workshop | After Kubernetes cleanup/verification, use **Ctrl+C** in their own terminals. Leave shared/preexisting sessions running; do not kill processes by name |
| Chapter 05 **SSH sessions and Arc SSH connection** | Exit SSH and terminate only the demo connection if still running. This is separate from the chapter 09 Kubernetes proxy |
| Chapter 05 guest **`sshd`** startup/running state, **`sshd_config`** authentication and guest firewall settings | They disappear with the deleted guest. If retaining it, restore only changes made for this demo from the recorded baseline; do not stop an existing operational SSH service, remove preinstalled OpenSSH or change shared domain policies |
| Chapter 04 **`configureBGInfo`** extension, **`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run\AzLDemoBGInfo`**, **`C:\Program Files\AzLDemo\BGInfo`** and each demo user's **`%LOCALAPPDATA%\AzLDemo\BGInfo`** | They disappear with VM deletion. If retaining the guest, remove only that demo-created startup value, stop any active demo BGInfo updater, and have each affected user restore their intended wallpaper before removing their generated bitmap/logs. Remove the owned install directory only after checking its **`.azldemo-bginfo`** marker. Removing the Custom Script Extension alone does not uninstall BGInfo or revert wallpaper. Preserve other startup values, unrelated BGInfo installations, user settings and shared wallpaper GPOs |
| Demo-only SSH **known_hosts** entry and optional key/SSH config files | Record the actual target/fingerprint and file paths if the tools create them; remove only newly created demo-specific entries/files after use. Preserve shared SSH keys/configuration and other host fingerprints. A reusable Azure CLI proxy binary/cache (normally **`.clientsshproxy`** in the client home) is not automatically demo-owned; do not delete the whole shared cache |
| Dedicated kubeconfig **`KubeconfigPath`**, example **`C:\LocalBox\workshop.kubeconfig`** | Remove only the confirmed demo-created file with `Remove-Item -LiteralPath '<exact-recorded-file>'`. Also remove separately created troubleshooting copies such as **`C:\LocalBox\workshop-direct.kubeconfig`** and **`C:\LocalBox\workshop-proxy-current.kubeconfig`**, if created. Preserve any preexisting/shared kubeconfig |
| Any demo-only context/cluster/user entries added to a default kubeconfig | The documented proxy commands use a separate file. If earlier commands changed a shared/default file, have its owner remove only the recorded new entries after checking other contexts do not reference them. Do not delete the entire default file or restore an old backup over unrelated changes |
| Optional mirrored registry tag **`<LocalRegistry>/azldemo/web:workshop`**, its recorded destination digest and any other separately staged demo-only repository/tag | The image-copy helper does not undo its push. Ask the registry operator to remove only demo-owned content and verify the tag is absent. Do not delete a digest still referenced by shared tags/workloads, a shared registry/repository, or the public nginx source image |
| Optional preparation-client Docker images identified by their recorded source/destination references | If pulled solely for preparation, remove only unused demo-specific local references through Docker. Do not prune all images/volumes or remove images directly from shared AKS nodes; shared runtime caches are not workshop-owned resources |
| Entra Reader/Contributor groups identified by **`ReaderGroupObjectId`** and **`ContributorGroupObjectId`**; demo user's recorded object ID | Deactivate demo-user PIM activations; an authorized identity admin removes demo-only eligible memberships/configuration, groups and user if created solely for this workshop. RG deletion only removes RG-scoped Azure role assignments. Preserve all reused identities and unrelated memberships; verify by object ID, not display name |
| Optional Update Manager maintenance configuration, schedule assignment, patch extension or changed assessment setting | Chapter 07 is read-only and creates none. If separately rehearsed, record each exact resource ID/extension name and restore/remove only demo-created settings through supported management. Do not remove operational schedules or shared agents |
| Optional client hosts entries, firewall rules or imported certificates created during manual preparation | Restore only recorded demo-specific entries/rule names/certificate thumbprints after their last use. None are created by the workshop scripts. Do not remove a shared lab CA, trust store, firewall policy or host configuration |
| Private credentials/configuration copies and sessions | After all verification, close credential-holding PowerShell/browser sessions; remove demo-only credential exports/backups if any were created outside the documented workflow. Never export `$localAdmin`/`$joiner`, include secrets in screenshots, or delete shared Azure CLI/Docker credential stores as a blanket cleanup |

### D. Explicitly preserve

Keep the LocalBox hosting RG/outer VM, Azure Local hosts, AD domain/DC/DNS
infrastructure, **`DomainJoin.OUPath`**, **`DomainJoin.Username`** (joiner),
shared GPOs, staged VM image, custom location/resource bridge, storage path,
logical networks/NSGs, **`localbox-aks`**, node pools, shared registry, controller/
address pools, preexisting credentials/identities, subscription resource-provider
registrations (including **`Microsoft.HybridConnectivity`**) and all unrelated workloads.
Do not delete an OU, joiner or GPO to clean up one demo computer account.

Cleanup is complete only when each applicable row is verified absent/released
or restored to its recorded baseline. Mark unused items **not created**, not
silently successful. Record any unresolved item with its exact ID and responsible
operator; do not describe the whole environment as clean while such items remain.

## Recorded deletion confirmation

![Azure Portal resource group deletion confirmation listing two storage accounts](../_images/RG%20-%20Delete%2001.png)

This **online confirmation dialog** lists the sandbox RG and two storage accounts,
and requires typing the RG name. It is a pre-deletion inventory, **not successful
deletion evidence**. If the Bicep VM/extension or other resources have since been
added, the current inventory will differ: review it again before confirming.
Do not use the screenshot's resource count as a safety check.

Still to capture: current sandbox inventory (including the Bicep VM if used),
`-WhatIf`, successful absence verification and optionally a rehearsed lock failure.
