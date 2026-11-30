# 03a - Azure Local IaC and guest AD configuration (30 minutes)

## One VM, one control-plane management model (5 minutes)

[main.bicep](main.bicep) creates an **Azure Local-managed VM**, its managed NIC
and HCI machine/VM-instance resources. It references an existing Azure Local image,
logical network, storage path and custom location. It does not create an Azure
IaaS VM or call native Hyper-V commands.

The portal walkthrough in section 03 and this Bicep template are **alternative
clients for the same management API**. Use Bicep for the actual creation, then
use section 03's portal/CLI lifecycle on that same resource.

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
- Stage a supported generalized Windows image through Azure Local image management.
  It must support unattended first boot and the Azure Local VM configuration
  agent. Configure local AD DNS servers in `BicepVM.DnsServers`; ensure the
  logical network has available IPs and routing to AD. The VM uses 2 vCPUs / 4 GiB.
- Keep shared image/network/custom-location/storage-path assets outside the
  disposable RG and on the same Azure Local instance. Delegate the required
  use/read permissions across resource scopes.
- The template provisions the VM configuration agent, not the optional connected
  machine guest-management agent (`provisionVMAgent=false`). That choice does
  not bypass Azure Local VM infrastructure management.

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

## Bicep creation (10 minutes)

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
Disable-AzContextAutosave -Scope Process
Connect-AzAccount -Tenant $c.TenantId -Subscription $c.SubscriptionId -Scope Process
$localAdmin = Get-Credential -UserName $c.BicepVM.AdminUsername -Message 'New Windows VM local administrator'

# Script preview: no deployment, password prompt or compilation:
.\03a-bicep-automation\Deploy-BicepVM.ps1 -Action Deploy -WhatIf
# Actual ONLINE ARM what-if and incremental deployment in LocalBox:
.\03a-bicep-automation\Deploy-BicepVM.ps1 -Action Preview -LocalAdminCredential $localAdmin
.\03a-bicep-automation\Deploy-BicepVM.ps1 -Action Deploy -LocalAdminCredential $localAdmin
```

Walk through parameters, references/dependencies, secure inputs and outputs.
The password is `@secure()` in Bicep and a runtime `SecureString` in PowerShell.
No plaintext password file or CLI argument is used. Deployment mode is
**Incremental**, not Complete. Foreign/untagged name collisions are rejected.
Review the actual ARM what-if before every rerun. A successful ARM deployment
is not proof of guest application readiness or domain membership.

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

Return to [managed VM lifecycle](../03-local-vm-lifecycle/README.md) to inspect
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

## Optional guest AD join (10 minutes)

Domain membership configures the **guest OS**, not the hypervisor or the VM
resource's management identity. It remains separate from Azure Local RBAC.
The joiner username, domain and OU are configured; passwords remain runtime
credentials and are never sent as Bicep/ARM parameters.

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
.\03a-bicep-automation\Join-BicepVMDomain.ps1 -Action Join -WhatIf
.\03a-bicep-automation\Join-BicepVMDomain.ps1 -Action Join `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
# Wait for the scheduled guest reboot and first boot completion:
.\03a-bicep-automation\Join-BicepVMDomain.ps1 -Action Verify `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
```

For a shell with **no direct AD access**, add the switch to both operations:

```powershell
.\03a-bicep-automation\Join-BicepVMDomain.ps1 -Action Join -SkipDirectoryChecks `
    -LocalAdminCredential $localAdmin -DomainCredential $joiner
# After the guest reboot:
.\03a-bicep-automation\Join-BicepVMDomain.ps1 -Action Verify -SkipDirectoryChecks `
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

## Cleanup / evidence (5 minutes)

Section 06 deletes the managed VM/NIC and provider-owned storage with the
disposable RG. Shared platform resources stay outside the RG.
The guest's AD computer account is external: after confirming deletion, have the
delegated AD admin remove only that stale account from the configured OU.
No OU, joiner, domain or shared image is deleted. Close the credential-holding
process afterward; never export credentials or log deployment inputs.

Screenshots: Bicep resource references, ARM what-if, portal resource/deployment,
guest AD computer placement and post-reboot verification, with secrets redacted.
