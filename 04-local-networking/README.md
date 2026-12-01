# 04 - Azure Local logical networks, NICs and SDN (25 minutes)

## Management view (5 minutes)

Show Azure Local networking **resources**, not Hyper-V switch administration:

```text
Azure Local VM resource -> Azure Local NIC resource -> logical network
  -> configured address pool / DNS / gateway / VLAN or supported SDN topology
  -> guest application
```

The outer Azure VNet/NSG hosts the LocalBox simulation. It is not the nested
Azure Local logical network or SDN tenant network. In production disconnected
operations these resources are managed through the local ARM resource providers.

## Inspect through the control plane (10 minutes)

```powershell
.\04-local-networking\Show-AzureLocalNetwork.ps1
.\04-local-networking\Test-LocalWorkload.ps1 -ProbeHttp
```

The script reads the same managed VM's NIC references, resolves NIC resources
and displays the configured logical network through ARM. Trace the actual IDs,
address allocation, DNS, gateway and subnet in the output and portal.
No host remoting, `Get-VMSwitch`, `Get-NetAdapter`, VLAN changes or infrastructure
reconfiguration is needed. The HTTP probe is a **guest application test**, not
an alternative management plane.

Disconnected portal limitations are release-specific: current documentation
requires NIC creation through CLI, and logical-network blades may not fully
load. Use the local API/CLI rather than promising every public portal blade.
Shared networks were prepared before the workshop; this demo only reads them.

## Recorded network security choices

These are **online portal creation forms**, not the resulting network's applied
policy or a connectivity test. The selected logical network shows static IPv4
with automatic address allocation; this is not evidence that DHCP is used.

**None:** no NSG selected in this form. This does not bypass the guest firewall
or prove internet reachability; the warning must be read in the context of actual
routing and the outer hosting network.

![Azure Local NIC creation with no NSG selected](../_images/VM%20create%20-%20Network%20-%20NSG%2001.png)

**Basic:** the form proposes selected inbound ports, here RDP. This is an example,
not a recommendation to expose RDP publicly. Review permitted sources and effective
rules before applying anything.

![Azure Local NIC creation with Basic NSG and RDP selected](../_images/VM%20create%20-%20Network%20-%20NSG%2002.png)

**Advanced:** the form selects an existing NSG. Inspect that NSG's rules and actual
NIC/logical-network association to establish what is enforced.

![Azure Local NIC creation with an existing NSG selected](../_images/VM%20create%20-%20Network%20-%20NSG%2003.png)

## Prepared SDN walkthrough (5 minutes)

If a tenant SDN topology is already configured and supported for the demonstrated
release, show its managed virtual network/subnet and existing policy through the
supported Azure Local management experience. Contrast network traffic policy
with Azure RBAC management authorization.

Enabling SDN infrastructure alone does not demonstrate tenant isolation or prove
every VM NIC uses an overlay. If no tenant network is configured, keep this part
architectural. Do not improvise Network Controller, gateway, switch or ACL changes.

### Network Controller architecture reference

![Conceptual Network Controller on Failover Cluster architecture marked Preview](../_images/network-controller-architecture.png)

The supplied diagram is explicitly labelled **Preview**. It illustrates the
management policy path through Network Controller, host agents and the virtual
filtering platform, separate from guest traffic. It is not a capture of this
LocalBox's configured SDN architecture or evidence that this preview topology is
deployed/supported on the selected release. Confirm the actual deployment before
mapping the diagram to the lab; do not reconfigure hosts to match it.

## Acceptance / reset (5 minutes)

The managed NIC references the intended logical network and the guest application
is reachable on its configured local port. An explicit probe failure means inspect
the VM state, guest service/firewall, assigned IP/DNS, routing and managed-network
configuration. ICMP alone is not application health.

No changes are made here. For an outage comparison, stop/start only the managed
demo VM through section 03's control-plane action. Never stop AD/router/SDN/AKS
system VMs or rewire a host NIC as part of this workshop.

Screenshots: NIC and logical-network ARM IDs, address/DNS settings, prepared SDN
topology, and a diagram separating LocalBox's outer Azure hosting network.
