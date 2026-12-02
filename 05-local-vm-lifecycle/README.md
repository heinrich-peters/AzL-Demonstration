# 05 - Azure Local-managed VM lifecycle (20 minutes)

## Goal (2 minutes)

Create and manage an **Azure Local VM resource** through the platform's
portal/API/control plane. The backing hypervisor is implementation infrastructure,
not the customer management interface demonstrated here.

In LocalBox, the public portal/ARM is the **online stand-in**. In actual
disconnected operations, administrators use the installed **local** portal/ARM.
Both are Azure Local management workflows; LocalBox does not prove offline
availability of its public management endpoint.

Also connect to the **Windows guest** through **Arc SSH**, using the OpenSSH
extension installed by Bicep in chapter 04. This is a guest-access path,
not VM provisioning or native host access. The public Azure Arc relay
demonstrated here is an **online comparison**, not proof of disconnected access.

## Review the alternative portal provisioning path (3 minutes)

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

## Connect to the Windows guest via SSH (4 minutes)

### Prepare before the workshop

Use only the configured disposable VM, not the LocalBox hosts, DC/router or AKS
nodes. Record its existing settings and any resources created by this preparation.

**Client:**

- Use a Windows client with OpenSSH client (`ssh.exe`, `ssh-keygen.exe`) and the
  approved Azure CLI **`ssh` extension**. Stage these before the workshop.
  The current CLI reference requires the ssh extension **2.0.4 or newer**;
  verify the release-supported version and `az ssh arc --help`.
- For Arc access, authenticate Azure CLI to the configured cloud/tenant/
  subscription. The presenter needs appropriate permissions on the Arc machine
  (documented Owner/Contributor for this workflow); RG Reader alone is not enough.
  Have the subscription operator verify that **`Microsoft.HybridConnectivity`**
  is registered. Do not register/unregister shared providers during the demo.

**Windows guest:**

- Confirm **guest management is enabled and connected**, with Azure Connected
  Machine agent version **1.31 or newer** and working Arc/relay outbound
  connectivity. Bicep now enables guest management whether or not `-JoinDomain`
  is used. An HCI ARM resource alone does not establish a working guest agent
  or Arc SSH readiness.
- In the guest resource's **Extensions** list, verify **`WindowsOpenSSH`**,
  publisher **`Microsoft.Azure.OpenSSH`**, reports **Succeeded** from chapter 04's
  Bicep deployment. Do not install it separately. If it failed, inspect the ARM
  deployment/extension error before continuing.
- Inspect guest firewall policy. Allow only the approved relay path; do not
  expose port 22 publicly or modify shared NSGs. Arc SSH requires neither
  direct client routing to the guest nor internet-facing inbound SSH ports.

On the **guest**, an authorized operator can check in elevated PowerShell:

```powershell
Get-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
Get-Service -Name sshd
```

Expect OpenSSH installed and `sshd` Running.
Here `-Online` means the currently running Windows image, not internet access.
If not ready, have the guest administrator prepare the service using supported
Windows controls. Do not disable domain policy or SSH host key verification as a
workaround. Keep installation/startup changes out of the live four-minute
connection slot.

### SSH through Azure Arc (4 minutes; ONLINE)

On the authenticated client, validate the managed VM target first. The following
Arc example deliberately requires the LocalBox/public-cloud mode:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
if ($c.ControlPlane.Mode -ne 'LocalBoxConnected') {
    throw 'This Arc SSH walkthrough uses the public Azure relay. Use approved local guest access for the disconnected demonstration.'
}
.\05-local-vm-lifecycle\Invoke-AzureLocalVMAction.ps1 -Action Inspect
if (-not $?) { throw 'VM target/context/ownership validation failed. Stop before connecting.' }
$env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL = 'no'
Get-Command ssh, ssh-keygen -ErrorAction Stop
az extension show --name ssh --query version --output tsv
if ($LASTEXITCODE -ne 0) { throw 'Stage the approved Azure CLI ssh extension before connecting.' }
az ssh arc `
    --subscription $c.ControlPlane.SubscriptionId `
    --resource-group $c.ControlPlane.ResourceGroup `
    --name $c.BicepVM.Name `
    --resource-type Microsoft.HybridCompute/machines `
    --local-user $c.BicepVM.AdminUsername
```

**`--name` is the ARM/Arc machine name**
(`azldemo-bicep` by default), not Windows computer name `azlbicep01`.
Review any prompt to enable SSH on the machine's Arc connectivity endpoint at
port 22. The CLI can create/configure **`Microsoft.HybridConnectivity/endpoints/default`**
and **`serviceconfigurations/SSH`** below the machine; this is a scoped
configuration change, not a read-only command. Record these exact IDs if created.
Do not use `--yes` to skip review or change a preexisting endpoint's port blindly.

Verify the guest host key through a trusted channel before accepting it.
Enter the approved **guest local-account** password interactively, or use an
already approved key configuration. Never put passwords in arguments/config or
use the delegated domain joiner as an interactive demo account. In the remote
Windows shell, verify `hostname`/`whoami`, then `exit`. The default Windows SSH
shell may be Command Prompt, not PowerShell. Azure
authorization to establish the connection and Windows guest authentication are
separate. **Windows does not gain Entra SSH sign-in from this command**; the
documented Entra SSH login extension applies to Linux, not this Windows demo.

Arc SSH is not the Kubernetes `az connectedk8s proxy` from chapter 09. This public
Arc relay example is **not proof of offline access**. For actual disconnected
operations, use a remoting path explicitly supported by the installed local
release; this workshop does not demonstrate direct guest SSH.

### Recorded portal and guest SSH session

![Online Azure Local VM overview showing azldemo-bicep Running alongside a Windows guest shell with hostname, whoami and ipconfig](../_images/VM%20-%20operate%20-%20connect%20via%20arc%20ssh.png)

The supplied Arc SSH capture pairs the **online Azure Portal** resource
**`azldemo-bicep`**, **Running** in **`rg-azldemo-workshop`**, with a Windows
guest Command Prompt. `hostname` returns **`azlbicep01`** and `whoami` returns
the **guest local account**, **`azlbicep01\workshopadmin`**; `ipconfig` shows
the recorded guest IP **`192.168.200.3`**. This ties the managed-resource and
guest names together and illustrates separate Azure authorization/guest sign-in.

The connection command and initial host-key check are not visible, so this frame
does not independently verify the exact client command/transport. It also does
not show Entra guest login, a completed stop/start cycle or disconnected access.
Use the validated commands above rather than inferring client settings from the
portal terminal. The
[BGInfo desktop result](../04-bicep-automation/README.md#recorded-bginfo-desktop-result)
shows the same guest name/IP through a separate recorded desktop view.

## Acceptance, troubleshooting and reset (3 minutes)

- Portal and CLI show the **same managed VM**, and the bounded status check
  reports the requested power state. The local guest service recovers after boot.
- A completed API request without the requested state is an error, not success.
  Missing management connectivity is not a reason to fall back to host commands.
- For LocalBox show the public endpoint openly. On an appliance, verify the local
  endpoint and use release-supported extensions/APIs; never silently redirect.
- Verify the SSH shell identifies the configured guest. An Arc
  relay connection does not prove direct network reachability. If SSH fails,
  inspect agent/relay status, endpoint authorization, `sshd` and guest credentials.
  Do not broaden network access or disable security controls.
- Record any new `WindowsOpenSSH` extension, connectivity endpoint/SSH service
  configuration, guest settings and client artifacts. With final VM deletion,
  its guest changes/extension are removed; if retaining the VM, restore only
  demo-specific settings/endpoint changes to the recorded baseline. Follow
  [the explicit final cleanup checklist](../10-scoped-cleanup/README.md#local-and-external-cleanup-checklist).
- Leave the managed guest running for networking and the update comparison.
  AD join/evidence belongs to section 04. Its final deletion
  is through the disposable RG/control plane in section 10, not native VM removal.

Still to capture: the **same Bicep-managed demo VM's** ARM ID/scope and verified
Stopped then Running states. The portal examples above are not that paired
before/after evidence. The new session already covers SSH identity/hostname
and guest IP; optionally add the sanitized connection invocation/host-key
verification without passwords/tokens.
Do not use Hyper-V Manager as the featured experience.

References:
[disconnected VM management](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm),
[VM lifecycle](https://learn.microsoft.com/en-us/azure/azure-local/manage/manage-arc-virtual-machines),
[Azure Local SSH walkthrough](https://learn.microsoft.com/en-us/azure/azure-local/manage/connect-arc-vm-using-ssh),
[Arc SSH prerequisites and endpoint configuration](https://learn.microsoft.com/en-us/azure/azure-arc/servers/ssh-arc-overview),
[az ssh arc reference](https://learn.microsoft.com/en-us/cli/azure/ssh#az-ssh-arc).
