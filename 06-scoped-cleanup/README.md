# 06 - Delete a resource group and everything inside it (20 minutes; ONLINE)

## Explain lifecycle and blast radius (5 minutes)

Delete the **sandbox RG itself**, rather than looping over resources in arbitrary
order. ARM orchestrates deletion of the group's resources and their dependencies.
RG deletion also removes its scoped role assignments and deployment history.
It is not a recycle bin or a backup strategy.

This demonstration uses the public-Azure sandbox from section 01, **not the
LocalBox RG**. Deleting LocalBox's hosting RG could remove your entire lab.
Do not delete an RG containing an Arc-managed production VM either: provider
delete operations may affect the real infrastructure.

If you ran [Bicep automation](../03a-bicep-automation/README.md), the sandbox also
contains its **disposable Arc-managed guest**. Deleting the sandbox intentionally
removes that real nested VM and its NIC/provider-owned disks, not just cloud
metadata. Section 03 uses this same managed VM, not a separate native guest.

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

## Preview, then delete (10 minutes)

Return to the **presenter's** PowerShell process and verify its account/context.
First complete [AKS application cleanup](../05-local-kubernetes/README.md): delete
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
.\06-scoped-cleanup\Remove-WorkshopResourceGroup.ps1 `
    -ConfirmResourceGroupName $c.DemoResourceGroup -WhatIf

# Read the displayed inventory, then execute and accept the confirmation prompt:
.\06-scoped-cleanup\Remove-WorkshopResourceGroup.ps1 `
    -ConfirmResourceGroupName $c.DemoResourceGroup
```

The mandatory confirmation name must exactly match the configured sandbox name.
An existing RG must have both `Workshop=AzureLocalDisconnectedDemo` and
`Purpose=Disposable`. Missing tags cause refusal, not automatic retagging.
Never add those tags to an unknown RG merely to pass this check.

Expect two empty storage accounts plus the Bicep VM resources if section 03a ran.
Shared LocalBox assets must not be in this RG. The inventory is a
management-plane listing; it does not list every blob/child object, secret,
retained backup or soft-deleted record. Review any unexpected resource before
confirming; do not treat resource counts as the complete data inventory.

## Verify and discuss (5 minutes)

The command waits synchronously for ARM deletion and then lists RGs again to
verify that the exact sandbox RG is absent. Any API/deletion/verification failure
is surfaced as an error. Refresh the portal and show that the group and its contained
resources no longer appear. Ask Reader/Contributor to refresh their views too.

If blocked by locks, deny assignments, policy or cross-resource dependencies,
investigate the explicit error. The script does not remove protection, use forced
provider deletion, or retry forever. Do not escalate privileges during the demo.
Long-running deletion may exceed the live slot: use labelled pre-recorded evidence,
but do not announce success until the script has verified completion.

Reset: rerun section 01 to make a fresh RG, then section 02 for fresh scoped role
assignments. AKS namespace cleanup and removal of any demo-only local credential
file are described in its own folder; existing cluster infrastructure/credentials
remain untouched. Remove the managed guest's stale AD computer account only after
confirming its VM is gone, as described in section 03a. Keep the LocalBox Azure RG until the entire lab is no longer needed;
it continues to incur Azure costs while retained.

## Recorded deletion confirmation

![Azure Portal resource group deletion confirmation listing two storage accounts](../_images/RG%20-%20Delete%2001.png)

This **online confirmation dialog** lists the sandbox RG and two storage accounts,
and requires typing the RG name. It is a pre-deletion inventory, **not successful
deletion evidence**. If the Bicep VM/extension or other resources have since been
added, the current inventory will differ: review it again before confirming.
Do not use the screenshot's resource count as a safety check.

Still to capture: current sandbox inventory (including the Bicep VM if used),
`-WhatIf`, successful absence verification and optionally a rehearsed lock failure.
