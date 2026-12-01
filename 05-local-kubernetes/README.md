# 05 - Reuse localbox-aks: applications on AKS on Azure Local (30 minutes)

## Scope and safety boundary (3 minutes)

Reuse the **existing `localbox-aks` workload cluster in the Azure Local cluster
RG**. Do not create another cluster, retag the existing one as disposable,
scale its node pools, upgrade it or delete it.

```text
Portal / az aksarc -> existing localbox-aks + node pools (READ ONLY)
kubectl            -> namespace azldemo-workload (demo application changes only)
```

Kubernetes control-plane/worker VMs run on Azure Local, not regular cloud AKS.
LocalBox still uses public ARM as its online management plane. A real disconnected
installation uses its local ARM; the chosen kubeconfig must reach the workload
cluster's direct local HTTPS API. Selecting disconnected mode does not install
a control plane or make Entra refresh/proxy access offline.

**Cleanup deletes the demo namespace and everything inside it, not AKS.**
No cluster-scoped Kubernetes objects, cluster extensions, node-pool changes,
Azure role assignments, registry configuration or shared network changes are
part of this use case.

## Preparation: point at the existing service

In [configuration](../Workshop.example.psd1), replace the previous AKS creation
settings with:

```powershell
AKS = @{
    Name = 'localbox-aks'
    ResourceGroup = '<existing-Azure-Local-cluster-RG>'
}
```

`AKS.ResourceGroup` is **not** `DemoResourceGroup` or `ControlPlane.ResourceGroup`
(the disposable VM sandbox). It can also differ from the outer hosting VM's
`LocalBoxResourceGroup`. The existing cluster uses `ControlPlane.SubscriptionId`;
select/authenticate that tenant, subscription and CLI cloud explicitly.
Creation parameters such as SSH key, Kubernetes version and node count are no
longer used.

Readiness accepts the AKS provisioning state under `properties.provisioningState`
or the CLI's flattened `provisioningState` layout. Both require `Succeeded`.
If the state is missing, inspect `az aksarc show --name localbox-aks
--resource-group <existing-Azure-Local-cluster-RG> --subscription <subscription-id>`
and `az extension show --name aksarc` in the configured CLI cloud; a missing
state is not treated as a healthy cluster. Inspection does not change AKS.

Before the workshop:

- Obtain permission to inspect this existing AKS service and deploy namespaced
  applications. Reuse an operator-provided kubeconfig/credentials; do not grant
  cluster-admin or change shared authorization for the demonstration.
- Set explicit `KubeconfigPath` and `KubeContext` for **localbox-aks**. Compare the
  direct API endpoint with the operator's cluster details; context names alone
  do not prove cluster identity. Do not merge demo credentials into a shared
  default kubeconfig.
- Use the release-supported credential workflow if credentials must be retrieved.
  Run `az aksarc get-credentials --help` for the installed version, target
  `AKS.ResourceGroup` rather than the sandbox, and use a separate private file.
  Protect it with user-only ACLs. If created solely for this demo, record its
  exact path and remove it after the last cluster verification; retain preexisting
  kubeconfigs unchanged.
- The application helper rejects loopback Arc proxies, non-HTTPS endpoints and
  external authentication plugins. Have the operator provide approved direct
  credentials; do not weaken cluster policy or TLS checks to bypass a rejection.
- Confirm healthy nodes and spare capacity for 1-3 tiny Linux application replicas.
  Do not enable/change the autoscaler or add nodes just for this demo. If capacity
  is insufficient, reduce application replicas or use recorded evidence.
- Reserve **`azldemo-workload` exclusively for this workshop**. If it already
  exists without `workshop=AzureLocalDisconnectedDemo`, stop: the script refuses
  to adopt it. Do not add a label to an unknown namespace just to pass the check.
  A previously owned namespace can be reused; its entire contents will be removed.
- Use a **pre-staged**, digest-pinned nginx-compatible image in the existing local
  registry, serving port 80 from `/usr/share/nginx/html`. Set `LocalRegistry` and
  `ContainerImage`. All nodes need existing registry DNS, trust and pull access.
  A cached image alone is not proof of offline fresh pulls.

Registry/image staging is an operator prerequisite, not a workshop change.
Do not run the optional image-mirroring helper as part of this shared-cluster
use case or alter node trust, cluster-wide pull secrets or a registry's settings.
If you separately prepare a new image, record it for operator-managed cleanup;
never delete a shared image/digest as part of namespace cleanup.

### Optional namespace-local private pull credentials

For private images, use an approved secret tool to create an imagePullSecret
**only inside the dedicated demo namespace**. If the namespace is absent,
prepare it before creating the secret:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
# Create is intentionally not apply: an existing namespace must not be adopted.
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext create namespace azldemo-workload
# Continue only if creation succeeded:
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext label namespace azldemo-workload workshop=AzureLocalDisconnectedDemo
# Create registry-pull in this namespace through approved secret tooling.
# Do not put its credentials in this repository or command history.
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    -n azldemo-workload patch serviceaccount default --type merge `
    -p '{"imagePullSecrets":[{"name":"registry-pull"}]}'
```

Check each command's exit code before continuing. For an already workshop-owned
namespace, confirm ownership and skip creation/label changes. Namespace deletion
also removes this secret and its service-account configuration. Do not patch
the default service account in `default`, `kube-system` or another shared namespace.
If setup fails before the ownership label is applied, stop and ask the operator
to remove only the empty namespace you just created.

## Part A - Inspect existing AKS infrastructure (5 minutes)

```powershell
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Inspect
# Can be run before the VM sandbox RG is created:
.\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM
```

The inspection wrapper validates the CLI cloud, endpoint, tenant and subscription,
checks the exact connected-cluster ARM ID in `AKS.ResourceGroup`, then reads the
AKS provisioning state and node pools. Existing infrastructure needs no disposable
workshop tags. **Only `Inspect` is supported**; old Create/ScaleNodePool/Remove
commands are rejected before contacting Azure.

In Azure Portal, open `localbox-aks` in the Azure Local cluster RG. Show the
provisioning state, actual placement/version, existing node pools and node counts.
Compare read-only infrastructure details with Kubernetes nodes. Node scaling
would change shared infrastructure, so demonstrate **application replicas** below
instead. Never operate the backing worker VMs manually.

### Recorded existing cluster and node pools

![Existing localbox-aks overview with Azure Local infrastructure and parent cluster](../_images/AKS%20-%20Overveiw.png)

The online overview identifies **Azure Local** infrastructure and a **Workload**
distribution, with connected status, successful current state, parent cluster,
logical network and Kubernetes version. These are recorded values, not the
current state or proof of disconnected API access. The resource group's spelling
shown here can help populate `AKS.ResourceGroup`; confirm it in your own context.
Do not use the Delete button visible in this capture.

![Existing AKS node pool with four nodes and an open update form](../_images/AKS%20-%20Node%20Pools.png)

This capture shows a four-node pool and an **Update node pool** form, not a
completed scaling operation. Inspect only; close the form without saving.
The overview's total node count and one pool's worker count can differ; verify
node roles rather than assuming every reported node is a workload worker.

### Recorded pre-demo namespace baseline

![Existing Kubernetes system and Arc namespaces before the demo](../_images/AKS%20-%20NameSpaces.png)

The listed namespaces are preexisting platform/shared namespaces.
`azldemo-workload` is not present in this capture: it is useful as a **baseline**,
not proof that a later demo was successfully cleaned up. Preserve every listed
namespace and capture a fresh post-cleanup result after running Remove.

## Part B - Deploy, inspect and scale the application (15 minutes)

```powershell
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Verify
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Scale -Replicas 3
```

The manifest creates only the labelled namespace, ConfigMap, Deployment and
**ClusterIP** Service. It creates no LoadBalancer, ingress controller, persistent
volumes, CRDs, cluster roles or node configuration. The helper waits for rollout
and checks image/available replica count. A successful apply alone is not proof
that the application runs. Three replicas do not imply three nodes or fault domains.

In a second terminal:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    -n azldemo-workload port-forward service/web 8080:80 --address 127.0.0.1
# Browse http://127.0.0.1:8080 on the client.
```

Expected: "Azure Local - local workload", ready pods on the existing AKS nodes,
and the approved local image reference. For pull failures inspect namespace
events and existing registry access; never download a public fallback silently.

### Optional background: existing Kubernetes resources

<details>
<summary>Recorded shared platform workloads and services (read-only reference)</summary>

These online portal captures show **system/Arc components, not the demo web
application**. Do not edit, scale or delete them. During the live application
demo, filter to `azldemo-workload`; that view still needs its own screenshots.

**Deployments** maintain desired pod replicas. The capture shows platform
deployments in shared namespaces, not the demo's `web` deployment.

![Existing system and Arc deployments](../_images/AKS%20-%20Workloads%20-%20Deployments.png)

**ReplicaSets** underpin deployments' pod replica management. Public-registry
references shown here are not proof that images were pulled offline or mirrored
to the workshop's local registry.

![Existing system and Arc ReplicaSets with container image references](../_images/AKS%20-%20Workloads%20-%20Replica%20Sets.png)

**Pods** show runtime readiness and restart information. Running platform pods
do not establish that the workshop application has been deployed.

![Existing control-plane and Arc pods](../_images/AKS%20-%20Workloads%20-%20Pods.png)

**DaemonSets** run node-scoped components on eligible nodes. Different desired
counts can reflect node/OS selection; do not scale these as an application demo.

![Existing system DaemonSets and readiness counts](../_images/AKS%20-%20Workloads%20-%20Deamon%20Sets.png)

**Services** provide stable cluster networking. These are existing Kubernetes,
DNS and Arc services, not the demo's namespace-local `web` ClusterIP Service.

![Existing shared Kubernetes and Arc ClusterIP services](../_images/AKS%20-%20Services.png)

</details>

## Reset / cleanup: preserve localbox-aks (7 minutes)

1. Stop the port-forward in its terminal with **Ctrl+C**; close the browser tab.
2. Remove the entire workshop-owned namespace, including any optional pull secret,
   service account changes, ConfigMap, Service, Deployment, ReplicaSets and pods:

   ```powershell
   .\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove -WhatIf
   .\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove
   ```

   The wrapper requires the ownership label, waits for deletion and checks that
   the namespace is absent. Repeating Remove when it is already absent is safe.
   A terminating namespace, timeout or API error is a cleanup failure, not success.
   Do not force-remove finalizers or delete cluster resources to unblock it.

3. Verify that the preexisting service remains healthy and its pools/nodes remain:

   ```powershell
   .\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Inspect
   $c = Import-PowerShellDataFile .\Workshop.local.psd1
   kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext get nodes -o wide
   kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
       get namespace azldemo-workload --ignore-not-found
   ```

   The final command should emit no namespace. Check the command's exit code too;
   a connection/authorization error is not proof of absence. Compare node pools
   and other preexisting workloads with their pre-demo state.

4. Close demo terminals holding credentials. If you created a **dedicated** local
   kubeconfig for this demonstration, remove that exact recorded file now using
   `Remove-Item -LiteralPath '<exact-demo-only-kubeconfig-path>'`; do not delete or
   edit a preexisting/shared kubeconfig. No registry image or Azure resources were
   created by the application scenario.

**Never run `az aksarc delete`, delete `localbox-aks` in the portal, remove node
pools, or delete its Azure Local cluster RG.** Section 06 is only for the separate
VM/storage sandbox; its safety checks protect `AKS.ResourceGroup` and refuse a
sandbox containing Kubernetes cluster resources. Deleting the sandbox RG does
not clean Kubernetes objects on this shared cluster: complete namespace cleanup
here first.

For the shorter workshop, reuse this same cluster and shorten application
discussion; do not replace application scaling with shared node-pool changes.

Still to capture: **demo-specific** namespace/ownership label, `web` deployment,
pods and Service before/after scaling, the served page, fresh namespace absence
after cleanup and the preserved cluster/node pools. The recorded system-resource
screenshots above do not replace these. Do not capture kubeconfig secrets.

## References

- [AKS on Azure Local](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/overview)
- [Disconnected AKS control plane](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/disconnected-operations/overview)
- [Managed node pools (read-only explanation here)](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/hyperconverged/manage-node-pools)
