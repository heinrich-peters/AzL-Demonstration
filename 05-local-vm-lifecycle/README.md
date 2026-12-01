# 05 - Azure Local-managed VM lifecycle (20 minutes)

## Goal (3 minutes)

Create and manage an **Azure Local VM resource** through the platform's
portal/API/control plane. The backing hypervisor is implementation infrastructure,
not the customer management interface demonstrated here.

In LocalBox, the public portal/ARM is the **online stand-in**. In actual
disconnected operations, administrators use the installed **local** portal/ARM.
Both are Azure Local management workflows; LocalBox does not prove offline
availability of its public management endpoint.

## Review the alternative portal provisioning path (5 minutes)

Use the prerequisite inventory from the
[cluster portal tour](../03-cluster-portal-tour/README.md); VM images, logical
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

**Use one creation path:** section 04 already created the demonstration VM with
Bicep. Only review the portal form here without submitting it or creating another
guest. Then inspect and manage that existing VM below. If provisioning was
prestaged, explain the recorded deployment and portal as clients of the same
management API. Do not adopt a portal-created untagged VM merely to bypass
script safeguards.

### Recorded portal creation review

This **online LocalBox creation form** shows the custom location, staged image,
storage selection, guest management and NIC count before submission. It is not
proof that creation completed. Its example uses 4 vCPUs / 8 GiB and different
names/tags from the Bicep workshop defaults; follow your validated configuration,
not the screenshot's values.

![Azure Local VM creation summary with image, placement and guest management](../_images/VM%20create%20-%20Summary.png)

![Azure Local VM sizing form with four CPUs, 8192 MiB and GPU options](../_images/VM%20create%20-%20Sizing.png)

The sizing form records **4 CPUs / 8192 MiB**, not the Bicep template's
2 CPUs / 4096 MiB defaults. GPU is **Unassigned**; the DDA/GPU Partition choices
do not establish that suitable hardware is installed or configured. Do not add a
GPU dependency or change the shared environment to match this form.

For the network form's None/Basic/Advanced NSG choices, see the
[networking screenshots](../06-local-networking/README.md#recorded-network-security-choices).

## Lifecycle through management APIs (8 minutes)

The provided script targets the same tagged VM created by
[Bicep automation](../04-bicep-automation/README.md):

```powershell
.\05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Inspect
.\05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Stop -WhatIf
# Only after confirming release >= 2604 and enabling GracefulStopSupported:
.\05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Stop
.\05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Start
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

### Recorded portal lifecycle controls

![Azure Local VM portal Stop menu showing Shut down and Turn off for a Running Windows 11 guest](../_images/VM%20-%20operate%20-%20shutdown%20options.png)

The Running guest's **Stop** menu distinguishes **Shut down (Recommended)** from
**Turn off**. This records available portal choices, not a completed shutdown or
proof that every release's CLI Stop is graceful. Follow the release guard above.

![Azure Local Windows Server VM shown Stopped with the Start control enabled](../_images/VM%20-%20operate%20-%20start.png)

This second capture shows a **Stopped** Windows Server guest and an enabled
**Start** control. It is not the same image as the Windows 11 guest above, and
neither capture identifies a completed stop/start cycle for the Bicep demo VM.
Use them as UI examples; do not operate those shared/example VMs during the demo.

## Acceptance, troubleshooting and reset (4 minutes)

- Portal and CLI show the **same managed VM**, and the bounded status check
  reports the requested power state. The local guest service recovers after boot.
- A completed API request without the requested state is an error, not success.
  Missing management connectivity is not a reason to fall back to host commands.
- For LocalBox show the public endpoint openly. On an appliance, verify the local
  endpoint and use release-supported extensions/APIs; never silently redirect.
- Leave the managed guest running for networking and the update comparison.
  AD join/evidence belongs to section 04. Its final deletion
  is through the disposable RG/control plane in section 10, not native VM removal.

Still to capture: the **same Bicep-managed demo VM's** ARM ID/scope and verified
Stopped then Running states. The portal examples above are not that paired
before/after evidence. Do not use Hyper-V Manager as the featured experience.

References:
[disconnected VM management](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm),
[VM lifecycle](https://learn.microsoft.com/en-us/azure/azure-local/manage/manage-arc-virtual-machines).
