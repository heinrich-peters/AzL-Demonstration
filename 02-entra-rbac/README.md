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

## Presenter preparation (before the workshop)

1. Prepare separate Reader and Contributor Entra security groups and **one
   non-admin demo user**. Enter the group **object IDs** into the configuration.
   Never reuse presenter groups.
2. Enable both groups for **PIM for Groups**. Assign the demo user as an
   **eligible member**, not an active member or group owner, of each group.
   Prepare the required Microsoft Entra ID P2 or Microsoft Entra ID Governance
   licensing and permissions to configure PIM. Rehearse MFA, justification,
   approval and activation duration; arrange an approver if approval is required.
3. Ensure the demo user has no other effective Azure resource access through
   direct assignments, inherited roles or active group memberships. An eligible
   membership alone must not grant the group's Azure RBAC permissions.
4. In the presenter's explicitly selected Azure context:

   ```powershell
   .\02-entra-rbac\Set-WorkshopRbac.ps1 -WhatIf
   .\02-entra-rbac\Set-WorkshopRbac.ps1
   ```

   This script assigns the groups **active Azure RBAC roles at the sandbox RG**;
   it does not configure PIM or user membership. Access becomes temporary by
   activating eligible **group membership**, not by activating an Azure role.
5. Keep the presenter/admin browser separate. Bookmark the sandbox RG's Overview
   and Access control (IAM) pages. Prepare a disposable, empty resource for the
   Reader delete attempt; use only workshop storage examples, not the managed
   VM, AKS cluster or shared LocalBox infrastructure.

## Portal walkthrough (15 minutes)

### 0. Demo user: no active access

1. Open a **new private/InPrivate browser session**, go to
   [portal.azure.com](https://portal.azure.com/), and sign in as the demo user.
   Verify the account and tenant before each test.
2. Show Subscriptions and Resource groups, then open the bookmarked sandbox RG.
   Expected: no accessible demo resources and no permission to read the RG.
   The user can still sign in, see the portal shell and access their PIM page;
   "no access" means **no Azure resource access**, not inability to authenticate.
3. Side by side, show that the presenter can see the subscription, sandbox RG,
   resources and IAM assignments. Different views result from effective access,
   not a different portal product. A subscription-wide assignment would expose
   more resources than this RG-scoped demonstration.

### 1. Activate Reader group membership

1. As the demo user, open
   [PIM - Groups](https://portal.azure.com/#view/Microsoft_Azure_PIMCommon/CommonMenuBlade/~/aadgroup).
   Under **My roles / Groups / Eligible assignments** (labels may vary), select
   **Activate** for the Reader group's **Member** assignment.
2. Enter a workshop justification and a short activation duration. Complete MFA
   and any required approval. Show the assignment as **active** before proceeding;
   a pending approval is not an access grant.
3. Re-open Azure Portal and the bookmarked RG. If access has not propagated,
   allow time, sign out and close **all private windows**, then start a new
   private session and sign in again. Reopening a tab alone does not refresh all
   cached credentials. Confirm that Contributor membership remains inactive.
4. Show that the user can now inspect the RG, resource properties and tags.
   Compare the same pages with the admin view: actions may be missing, disabled
   or rejected for the limited user. Seeing IAM does not grant permission to
   manage assignments.
5. Try **create / change / delete** within the sandbox:
   - Create: attempt to create a new empty storage account in the sandbox RG.
   - Change: attempt to add a harmless tag to the RG.
   - Delete: attempt to delete the prepared empty workshop resource.

   Expected: no mutation succeeds. Where an action is hidden or disabled, show
   that UI restriction; use the API tag test below to prove an actual
   `AuthorizationFailed` response. A deployment form opening is not successful
   creation. If any Reader write succeeds, stop and inspect effective access.

### 2. Repeat with Contributor membership

1. Return to PIM and **deactivate Reader membership**. Wait for its removal to
   propagate and confirm it is inactive; use a fresh private sign-in to demonstrate
   the no-access baseline again. Then activate the Contributor group's Member
   assignment, satisfying the same MFA/justification/approval requirements.
2. Re-open Azure Portal in a refreshed demo-user session and navigate to the
   same RG. Verify the identity and active membership before testing.
3. Repeat the operations: create a **new disposable empty storage account**,
   change a harmless tag, then delete **only that newly created account**.
   Use a unique valid name and the sandbox's approved location/settings.
   Expected: creation, change and deletion succeed, subject to policy, locks,
   quota and provider registration. Do not delete the RG here.
4. Compare the admin and Contributor views. Contributor can manage resources,
   but cannot grant Azure RBAC roles through IAM. Show the unavailable/rejected
   role-assignment action without granting additional permissions.
5. Explain that permissions are additive: leaving Reader active would not limit
   Contributor. Separating the activations makes the access transitions clear.
   PIM changes **when** access is active; Azure RBAC defines **what** and **where**.

## Optional API evidence

For a repeatable authorization test, use a **fresh PowerShell process after each
membership activation**, import the local config, and run:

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
`-WhatIf` previews the write but does not prove authorization. Browser and
PowerShell sign-ins are independent; a refreshed browser does not refresh the
PowerShell token.

Inspect IAM **Check access** for the demo user and show RG scope versus
subscription scope. These assignments grant nothing on other RGs; another
preexisting assignment may do so. Do not claim a deny boundary.

## Acceptance, troubleshooting and reset (5 minutes)

- Reader sees both storage resources; the tag write is explicitly denied.
- Contributor adds `AccessCheck=Contributor`; the presenter can inspect it.
- If Reader can write, stop: inspect inherited roles, group memberships and PIM.
  The script reports this as a failed test, not a successful Reader demo.
- Allow role propagation time, sign out/in and retry in a fresh process. Directory
  membership activation/deactivation and token caches can also delay results.
  A portal refresh is not proof that access has been revoked.
- `RequestDisallowedByPolicy`, authentication failures and connectivity errors
  are not accepted as proof of Reader RBAC denial.
- A rerun reuses exact existing assignments. Do not grant Owner to attendees.
- Deactivate Contributor membership at the end and verify no effective sandbox
  access remains after propagation and a fresh sign-in. Activation expiry is
  time-bound, not a promise of instant revocation in already issued tokens.
- RG-scoped assignments disappear with RG deletion in section 10. Entra groups,
  users, PIM eligibility and membership settings are not deleted; manage those
  separately using the configured group object IDs and recorded demo-user ID.
  [The final cleanup checklist](../10-scoped-cleanup/README.md#local-and-external-cleanup-checklist)
  names these manual identity tasks; preserve preexisting users/groups.

## Recorded portal screenshots

**Online Entra group inventory:** the Reader and Contributor security groups.
Despite the filename, this capture does not show eligible membership, an activation
request or successful PIM activation.

![Reader and Contributor security group inventory](../_images/PIM%20enable%20Group%20membership.png)

**Sandbox RG IAM:** active, permanent role assignments to the two groups.
Those group role assignments are separate from the user's time-limited PIM
membership; this screenshot does not prove the demo user's effective access.

![Reader and Contributor group role assignments at resource scope](../_images/RG%20-%20IAM.png)

Still to capture: no-access baseline, actual PIM activation, admin/limited-user
comparison, Reader denial, Contributor create/change/delete and inherited scope
entries. Review redaction before sharing.

## References

- [Activate eligible PIM group membership](https://learn.microsoft.com/en-us/entra/id-governance/privileged-identity-management/groups-activate-roles)
- [PIM for Groups: membership versus role activation](https://learn.microsoft.com/en-us/entra/id-governance/privileged-identity-management/concept-pim-for-groups)
- [PIM licensing requirements](https://learn.microsoft.com/en-us/entra/id-governance/privileged-identity-management/subscription-requirements)
