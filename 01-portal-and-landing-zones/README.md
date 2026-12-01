# 01 - Portal, subscriptions and landing zones (15 minutes; ONLINE)

## Learning outcome

Explain the Azure management model without selling cloud features as offline ones.
The portal is a UI over management APIs, not where the guest application runs.
The **public** portal needs cloud connectivity. Disconnected operations provides
a separately deployed local portal with a subset of services, not a cached
public portal.

## Whiteboard (5 minutes)

```text
Microsoft Entra tenant: identity directory (not an AD DS domain)
  Management groups: organize subscriptions and inherited governance (public Azure)
    Subscription: resource/governance boundary and public-Azure billing boundary
      Resource group: lifecycle and RBAC scope for related resources
        Resource: VM, NIC, storage account, ...
```

- A tenant can be associated with multiple subscriptions. Each subscription
  trusts one Entra tenant at a time; it is not an individual user's account.
- RGs belong to one subscription and cannot nest. A resource belongs to one RG.
  The RG metadata location does not force its resources into that location.
- Group by lifecycle/ownership, not just resource type. Deleting a project RG
  is appropriate only if **everything inside it is disposable together**.
- Azure RBAC determines **who can do what at which scope**. Azure Policy
  evaluates/enforces resource configuration; it does not grant access.
  Tags support ownership/cost classification but are not security boundaries.
- Locks protect against accidental changes. A privileged identity able to remove
  a lock can remove that protection. Budgets alert; they do not hard-cap spending.
- An Azure landing zone is an operating-model/design foundation, not a product,
  one RG, or merely a virtual network. Separate platform capabilities (identity,
  connectivity, management) from application landing zones. Establish ownership,
  subscription organization, access, networking, security, operations and automation.
  A workload subscription typically contains multiple lifecycle-oriented RGs.
- Reuse these **design principles** locally. Do not claim identical cloud
  hierarchy/features: disconnected operations has local subscriptions/RGs/RBAC,
  but documented identity limitations exclude management groups across subscriptions.
  Public Azure billing semantics are not a promise about disconnected licensing.

## Live walkthrough (7 minutes)

### Recorded management-group and subscription hierarchy

![Public Azure management groups with separate Management and Sandbox subscriptions](../_images/Portal-ManagementGroups%2BSubscriptions.png)

This **online Azure Portal** capture illustrates a tenant root, separate
management groups and their subscriptions. Use it to explain inherited governance
and platform-versus-sandbox separation. RGs/resources are not shown, and this is
not evidence of management-group support in disconnected operations.

1. Open the public portal and show directory/subscription filtering.
2. Show the existing LocalBox RG **read-only**: the outer VM and Azure resources
   are the lab hosting layer. Distinguish that from nested Azure Local guests.
3. Authenticate a presenter PowerShell process explicitly:

   ```powershell
   $c = Import-PowerShellDataFile .\Workshop.local.psd1
   Disable-AzContextAutosave -Scope Process
   Connect-AzAccount -Tenant $c.TenantId -Subscription $c.SubscriptionId -Scope Process
   ```

   If the exact known workshop sandbox was prestaged for Bicep/Policy rehearsal,
   inspect its ID, tags and prepared inventory instead; **do not rerun creation**.
   Do not adopt an unrelated existing RG. Only if the configured sandbox does
   not yet exist, run:

   ```powershell
   .\01-portal-and-landing-zones\New-GovernanceSandbox.ps1 -WhatIf
   .\01-portal-and-landing-zones\New-GovernanceSandbox.ps1
   ```

4. Show the **separate** `rg-azldemo-...` RG, its tags and two empty storage
   accounts. These are online disposable examples, not Azure Local disks.
   The script refuses to reuse any existing RG, preventing adoption of resources
   that it did not create. It prints a unique suffix for the account names.
5. Open Access control (IAM), Tags, Activity log and Locks. Explain the scope
   and inherited entries. Do not add a lock unless you intend to remove it
   manually before the cleanup demo.

## Expected result / fallback (3 minutes)

One disposable RG contains exactly two empty Standard LRS storage accounts and
workshop tags. No blobs, keys, secrets or customer data are needed. The script
uses ARM directly through Az.Resources; Az.Storage is not required.

If subscription policy blocks storage accounts or the region, resolve the policy
with the subscription owner **before the workshop**; do not disable governance
or silently substitute resources. If creation partially fails, the tagged RG may
remain: inspect it and use the scoped cleanup, then rerun creation.

Use locally saved screenshots if public Azure is unavailable; label them as an
online comparison, not live disconnected management.

## Screenshots to add

Directory/subscription filter, LocalBox hosting RG (read-only), sandbox resources,
tags/IAM, and a simple platform-versus-application landing-zone sketch.
