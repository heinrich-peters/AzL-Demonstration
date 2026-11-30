# 05 - AKS on Azure Local: managed infrastructure, then applications (40 minutes)

## Two APIs, different responsibilities (5 minutes)

```text
Portal / az aksarc -> Azure Local control plane -> AKS cluster and node pools
kubectl            -> that cluster's Kubernetes API -> namespaces, apps and pods
```

**We do not create Kubernetes manually on hosts.** AKS provisions and operates
its infrastructure through Azure Local resource providers. `kubectl` is still
the normal application interface after the platform has created the cluster;
it is not a replacement for AKS infrastructure management.

In LocalBox, `az aksarc` targets public ARM (online stand-in). In actual
disconnected operations, it targets the installed local ARM/control plane.
The script checks the explicit `ControlPlane` cloud/endpoint/tenant/subscription.
Selecting `Disconnected` does not install a control plane or stage images.

## Prepare before the workshop

- Keep the LocalBox system/management clusters untouched. Create a **dedicated
  disposable AKS workload cluster** with an `azldemo-` name in the demo workload RG.
  Existing AKS infrastructure alone is not that cluster.
- Fill in `AKS`: existing custom location/logical network IDs, advertised location,
  supported **staged** Kubernetes version, 1-3 nodes and an existing SSH public-key
  file. Keep its private key secure, outside the repository. Prepare capacity,
  IPs, DNS, NTP, PKI and AKS node images using the release's supported workflows.
- LocalBox uses an Entra admin group for the online experience. In disconnected
  mode the script does **not** pass an Entra group; prepare the appliance's
  supported local authentication and credential-retrieval workflow.
- Use versions of CLI/extensions matched to the deployment. Do not install
  current public extensions indiscriminately on a disconnected client.
- Cluster creation can exceed this workshop slot. Rehearse/provision beforehand
  and show the request and captured deployment if needed; never call generic
  manual Kubernetes installation a substitute.

## Part A - Azure Local AKS infrastructure (15 minutes)

```powershell
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Create -WhatIf
# Real platform-managed workload-cluster creation, potentially long running:
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Create
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Inspect
```

The script uses `az aksarc create` with explicit custom location, logical network,
version, SSH public key and node count. It rejects an existing name instead of
adopting an unknown cluster. Creation is a platform operation; the script never
logs into a host or creates its worker VMs manually.

Show the managed cluster, deployment/provisioning state and node pools in the
appropriate portal/API. On a disconnected appliance use its **local** portal;
portal feature availability differs by release. CLI creation is the fallback
when a blade is not supported, not native host provisioning.

After creation, list the pools and set `AKS.NodePoolName` to the actual dedicated
pool. With available capacity, demonstrate **infrastructure** scaling:

```powershell
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action ScaleNodePool -NodeCount 2 -WhatIf
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action ScaleNodePool -NodeCount 2
```

It verifies the management API's requested count, successful provisioning and
ready replica count. Confirm Ready nodes with the Kubernetes API too.
Scaling nodes is different from scaling application replicas below. Do not change
AKS worker VMs directly or scale any shared/system cluster.

References:
[disconnected AKS control plane](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/disconnected-operations/overview),
[create AKS through CLI](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/aks-create-clusters-cli),
[managed node pools](https://learn.microsoft.com/en-us/azure/aks-hybrid-edge/local/hyperconverged/manage-node-pools).

## Retrieve credentials through the control plane

Use the release-supported `az aksarc get-credentials` command with the dedicated
cluster's name/RG/subscription and an explicit private output file. Check its
installed `--help` for supported flags. Where permitted, local admin credentials
can be retrieved using `--admin`; never disable a policy that forbids them merely
for this demo. Select the resulting direct API context in `KubeContext` and
`KubeconfigPath`. Protect the file with user-only ACLs.

For a disconnected claim the credentials must work without public Entra refresh
or an Arc cloud proxy. Do not use `az connectedk8s proxy` as evidence of offline
access. The sample application wrapper rejects loopback, non-HTTPS and external
authentication plugins. Confirm the direct endpoint resolves/routes to **this
AKS workload cluster**; the wrapper cannot prove locality from its hostname.

## Stage application content

The cluster/node images and application container images are separate supply chains.
Prepare a local OCI registry reachable from **all workload nodes**, with trusted
CA, node-side DNS/routing and approved pull authentication.

While connected, use an approved digest-pinned nginx-compatible Linux image that
serves port 80 from `/usr/share/nginx/html`:

```powershell
.\05-local-kubernetes\Copy-WorkshopImage.ps1 `
    -SourceImage 'docker.io/library/nginx@sha256:<approved-real-digest>' `
    -LocalRegistry 'registry.lab.example:5000' -WhatIf
# Fill the real digest, review, then repeat without -WhatIf.
```

Docker must already be installed/logged in on the preparation machine.
Set `ContainerImage` to the resulting **local registry digest**, and
`LocalRegistry` to the matching registry. Do not use insecure registries or TLS
bypasses. For private pulls, prepare the labelled namespace and imagePullSecret
using approved secret tooling, then attach it to the default service account:

```powershell
# Namespace must be azldemo-workload, labelled workshop=AzureLocalDisconnectedDemo.
# Secret registry-pull must already exist; do not put credentials in this repo.
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    -n azldemo-workload patch serviceaccount default --type merge `
    -p '{"imagePullSecrets":[{"name":"registry-pull"}]}'
```

The sample otherwise assumes anonymous image reads inside the private lab.
A cached image alone does not prove a disconnected fresh pull: rehearse with
approved network evidence and the actual local registry.

## Part B - Application on the managed AKS cluster (15 minutes)

```powershell
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Deploy
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Verify
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Scale -Replicas 3
```

This creates one labelled namespace, ConfigMap, deployment and ClusterIP service.
It waits for rollout and checks image/available replica count. A successful
`apply` alone is not successful workload execution. Three application replicas
do not guarantee three nodes or fault-domain placement.

In a second terminal:

```powershell
$c = Import-PowerShellDataFile .\Workshop.local.psd1
kubectl --kubeconfig $c.KubeconfigPath --context $c.KubeContext `
    -n azldemo-workload port-forward service/web 8080:80 --address 127.0.0.1
# Browse http://127.0.0.1:8080 on the client. Stop with Ctrl+C afterward.
```

Expected: "Azure Local - local workload", ready pods on the managed AKS nodes,
and locally mirrored image references. For pull failures inspect events, registry
auth/trust and **node-side** DNS/routes rather than downloading a public fallback.

## Reset / cleanup (5 minutes)

Remove the application namespace first:

```powershell
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove -WhatIf
.\05-local-kubernetes\Invoke-KubernetesDemo.ps1 -Action Remove
# Optionally restore the dedicated managed pool to its rehearsed baseline:
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action ScaleNodePool -NodeCount 1
```

Then delete the disposable AKS cluster through its control plane:

```powershell
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Remove -WhatIf
.\05-local-kubernetes\Invoke-AzureLocalAKS.ps1 -Action Remove
```

The wrapper uses `az aksarc delete` and verifies absence from the managed cluster
list. Do this **before RG cleanup**; allow provider cleanup to
finish. Do not remove worker VMs manually. Section 06 must not accidentally
contain a shared cluster. Registry images and SSH keys are external to the RG.

Screenshots: AKS creation/deployment, managed node pools before/after scaling,
credential-retrieval workflow without secrets, and the application on those nodes.
