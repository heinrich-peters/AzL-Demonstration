# 09 - Reuse localbox-aks: applications on AKS on Azure Local (30 minutes)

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
cluster's direct local HTTPS API for disconnected claims. An explicit
LocalBox-only proxy option supports an **online** application demonstration.
Selecting disconnected mode does not install a control plane or make Entra
refresh/proxy access offline.

**Cleanup deletes the demo namespace and everything inside it, not AKS.**
No cluster-scoped Kubernetes objects, cluster extensions, node-pool changes,
Azure role assignments, registry configuration or shared network changes are
part of this use case. Optional LoadBalancer exposure uses the existing controller
and pool to allocate a **demo-Service-owned** address; it does not install or
reconfigure that shared infrastructure.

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
  selected endpoint with the operator's cluster details; context names alone
  do not prove cluster identity. Do not merge demo credentials into a shared
  default kubeconfig.
- Use the release-supported credential workflow if credentials must be retrieved.
  Run `az aksarc get-credentials --help` for the installed version, target
  `AKS.ResourceGroup` rather than the sandbox, and use a separate private file.
  Protect it with user-only ACLs. If created solely for this demo, record its
  exact path and remove it after the last cluster verification; retain preexisting
  kubeconfigs unchanged.
- By default, the application helper rejects loopback Arc proxies, non-HTTPS
  endpoints and external authentication plugins. Use approved direct credentials
  for disconnected claims, or the explicit online proxy option below for LocalBox.
  Do not weaken cluster policy or TLS checks to bypass a rejection.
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

### Find the Kubernetes and image values

These are environment-specific values, **not additional Azure resources created
by the demo**. Run the following from the computer that will run the workshop
scripts, with the repository as the current directory. If that computer is
outside the lab, direct access needs approved routing/DNS to the Kubernetes API;
the online proxy option below is an alternative for LocalBox. Nodes separately
need access to the registry; a working Azure Portal session alone provides
neither connection.

#### 1. KubeconfigPath and KubeContext

Obtain an approved kubeconfig for **localbox-aks** from its operator and save it
outside this repository, for example `C:\LocalBox\workshop.kubeconfig`. It
contains credentials: do not commit it, paste its contents into tickets or use
`kubectl config view --raw` for screenshots. Only use a trusted kubeconfig.
If you need to retrieve one yourself, first check
`az aksarc get-credentials --help` for your installed release and have the
operator confirm the authentication mode/output-file options. Use the existing
AKS RG, explicit subscription and a dedicated file, not your default kubeconfig.

List the contexts **in that file**, without changing the current context:

```powershell
$kubeconfig = 'C:\LocalBox\workshop.kubeconfig'
kubectl --kubeconfig $kubeconfig config get-contexts
```

Copy the exact value from the **NAME** column into `KubeContext`. It might be
`localbox-aks`, but can have another name; the Azure resource name, CLUSTER column
and USER column are not necessarily the context name.

Check your selected context explicitly:

```powershell
$context = '<NAME-from-get-contexts>'
kubectl --kubeconfig $kubeconfig --context $context config view --minify `
    -o 'jsonpath={.clusters[0].cluster.server}'
kubectl --kubeconfig $kubeconfig --context $context get nodes -o wide --request-timeout=15s
```

Compare the HTTPS API address and nodes with the operator's cluster details.
By default the helper rejects localhost/Arc proxy endpoints and
`exec`/`auth-provider` credentials that depend on external authentication.
Request approved direct credentials for disconnected access, or explicitly
select the online proxy option below; do not strip authentication settings or
bypass TLS.
A timeout usually requires checking lab routing/DNS/firewalls; Unauthorized or
Forbidden requires checking credentials/permissions with the operator.
`GuestConnectionUri` is unrelated: it is the optional Windows VM WinRM endpoint,
not the Kubernetes API.

##### Online LocalBox alternative: use your existing local proxy

If you need the local proxy, keep `ControlPlane.Mode = 'LocalBoxConnected'`
and add this **top-level** setting to your private configuration:

```powershell
AllowLocalKubeProxy = $true
KubeconfigPath = 'C:\LocalBox\workshop.kubeconfig'
KubeContext = 'localbox-aks' # Use the actual NAME from your file.
```

Start your approved proxy for **localbox-aks** using the
[Terminal 1 commands at the start of Part A](#start-the-localbox-proxy-first-terminal-1-online-only).
Leave it running through readiness, deployment, verification and namespace
cleanup. This is **`az connectedk8s proxy`**, not `kubectl proxy`: the latter
requires an already working Kubernetes connection and does not establish Arc
Cluster Connect access.

The commands explicitly update your dedicated `KubeconfigPath` and select
`KubeContext`, avoiding a stale export from another proxy session. Use only a
demo-specific file outside the repository; its parent directory must already
exist. If the proxy restarts, let it refresh that file before retrying. Do not
copy an old certificate/token over the refreshed configuration or disable TLS.
Check `az connectedk8s proxy --help` for your installed release; the `connectedk8s`
extension, proxy dependencies and required access must be prepared in advance.
Do not install cluster extensions or change shared authorization just for this demo.

The opt-in permits HTTP or HTTPS **only on loopback addresses** such as
`127.0.0.1`, `localhost` or `::1`; remote endpoints still require HTTPS. Existing
authentication plugins are permitted for the loopback proxy, so their installed
tools/login may also be required. Do not expose the proxy on other interfaces
or disable TLS validation. The helper prints an **ONLINE LocalBox** warning.

This changes only the client access path: it does not relocate AKS or the
application to cloud AKS. Arc proxy access can depend on Azure connectivity/
authentication and is **not a disconnected-access demonstration**. Proxy mode
is rejected when `ControlPlane.Mode = 'Disconnected'`.

In a second terminal, test the exact generated context before readiness:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    get nodes -o wide --request-timeout=15s
# Continue only if the Kubernetes API call succeeded:
.\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM
```

<details>
<summary>Recorded online proxy and context setup (sanitized reference)</summary>

![Arc Cluster Connect proxy listening on port 47011 and updating a kubeconfig](../_images/AKS%20-%20kubectl%20-%20proxy.png)

The proxy is listening and the context is merged into the user's **default**
kubeconfig. This is online Arc access. Follow Part A's current commands with
explicit subscription, dedicated `--file` and `--kube-context`, rather than
copying this older command's environment-variable/default-file assumptions.

![Sanitized kubeconfig view showing a localhost proxy endpoint and localbox-aks context](../_images/AKS%20-%20kubectl%20-%20config.png)

The certificate content is obscured and the token shown is a placeholder.
The localhost endpoint identifies the proxy path, **not direct/offline cluster
access**. Do not copy this configuration or publish unredacted `--raw` output.

![Earlier kubeconfig export followed by a context listing identifying localbox-aks](../_images/AKS%20-%20kubectl%20-%20configfile.png)

The **NAME** column identifies `localbox-aks`. The earlier export shown here
preserves the existing proxy endpoint/certificate; it does not refresh stale
credentials. Prefer the running proxy writing the dedicated config directly as
documented above. Never capture or commit a real credential-bearing export.

</details>

#### 2. LocalRegistry

Ask the operator which **existing registry** the Linux worker nodes can resolve,
reach and trust without internet access. Neither this repository nor the
presence of `localbox-aks` guarantees that a registry has been installed.
`registry.lab.example:5000` is only a placeholder.

Set only the registry hostname and optional port, for example
`registry.example.internal:5000`: no `https://`, trailing slash or repository.
This is not the Kubernetes API address, Azure Local cluster name or a directory
on the jumpbox. The registry must already contain the selected image, have
trusted TLS and allow node pulls. Use the namespace-local secret procedure below
if authentication is required. Do not configure an insecure registry, change
shared node trust or deploy a new registry during the use case.

If no suitable registry/image exists, image staging is a separate operator
prerequisite. Do not substitute Docker Hub/ACR internet pulls and call the result
disconnected.

#### 3. ContainerImage

Obtain an approved **Linux nginx-compatible** image from that registry: it must
listen on port 80 and serve `/usr/share/nginx/html`. An arbitrary system image
already used by AKS will not work for this application. Confirm that it supports
the worker nodes' OS/architecture.

The required format is:

```text
<LocalRegistry>/<repository>@sha256:<64 lowercase hexadecimal characters>
```

For example, the repository could be `azldemo/web`; it need not have that name
when reusing an existing approved image. Obtain the manifest digest from the
registry's UI/tooling or ask the operator for the full destination reference.
Do not use a tag alone, a Docker image ID or an unrelated source registry digest.

If Docker is already available on a preparation client with registry access,
you can inspect an existing approved tag without pushing or changing the cluster:

```powershell
$candidate = '<registry-host:port>/<approved-repository>:<approved-tag>'
docker pull $candidate
if ($LASTEXITCODE -ne 0) { throw 'Image pull failed; resolve registry access before continuing.' }
docker image inspect $candidate --format '{{json .RepoDigests}}'
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect the image digest.' }
```

Choose the RepoDigest matching the **destination registry and repository**.
Docker/login is optional preparation tooling, not required by the Kubernetes
demo itself. Handle credentials through approved tooling, not this config or
command-line passwords. A successful client pull does not prove node access;
the application rollout must also succeed. For mixed-architecture nodes, have
the operator confirm a suitable multi-platform digest.

The optional [image-copy helper](Copy-WorkshopImage.ps1) is only for separately
approved **online preparation**: it pulls a reviewed digest-pinned source and
pushes `azldemo/web:workshop` into an existing registry, then prints the local
digest reference. It does not create/configure a registry. Do not run it during
the shared-cluster use case; any newly staged image needs operator-managed
cleanup, not namespace cleanup.

After replacing the placeholders in your private config, verify:

```powershell
.\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf
```

Readiness checks the cluster/API; WhatIf checks the application target and image
reference format, **not registry availability or pull permissions**. The later
real Deploy and successful rollout verify that nodes can run the image.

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

### Start the LocalBox proxy first (Terminal 1, online only)

If `AllowLocalKubeProxy = $true`, open a **separate PowerShell terminal** in the
repository and run this **before** readiness or application commands. Use the
explicitly authenticated CLI cloud/tenant/subscription prepared in chapter 00.
Skip this step for direct API access or Disconnected mode.

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
az connectedk8s proxy `
    --name $c.AKS.Name `
    --resource-group $c.AKS.ResourceGroup `
    --subscription $c.ControlPlane.SubscriptionId `
    --file $c.KubeconfigPath `
    --kube-context $c.KubeContext
```

Wait for the proxy to report that it is listening and the kubeconfig is ready.
**Leave Terminal 1 running.** If the command fails, resolve that error first;
do not continue using a leftover kubeconfig. Do not launch a second proxy on
the same port if your existing demo proxy is already running with this file/context.

### Inspect and check readiness (Terminal 2)

In another terminal in the repository, verify the proxy connection if used,
then run the read-only infrastructure checks:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    get nodes -o wide --request-timeout=15s
# Continue only if the Kubernetes API call succeeded:
.\09-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Inspect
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

Continue in **Terminal 2**; keep the online proxy in Terminal 1 running if used.

```powershell
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Verify
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Scale -Replicas 3
```

The rendered manifest creates only the labelled namespace, ConfigMap, Deployment
and Service: **ClusterIP** by default, or **LoadBalancer** when explicitly selected
below. It installs no load-balancer/ingress controller, address pool, persistent
volumes, CRDs, cluster roles or node configuration. The helper waits for rollout
and checks image/available replica count. A successful apply alone is not proof
that the application runs. Three replicas do not imply three nodes or fault domains.

For the default ClusterIP Service, use a second terminal:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    -n azldemo-workload port-forward service/web 8080:80 --address 127.0.0.1
# Browse http://127.0.0.1:8080 on the client.
```

Expected: "Azure Local - local workload", ready pods on the existing AKS nodes,
and the approved local image reference. For pull failures inspect namespace
events and existing registry access; never download a public fallback silently.

#### Recorded application replica scale-out

![Three web application pods showing Running and one ready container each on different nodes](../_images/AKS%20-%20Pods%20-%20Skaled.png)

The three `web-*` pods each show **1/1 Ready**, Running and zero restarts,
on three different node names. This is application scale-out, not a node-pool
change. It does not show the earlier one-replica baseline, namespace ownership
label, configured image digest or distinct fault domains; verify those separately.

### Optional: browser access through a LoadBalancer Service

Use this to open the website directly from a browser in the demo network,
without `kubectl port-forward`. Prerequisites to confirm with the cluster operator:

- The existing AKS deployment already supports Kubernetes `type: LoadBalancer`,
  using its release-supported controller/integration and an approved address pool.
  Do not assume a cloud-style public IP is provided just because AKS is Arc-connected.
- The pool has a free address approved for this demo. Its subnet/routing must
  allow the browser machine to reach the assigned address on **TCP 80**.
- The controller can allocate and later release per-Service resources. Do not
  install MetalLB, change SDN, create a pool or broaden shared firewall rules
  as part of this shared-cluster demonstration.

Set this **top-level** value in your private configuration:

```powershell
KubernetesServiceType = 'LoadBalancer'
```

The default (also used when the setting is absent) is `ClusterIP`. No fixed IP,
provider-specific annotation or new shared controller is configured by the demo.
If the existing integration requires such settings, have the operator confirm
them first rather than guessing an IP or changing the shared pool.

Deploy or update the existing application:

```powershell
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf
.\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy
```

After the pods are ready, the helper waits up to another **120 seconds** for the
Service's load-balancer ingress address and prints each assigned browser URL:

```text
Browser URL (verify from the demo network): http://<assigned-IP-or-hostname>/
```

Open that URL on the demo VM/jumpbox with routing to the Service address.
For example, `http://10.10.0.200/` would use port 80, **not** a NodePort or the
Kubernetes API port; this IP is illustrative, not a reserved address.
An address assignment alone is not an HTTP reachability test: confirm that the
page displays "Azure Local - local workload". This is an unauthenticated HTTP
demo page; expose it only to the approved demo network, not the public internet.

The browser connects directly to the Service address, not through the Arc proxy.
Keep the proxy running for management/cleanup if your kubeconfig uses it.
If the browser is outside the lab network, use an approved lab desktop/network
path; a successful proxy connection does not establish a route to the VIP.

If assignment times out or `EXTERNAL-IP` stays `<pending>`, inspect:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
$k = @('--kubeconfig', $c.KubeconfigPath, '--context', $c.KubeContext)
kubectl @k -n azldemo-workload get service web -o wide
kubectl @k -n azldemo-workload describe service web
kubectl @k -n azldemo-workload get events --sort-by=.metadata.creationTimestamp
```

Stop and ask the operator to check the existing controller and available pool;
do not treat a Pending Service as successful exposure. If an address is assigned
but HTTP fails, check pod readiness, Service endpoints and the browser-to-VIP
network path. Do not alter shared networking to hide an image-pull/startup error.

`Verify` and `Scale` also check/report the address when LoadBalancer is selected.
To return to the default, set `KubernetesServiceType = 'ClusterIP'` and run Deploy;
this may reset application replicas to the manifest's initial one. The controller
should release the old per-Service allocation; have the operator confirm release.
Deleting the workshop namespace performs final cleanup as described below.

#### Recorded load-balancer allocation and browser result

![Existing ARP-advertised load-balancer pool with address range 10.10.0.20 through 10.10.0.50](../_images/AKS%20-%20Network%20-%20ARP%20LB.png)

The recorded pool **`arpmetallab`** is Succeeded, uses **ARP** advertisement and
contains **`10.10.0.20-10.10.0.50`**. This is existing shared configuration,
not a pool created by the demo. Do not recreate it or assume its addresses are
available in another environment.

![Namespace-local web LoadBalancer Service with external IP 10.10.0.20](../_images/AKS%20-%20Service%20with%20External%20URL.png)

The Service is explicitly in **`azldemo-workload`**: `web` is **LoadBalancer**,
with ClusterIP **`10.103.251.2`**, external/VIP **`10.10.0.20`** and
**`80:31309/TCP`**. The browser uses **`http://10.10.0.20/`**, not the ClusterIP,
the NodePort 31309 or the Arc proxy's localhost port. "External" means external
to the Kubernetes Service network here, not necessarily a public-internet IP.

![Browser inside the lab displaying the Azure Local workshop page at 10.10.0.20](../_images/AKS%20-%20internal%20Browser.png)

This records successful HTTP access to the matching VIP from inside the lab.
It does not prove access from an outside client, image pulls without internet,
or disconnected management. The page's "locally mirrored content" wording is
static demonstration text, **not verification of the deployed image's registry**.
The address is plain HTTP and appropriate only for the approved demo network.
Capture fresh namespace absence and VIP release after cleanup; none of these
screenshots proves that resources were subsequently removed.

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
DNS and Arc services, not the demo's namespace-local `web` Service.

![Existing shared Kubernetes and Arc ClusterIP services](../_images/AKS%20-%20Services.png)

</details>

## Reset / cleanup: preserve localbox-aks (7 minutes)

1. If used, stop the port-forward in its terminal with **Ctrl+C**; close the browser tab.
   For LoadBalancer mode, record the assigned address so its release can be checked.
2. Remove the entire workshop-owned namespace, including any optional pull secret,
   service account changes, ConfigMap, Service, Deployment, ReplicaSets and pods:

   ```powershell
   .\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove -WhatIf
   .\09-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove
   ```

   The wrapper requires the ownership label, waits for deletion and checks that
   the namespace is absent. Repeating Remove when it is already absent is safe.
   A terminating namespace, timeout or API error is a cleanup failure, not success.
   Do not force-remove finalizers or delete cluster resources to unblock it.
   LoadBalancer Service deletion asks the existing controller to release its
   per-Service allocation. Have the operator confirm the recorded VIP/allocation
   was released; do not delete the shared controller, pool or unrelated addresses.

3. Verify that the preexisting service remains healthy and its pools/nodes remain:

   ```powershell
   .\09-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Inspect
   $c = Import-PowerShellDataFile .\Workshop.local.psd1
   kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext get nodes -o wide
   kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
       get namespace azldemo-workload --ignore-not-found
   ```

   The final command should emit no namespace. Check the command's exit code too;
   a connection/authorization error is not proof of absence. Compare node pools
   and other preexisting workloads with their pre-demo state.

4. If you started a dedicated proxy for this demo, stop it with **Ctrl+C** only
   after namespace cleanup and final verification. Leave preexisting/shared
   proxy sessions untouched. Close demo terminals holding credentials.
   If you created a **dedicated** local
   kubeconfig for this demonstration, remove that exact recorded file now using
   `Remove-Item -LiteralPath '<exact-demo-only-kubeconfig-path>'`; do not delete or
   edit a preexisting/shared kubeconfig. No registry image or ARM resources were
   created directly by the helper. Any controller-managed per-Service load-balancer
   resources must have been released through Service deletion.

5. Complete [chapter 10's remaining local/external checklist](../10-scoped-cleanup/README.md#local-and-external-cleanup-checklist),
   including any separately staged registry tag `azldemo/web:workshop`, demo-only
   client image references and additional kubeconfig copies. Namespace deletion
   does not remove these. Preserve shared registry images and all preexisting files.

**Never run `az aksarc delete`, delete `localbox-aks` in the portal, remove node
pools, or delete its Azure Local cluster RG.** Section 10 is only for the separate
VM/storage sandbox; its safety checks protect `AKS.ResourceGroup` and refuse a
sandbox containing Kubernetes cluster resources. Deleting the sandbox RG does
not clean Kubernetes objects on this shared cluster: complete namespace cleanup
here first.

For the shorter workshop, reuse this same cluster and shorten application
discussion; do not replace application scaling with shared node-pool changes.

Still to capture: **demo-specific** namespace/ownership label, `web` Deployment
and verified image reference, one-replica baseline paired with the recorded
three-pod state, released LoadBalancer allocation, fresh namespace absence after
cleanup and preserved cluster/node pools. The new Service/browser screenshots
cover exposure and page delivery, not cleanup or offline image provenance.
Do not capture kubeconfig secrets.

## References

- [AKS on Azure Local](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/overview)
- [Disconnected AKS control plane](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/disconnected-operations/overview)
- [Managed node pools (read-only explanation here)](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/hyperconverged/manage-node-pools)
