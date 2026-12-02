# Azure Local: control-plane-first customer workshop

A 3-4 hour presenter-led workshop using **Azure Arc Jumpstart LocalBox**:
two nested Azure Local hosts, AD, a router, and prepared SDN/AKS infrastructure.
Demonstrate **Azure Local resources through its portal, ARM APIs and CLI**,
not native Hyper-V VM creation or host-level Kubernetes provisioning.

## The model to explain

```text
Disconnected production:
  Local portal / CLI / IaC -> LOCAL ARM + resource providers
    -> Azure Local VM and AKS lifecycle -> locally running guests and applications

This LocalBox demonstration:
  Public portal / CLI / Bicep -> PUBLIC ARM + resource providers
    -> Azure Local VM and AKS lifecycle -> locally running guests and applications
```

**Disconnected does not mean unmanaged.** The local control plane provides
subscriptions, resource groups, RBAC and supported VM/AKS management capabilities.
Guest OS configuration and Kubernetes application deployment are separate from
VM/cluster infrastructure provisioning.

**LocalBox is not the disconnected-operations product.** Unless the separate
disconnected control plane is actually deployed, its public portal/ARM is an
**online stand-in** for demonstrating the Azure Local management model. Do not
cut off LocalBox's internet and claim its public management plane moved on-premises.
The outer Azure VM, billing and remote access also remain cloud dependencies.

| Topic | What the live LocalBox demo proves | Production disconnected counterpart |
| --- | --- | --- |
| Subscriptions / RGs / governance | Public portal comparison | Local subscriptions, RGs and supported governance through local ARM |
| Access levels | Entra PIM group activation with Azure RBAC, explicitly online | Local RBAC with the supported local identity integration; not cloud Entra sign-in/PIM |
| VM provisioning and lifecycle | Azure Local-managed VM via portal/Bicep/`stack-hci-vm` | Local portal/API and Azure Local resource providers |
| Windows guest access | Bicep installs OpenSSH; connect through the public Azure Arc relay with separate guest authentication | Validate local extension delivery/remoting support for the installed release; the public relay is not an offline access path |
| Networking / SDN | Managed logical networks, NICs and prepared SDN topology | Supported local networking resources and APIs |
| Existing AKS and node pools | Read-only `az aksarc` inspection of `localbox-aks`; only demo application replicas change | Inspect existing AKS through the installed local control plane; keep shared infrastructure unchanged |
| Guest AD join | Deployment-time domain join extension with secure runtime credentials | Guest AD/DNS required; validate extension availability against the appliance release |
| Container application | `kubectl` to the AKS API using local image content | Same application/data-plane boundary; not cluster provisioning |
| Update management | Azure Update Manager: Azure Local solution update inventory/history and guest patching comparison, explicitly online | Release-supported local solution/appliance update workflows and local guest update sources; not public Azure Update Manager |
| Azure Policy | Sandbox-scoped tag enforcement through public Azure Policy, explicitly an online stand-in | Supported built-in definitions and assignments through local portal/CLI; no disconnected compliance dashboard, remediation actions or exemptions |

Current documented disconnected identity integration uses **AD FS authentication
and AD groups**. Entra RBAC remains an explicitly online comparison. Management
groups across disconnected subscriptions and full public-Azure feature parity
must not be promised.

<details>
<summary>Illustrative Azure / Azure Local connected / disconnected comparison</summary>

![Illustrative service comparison across Azure and Azure Local operating modes](_images/Az%20vs.%20AzL%20vs.%20AzLD.png)

**Discussion aid, not a supported-service matrix.** This supplied diagram has
asterisks without their accompanying legend and no source/release information
in the image. Some labels, including Update Manager in the disconnected row,
need service-specific scope clarification. Do not infer that the public Azure
service works offline, that preview/roadmap features are generally available,
or that all depicted services are installed in LocalBox. Use the documented
boundaries above and the selected release's support matrix for commitments.

</details>

## Agenda

| Folder / use case | Minutes | Outcome |
| --- | ---: | --- |
| [00 - Readiness and management endpoints](00-readiness/README.md) | 15 | Identify which portal/control plane is actually present |
| [01 - Portal and landing zones](01-portal-and-landing-zones/README.md) | 15 | Explain subscriptions, RGs and governance |
| [02 - Entra-backed Azure RBAC](02-entra-rbac/README.md) | 25 | Private-browser no-access baseline, then PIM Reader/Contributor activation |
| [03 - Cluster portal and LocalBox architecture](03-cluster-portal-tour/README.md) | 20 | Tour hosts, images, storage, logical networks/NSGs, machines and AKS prerequisites |
| [04 - Bicep and AD automation](04-bicep-automation/README.md) | 25 | Create the managed VM through IaC, install OpenSSH/BGInfo with every-desktop-login refresh and join its guest to AD |
| [05 - Azure Local VM lifecycle](05-local-vm-lifecycle/README.md) | 20 | Review portal creation; inspect/start/stop the VM; connect via Arc SSH (online comparison) |
| [06 - Azure Local networking / SDN](06-local-networking/README.md) | 15 | Inspect managed NIC/logical-network resources, not host switches |
| Break | 10 | |
| [07 - Azure Update Manager](07-update-manager/README.md) | 20 | Inspect Azure Local solution updates; distinguish guest patching and disconnected maintenance |
| [08 - Azure Policy](08-azure-policy/README.md) | 20 | Explain RBAC versus Policy; demonstrate a missing-tag denial and compliant resource creation |
| [09 - Existing AKS and isolated application](09-local-kubernetes/README.md) | 30 | Inspect localbox-aks; deploy/scale/remove a dedicated namespace; optionally expose its website through the existing load-balancer integration |
| [10 - Scoped cleanup](10-scoped-cleanup/README.md) | 15 | Delete disposable managed resources, preserving shared infrastructure |
| Discussion / buffer | 10 | Map the demonstrated model to the customer's disconnected deployment |
| **Total** | **240** | **4 hours** |

For 3 hours: readiness 10, portal 10, RBAC 15, cluster tour 15, Bicep/AD 20,
VM 15, networking 10, break 10, Update Manager 10, Policy 10, AKS 30, cleanup 15,
discussion 10 = 180 minutes.
Prestage VM creation for the short version; show the API request and existing
deployment evidence rather than waiting for first boot live. Reuse the existing
`localbox-aks` cluster in the Azure Local cluster RG for both workshop lengths.
The portal and
Bicep walkthroughs are alternative creation paths for **one** VM, not two guests.
Use read-only inventory/history and prestaged screenshots for Update Manager;
do not start a platform upgrade or wait for guest patch installation live.
Prestage the Policy assignment and rehearse propagation before the workshop;
do not spend the live slot waiting for enforcement or compliance reporting.

Chapters now use consecutive numbers **00-10**, without letter suffixes. Update
saved commands/bookmarks to the new folder names. In particular, Bicep is `04`,
VM lifecycle is `05`, Update Manager is `07`, Policy is `08` and Kubernetes is `09`.

## Start here

The [PowerPoint demo companion](PPTX/Azure-Local-Live-Demo-Companion.pptx)
follows the workshop with short chapter cues, main takeaways, presenter notes and
a hidden, clickable screenshot-backup appendix. Run it beside the live demos;
recorded public-Azure evidence is labelled rather than presented as disconnected
results. Keep the repository alongside the deck for its relative runbook links.
Rebuild it on Windows with desktop PowerPoint using
[`New-WorkshopPresentation.ps1`](PPTX/New-WorkshopPresentation.ps1).

1. Copy [Workshop.example.psd1](Workshop.example.psd1) to `Workshop.local.psd1`.
   Set the explicit `ControlPlane` target, managed VM resource IDs, AKS configuration
   and AD metadata. Passwords are runtime credentials, never configuration values.
2. Read [readiness](00-readiness/README.md). Stage supported tools/extensions,
   VM images, credentials for existing `localbox-aks`, DNS/PKI, a pre-staged local
   container image and delegated identity permissions.
3. Use a disposable `rg-azldemo-...` RG, **never the LocalBox infrastructure RG**.
   The online sandbox can contain empty cloud storage examples plus the managed
   VM. Its RG deletion affects that real nested VM. The existing AKS service stays
   in `AKS.ResourceGroup` (the Azure Local cluster RG), which must never be the
   disposable sandbox. The shared image, logical networks, custom location and
   storage paths also stay outside. Remove AKS demo objects through namespace
   cleanup, not RG deletion. Finish [the local/external cleanup checklist](10-scoped-cleanup/README.md#local-and-external-cleanup-checklist)
   too: the AD computer, stale DNS records, demo-only credentials/files and
   optionally staged registry content are not removed by RG deletion.
4. The control-plane CLI scripts support explicit `LocalBoxConnected` and
   `Disconnected` endpoint checks. They do not install a local control plane,
   configure a cloud, sign in, disable TLS validation or fall back to public Azure.
   The public portal/RBAC/storage sandbox and Az PowerShell Bicep wrapper are
   **LocalBox/public-Azure demonstrations**, not appliance deployment tooling.
5. Add remaining screenshots to `_images` and embed them in the matching chapter.
   Capture the endpoint/cloud, resource scope and release; label online stand-ins
   and recorded evidence. Use the capture checklist below.

```powershell
Copy-Item .\Workshop.example.psd1 .\Workshop.local.psd1
# Fill the configuration, create the sandbox, then authenticate CLI explicitly:
az cloud set --name AzureCloud
az login --tenant '<configured-tenant>'
az account set --subscription '<configured-subscription>'
# Initial endpoint/tool check; no sandbox RG or workloads required:
.\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM -SkipKubernetes
# Create the tagged sandbox (section 01), provision workloads and prepare credentials:
.\00-readiness\Test-WorkshopReadiness.ps1
# Repository-only validation, no live infrastructure calls:
.\tests\Test-Workshop.ps1
```

PowerShell 7 runs on the client; deployment-time AD join uses an extension and
requires no client AD connectivity or WinRM. The optional legacy guest script uses
trusted HTTPS remoting. No workshop script requires nested-host administrator
access or uses native Hyper-V creation/lifecycle commands.
Live appliance behavior must be rehearsed against the selected release: static
tests are not proof that this LocalBox contains a disconnected control plane.

## Recommended screenshots still missing

**Screenshot review: 2 December 2026. All 52 supplied PNGs are now embedded.**
Coverage includes portal hierarchy, RBAC group assignments, configured VM images,
VM creation/deployment and lifecycle UI examples, AD guest OU placement, logical
networks/NIC mappings, NSG forms/rules/probes, online AKS proxy setup, three ready
application pods, LoadBalancer/VIP browser access, shared AKS inventory and
Update Manager's machine inventory.

The latest captures additionally cover:

- The deployed Bicep/ARM template, including OpenSSH, BGInfo and domain join resources.
- A completed deployment with **OK** operations for all six declared resources.
- The Running Bicep VM alongside guest `hostname`, local-account `whoami` and IP output.
- An applied BGInfo background on that same Windows Server guest.
- The Policy assignment's RG scope/enforcement/required tag, missing-tag portal
  validation, a successfully tagged storage account and a denied tag update.

Those are **no longer missing**. Remaining recommended evidence is below.
Capture actual results rather than relabelling a form, a single desktop snapshot
or a pre-demo baseline. Prioritize High items when rehearsal time is limited.

| Priority | Chapter | Recommended capture |
| --- | --- | --- |
| High | [Cluster tour](03-cluster-portal-tour/README.md) | Selected Windows image detail/ARM ID, agent compatibility and disconnected import evidence if applicable; the configured Available-image catalogue is now included |
| High | [Cluster tour](03-cluster-portal-tour/README.md) | Azure Local main Overview with solution version/health, two-host inventory/capacity, custom location/resource bridge and selected storage path |
| High | [Networking](06-local-networking/README.md) | Selected logical-network subnet/IP pool/DNS/gateway and exact NSG association IDs; a matched rule/source/destination before-and-after test, since recorded rule sources do not match the probe source |
| High | [RBAC](02-entra-rbac/README.md) | Demo-user no-access baseline; actual PIM eligible membership and completed activation; Reader write denial versus Contributor success |
| High | [AKS application](09-local-kubernetes/README.md) | `azldemo-workload` ownership label, `web` Deployment/image provenance and one-replica baseline paired with the supplied three-ready-pod result; Service/VIP and served page are now included |
| High | [AKS cleanup](09-local-kubernetes/README.md) | Fresh namespace absence after Remove **and** preserved localbox-aks/node pools; existing namespace baseline is not cleanup evidence |
| High | [Scoped cleanup](10-scoped-cleanup/README.md) | Current sandbox inventory/WhatIf, verified RG/guest absence, AD computer/DNS cleanup and VIP release; supplied captures show existing objects/confirmation, not completed removal |
| High | [Azure Policy](08-azure-policy/README.md) | Selected built-in definition JSON/name with Indexed mode and deny effect, plus verified assignment/probe cleanup in the actual Policy RG. Scope/enforcement/tag parameter, missing-tag portal validation, tagged resource success and a RequestDisallowedByPolicy tag-update error are now included |
| Medium | [Bicep/AD](04-bicep-automation/README.md) | ARM Preview/what-if and full deployment output values; post-reboot domain/healthy secure channel and AD DN/GUID properties. Template and successful extension deployment are included; the directory tree/BGInfo domain labels do not prove secure-channel health |
| Medium | [BGInfo](04-bicep-automation/README.md#recorded-bginfo-desktop-result) | The AzLDemoBGInfo all-user startup value and fresh per-user update logs after two desktop logins, including an approved standard user and distinct user output paths. The applied background is included; repeated/all-user execution is not yet demonstrated |
| Medium | [VM lifecycle](05-local-vm-lifecycle/README.md) | The same Bicep VM's full machine/instance ARM IDs and paired Stopped then Running states. A Running portal/guest SSH identity view is included; the older Stop/Start controls show different Windows images, not that paired transition |
| Medium | [Update Manager](07-update-manager/README.md) | **Azure Local** solution-update inventory/details/history; completed guest assessment and prepared maintenance window/history; existing Machines view shows assessment in progress |
| Medium | [Portal/landing zones](01-portal-and-landing-zones/README.md) | LocalBox outer hosting RG, separate sandbox inventory/tags, directory/subscription filtering and admin-versus-limited-user comparison |
| Medium | [Readiness](00-readiness/README.md) | Successful tool/endpoint readiness output and verified CLI cloud/ARM target, with identifiers redacted |
| Optional | [Architecture](03-cluster-portal-tour/README.md) | Labelled LocalBox outer/nested topology; documented source/release/legend for the service comparison and confirmation of actual Network Controller topology |
| Optional | [Arc SSH](05-local-vm-lifecycle/README.md#recorded-portal-and-guest-ssh-session) | Sanitized connection invocation showing the explicit subscription/RG/machine/local user and approved host-key verification. The supplied terminal already shows the resulting guest hostname, local identity and IP, but not the initial command |
| Optional | [Policy request details](08-azure-policy/README.md#recorded-missing-tag-validation) | Raw error/assignment reference from a submitted noncompliant create request, if rehearsed; the supplied create failure is portal validation, while the explicit RequestDisallowedByPolicy error is from a later tag update |

Review all images for sensitive identifiers before sharing. Add capture dates
and release/context captions. Only add local disconnected portal evidence if that
control plane is actually deployed; public Azure screenshots cannot substitute.
BGInfo exposes host/domain/network details too: keep only approved demo metadata.
The desktop image is guest-output evidence, not an RDP-over-Arc-SSH demonstration.
The Policy screenshots use a separate RG and a FileStorage account rather than
the recommended StorageV2 probe. Their tag-update error is not resource deletion
or cleanup evidence; chapter 08 explains these differences.

## Authoritative references

- [LocalBox](https://jumpstart.azure.com/azure_jumpstart_localbox)
- [Disconnected operations: local portal/ARM and supported services](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-overview)
- [Disconnected CLI/cloud endpoints and extension versions](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-cli)
- [Disconnected VM management and portal limitations](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-arc-vm)
- [Disconnected identity](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-identity)
- [AKS through the disconnected control plane](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/disconnected-operations/overview)
- [Azure landing zones](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/)
- [Azure Policy in disconnected operations and its limitations](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-policy)
- [RG deletion behavior](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/delete-resource-group)
