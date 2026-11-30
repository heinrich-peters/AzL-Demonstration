# 05a - Azure Update Manager (20 minutes; ONLINE comparison)

## Purpose and boundaries (3 minutes)

Demonstrate centralized update visibility for Azure Local, then distinguish
**Azure Local solution updates**, **guest OS patches**, and **disconnected
control-plane updates**. These are different maintenance workflows.

| Target | Connected demonstration | Disconnected approach |
| --- | --- | --- |
| Azure Local infrastructure | Azure Update Manager's Azure Local inventory and solution update history | Release-supported local solution update workflow with staged/imported packages |
| Windows/Linux guest VM | Update Manager assessment and patch schedules for a supported Azure/Arc-enabled server | Approved local Windows update service or Linux repository and guest patch orchestration |
| Disconnected control-plane appliance | Explain separately; LocalBox does not contain it by default | Appliance-specific update packages, backup and update procedure |

**Public Azure Update Manager is an online service, not a local Update Manager
deployed by selecting disconnected mode.** A local WSUS/repository can supply
guest update content, but does not remove Update Manager's Azure management
connectivity requirement. For this disconnected-focused workshop, present the
public portal as an explicit comparison, not a claim of air-gapped capability.

## Presenter preparation

- Use the presenter's separate Azure Portal session in the configured tenant and
  subscription. Verify read permissions on the existing LocalBox Azure Local
  instance; sandbox RG access alone does not expose that infrastructure.
- Confirm that the LocalBox instance appears under Azure Update Manager's
  **Resources > Azure Local** view. Rehearse its supported release/region and
  connection status. If it is absent or has no update history, use clearly
  labelled screenshots from an approved environment rather than inventing results.
- Capture an existing solution update's version, components, readiness status
  and history. Redact tenant, account and infrastructure identifiers.
- For the optional guest comparison, prepare a supported disposable Windows/Linux
  guest with **connected guest management/Azure Arc**, supported update sources
  and the required assessment permissions. Check current service pricing.
  The workshop Bicep template enables guest management with `-JoinDomain`, but
  leaves `provisionVMAgent=false` without it. VM infrastructure management alone
  does **not** prepare a guest for Azure Update Manager; verify the guest agent
  and supported connectivity explicitly before this slot.
- Assess the guest before the workshop; stage screenshots of compliance,
  maintenance-window settings and a completed patch run. Update Manager deploys
  its patch extensions when required; no Log Analytics workspace or Azure
  Automation account is required for this service.

This is a **portal-led, read-only demonstration**. No additional scripts are
required. Do not run generic host OS patch scripts or initiate a solution update
on the shared nested LocalBox infrastructure during the customer workshop.

## 1. Azure Local solution update visibility (8 minutes)

1. Open [Azure Portal](https://portal.azure.com/), search for **Azure Update
   Manager**, and select **Resources > Azure Local** (labels may vary).
2. Locate the existing LocalBox Azure Local instance. Show its installed version,
   connection status and whether updates are available.
3. Open the available update/version details or prepared screenshots. Explain
   solution components and release notes, and why host OS patching alone is not
   Azure Local solution lifecycle management.
4. Explain **Prepare** (readiness/preparation) and **Install now**, but **do not
   click either** on shared infrastructure. An actual update requires the
   release's supported procedure, health checks, backups, capacity and a planned
   maintenance window; it may outlast the workshop.
5. Open **History** and an existing run. Show completion or failure details and
   explain that a started operation is not proof of a completed update.

## 2. Guest OS patching comparison (6 minutes)

1. Switch to the machines/guest view and show the **prepared Arc-enabled guest**,
   or explicitly labelled recorded evidence if no suitable guest is available.
2. Show the latest assessment timestamp, missing updates and classifications.
   Stale assessment data is not current compliance.
3. Explain **Check for updates**, a one-time patch deployment and scheduled
   patching through a maintenance configuration. Show a prepared schedule's
   target scope, time zone, window, classifications and reboot setting without
   enabling or assigning a live recurring schedule.
4. Open a completed guest patch run's history, including reboot/result status.
   Keep this separate from Azure Local solution update history.
5. Explain that patching/rebooting the guest can interrupt the HTTP/AD demo.
   No live installation or reboot is needed for this slot.

### Recorded machine inventory

![Azure Update Manager machine inventory and assessment status](../_images/Azure%20Update%20Manager%20-%20Machine%20Overview.png)

This is the **online Machines view**, not the **Azure Local solution update**
inventory. It includes both Arc-enabled servers and an Azure VM. The demo machine
is **Checking for updates**: no completed assessment or installation is shown.
Other entries illustrate missing update data, pending updates and pending reboot;
these recorded counts are not current compliance results. The banner also shows
that periodic assessment is not enabled for every machine.

Use the **Azure Local** navigation item to explain the separate infrastructure
update workflow. Do not select the listed cluster hosts, domain controller or
router for generic guest patching just because they appear in this inventory.

## 3. Return to the disconnected scenario (3 minutes)

- Solution updates and appliance updates use **different** local workflows.
  Match packages and update order to the installed control-plane/platform
  compatibility matrix; do not assume their versions must always match.
- Stage approved update content through the documented transfer/import process
  before the maintenance window. Local content availability is separate from
  readiness, backups and successful installation.
- Guest updates need a reachable local update source and an approved local
  deployment/reboot policy. Do not present WSUS as an Azure Local control-plane
  feature or promise public Azure Update Manager scheduling while air-gapped.
- In the 3-hour agenda, use 10 minutes for solution inventory/history and the
  disconnected comparison; summarize guest patching using one screenshot.

## Acceptance and reset

- Audience can distinguish infrastructure solution updates, guest patches and
  appliance updates, and identify which demonstrated service requires Azure.
- No shared host updates, guest installations, reboots or recurring schedules
  were initiated. No resources are created by this walkthrough.
- If you separately rehearse guest assessment, document any patch extensions or
  settings it creates. Remove only dedicated demo schedule assignments/configs
  if you created them; do not alter existing operational maintenance policies.

## References

- [Azure Update Manager for Azure Local](https://learn.microsoft.com/en-us/azure/azure-local/update/azure-update-manager-23h2)
- [Azure Update Manager overview](https://learn.microsoft.com/en-us/azure/update-manager/overview)
- [Guest prerequisites, extensions and update sources](https://learn.microsoft.com/en-us/azure/update-manager/prerequisites)
- [Update Manager permissions](https://learn.microsoft.com/en-us/azure/update-manager/roles-permissions)
- [Disconnected Azure Local solution updates](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-update-azure-local-instance)
- [Disconnected control-plane appliance updates](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-update)
