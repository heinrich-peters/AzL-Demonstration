# 06 - Azure Local logical networks, NICs and SDN (15 minutes)

## Management view (3 minutes)

Show Azure Local networking **resources**, not Hyper-V switch administration:

```text
Azure Local VM resource -> Azure Local NIC resource -> logical network
  -> configured address pool / DNS / gateway / VLAN or supported SDN topology
  -> guest application
```

The outer Azure VNet/NSG hosts the LocalBox simulation. It is not the nested
Azure Local logical network or SDN tenant network. In production disconnected
operations these resources are managed through the local ARM resource providers.

## Inspect through the control plane (5 minutes)

```powershell
.\06-local-networking\Show-AzureLocalNetwork.ps1
.\06-local-networking\Test-LocalWorkload.ps1 -ProbeHttp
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

### Recorded logical networks and managed NICs

![Azure Local logical network inventory with AKS VLAN 110 and VM VLAN 200 entries](../_images/AzL%20-%20Logical%20Networks.png)

The connected inventory lists **`localbox-aks-lnet-vlan110`** and
**`localbox-vm-lnet-vlan200`**, both Succeeded. The names alone do not verify
VLAN configuration; the list does not expose subnet/pool/DNS/gateway details.
Its `eastus` location is recorded ARM metadata, not a required workshop setting.

![Managed NIC inventory mapping the disposable Bicep NIC and other guests to the VM logical network](../_images/VM%20-%20Vm%20network%20interfaces.png)

The Bicep entry maps **`azldemo-bicep-nic`** in **`rg-azldemo-workshop`** to
**`localbox-vm-lnet-vlan200`**, with recorded IP **`192.168.200.3`** and guest
**`azldemo-bicep`**. The other NICs belong to different guests/RGs. This supports
the managed-resource dependency chain; it does not prove DNS, application health
or NSG enforcement. Do not copy addresses into config without checking live state.
The newer [guest SSH view](../05-local-vm-lifecycle/README.md#recorded-portal-and-guest-ssh-session)
and [BGInfo desktop](../04-bicep-automation/README.md#recorded-bginfo-desktop-result)
show the same guest IP. This is a useful inventory-to-guest consistency check,
not evidence that the unrelated Win11 NSG probes below apply to this VM.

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

### Recorded NSG rules and connectivity probes

<details>
<summary>Existing rule configuration and separate RDP test results</summary>

![Configured NSG with a host-specific RDP allow rule and logical-network and NIC association counts](../_images/VM%20-%20NSG%20-%20Allow%20RDP%20Host%20Only.png)

Unlike the creation forms, this view shows a **Succeeded** inbound rule at
priority **100**, port **3389**, source **`192.168.200.250`**, action Allow,
and associations with **one logical network and one VM NIC**. The exact associated
resource IDs are not expanded. Do not assume it applies to the Bicep NIC.

![Internal RDP rule edit with a successful-save notification](../_images/VM%20-%20NSG%20-%20Allow%20internal%20RDP.png)

The rule editor records **`AllowInternalRDP`**, priority **200**, source
**`192.168.200.1/24`**, destination port **3389**, and a successful edit notification.
It is a configured rule example, not a reason to edit shared NSGs live.

![RDP probes to Win11 by name and IP reporting TcpTestSucceeded False](../_images/VM%20-%20NSG%20-%20no%20Access.png)

![RDP probes to Win11 by name and IP reporting TcpTestSucceeded True](../_images/VM%20-%20NSG%20-%20Access%20granted.png)

These separate tests target **Win11 / `192.168.200.2`**, not the Bicep guest,
and show failed versus successful TCP 3389 connectivity from **`192.168.1.254`**.
That source is neither the host-specific allowed address nor inside the displayed
`192.168.200.0/24` source range. Therefore these captures **do not establish that
either displayed rule caused the change**. A failed TCP probe alone also cannot
distinguish NSG denial from routing, a stopped service or guest firewall.

For a causal before/after demonstration, record the same source, destination,
rule association and effective policy alongside the probes. Preserve the existing
shared configuration; these supplied screenshots are read-only discussion evidence.

</details>

## Prepared SDN walkthrough (4 minutes)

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

## Acceptance / reset (3 minutes)

The managed NIC references the intended logical network and the guest application
is reachable on its configured local port. An explicit probe failure means inspect
the VM state, guest service/firewall, assigned IP/DNS, routing and managed-network
configuration. ICMP alone is not application health.

No changes are made here. For an outage comparison, stop/start only the managed
demo VM through section 05's control-plane action. Never stop AD/router/SDN/AKS
system VMs or rewire a host NIC as part of this workshop.

Screenshots: NIC and logical-network ARM IDs, address/DNS settings, prepared SDN
topology, and a diagram separating LocalBox's outer Azure hosting network.
