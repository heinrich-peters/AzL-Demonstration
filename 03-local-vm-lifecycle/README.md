# 03 - Azure Local-managed VM lifecycle (30 minutes)

## Goal (5 minutes)

Create and manage an **Azure Local VM resource** through the platform's
portal/API/control plane. The backing hypervisor is implementation infrastructure,
not the customer management interface demonstrated here.

In LocalBox, the public portal/ARM is the **online stand-in**. In actual
disconnected operations, administrators use the installed **local** portal/ARM.
Both are Azure Local management workflows; LocalBox does not prove offline
availability of its public management endpoint.

## Provision through the portal (10 minutes)

Use the prerequisite inventory from the
[cluster portal tour](../02a-cluster-portal-tour/README.md); VM images, logical
networks, storage paths and the custom location must already be available.

1. Show the Azure Local instance, custom location, staged Windows image, storage
   path and logical network as managed resources. Explain ownership/use permissions.
2. Choose the **disposable workload RG**, never the LocalBox infrastructure RG.
3. Walk through creating the configured `BicepVM.Name`, Windows computer name,
   local administrator, NIC/logical network, two vCPUs and 4 GiB RAM. Keep the
   shared image/network/storage-path resources outside the disposable RG.
4. For disconnected operations, use the documented portal path **Azure Arc >
   Machines > Add/Create > Create a machine in a connected host environment**.
   That UI wording does not mean public-cloud connectivity. Follow the selected
   release's limitations: NIC creation is CLI-only in the currently documented
   disconnected release; precreate the NIC through its resource provider.
5. Review and show the deployment/provisioning status. Do not show credentials.

**Use one creation path:** for a live Bicep creation demo in section 03a, only
walk through the portal form here without submitting it. Deploy via Bicep, then
return to lifecycle below. Alternatively prestage the VM via Bicep before the
workshop and explain the portal as another client of the same management API.
Do not adopt a portal-created untagged VM merely to bypass script safeguards.

### Recorded portal creation review

This **online LocalBox creation form** shows the custom location, staged image,
storage selection, guest management and NIC count before submission. It is not
proof that creation completed. Its example uses 4 vCPUs / 8 GiB and different
names/tags from the Bicep workshop defaults; follow your validated configuration,
not the screenshot's values.

![Azure Local VM creation summary with image, placement and guest management](../_images/VM%20create%20-%20Summary.png)

For the network form's None/Basic/Advanced NSG choices, see the
[networking screenshots](../04-local-networking/README.md#recorded-network-security-choices).

## Lifecycle through management APIs (10 minutes)

The provided script targets the same tagged VM created by
[Bicep automation](../03a-bicep-automation/README.md):

```powershell
.\03-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Inspect
.\03-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Stop -WhatIf
# Only after confirming release >= 2604 and enabling GracefulStopSupported:
.\03-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Stop
.\03-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Start
```

Show equivalent Start/Stop controls in the appropriate portal, and the VM's
ARM resource ID, provisioning state, hardware profile and power status.
The script uses `az stack-hci-vm` for writes and ARM for status verification.
It checks cloud/endpoint/tenant/subscription, sandbox ID/tags, `kind=HCI` and
the exact VM ID/name/tags. No host credentials, `New-VM`, `Start-VM`, `Stop-VM`,
host VHDX copy, host switch changes or manual resource registration are involved.

Graceful stop is release-dependent: before Azure Local 2604 the API's Stop can
power off the guest. The wrapper refuses Stop until the presenter has confirmed
support in configuration. It never uses `--skip-shutdown`. Start/Restart verifies
the reported Running state; Restart's API completion plus Running is not proof
that a guest application recovered. Use the separate workload probe after boot.

## Acceptance, troubleshooting and reset (5 minutes)

- Portal and CLI show the **same managed VM**, and the bounded status check
  reports the requested power state. The local guest service recovers after boot.
- A completed API request without the requested state is an error, not success.
  Missing management connectivity is not a reason to fall back to host commands.
- For LocalBox show the public endpoint openly. On an appliance, verify the local
  endpoint and use release-supported extensions/APIs; never silently redirect.
- Leave the managed guest running for networking and AD join. Its final deletion
  is through the disposable RG/control plane in section 06, not native VM removal.

Screenshots: managed-resource overview, deployment, ARM ID/scope, status change,
and management endpoint. Do not use Hyper-V Manager as the featured experience.

References:
[disconnected VM management](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm),
[VM lifecycle](https://learn.microsoft.com/en-us/azure/azure-local/manage/manage-arc-virtual-machines).
