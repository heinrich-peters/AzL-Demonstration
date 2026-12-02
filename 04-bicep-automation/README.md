# 04 - Azure Local IaC and guest AD configuration (25 minutes)

## One VM, one control-plane management model (4 minutes)

[main.bicep](main.bicep) creates an **Azure Local-managed VM**, its managed NIC
and HCI machine/VM-instance resources, enables guest management and deploys the
**`WindowsOpenSSH`** Arc machine extension. A Bicep-declared Custom Script Extension
also installs **BGInfo** and registers a per-user desktop refresh at every
interactive logon. It references an existing Azure Local image,
logical network, storage path and custom location. It does not create an Azure
IaaS VM or call native Hyper-V commands.

The portal walkthrough in section 05 and this Bicep template are **alternative
clients for the same management API**. Use Bicep for the actual creation, then
use section 05's portal/CLI lifecycle on that same resource.

For LocalBox the provided Az PowerShell deployment wrapper uses **public ARM**.
This is the online stand-in for the production disconnected operating model,
not a requirement to use public Azure in production. A real disconnected
installation provides **local ARM/resource providers** for VM provisioning.
Compile IaC locally, then use its supported local deployment API/toolchain and
the release's supported resource schemas. The wrapper deliberately refuses
`Disconnected` mode rather than silently sending a local demo to public ARM.

## Prepare before the workshop

- Complete the tagged disposable sandbox in section 01 for LocalBox. Set both
  public-Azure config and `ControlPlane` to that same workload subscription/RG.
  CLI and Az PowerShell contexts are independent and must both be explicit.
- Stage a standalone `bicep` executable on PATH plus Az.Accounts/Az.Resources.
  The VS Code extension alone does not provide the executable used by this script.
  Follow the [Windows installation commands and prerequisite check](../00-readiness/README.md#install-the-bicep-client-prerequisites-windows--localbox).
  Run readiness with `-SkipVM -SkipKubernetes` before creating the RG; it checks
  these tools and compiles the template without deploying.
- Set `BicepVM` in [configuration](../Workshop.example.psd1): managed name,
  Azure Local ARM region (`BicepVM.Location`), Windows computer name,
  local administrator username and full resource IDs.
  **No hostnames, Hyper-V GUIDs, VHDX-copy paths or host credentials are required.**
- Stage a supported generalized **x64 Windows image with Desktop Experience**
  through Azure Local image management. BGInfo needs a desktop; Server Core is
  rejected explicitly by the installer.
  It must support unattended first boot and the Azure Local VM configuration
  agent. Configure local AD DNS servers in `BicepVM.DnsServers`; ensure the
  logical network has available IPs and routing to AD. The VM uses 2 vCPUs / 4 GiB.
- Keep shared image/network/custom-location/storage-path assets outside the
  disposable RG and on the same Azure Local instance. Delegate the required
  use/read permissions across resource scopes.
- Guest management is always enabled (`provisionVMAgent=true`) because the template
  installs **`Microsoft.Azure.OpenSSH/WindowsOpenSSH`**, handler **`3.0.1.0`**
  with minor-version upgrades allowed, as an Arc machine extension. Stage/rehearse
  the connected guest agent and extension delivery before the workshop.
  No separate portal installation or extension-install command is required.
- With `-JoinDomain`, the template also deploys
  `Microsoft.Compute/JsonADDomainExtension`. Without that switch, it still enables
  guest management and installs OpenSSH, but does not join AD.
- For BGInfo, allow the guest's deployment-time HTTPS download from
  **`https://download.sysinternals.com/files/BGInfo.zip`** and normal Microsoft
  code-signing certificate validation. This is the chosen **connected LocalBox**
  installation source, not a disconnected package-delivery demonstration.
  Login refreshes use only the installed files and need no public download.
- Before joining, have the AD operator record whether `BicepVM.ComputerName`
  already exists in `DomainJoin.OUPath`, including any preexisting object GUID
  and DNS records. After joining, record the actual computer GUID/DNS name/IP.
  This distinguishes a demo-created object from a reused account during manual
  cleanup; it does not require the workshop client to have direct AD access.

### Resource region versus RG location

The top-level `Location` controls the sandbox RG/storage examples.
**`BicepVM.Location` controls the Azure Local NIC and HCI machine resources**.
The RG's metadata location does not determine where its resources must be created.
For example, an RG in `swedencentral` can contain Azure Local resources registered
in `westeurope`; do not move or recreate the RG to fix this deployment error.

Find the Azure Local custom location's ARM region using your explicitly selected
CLI context:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
az resource show --ids $c.BicepVM.CustomLocationId --query location --output tsv
```

Set that returned region in `BicepVM.Location` in your private configuration.
Check that the referenced image, logical network and storage path belong to the
same Azure Local deployment/region. Do not choose an arbitrary region from the
error's supported-region list: use the region of your existing Azure Local assets.
This is an ARM registration region, not the physical location of the hosts.
Then rerun ARM Preview before Deploy; a failed deployment may have left resources
behind. The wrapper retains its ownership checks and incremental deployment mode.

## Bicep creation (8 minutes)

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
Disable-AzContextAutosave -Scope Process
Connect-AzAccount -Tenant $c.TenantId -Subscription $c.SubscriptionId -Scope Process
$localAdmin = Get-Credential -UserName $c.BicepVM.AdminUsername -Message 'New Windows VM local administrator'
$joiner = Get-Credential -UserName $c.DomainJoin.Username -Message 'Delegated AD joiner'

# Script preview: no deployment, password prompt or compilation:
.\04-bicep-automation\Deploy-BicepVM.ps1 -Action Deploy -JoinDomain -WhatIf
# Actual ONLINE ARM what-if and incremental deployment in LocalBox:
.\04-bicep-automation\Deploy-BicepVM.ps1 -Action Preview -JoinDomain `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
.\04-bicep-automation\Deploy-BicepVM.ps1 -Action Deploy -JoinDomain `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
```

Walk through parameters, references/dependencies, secure inputs and outputs.
The password is `@secure()` in Bicep and a runtime `SecureString` in PowerShell.
No plaintext password file or CLI argument is used. Deployment mode is
**Incremental**, not Complete. Foreign/untagged name collisions are rejected.
Review the actual ARM what-if before every rerun. A successful ARM deployment
is not proof of guest application readiness or domain membership.
Omit `-JoinDomain` and `-DomainCredential` for a workgroup-only VM deployment.
OpenSSH and BGInfo are included in both deployment paths. The dependency order is
**VM instance -> WindowsOpenSSH -> configureBGInfo -> optional domain join**,
so the domain-join reboot cannot interrupt either installation.
Review **`WindowsOpenSSH`** and **`configureBGInfo`** in ARM what-if and verify
their provisioning states are **Succeeded** in the machine's **Extensions** list.
The [Arc SSH walkthrough](../05-local-vm-lifecycle/README.md#connect-to-the-windows-guest-via-ssh-4-minutes)
uses this extension; installing it alone does not establish an Arc relay connection.

### BGInfo installation and every-login refresh

[main.bicep](main.bicep) embeds [Install-BGInfo.ps1](Install-BGInfo.ps1) into the
**`configureBGInfo`** extension, publisher **`Microsoft.Compute`**, type
**`CustomScriptExtension`**, handler **`1.10`**. There is no separate install
command, script-hosting endpoint or download of our PowerShell code.
The installer runs in the guest as SYSTEM, verifies the downloaded x64 binary's
**valid Microsoft Authenticode signature**, and installs into
**`C:\Program Files\AzLDemo\BGInfo`** on a default Windows installation.

It creates the machine-wide startup value
**`HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run\AzLDemoBGInfo`**.
At each subsequent **interactive Windows desktop logon**, including local and
domain users, Windows runs **`Update-BGInfo.ps1` as that user**, without elevation.
The updater invokes BGInfo with **`/timer:0`** to apply current default system
information to the desktop background and exits. It does not merely display a
popup, and it does not try to change a user's wallpaper from SYSTEM/session 0.
Temporary bitmap output and logs use the user's
**`%LOCALAPPDATA%\AzLDemo\BGInfo`** directory, not the protected install directory.

**Acceptance on the demo guest:**

1. After deployment/reboot, sign in to a guest **desktop** and allow Windows
   startup processing to complete. Confirm the background shows that guest's
   computer name and current system information.
2. Check **`%LOCALAPPDATA%\AzLDemo\BGInfo\Update-BGInfo.log`** for a new timestamp
   and `Updated <bitmap-path>` entry. The updater checks BGInfo exit status,
   its error log and that the configured desktop bitmap was freshly written.
3. Sign out and sign in again; confirm the log gains a fresh update. Repeat
   with an approved **non-administrator** desktop account to verify all-user
   coverage and that each profile has its own output/log directory.
4. An SSH, service or network-only logon does **not** start Explorer's desktop
   startup entries. SSH success is not evidence that the wallpaper was applied.
   The installer does not change an already-open desktop; sign out/in to test.

Failures are recorded in **`Update-BGInfo.log`** and, when BGInfo reports one,
**`BGInfo-errors.log`** in that same per-user directory. Do not hide errors using
`/silent`. If startup/script policy or an enforced wallpaper GPO prevents the
refresh, resolve that specific policy with its owner; do not disable shared GPOs.
The logon PowerShell process uses `RemoteSigned`; higher-priority execution
policies still apply. Use the default BGInfo per-user layout for this fresh VM;
custom `.bgi` layouts are not deployed.

Reinstallation updates the same owned files/startup value rather than adding
duplicates. The installer refuses a preexisting install directory without its
**`.azldemo-bginfo`** ownership marker. Keep the installation files protected by
the normal Program Files permissions. Removing the Custom Script Extension
alone does **not** undo the installed files or startup entry.

### Recorded BGInfo desktop result

![Windows Server 2025 desktop with BGInfo displaying AZLBICEP01 and current guest information](../_images/VM%20create%20-%20RDP%20result%20incl.%20BGinfo.png)

The supplied **2 December 2026** guest-desktop capture shows BGInfo rendered on
**`AZLBICEP01`**, with Windows Server 2025, the recorded guest IP
**`192.168.200.3`**, domain labels and a snapshot timestamp. This is now evidence
of an applied background, not just successful extension provisioning.
The visible remote-desktop connection bar is only the capture method: this does
**not** reintroduce an RDP-over-Arc-SSH walkthrough or establish which remote
transport was used.

A single frame does **not** prove automatic execution at every login,
non-administrator coverage, a healthy AD secure channel or exact OU placement.
Still capture the startup registration and fresh per-user log entries across
two logins, including an approved standard user. Treat the displayed values as
a recorded snapshot, not live monitoring or proof of disconnected deployment.

### Recorded template and deployment evidence

The updated **online deployment Template view** is for **`azldemo-bicep-vm`**
in **`rg-azldemo-workshop`**. Its parameter/resource names are consistent with
this repository's Bicep: secure administrator/domain-join passwords, the
`workshopTags`/`bgInfoInstaller` variables, managed NIC, HCI machine, `default`
VM instance and the **`WindowsOpenSSH`**, **`configureBGInfo`** and
**`domainJoinExtension`** resources. It shows six resource declarations, not a
separately declared disk resource; disk configuration belongs to the VM instance.
Use it to explain the deployed ARM representation of Bicep, not a separate
portal-generated provisioning path. The template view alone does not prove execution.

![Deployed ARM template with secure parameters, managed VM resources and OpenSSH, BGInfo and domain join extensions](../_images/VM%20create%20-%20Template%20%28overview%29.png)

The updated **2 December 2026 online ARM deployment** below reports
**Your deployment is complete**, with **OK** operations for all six resources:
machine **`azldemo-bicep`**, NIC **`azldemo-bicep-nic`**, VM instance **`default`**,
and extensions **`WindowsOpenSSH`**, **`configureBGInfo`** and
**`domainJoinExtension`**. OpenSSH/BGInfo installation evidence is therefore
already supplied. This is recorded deployment evidence, not proof of
present-day guest health, repeated login refresh, secure-channel health or exact
AD OU placement.

![Completed Bicep deployment with OK operations for the VM, NIC, instance and all three guest extensions](../_images/VM%20-%20Bicep%20Deployment%20Success.png)

The wrapper prints the four actual output strings (resource IDs and guest name)
without table truncation, and still returns the original ARM output dictionary
for callers. A `Key / Value` table showing `...` can be PowerShell's abbreviated
display of nested `{type, value}` objects, not empty deployment values.
To inspect an already completed deployment without redeploying:

```powershell
$d = Get-AzResourceGroupDeployment -ResourceGroupName $c.DemoResourceGroup -Name 'azldemo-bicep-vm'
$d.Outputs | ConvertTo-Json -Depth 10
```

Missing or empty expected outputs now cause an explicit error after deployment;
inspect that existing deployment rather than treating this as a failed VM creation.

Continue to [managed VM lifecycle](../05-local-vm-lifecycle/README.md) to inspect
the ARM ID and show API-driven Start/Stop. Do not discover or save a Hyper-V ID.

### Mapping this to actual disconnected operations

The operator supplies the local cloud configuration, trusted CA, workload
subscription, region/location and staged image/network IDs. Use those with
the local portal/CLI/deployment APIs; see
[CLI setup](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-cli)
and [VM workflow](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm).
For example, the **operator-validated** local CLI can submit a compiled ARM
template with `az deployment group create` to its selected local cloud. Secure
parameter injection and exact API/what-if support must be rehearsed for that
release; do not copy public-cloud parameters or put passwords in command history.
The public wrapper is not evidence that this exact template has been tested on
an appliance. No fallback to host-level VM creation is part of this workshop.
In particular, the connected Arc OpenSSH, BGInfo and domain join extension samples are not proof of
disconnected extension support. Validate the specific handler, agent, local
extension delivery and resource API against the appliance release before claiming
the same extension deployment works offline. The public Arc SSH connection in
chapter 05 remains an online LocalBox comparison.
For a real disconnected installation, first provide an approved locally staged
BGInfo package and validate local Custom Script Extension delivery; this public
download installer is not an offline workflow.

## Deployment-time AD join (9 minutes)

The primary path is now the Bicep deployment's `-JoinDomain` switch, based on the
[Microsoft Azure Local VM/domain join quickstart](https://github.com/Azure/azure-quickstart-templates/tree/master/quickstarts/microsoft.azurestackhci/vm-windows-disks-and-adjoin).
It creates `Microsoft.HybridCompute/machines/extensions`, publisher
`Microsoft.Compute`, type `JsonADDomainExtension`, handler `1.3`.
This is **not** an Azure IaaS `Microsoft.Compute/virtualMachines` resource.

- Set `DomainJoin.DomainName`, `OUPath` and the full `DOMAIN\joiner` or UPN
  `Username` in configuration. The VM's DNS must resolve AD; the guest must reach
  domain controllers with working routing, time synchronization and AD ports.
- Pre-create the OU and delegate the joiner only the required computer-account
  permissions. The client does no AD queries and needs no RSAT or WinRM access.
- The extension waits for BGInfo installation, which follows OpenSSH and VM-instance
  provisioning, so domain-join reboot does not overlap software installation. Guest management
  is enabled, so the guest also needs the supported connected Arc agent/extension
  endpoints in LocalBox. Do not equate guest AD connectivity with Arc readiness.
- The password is passed as a runtime `SecureString` to an `@secure()` Bicep
  parameter and used **only in extension `protectedSettings.Password`**.
  It is sent securely through ARM to the extension; unlike the legacy remoting
  workflow, it is no longer kept out of the deployment path. Never put it in
  configuration, parameter files, outputs, command-line text or transcripts.
- `Options=3` requests domain join and computer-account creation; `Restart=true`
  allows the extension to reboot the guest. Keep the reboot inside the demo's
  maintenance window. AD account reuse/hardening can still cause join failures.
- ARM must report deployment success, including extension provisioning. Inspect
  the machine's **Extensions > domainJoinExtension** provisioning status/errors.
  After reboot, verify domain membership, secure channel and exact OU placement
  from the guest/AD administration tools; extension success alone does not prove
  application recovery or replace those checks.

### Recorded guest computer placement

![AD Users and Computers showing AZLBICEP01 under AzL-VMs and the demo OU](../_images/VM%20-%20Bicep%20VM%20in%20AD.png)

The directory tree shows **`AZLBICEP01`** beneath
`jumpstart.local > AzL-VMs > demo`, matching the intended separation of disposable
guest computer accounts from infrastructure. It shows account presence/OU
placement, not the guest's current domain membership, healthy secure channel
or successful reboot. Verify those separately and record the actual object GUID.
Use your configured domain/OU rather than copying these recorded lab values.
The object remains a [manual cleanup target](../10-scoped-cleanup/README.md#b-ad-computer-object-manual-after-the-vm-is-gone)
after VM deletion; this capture is **not** removal evidence.

### Your already-created VM

Microsoft's [Azure Local extension guidance](https://learn.microsoft.com/en-us/azure/azure-local/manage/virtual-machine-manage-extension)
documents domain join extensions as a **VM-creation** workflow. The wrapper
therefore refuses `-JoinDomain` if the machine already exists. It does not silently
attach the extension to your existing VM or delete/recreate it.
Use a new disposable `BicepVM.Name` **and** `ComputerName` for this demonstration,
with sufficient capacity, or keep the existing VM and use the legacy guest
workflow below. Do not delete the working VM just to test this without reviewing
its data and the cleanup inventory.

If extension provisioning fails after VM creation, inspect the existing
deployment and extension error before recovery; do not blindly rerun as a new
creation or adopt another computer account.
For a VM created with an older template, first check whether guest management is
already enabled. Do not assume redeploying this template can change a
creation-time agent setting; use the supported guest-management enablement workflow
if needed. Do not delete/recreate an existing guest just to add SSH.

## Optional legacy guest AD join and verification

Domain membership configures the **guest OS**, not the hypervisor or the VM
resource's management identity. It remains separate from Azure Local RBAC.
The standalone script below is retained for existing VMs and optional guest
verification. Its credentials travel over guest HTTPS remoting, not ARM; this
is separate from the primary extension-based creation path above.

Prerequisites:

- Existing AD OU and a dedicated account delegated to join computers there.
  Use `DOMAIN\joiner` or a UPN; do not grant Domain Admin for this demo.
- Client RSAT ActiveDirectory module and direct AD connectivity for optional OU
  lookup and final AD computer lookup. Use `-SkipDirectoryChecks` when the
  client is outside the demo network; these prerequisites then apply only if you
  later perform directory verification from a suitable client.
- Guest DNS/routing/time synchronization and required AD ports.
- A **preconfigured WinRM HTTPS endpoint in the guest** using a trusted CA and
  matching hostname, reachable from the client. Set
  `DomainJoin.GuestConnectionUri`, such as `https://azlbicep01.lab.example:5986/wsman`.
  Prepare this through an approved guest-image/bootstrap process or guest access
  before rehearsal. The Bicep template does not enable WinRM or issue certificates.
- The configured local administrator must be permitted to use guest remoting.
  Domain joiner credentials are passed explicitly to `Add-Computer`; no Kerberos
  double-hop delegation, CredSSP, TrustedHosts wildcard or TLS bypass is used.

### Install client RSAT Active Directory tools

Install on the **computer running Join-BicepVMDomain.ps1**, not on the new guest.
Choose the command for that client's operating system and run it from an
**elevated PowerShell** session:

```powershell
# Windows Server client/jumpbox:
Install-WindowsFeature -Name RSAT-AD-PowerShell

# OR supported Windows 10/11 client with RSAT capability available:
Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0
```

Then in the PowerShell 7 session used for the workshop:

```powershell
Import-Module ActiveDirectory -ErrorAction Stop
Get-Command Get-ADOrganizationalUnit, Get-ADComputer -ErrorAction Stop
```

Do not use `Install-Module ActiveDirectory` from PSGallery as a substitute for
Windows RSAT. On air-gapped clients, use your approved staged Windows feature/
capability source rather than relying on Windows Update downloads. If installation
requests a restart, complete it before rerunning the join script.

The script now reports a missing AD cmdlet before prompting for credentials or
contacting the guest unless `-SkipDirectoryChecks` is selected. RSAT availability does not verify AD connectivity, the
OU/joiner permissions or guest WinRM readiness. Replace any example
`lab.example` guest URI with the actual resolvable guest endpoint matching its
trusted TLS certificate; the pre-join guest DNS name need not use the AD suffix.

```powershell
$joiner = Get-Credential -UserName $c.DomainJoin.Username -Message 'Delegated local AD joiner'
.\04-bicep-automation\Join-BicepVMDomain.ps1 -Action Join -WhatIf
.\04-bicep-automation\Join-BicepVMDomain.ps1 -Action Join `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
# Wait for the scheduled guest reboot and first boot completion:
.\04-bicep-automation\Join-BicepVMDomain.ps1 -Action Verify `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
```

For a shell with **no direct AD access**, add the switch to both operations:

```powershell
.\04-bicep-automation\Join-BicepVMDomain.ps1 -Action Join -SkipDirectoryChecks `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
# After the guest reboot:
.\04-bicep-automation\Join-BicepVMDomain.ps1 -Action Verify -SkipDirectoryChecks `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
```

This performs no client AD lookups and requires no client RSAT. The shell must
still reach the guest's trusted WinRM HTTPS endpoint, and the **guest** must
reach AD/DNS. `Add-Computer` still receives the configured OU and delegated joiner;
join errors, including an invalid OU, are not suppressed. Verification checks
the guest's domain membership and secure channel, but **not exact OU placement**.
Verify the computer's OU later from an AD-capable client or with an administrator.

This script contacts **only the guest and AD**, never a nested host. Guest
identity is checked against the configured computer name, and domain controllers
are rejected. First join reports accepted/reboot pending, not completed.
Full verification requires the expected domain, exact OU and healthy secure channel;
with `-SkipDirectoryChecks`, exact OU verification is explicitly omitted.
Wrong-domain/OU or broken trust states fail without automatic unjoin/move/repair.
Existing computer-account reuse can be blocked by domain hardening; resolve the
specific conflict rather than disabling policy.

This optional step demonstrates local guest automation, not an Azure Local
infrastructure provisioning feature. For larger automation, use the platform's
release-supported guest-configuration/extension mechanism or your approved
configuration manager. Do not present Hyper-V PowerShell Direct as the platform.

## Cleanup / evidence (4 minutes)

Section 10 deletes the managed VM/NIC, `WindowsOpenSSH` and `configureBGInfo`
extensions and provider-owned storage with the
disposable RG. Shared platform resources stay outside the RG.
The guest's AD computer account is external: after confirming VM deletion,
have the delegated AD admin remove the **demo-created** computer
**`BicepVM.ComputerName`** (default **`azlbicep01`**, sAMAccountName
**`azlbicep01$`**) from **`DomainJoin.OUPath`**, not the ARM name `azldemo-bicep`.
Record the actual AD object GUID, DNS hostname and guest IP before cleanup;
preserve a preexisting/reused computer account. Also check the guest's stale
A/AAAA/PTR records and any demo-created reservation.
Follow [the exact AD/DNS and external cleanup checklist](../10-scoped-cleanup/README.md#local-and-external-cleanup-checklist)
for manual steps and verification. No OU, joiner, domain, GPO or shared image is
deleted. Close the credential-holding process after the remaining verification;
never export credentials or log deployment inputs.
BGInfo's startup entry, binaries and per-user bitmaps/logs disappear with the
deleted guest. If retaining it, follow section 10's explicit BGInfo uninstall/
wallpaper-restoration checklist; removing the extension alone is insufficient.

Still to capture: ARM what-if, actual deployment output values, post-reboot guest
domain/secure-channel verification and AD DN/GUID properties, BGInfo startup
registration and fresh log entries across repeated/standard-user desktop logins,
and AD object absence after cleanup. Template/resource references, successful
extension deployment and one applied BGInfo desktop are now included.
The recorded AD tree covers account presence/placement only; redact secrets in all evidence.

References: [BGInfo behavior and options](https://learn.microsoft.com/en-us/sysinternals/downloads/bginfo),
[Arc Custom Script Extension through ARM](https://learn.microsoft.com/en-us/azure/azure-arc/servers/manage-vm-extensions-template#deploy-the-custom-script-extension).
