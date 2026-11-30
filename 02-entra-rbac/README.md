# 02 - Entra identities, Azure RBAC and access levels (25 minutes; ONLINE)

## Model (5 minutes)

A role assignment combines **principal + role definition + scope**.
Use Entra security groups, not per-user assignments, in the public-Azure example.
Membership is managed in Entra; Azure RBAC authorizes ARM operations. AD DS
domain administrator rights do not automatically grant Azure subscription access.
Likewise, Azure RG Contributor does not automatically grant guest OS, Hyper-V,
Kubernetes or storage data access.

| Persona / scope: sandbox RG | Read resources | Change resources/tags | Grant access |
| --- | --- | --- | --- |
| Reader | Yes | No | No |
| Contributor | Yes | Yes, including deletion | No |
| Owner (presenter only) | Yes | Yes | Yes |

The presenter needs permission to create role assignments, such as Owner, or
Contributor plus Role Based Access Control Administrator at the appropriate scope.
Permissions are additive across assignments/scopes: Reader is not an explicit
deny against inherited Contributor. Data-plane roles are separate. A Contributor
can delete the sandbox RG; never use the LocalBox RG for these test identities.

**Disconnected comparison:** production disconnected operations uses local RBAC
scopes with its configured local identity provider. Current documented integration
is AD FS authentication and AD groups; this Entra-only sign-in demo does not work
air-gapped. LocalBox host access still uses local/domain permissions.

## Setup and demo (15 minutes)

1. Prepare two Entra security groups and two non-admin test users beforehand.
   Enter group **object IDs** into the configuration. Never reuse presenter groups.
2. In the presenter's explicitly selected Azure context:

   ```powershell
   .\02-entra-rbac\Set-WorkshopRbac.ps1 -WhatIf
   .\02-entra-rbac\Set-WorkshopRbac.ps1
   ```

3. Open isolated browser profiles for Reader and Contributor. Show the same RG
   and IAM assignments. Reader can inspect but cannot edit tags; Contributor can
   edit tags but cannot assign roles. Do not demonstrate by deleting resources yet.
4. For a repeatable API test, open a **separate fresh PowerShell process per
   persona**, import the local config, and run:

   ```powershell
   $c = Import-PowerShellDataFile .\Workshop.local.psd1
   Disable-AzContextAutosave -Scope Process
   Connect-AzAccount -Tenant $c.TenantId -Subscription $c.SubscriptionId -Scope Process
   # Sign in as Reader in this process:
   .\02-entra-rbac\Test-WorkshopAccess.ps1 -ExpectedRole Reader
   # In a different process signed in as Contributor:
   .\02-entra-rbac\Test-WorkshopAccess.ps1 -ExpectedRole Contributor
   ```

   Confirm the account name printed by the script. It attempts a harmless tag
   merge. Reader must get `AuthorizationFailed`; Contributor must succeed.
   `-WhatIf` previews the write but does not prove authorization.
5. Explain RG scope versus subscription scope. Inspect "Check access" for each
   user and show that this assignment grants nothing on other RGs. Another
   preexisting assignment may do so; do not claim a deny boundary.

## Acceptance, troubleshooting and reset (5 minutes)

- Reader sees both storage resources; the tag write is explicitly denied.
- Contributor adds `AccessCheck=Contributor`; the presenter can inspect it.
- If Reader can write, stop: inspect inherited roles, group memberships and PIM.
  The script reports this as a failed test, not a successful Reader demo.
- Allow role propagation time, sign out/in and retry in a fresh process. Directory
  membership changes and token caches can also delay results.
- `RequestDisallowedByPolicy`, authentication failures and connectivity errors
  are not accepted as proof of Reader RBAC denial.
- A rerun reuses exact existing assignments. Do not grant Owner to attendees.
- RG-scoped assignments disappear with RG deletion in section 06. Entra groups,
  users and their memberships are not deleted; manage those separately.

## Screenshots to add

Group-based role assignments, Reader denial, Contributor tag update, and inherited
scope entries. Redact tenant/user information before sharing.
