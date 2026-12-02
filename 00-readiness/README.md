# 00 - Readiness: establish the management endpoint (15 minutes)

## Opening statement

"Azure Local disconnected operations has a local portal, ARM APIs and resource
providers. Administrators provision VMs and AKS through that control plane.
Today LocalBox demonstrates Azure Local-managed resources using public ARM as
an online stand-in. We are not replacing Azure Local management with Hyper-V
Manager, `New-VM`, or manually installed Kubernetes."

## Determine which environment you have

| Check | LocalBox as supplied | Actual disconnected operations |
| --- | --- | --- |
| Portal | Public Azure portal | Appliance's installed local portal |
| ARM | `https://management.azure.com/` | Appliance's local ARM HTTPS endpoint |
| Identity | Microsoft Entra ID | Supported local identity integration |
| Provisioning | Azure Local resource providers, requires public management connectivity | Resource providers served by the local control plane |

Do not invent a local portal URL from the LocalBox hostname. Ask the platform
operator for the actual portal URL, local cloud configuration, workload
subscription, identity endpoint, trusted CA and supported client versions.
If these are not deployed, explain the production architecture rather than
claiming a live disconnected demonstration.

## Prepare beforehand

- Preserve the LocalBox hosting VM/RG, resource bridge, AD/DNS/router, SDN
  infrastructure and existing system/management clusters.
- Stage PowerShell 7, Azure CLI with **release-supported** `stack-hci-vm` and
  `aksarc` extensions, Az.Accounts/Az.Resources for the public-Azure examples,
  standalone Bicep CLI, kubectl and any approved registry tooling. Stage extension
  wheels for an appliance; do not install/update over the internet during the demo.
  CLI scripts disable dynamic extension installation for their calls.
- In [configuration](../Workshop.example.psd1), set `ControlPlane` explicitly.
  VM/AKS/network CLI scripts check the active cloud name, actual ARM endpoint,
  tenant and subscription before accessing the demo RG. They do not switch
  clouds or authenticate automatically. Az PowerShell and CLI have independent
  contexts; authenticate both for LocalBox Bicep + lifecycle.
- Create the disposable tagged sandbox via section 01 for LocalBox. On a real
  appliance, the operator instead prepares a workload RG with the same safety tags:
  `Workshop=AzureLocalDisconnectedDemo`, `Purpose=Disposable`. Do not run the
  public-Azure storage sandbox script against disconnected operations.
- Stage a supported generalized Windows image through Azure Local image
  management, a logical network with AD DNS/routing, storage path and custom
  location. Keep these shared resources outside the disposable RG.
  Disconnected VM images come from local shares, not public Marketplace downloads.
- Prepare **one Azure Local-managed VM** using the portal or section 04's Bicep.
  Set `BicepVM` metadata/IDs. No Hyper-V GUIDs or host filesystem paths are needed.
- Chapter 04 also installs **BGInfo** through Bicep. Use an x64 Windows image
  with **Desktop Experience**, not Server Core, and allow the guest to download
  the official Microsoft package over HTTPS during deployment. Verify background
  refresh after interactive desktop logon, including an approved standard user;
  SSH logon alone does not trigger it. Subsequent login refreshes use local files.
- For [chapter 05's Windows SSH connection demo](../05-local-vm-lifecycle/README.md#connect-to-the-windows-guest-via-ssh-4-minutes),
  stage the Windows OpenSSH client and supported Azure CLI `ssh`
  extension. Prepare the guest's connected Arc agent/guest management, running
  `sshd` and approved SSH authentication. Chapter 04's Bicep template enables
  guest management and installs the guest-only `WindowsOpenSSH` extension,
  including without `-JoinDomain`; verify its provisioning succeeds. Have the
  subscription operator verify `Microsoft.HybridConnectivity` registration and
  the presenter's machine-scoped authorization. Public Arc SSH requires Azure
  connectivity and is labelled online; direct guest SSH is not demonstrated.
  These optional guest-access prerequisites are rehearsed separately; the
  readiness script does not install or certify them. Record all changed settings
  for chapter 10 cleanup; do not modify shared host/network policy.
- Reuse the existing **`localbox-aks` workload cluster** in the Azure Local
  cluster RG. Set `AKS.ResourceGroup` explicitly, separate from the disposable
  sandbox; no cluster creation, node-pool scaling, upgrades or deletion are part
  of section 09. Confirm existing healthy nodes, capacity and a pre-staged local
  application image/registry. Do not mark the shared cluster disposable.
  For optional browser access with `KubernetesServiceType = 'LoadBalancer'`,
  confirm the existing controller/address pool, spare VIP capacity, browser-to-VIP
  routing on TCP 80 and controller-managed release on Service deletion. See the
  [LoadBalancer setup](../09-local-kubernetes/README.md#optional-browser-access-through-a-loadbalancer-service).
- Prepare Kubernetes credentials through the control plane. The application
  API uses an explicit kubeconfig/context; credentials must work locally for
  disconnected claims. Do not present an Entra token or public Arc proxy as offline.
  For an online LocalBox rehearsal through a running local proxy, explicitly set
  `AllowLocalKubeProxy = $true`; see the [AKS proxy setup](../09-local-kubernetes/README.md#online-localbox-alternative-use-your-existing-local-proxy).
  This opt-in is rejected in Disconnected mode.
- For deployment-time AD join, prepare an existing OU, delegated joiner and guest
  AD/DNS connectivity. `Deploy-BicepVM.ps1 -JoinDomain` also deploys the domain
  join extension after OpenSSH installation; the client needs neither RSAT, direct AD
  connectivity nor WinRM. Rehearse guest agent/extension connectivity for LocalBox.
  The [legacy guest workflow](../04-bicep-automation/README.md#optional-legacy-guest-ad-join-and-verification)
  remains available separately with its HTTPS/optional RSAT prerequisites.
- Pre-create Entra test users/groups for the short **online** RBAC comparison.
  Local management RBAC, guest AD membership and Kubernetes RBAC are distinct.
- Rehearse [chapter 08's Policy assignment](../08-azure-policy/README.md) at the
  disposable RG only. Prepare assignment permissions, propagation and an empty
  tagged storage probe for the online comparison. Verify local built-in support
  separately on an actual appliance; no disconnected compliance dashboard,
  remediation or exemption is demonstrated. Remove the demo assignment/probe
  before final RG cleanup.
- Rehearse resource provisioning and record long-running operations before the
  workshop. Use screenshots as labelled fallback evidence, not false live success.

## Install the Bicep client prerequisites (Windows / LocalBox)

Run these **while connected, before the workshop**, using approved package
sources:

```powershell
# Install PowerShell 7 and the standalone compiler:
winget install --id Microsoft.PowerShell --exact
winget install --id Microsoft.Bicep --exact
```

Open a **new PowerShell 7 terminal** (`pwsh`) so the updated PATH is available,
then install the deployment wrapper's PowerShell modules:

```powershell
Install-Module Az.Accounts -Scope CurrentUser -Repository PSGallery
Install-Module Az.Resources -Scope CurrentUser -Repository PSGallery
bicep --version
```

The VS Code Bicep extension is optional editor support, not the standalone
compiler. `az bicep install` alone does not guarantee that `bicep` is on PATH.
Azure CLI and the staged `stack-hci-vm` / `aksarc` extensions are also required
for the overall readiness/lifecycle demos, but the Bicep deployment wrapper
itself uses **Az PowerShell**, not Azure CLI.

Readiness now compiles the actual workshop template with `--stdout --no-restore`
(no generated file, credentials or deployment) and checks for Az.Accounts and
Az.Resources in `LocalBoxConnected` mode. These checks run even when both workload
probes are skipped. In disconnected mode, compilation is still checked, but the
public-Azure wrapper modules are not required; stage the appliance-supported
deployment tooling separately.

Installation alone is not deployment readiness: create the tagged sandbox,
configure existing Azure Local image/network/storage/custom-location IDs, and
set `BicepVM.Location` to their Azure Local ARM region (not the sandbox RG location).
Then authenticate Az PowerShell with the required resource permissions as described
in [the Bicep runbook](../04-bicep-automation/README.md).
For air-gapped clients, stage approved installers/modules in advance rather
than running internet-dependent installation commands.

## Explicit CLI cloud selection

LocalBox:

```powershell
az cloud set --name AzureCloud
az login --tenant '<Entra-tenant>'
az account set --subscription '<LocalBox-workload-subscription>'
.\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM -SkipKubernetes
```

With **both** skip switches, this pre-provisioning check validates Bicep compilation,
the applicable Az modules, CLI target and installed extensions without requiring an existing sandbox RG, VM or AKS
cluster. It does not certify workload readiness. With **`-SkipVM` only**, it checks
existing `localbox-aks` in `AKS.ResourceGroup` and its Kubernetes API without
requiring the sandbox RG. After creating the tagged sandbox and VM, run without
switches for full probes. The sandbox RG/tag checks apply whenever VM probes
are enabled; AKS uses its own protected infrastructure RG.

When using `AllowLocalKubeProxy = $true`, first start **`az connectedk8s proxy`**
in a separate terminal using the [AKS startup commands](../09-local-kubernetes/README.md#start-the-localbox-proxy-first-terminal-1-online-only).
Those commands select the configured cluster, subscription and dedicated
kubeconfig/context. Leave the proxy running, test `kubectl get nodes` as shown,
then run `-SkipVM` readiness in the second terminal. The
`-SkipVM -SkipKubernetes` client-only check above does not need a proxy.
Do not substitute `kubectl proxy` or present Arc proxy access as disconnected.

Actual disconnected operations: follow the appliance operator's
[CLI setup](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-cli)
to trust its CA and register its supplied cloud configuration. Then, in a
dedicated client profile/process, select and authenticate to **that local cloud**:

```powershell
# Only after the operator has registered this exact local cloud:
az cloud set --name '<registered-local-cloud>'
az login
az account set --subscription '<local-workload-subscription>'
az cloud show
az account show
```

Set `ControlPlane.Mode='Disconnected'` and copy those exact local IDs/endpoints
into the config; use the appliance's advertised location, not a public Azure
region. Selecting a mode does not create disconnected infrastructure.
Reconcile extension/API versions with the appliance release before rehearsing.
Do not use the operator subscription for attendee workload provisioning.

## Rehearsal acceptance

- [ ] Portal/ARM endpoint and identity provider explicitly identified.
- [ ] VM creation, lifecycle and network views are Azure Local-managed resources.
- [ ] CLI endpoint checks reject a deliberately wrong cloud or subscription.
- [ ] Stop semantics verified for the installed release. Set
      `GracefulStopSupported` only for confirmed release >= 2604; earlier stop
      commands may power off rather than gracefully shut down.
- [ ] Existing localbox-aks and node pools inspected read-only through `az aksarc`.
- [ ] Application uses that existing cluster and only its dedicated demo namespace;
      access is direct for disconnected claims, or explicitly labelled online
      when using the LocalBox loopback proxy option.
- [ ] Namespace deletion verified; localbox-aks, node pools and infrastructure RG preserved.
- [ ] AD join/reboot/verification rehearsed; no password in config or screenshots.
- [ ] Cleanup inventory contains only disposable resources; shared assets protected.

The readiness script performs API probes, not a complete platform health audit.
Review reported states and the portal's health before presenting. Never alter
egress/firewalls/router/NICs to simulate the existence of a disconnected control plane.
