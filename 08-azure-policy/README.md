# 08 - Azure Policy: guardrails at the resource boundary (20 minutes)

## 1. Explain the model and disconnected scope (4 minutes)

**RBAC answers who may act; Policy constrains what an authorized caller may
create or update.** A Contributor's permitted deployment can still be denied
by an assigned policy. Subscription/RG assignment scope is not a guest AD OU
or a Kubernetes namespace.

Explain these terms in the portal:

| Term | Meaning in this demonstration |
| --- | --- |
| Definition | Built-in **Require a tag on resources**, with the `deny` effect |
| Assignment | Bind that definition and its parameters to one disposable RG |
| Parameter | Required tag name: `Workshop`, already supplied by workshop provisioning |
| Enforcement | Enabled: noncompliant resource create/update requests are denied |
| Compliance | Separate evaluation/reporting; not proof that a particular deployment succeeded |

### What works disconnected?

Azure Local disconnected operations supports **selected built-in Azure Policy
definitions and local assignments** through its own portal/CLI, including tag
policies. This requires the actual disconnected control plane; changing the
workshop's mode does not deploy Policy.

The currently documented disconnected limitations exclude the **compliance
dashboard, remediation actions and policy exemptions**. Do not promise parity
with public Azure or demonstrate those features as local capabilities. Confirm
the selected appliance release and its available definition/effect catalogue.

In LocalBox, the following live walkthrough uses **public Azure Policy as an
online stand-in**. Its empty cloud storage account is a disposable governance
probe, not Azure Local storage or a disconnected storage service. On an actual
appliance, use an operator-approved, taggable disposable resource supported by
its local providers instead; do not send the storage probe to local ARM.

## Presenter preparation

- Complete [the sandbox](../01-portal-and-landing-zones/README.md). Verify the
  configured tenant/subscription and exact `DemoResourceGroup`, its
  `Workshop=AzureLocalDisconnectedDemo` and `Purpose=Disposable` tags.
- Use a separate **presenter/admin session**. Assignment requires
  `Microsoft.Authorization/policyAssignments/write`; ordinary Contributor
  access is not enough. Prepare an authorized operator, for example with
  Resource Policy Contributor plus the necessary resource-write permissions.
  Do not grant roles to the attendee or escalate privileges during the demo.
- Inspect inherited assignments before rehearsal. Other policies, locks or
  permissions must not be mistaken for this demo's denial.
- Reserve assignment display name **`azldemo-require-policy-tag`**. Stop if that name
  already belongs to an unrelated assignment; never overwrite/adopt it.
- Prepare an unused globally unique storage name, for example `azldemopol`
  followed by ten lowercase hexadecimal characters. Record the exact probe
  resource ID and assignment ID for cleanup.
- Rehearse well before the workshop: assignment propagation can take time.
  Confirm an actual denial caused by this assignment before presenting.
  Do not promise immediate enforcement or compliance refresh.
  If the sandbox/assignment are prestaged, chapter 01 must inspect that known
  sandbox rather than rerunning its create-only script. Requiring `Workshop`
  preserves normal Bicep/sandbox provisioning, which already supplies this tag.

This is a **portal-led demonstration**; no additional scripts, custom
definitions, identities, remediation tasks or cluster extensions are required.
Use screenshots if the presenter lacks permissions or propagation is incomplete;
do not claim a live denial that has not occurred.

**Recorded scope differs from the default:** the supplied screenshots use the
separate **`rg-azldemo-policy-workshop`** RG in the Sandbox subscription, not
the default **`rg-azldemo-workshop`** used by the VM examples. This is a recorded
isolated Policy rehearsal. For live work, verify the approved actual scope and
record its exact assignment/probe IDs; do not silently change the VM sandbox
configuration or adopt resources merely because their names match a screenshot.

## 2. Assign one narrowly scoped guardrail (5 minutes)

1. In the presenter's portal, open **Policy > Definitions**. Find the built-in
   **Require a tag on resources**. Inspect its JSON: the parameter is `tagName`,
   its mode is `Indexed`, and its effect is `deny`. It checks tag presence,
   not the tag value; it does not apply the required tag automatically.
2. Select **Assign** and set the scope to the **exact disposable RG**, not the
   subscription, management group, outer LocalBox RG or Azure Local cluster RG.
   Use assignment display name `azldemo-require-policy-tag`. Record its actual
   generated assignment resource ID rather than inferring the ID from the label.
3. Keep enforcement **Enabled** and set **Tag name** to `Workshop`.
   Do not select a similarly named resource-group-only policy.
4. Review the exact assignment scope and parameters, then create it.
   Record the assignment ID; do not create an exemption, identity or remediation.
5. Explain that existing resources missing the tag are not automatically deleted,
   retagged or repaired. Their later create/update operations can be denied.
   Pause unrelated VM/tag edits in this sandbox until the assignment is removed.

For the live slot, use the already rehearsed assignment rather than waiting
for fresh propagation. Public compliance reporting can be discussed separately,
but is asynchronous and is not the local disconnected compliance experience.

### Recorded assignment and required-tag parameter

![Online Policy assignment azldemo-require-policy-tag scoped to the separate Policy workshop resource group](../_images/AzPolicy%20-%20Assignment.png)

![Policy assignment details showing Default enforcement and tagName Workshop](../_images/AzPolicy%20-%20Details.png)

These **online Azure Portal** captures show **`azldemo-require-policy-tag`**
at **`Sandbox/rg-azldemo-policy-workshop`**, enforcement **Default**, and
**`tagName="Workshop"`**. The assignment ID is redacted: retain the real ID
privately for verification and cleanup. The definition's JSON/name is not shown,
so still capture **View definition** to confirm the intended built-in, `Indexed`
mode and `deny` effect. Visible compliance/exemption/remediation controls are
public-portal UI, not evidence that these features are supported disconnected.

## 3. Show a denied request (4 minutes)

1. In **Create storage account**, select the configured sandbox subscription/RG
   and the reserved unused name. Use `StorageV2`, Standard LRS and the configured
   sandbox `Location`, subject to existing organizational policies.
2. Keep the probe empty. Disable public network access and anonymous blob access;
   require HTTPS and TLS 1.2 or higher. Do not upload data or create private
   endpoints, diagnostic destinations or other dependent resources.
3. Add `Purpose=Disposable`, but deliberately **omit `Workshop`** for this
   one denied-request probe. Do not remove tags from any preexisting resource.
4. Review/create. Expect a policy rejection such as
   **`RequestDisallowedByPolicy`**, either during validation or deployment.
   Open the details and identify **this assignment's ID** and missing tag.

An AuthorizationFailed, unavailable region, invalid name or image/provider
failure is **not** evidence of this policy working. If creation unexpectedly
succeeds, stop, record the created resource for cleanup and investigate scope,
definition, enforcement and propagation. Do not repeatedly create more probes.

### Recorded missing-tag validation

![Storage account Review and create page failing validation on the Tags step in the Policy workshop resource group](../_images/AzPolicy%20-%20Create%20SA%20fail%20-%20Overview.png)

![Empty storage-account Tags form identifying azldemo-require-policy-tag and linking to Policy details](../_images/AzPolicy%20-%20Create%20SA%20fail%20-%20Tags.png)

The review page reports **Validation failed** on **Tags** in the recorded Policy
RG. The empty Tags page identifies **`azldemo-require-policy-tag`** and offers
**Policy details**. This demonstrates portal validation tied to the assignment,
not an RBAC denial. These two frames do not show a submitted ARM create request's
raw error/assignment ID; do not label them as that backend error response.

## 4. Correct the request and succeed (4 minutes)

1. Retry the same intended resource with the required tag
   **`Workshop=AzureLocalDisconnectedDemo`**, retaining `Purpose=Disposable`
   and the secure settings above.
2. Confirm resource provisioning succeeded and inspect its tags and exact RG.
   If the first attempt unexpectedly created it, do not pretend a second
   creation proves enforcement: use recorded evidence after investigating.
3. Contrast the outcomes: the same authorized user and resource type, but one
   request violates the guardrail and the other satisfies it.
4. Explain that requiring the specific value `AzureLocalDisconnectedDemo` would need a different
   definition, such as **Require a tag and its value on resources**. The chosen
   presence policy accepts any value.

The probe can incur normal storage charges; keep it empty and remove it.
This policy does not inspect nginx images or Kubernetes pods. Kubernetes
admission/Policy integration is a separate capability with additional
prerequisites. Do not install it or assign policy to shared `localbox-aks`.

### Recorded tagged resource and denied tag removal

![Storage account sa2work in the Policy workshop resource group showing Succeeded and the required Workshop tag](../_images/AzPolicy%20-%20Create%20SA%20work%20-%20Result.png)

The online **`sa2work`** resource shows provisioning **Succeeded** in
**`rg-azldemo-policy-workshop`**, with
**`Workshop=AzureLocalDisconnectedDemo`**. This supplies the successful tagged
resource result. It is a **FileStorage** account, not the runbook's recommended
`StorageV2` probe, and no `Purpose` tag is visible. Its networking/security
settings and an identical caller/request across the failed/successful attempts
are not established by this view. Do not copy its name, account kind or omitted
tags into a fresh demonstration; follow the secure disposable-probe steps above.

![Tag update rejected with RequestDisallowedByPolicy naming sa2work and azldemo-require-policy-tag](../_images/AzPolicy%20-%20Error%20Tag%20Delete.png)

Despite the filename, this is **a failed tag change**, not failed deletion of the
storage account or RG. The details report **`RequestDisallowedByPolicy`** for
**`sa2work`**, naming **`azldemo-require-policy-tag`**; the notification says
**Failed to assign tags**. It illustrates the guardrail also rejecting a tag
update that would leave the resource noncompliant. The earlier **Deployment
succeeded** notification is a separate operation. Keep the required tag during
cleanup; do not repeat tag removal on existing/shared resources.

## 5. Reset and hand off to Kubernetes (3 minutes)

1. In Policy assignments, verify the recorded ID/name/scope and delete **only**
   `azldemo-require-policy-tag`. Do not delete the built-in definition or any
   inherited/operational assignments.
2. Delete only the recorded disposable storage probe, including any unexpectedly
   created probe from the denied-request rehearsal. Confirm it is absent from
   the sandbox inventory; do not use a prefix-wide delete.
3. Verify that the exact demo assignment is absent and that the preexisting
   sandbox resources and shared infrastructure remain. A failed operation is
   not cleanup success. Retain the sandbox for [chapter 10](../10-scoped-cleanup/README.md).
4. Continue to [chapter 09: Kubernetes](../09-local-kubernetes/README.md).
   No policy is assigned to its infrastructure RG or shared cluster.

In the 10-minute short version, use a prestaged assignment: model/scope 2,
denial 3, compliant creation 3, reset 2 minutes. Use prepared evidence if
provisioning or propagation would exceed the slot; still verify actual cleanup.

If you used the recorded separate Policy RG, verify assignment/probe absence
**there**, not only in the VM sandbox. Deleting the configured VM sandbox in
chapter 10 does not clean a different RG. Preserve unrelated resources and do
not delete an entire separate RG merely because it appears in these captures.

## Screenshots still to capture

- The selected built-in definition JSON/name, `Indexed` mode and `deny` effect.
- Optional: a submitted noncompliant create request's error details identifying
  the assignment, to complement the supplied portal validation captures.
- Verified removal of the demo assignment and probe.
- A local portal capture only if the disconnected control plane is actually present.
  Label public-Azure evidence explicitly and redact sensitive identifiers.

Assignment scope/enforcement/tag parameter, missing-tag portal validation,
the successful tagged resource and an explicit tag-update Policy denial are
now supplied; they do not need replacement merely to fill the screenshot list.

## References

- [Azure Policy for disconnected Azure Local: built-ins and limitations](https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-policy)
- [Azure Policy overview and its relationship to RBAC](https://learn.microsoft.com/en-us/azure/governance/policy/overview)
- [Tag policy definitions](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/tag-policies)
- [Policy assignment quickstart](https://learn.microsoft.com/en-us/azure/governance/policy/assign-policy-portal)
