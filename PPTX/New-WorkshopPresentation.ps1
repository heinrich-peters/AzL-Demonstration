[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot 'Azure-Local-Live-Demo-Companion.pptx'),
    [string]$PreviewDirectory
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$colors = @{
    Ink = '102D3B'
    Teal = '007D83'
    Mint = 'BCF1DD'
    Amber = '9A4F06'
    PaleAmber = 'FFF0DB'
    Paper = 'F1F5F7'
    White = 'FFFFFF'
    Muted = '486371'
    Border = 'D3E0E5'
}
$slides = [ordered]@{}
$links = [Collections.Generic.List[object]]::new()
$presentation = $null
$application = $null

function Get-Color([string]$Value) {
    return [Convert]::ToInt32($Value.Substring(0, 2), 16) +
        256 * [Convert]::ToInt32($Value.Substring(2, 2), 16) +
        65536 * [Convert]::ToInt32($Value.Substring(4, 2), 16)
}

function Add-Box($Slide, $X, $Y, $W, $H, $Fill, $Border = $Fill, [int]$Kind = 1) {
    $shape = $Slide.Shapes.AddShape($Kind, $X * 72, $Y * 72, $W * 72, $H * 72)
    $shape.Fill.Solid()
    $shape.Fill.ForeColor.RGB = Get-Color $Fill
    $shape.Line.ForeColor.RGB = Get-Color $Border
    $shape.Line.Weight = 0.6
    return $shape
}

function Add-Text($Slide, [string]$Text, $X, $Y, $W, $H, $Size = 20,
    $Color = $colors.Ink, [bool]$Bold = $false, [string]$Font = 'Calibri') {
    $shape = $Slide.Shapes.AddTextbox(1, $X * 72, $Y * 72, $W * 72, $H * 72)
    $shape.TextFrame2.MarginLeft = 0
    $shape.TextFrame2.MarginRight = 0
    $shape.TextFrame2.MarginTop = 0
    $shape.TextFrame2.MarginBottom = 0
    $shape.TextFrame2.WordWrap = -1
    $shape.TextFrame2.AutoSize = 0
    $range = $shape.TextFrame2.TextRange
    $range.Text = $Text
    $range.Font.Name = $Font
    $range.Font.Size = $Size
    $range.Font.Bold = if ($Bold) { -1 } else { 0 }
    $range.Font.Fill.ForeColor.RGB = Get-Color $Color
    $range.ParagraphFormat.SpaceAfter = 0
    $shape.Height = $H * 72
    return $shape
}

function Add-Notes($Slide, [string]$Text, [string]$Chapter) {
    $source = if ($Chapter) {
        "`r`n`r`nRUNBOOK: ..\$Chapter\README.md (relative to this deck). The runbook is authoritative for commands and safety checks."
    } else { '' }
    $Slide.NotesPage.Shapes.Placeholders.Item(2).TextFrame.TextRange.Text =
        $Text + $source + "`r`n`r`nCONTEXT: Prepared 2 December 2026 from this repository. Screenshots are recorded connected LocalBox/public-Azure evidence, not proof of an installed disconnected control plane. Rehearse against the selected release. Review lab identifiers before external distribution."
}

function Add-Link($Shape, [string]$Target) {
    $links.Add([pscustomobject]@{ Shape = $Shape; Target = $Target })
}

function Add-Button($Slide, [string]$Label, [string]$Target, $X, $Y, $W = 2.4) {
    $shape = Add-Box $Slide $X $Y $W 0.37 $colors.Teal
    $shape.TextFrame2.MarginLeft = 9
    $shape.TextFrame2.MarginRight = 6
    $shape.TextFrame2.MarginTop = 3
    $shape.TextFrame2.MarginBottom = 0
    $shape.TextFrame2.TextRange.Text = $Label
    $shape.TextFrame2.TextRange.Font.Name = 'Calibri'
    $shape.TextFrame2.TextRange.Font.Size = 12
    $shape.TextFrame2.TextRange.Font.Bold = -1
    $shape.TextFrame2.TextRange.Font.Fill.ForeColor.RGB = Get-Color $colors.White
    Add-Link $shape $Target
}

function New-Slide([string]$Key, [string]$Title, [string]$Kicker, [string]$Badge,
    [string]$Chapter, [string]$Notes, [bool]$Dark = $false, [bool]$Hidden = $false) {
    $slide = $presentation.Slides.Add($presentation.Slides.Count + 1, 12)
    $slide.Name = $Key
    $slide.FollowMasterBackground = 0
    $slide.Background.Fill.Solid()
    $slide.Background.Fill.ForeColor.RGB = Get-Color $(if ($Dark) { $colors.Ink } else { $colors.Paper })
    $slide.SlideShowTransition.Hidden = if ($Hidden) { -1 } else { 0 }
    $slides[$Key] = $slide
    $fg = if ($Dark) { $colors.White } else { $colors.Ink }
    $muted = if ($Dark) { $colors.Mint } else { $colors.Muted }
    $null = Add-Text $slide $Kicker.ToUpperInvariant() 0.6 0.5 9.5 0.24 11 $muted $true
    $null = Add-Text $slide $Title 0.6 1.0 12.1 0.7 34 $fg $true 'Trebuchet MS'
    if ($Badge) {
        $null = Add-Box $slide 10.1 0.48 2.62 0.32 $(if ($Badge -match 'ONLINE|RECORDED') { $colors.PaleAmber } else { $colors.Mint })
        $null = Add-Text $slide $Badge 10.22 0.535 2.38 0.22 10 $colors.Ink $true
    }
    $footer = Add-Text $slide $(if ($Hidden) { 'BACKUP INDEX  /  RECORDED EVIDENCE' } else { 'AZURE LOCAL  /  LIVE DEMO COMPANION' }) 0.6 6.78 4.9 0.22 10 $muted
    if ($Hidden) { Add-Link $footer 'backup-index' }
    $null = Add-Text $slide ('{0:00}' -f $slide.SlideIndex) 12.15 6.78 0.55 0.22 10 $muted
    if ($Chapter) {
        $source = Add-Text $slide "Runbook: $Chapter" 5.3 6.78 6.55 0.22 10 $muted
        $source.ActionSettings.Item(1).Action = 7
        $source.ActionSettings.Item(1).Hyperlink.Address = "..\$Chapter\README.md"
    }
    Add-Notes $slide $Notes $Chapter
    return $slide
}

function Add-Card($Slide, $X, $Y, $W, $H, [string]$Number, [string]$Heading,
    [string]$Body, [bool]$Dark = $false) {
    $fill = if ($Dark) { '1C4351' } else { $colors.White }
    $fg = if ($Dark) { $colors.White } else { $colors.Ink }
    $bodyColor = if ($Dark) { 'D9E9ED' } else { $colors.Muted }
    $null = Add-Box $Slide $X $Y $W $H $fill
    $null = Add-Box $Slide ($X + 0.22) ($Y + 0.25) 0.46 0.46 $colors.Teal
    $null = Add-Text $Slide $Number ($X + 0.3) ($Y + 0.335) 0.35 0.27 14 $colors.White $true
    $null = Add-Text $Slide $Heading ($X + 0.22) ($Y + 0.92) ($W - 0.44) 0.77 23 $fg $true
    $null = Add-Text $Slide $Body ($X + 0.22) ($Y + 1.87) ($W - 0.44) ($H - 2.05) 19 $bodyColor
}

function Add-Takeaway($Slide, [string]$Text) {
    $null = Add-Text $Slide $Text 0.6 6.29 11.95 0.35 18 $colors.Teal $true
}

function Add-ImageFit($Slide, [string]$Name, $X, $Y, $W, $H, [int[]]$Crop) {
    $path = Join-Path (Join-Path $root '_images') $Name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing screenshot: $path" }
    $null = Add-Box $Slide $X $Y $W $H $colors.White $colors.Border
    $image = [Drawing.Image]::FromFile($path)
    $detail = $null
    $temporary = $null
    try {
        if ($Crop) {
            if ($Crop.Count -ne 4 -or $Crop[0] -lt 0 -or $Crop[1] -lt 0 -or
                $Crop[2] -le 0 -or $Crop[3] -le 0 -or
                ($Crop[0] + $Crop[2]) -gt $image.Width -or
                ($Crop[1] + $Crop[3]) -gt $image.Height) {
                throw "Invalid screenshot crop: $Name"
            }
            $detail = $image.Clone([Drawing.Rectangle]::new($Crop[0], $Crop[1], $Crop[2], $Crop[3]), $image.PixelFormat)
            $temporary = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName() + '.png')
            $detail.Save($temporary, [Drawing.Imaging.ImageFormat]::Png)
            $path = $temporary
            $ratio = $Crop[2] / $Crop[3]
        } else {
            $ratio = $image.Width / $image.Height
        }
        $width = [Math]::Min($W - 0.12, ($H - 0.12) * $ratio)
        $height = $width / $ratio
        $picture = $Slide.Shapes.AddPicture($path, 0, -1,
            ($X + ($W - $width) / 2) * 72, ($Y + ($H - $height) / 2) * 72,
            $width * 72, $height * 72)
        $picture.AlternativeText = "Recorded workshop screenshot$(if ($Crop) { ' detail crop' }): $Name"
    } finally {
        if ($null -ne $detail) { $detail.Dispose() }
        $image.Dispose()
        if ($temporary -and (Test-Path -LiteralPath $temporary)) { Remove-Item -LiteralPath $temporary }
    }
}

function Add-Backup([string]$Key, [string]$Title, [string]$Chapter, [string]$Return,
    [string]$Image, [string]$Caption, [string]$Notes) {
    $slide = New-Slide $Key $Title 'Backup / recorded lab evidence' 'RECORDED / ONLINE LAB' $Chapter $Notes $false $true
    Add-ImageFit $slide $Image 0.6 1.95 12.1 4.05
    $null = Add-Text $slide $Caption 0.6 6.12 9.25 0.48 14 $colors.Muted
    Add-Button $slide 'Return to demo' $Return 10.3 6.12
    return $slide
}

try {
    Add-Type -AssemblyName System.Drawing
    $application = New-Object -ComObject PowerPoint.Application
    $presentation = $application.Presentations.Add(0)
    $presentation.PageSetup.SlideWidth = 960
    $presentation.PageSetup.SlideHeight = 540

    $s = New-Slide 'opening' 'Azure Local' 'Disconnected-first customer workshop' 'LIVE DEMO / 3-4 HOURS' '' @'
OPENING, 1 minute within readiness: This is a demonstration-led workshop, not a feature-by-feature lecture. Ask which workloads must continue without public Azure connectivity.
Say explicitly: the target architecture has a separately deployed local portal/ARM and resource providers. This Jumpstart LocalBox uses public Azure as its management stand-in. Do not disconnect its outer Azure VM or imply this installs disconnected operations.
USE: show a cue slide, switch to the live runbook/portal, then return for the next topic. Screenshot buttons open hidden backup slides; their Return buttons restore the demo flow. Use the backup index if live access fails. All screenshots are embedded.
'@ $true
    $null = Add-Text $s 'Disconnected does not mean unmanaged.' 0.6 2.05 8.3 1.45 39 $colors.White $true 'Trebuchet MS'
    $null = Add-Text $s 'Local workloads. A local management plane. Deliberate governance.' 0.6 3.8 7.7 0.95 24 'D9E9ED'
    $null = Add-Box $s 9.3 2.05 3.4 3.72 '1C4351'
    $null = Add-Text $s 'LIVE FIRST' 9.6 2.4 2.8 0.4 24 $colors.Mint $true
    $null = Add-Text $s "Short framing`r`nLive platform workflows`r`nRecorded backup evidence`r`nClear takeaways" 9.6 3.18 2.8 2.1 20 $colors.White
    Add-Button $s 'Open backup index' 'backup-index' 0.6 5.65 2.6
    $null = Add-Text $s 'Lab boundary: connected LocalBox is not the disconnected product.' 0.6 6.18 11.9 0.35 17 $colors.Mint $true

    $s = New-Slide 'agenda' 'The workshop follows one workload journey' 'Live demonstration / 4-hour route' '240 MIN / WITH BREAK' '' @'
FOUR HOURS, matching the repository: 00 readiness 15, 01 portal 15, 02 RBAC 25; 03 tour 20, 04 Bicep 25, 05 VM 20, 06 network 15; break 10; 07 updates 20, 08 Policy 20, 09 Kubernetes 30; 10 cleanup 15 and discussion/buffer 10.
THREE HOURS: readiness 10, portal 10, RBAC 15, tour 15, Bicep 20, VM 15, network 10, break 10, updates 10, Policy 10, AKS 30, cleanup 15, discussion 10. Prestage the VM and Policy assignment. Do not wait for fresh boot, policy propagation or update installation.
The slides consume the chapter slots, not additional lecture time. Both AKS cue slides share the chapter's 30 minutes. Use portal creation as an alternative view of the same VM, not a second deployment.
'@
    $agenda = @(
        @('01','Orient + authorize','00-02 / 55 min','Endpoint, landing zone, RBAC'),
        @('02','Provision + operate','03-06 / 80 min','Inventory, Bicep, VM, network'),
        @('03','Pause','10 min','Questions + quick recap'),
        @('04','Govern + run apps','07-09 / 70 min','Updates, Policy, existing AKS'),
        @('05','Clean + conclude','25 min / includes Q&A','Delete safely; map to production')
    )
    for ($i = 0; $i -lt $agenda.Count; $i++) {
        $x = 0.6 + $i * 2.48
        $null = Add-Box $s $x 2.05 2.18 3.6 $colors.White
        $null = Add-Text $s $agenda[$i][0] ($x + 0.18) 2.28 1.7 0.65 34 $colors.Teal $true
        $null = Add-Text $s $agenda[$i][1] ($x + 0.18) 3.12 1.82 0.85 22 $colors.Ink $true
        $null = Add-Text $s $agenda[$i][2] ($x + 0.18) 4.12 1.82 0.65 16 $colors.Teal $true
        $null = Add-Text $s $agenda[$i][3] ($x + 0.18) 4.92 1.82 0.63 17 $colors.Muted
    }
    Add-Takeaway $s '3-hour option: prestage provisioning; keep the application and cleanup demos.'

    $s = New-Slide 'boundary' 'Two control planes. One management idea.' 'The most important distinction' 'LOCALBOX != OFFLINE' '00-readiness' @'
Explain the two rows before opening the public portal. Workloads running on Azure Local is not the same claim as disconnected management.
LocalBox: public portal / ARM / resource providers, Entra sign-in and public Arc paths depend on connectivity. The outer hosting VM, billing and remote access also remain cloud dependencies.
Production target: a separately installed local control plane with its own local ARM endpoint, subscriptions/RGs and supported providers. Current documented identity integration uses AD FS and AD groups; validate the installed release. Do not promise management groups across disconnected subscriptions or public feature parity.
Reference: https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-overview
Reference: https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-identity
'@
    foreach ($row in @(@(2.05,'THIS LAB / CONNECTED','Public portal + ARM','Azure Local providers','Nested local workloads',$colors.PaleAmber),
                       @(4.05,'PRODUCTION TARGET','Local portal + ARM','Local resource providers','On-premises workloads','E1F5EC'))) {
        $null = Add-Box $s 0.6 $row[0] 12.1 1.65 $row[5]
        $null = Add-Text $s $row[1] 0.85 ($row[0] + 0.2) 3.9 0.25 12 $colors.Muted $true
        for ($j = 0; $j -lt 3; $j++) {
            $null = Add-Text $s $row[$j + 2] (0.85 + 4.0 * $j) ($row[0] + 0.69) 3.42 0.7 22 $colors.Ink $true
            if ($j -lt 2) { $null = Add-Box $s (4.38 + 4.0 * $j) ($row[0] + 0.82) 0.27 0.3 $colors.Teal $colors.Teal 52 }
        }
    }
    Add-Takeaway $s 'A mode flag cannot install a local portal, identity service or resource provider.'

    $s = New-Slide 'readiness' '00 | Know exactly which endpoint you are using' 'Readiness / 15 min' 'VERIFY BEFORE WRITES' '00-readiness' @'
LIVE: show the active CLI cloud, ARM endpoint, tenant and subscription; identify the portal actually installed. Validate both CLI and Az PowerShell contexts because they are independent.
Before workloads: .\00-readiness\Test-WorkshopReadiness.ps1 -SkipVM -SkipKubernetes
Full readiness follows sandbox/workload preparation. Start the approved Arc proxy first if the LocalBox AKS kubeconfig uses it.
PRESTAGE: release-supported tools/extensions, image, DNS/trust/routing, approved credentials and locally available container content. Choosing Disconnected mode does not stage dependencies.
PASS: exact intended endpoint and identity, correct shared resource IDs and rehearsed credentials. Fail closed on mismatches; no TLS bypass or fallback to public Azure.
'@
    Add-Card $s 0.6 2.05 3.8 3.4 '1' 'Target' "Portal + ARM endpoint`r`nTenant + subscription`r`nCLI and PowerShell contexts"
    Add-Card $s 4.75 2.05 3.8 3.4 '2' 'Dependencies' "Images + tools staged`r`nDNS + trusted certificates`r`nRegistry + approved access"
    Add-Card $s 8.9 2.05 3.8 3.4 '3' 'Safety' "Disposable workload RG`r`nShared assets protected`r`nRecorded ownership + IDs"
    Add-Takeaway $s 'Validate the environment you have, not the environment a configuration label implies.'

    $s = New-Slide 'landing' '01 | Organize by ownership and lifecycle' 'Portal + landing-zone principles / 15 min' 'ONLINE COMPARISON' '01-portal-and-landing-zones' @'
LIVE: directory/subscription filtering, read-only outer LocalBox hosting RG, then the separate disposable workload RG, tags and IAM.
Explain public hierarchy: Entra tenant -> management groups -> subscription -> RG -> resources. A subscription trusts one tenant at a time; it is not a user account. An RG is a lifecycle/RBAC scope; RGs cannot nest. RG metadata location does not dictate resource placement.
Landing zone is an operating-model/design foundation covering identity, connectivity, security, operations and automation, not a product or one VNet. Separate shared platform from applications.
Use New-GovernanceSandbox.ps1 -WhatIf then creation only if the approved sandbox does not exist. Inspect an already prestaged known sandbox instead of rerunning create-only tooling.
PUBLIC VS LOCAL: apply design principles locally; do not promise management groups across disconnected subscriptions or identical public billing semantics. Tags describe ownership; they are not security boundaries.
'@
    $steps = @(@('Subscription','Governance boundary'),@('Resource group','Shared lifecycle'),@('Resources','VM + NIC + extensions'))
    for ($i = 0; $i -lt 3; $i++) {
        $y = 2.05 + $i * 1.21
        $null = Add-Box $s 0.6 $y 5.55 1.0 $colors.White
        $null = Add-Text $s $steps[$i][0] 0.85 ($y + 0.14) 4.95 0.41 23 $colors.Ink $true
        $null = Add-Text $s $steps[$i][1] 0.85 ($y + 0.57) 4.95 0.28 17 $colors.Muted
    }
    $null = Add-Box $s 6.55 2.05 6.15 3.42 $colors.Ink
    $null = Add-Text $s 'A landing zone separates concerns' 6.85 2.32 5.55 0.8 26 $colors.White $true
    $null = Add-Text $s "PLATFORM: identity, connectivity, management`r`n`r`nWORKLOAD: app ownership, access, lifecycle" 6.85 3.48 5.5 1.65 21 $colors.White
    Add-Button $s 'Hierarchy + IAM backup' 'backup-scope' 0.6 5.62 2.8
    Add-Takeaway $s 'Put resources together only when it is safe to delete them together.'

    $s = New-Slide 'rbac' '02 | Access = principal + role + scope' 'Entra-backed Azure RBAC / 25 min' 'ONLINE / ENTRA + PIM' '02-entra-rbac' @'
LIVE ROUTE: non-admin user in a separate private browser: no active access -> activate eligible Reader group membership -> read succeeds / write gets AuthorizationFailed -> deactivate / verify baseline -> activate Contributor membership -> approved disposable create/change/delete succeeds.
PIM activates GROUP MEMBERSHIP. The groups' Azure RBAC assignments remain active at the sandbox RG. The existing IAM screenshot proves group role assignments, not successful user activation or effective access.
Contributor cannot grant Azure RBAC access. Permissions are additive; Reader does not deny an inherited Contributor grant. Contributor also permits deletion, so never scope this demo to the LocalBox infrastructure RG.
Use a fresh PowerShell process for Test-WorkshopAccess.ps1 after activation. Browser and PowerShell tokens are independent. Refreshing a tab does not prove access removal. A Policy rejection is not an RBAC denial.
DISCONNECTED: local RBAC with the release-supported identity integration, currently documented AD FS/AD groups. Entra/PIM and Windows guest sign-in are separate.
'@
    $roles = @(@('Reader','Inspect','No writes / no access grants'),@('Contributor','Manage + delete','No Azure RBAC access grants'),@('Owner','Manage + grant access','Presenter only'))
    for ($i = 0; $i -lt 3; $i++) {
        $y = 2.05 + $i * 1.1
        $null = Add-Box $s 0.6 $y 12.1 0.9 $colors.White
        $null = Add-Text $s $roles[$i][0] 0.85 ($y + 0.25) 2.5 0.4 23 $colors.Teal $true
        $null = Add-Text $s $roles[$i][1] 3.55 ($y + 0.25) 3.3 0.4 22 $colors.Ink $true
        $null = Add-Text $s $roles[$i][2] 7.1 ($y + 0.29) 5.3 0.38 20 $colors.Muted
    }
    $null = Add-Text $s 'Live: no access  >  Reader  >  no access  >  Contributor' 0.6 5.48 9.1 0.42 21 $colors.Ink $true
    Add-Button $s 'IAM backup' 'backup-scope' 10.3 5.5
    Add-Takeaway $s 'Azure management permission is not guest OS access or Kubernetes authorization.'

    $s = New-Slide 'tour' '03 | Start with the shared platform inventory' 'Azure Local + LocalBox tour / 20 min' 'READ-ONLY INVENTORY' '03-cluster-portal-tour' @'
LIVE: outer Azure hosting VM/RG -> nested two-host Azure Local deployment -> its managed VM and existing localbox-aks inventory.
Inspect cluster version/health, hosts/capacity, custom location/resource bridge, selected Windows image, storage path and logical network. Existing image availability is not proof of guest agent readiness.
Explain that VMs and AKS nodes execute on the nested Azure Local hosts even though public ARM manages this LocalBox. Do not operate backing VMs in Hyper-V Manager.
All shared assets stay outside the disposable workload RG. An RG-limited Contributor does not automatically have use/read access to shared images/network/custom location.
The topology is conceptual, not an assertion that every optional SDN component is installed. No Network Controller deployment or infrastructure modification occurs.
'@
    $null = Add-Box $s 0.6 2.05 7.5 3.75 $colors.Ink
    $null = Add-Text $s 'LOCALBOX HOSTING LAYER / OUTER AZURE VM' 0.9 2.36 6.9 0.3 14 $colors.Mint $true
    $null = Add-Box $s 0.9 2.98 6.9 2.48 '1C4351'
    $null = Add-Text $s 'Nested Azure Local / two hosts' 1.18 3.24 6.3 0.5 27 $colors.White $true
    $null = Add-Text $s "Shared AD / DNS / routing`r`nShared management + network assets`r`nWorkload VM + existing AKS" 1.18 4.0 6.25 1.3 22 $colors.White
    $null = Add-Text $s "Before provisioning:`r`n`r`nImage + storage path`r`nLogical network + DNS`r`nCustom location + bridge" 8.55 2.2 4.1 2.8 22 $colors.Ink $true
    Add-Button $s 'Image inventory backup' 'backup-images' 8.55 5.34 3.4
    Add-Takeaway $s 'Manage Azure Local resources; preserve the infrastructure that makes them possible.'

    $s = New-Slide 'bicep' '04 | One managed VM, declared in Bicep' 'IaC + guest configuration / 25 min' 'ONLINE DEPLOYMENT' '04-bicep-automation' @'
LIVE: show main.bicep parameters, existing shared resource IDs, secure runtime credentials and dependency order. Configuration holds joiner username, AD domain and OU, never passwords.
Run script -WhatIf (PowerShell execution preview), then -Action Preview (actual ARM what-if), review output, then -Action Deploy -JoinDomain with runtime LocalAdminCredential and DomainCredential. The wrapper is LocalBox/public-Azure only and rejects Disconnected mode.
Creates managed NIC, HCI machine, VM instance, WindowsOpenSSH and configureBGInfo; optional domainJoinExtension makes six resources. VM instance -> OpenSSH -> BGInfo -> optional AD join prevents the join reboot interrupting installation.
BGInfo downloads the official Microsoft package over HTTPS during connected deployment, verifies Microsoft signature and registers a per-user desktop updater through machine-wide Run. Later desktop logins use installed files. SSH logins do not trigger this startup entry.
PASS: all applicable operations succeed, output IDs are present, guest reboot/domain secure channel separately verified; inspect current extension state. One screenshot does not prove every-login or standard-user execution.
DISCONNECTED: use the installed release's local API/schema, staged image and supported extension/content delivery. Do not run this public wrapper or public BGInfo download as an offline workflow.
'@
    $flow = @('VM instance','OpenSSH','BGInfo','AD join')
    for ($i = 0; $i -lt 4; $i++) {
        $x = 0.6 + $i * 3.1
        $null = Add-Box $s $x 2.1 2.8 1.05 $(if ($i -eq 3) { $colors.PaleAmber } else { $colors.White })
        $null = Add-Text $s $flow[$i] ($x + 0.2) 2.45 2.4 0.43 25 $colors.Ink $true
        if ($i -lt 3) { $null = Add-Box $s ($x + 2.87) 2.46 0.18 0.28 $colors.Teal $colors.Teal 52 }
    }
    $null = Add-Text $s 'Declare' 0.6 3.65 3.8 0.4 24 $colors.Teal $true
    $null = Add-Text $s "Existing image / network / storage`r`nVM + NIC + guest extensions`r`nOptional AD domain + OU" 0.6 4.25 5.8 1.35 21 $colors.Ink
    $null = Add-Text $s 'Preview, then verify' 6.8 3.65 5.6 0.4 24 $colors.Teal $true
    $null = Add-Text $s "ARM what-if before deployment`r`nCredentials only at runtime`r`nDeployment != guest readiness" 6.8 4.25 5.8 1.35 21 $colors.Ink
    Add-Button $s 'Template + result backup' 'backup-template' 0.6 5.7 3.0
    Add-Button $s 'BGInfo desktop backup' 'backup-bginfo' 3.9 5.7 2.9
    Add-Takeaway $s 'One repeatable management workflow; guest configuration is a separate layer.'

    $s = New-Slide 'vm' '05 | Operate the same Azure Local VM' 'VM lifecycle + Windows guest session / 20 min' 'ARC SSH IS ONLINE' '05-local-vm-lifecycle' @'
LIVE: Inspect -> preview Stop -> Stop only when the installed release supports graceful stop and GracefulStopSupported is confirmed -> Start -> inspect actual requested power state. Do not force power-off as an impromptu alternative.
The wrapper refuses Stop unless supported/configured. Before release 2604 stop semantics can power off the guest; verify the installed release rather than inferring safety from the portal menu.
The portal creation form is an alternative API client; do not submit a second VM. Use the Bicep guest azldemo-bicep / Windows name azlbicep01.
OPTIONAL ONLINE ARC SSH: use the validated chapter command and configured machine ID/local guest account. OpenSSH is already installed by Bicep; do not add a separate installation command. Verify the trusted host key. Azure authorization and Windows local-account authentication are separate.
No direct guest SSH or RDP-over-Arc walkthrough is part of this workshop. The screenshot does not display the initial connection command/host-key check and does not prove the relay transport by itself.
PASS: same managed VM, confirmed state, recovered guest workload, intended hostname/whoami. ARM completion alone is not application recovery.
'@
    Add-Card $s 0.6 2.05 3.8 3.4 '1' 'Inspect' "Same managed resource ID`r`nProvisioning + power state`r`nPortal and CLI agree"
    Add-Card $s 4.75 2.05 3.8 3.4 '2' 'Stop / start' "Release-supported semantics`r`nPreview before mutation`r`nVerify the resulting state"
    Add-Card $s 8.9 2.05 3.8 3.4 '3' 'Guest session' "Arc SSH: online comparison`r`nSeparate guest credentials`r`nhostname + whoami"
    Add-Button $s 'Running VM + guest backup' 'backup-ssh' 0.6 5.82 3.4
    Add-Takeaway $s 'A successful API operation is not proof that the guest application recovered.'

    $s = New-Slide 'network' '06 | Trace the managed network, end to end' 'Logical networks + NICs / 15 min' 'INSPECT / DO NOT REWIRE' '06-local-networking' @'
LIVE: Show-AzureLocalNetwork.ps1 resolves the managed VM -> NIC -> logical-network ARM references. Show the actual subnet, IP allocation, DNS and gateway. Test-LocalWorkload.ps1 -ProbeHttp is a separate application test; it requires a prepared guest HTTP service.
Distinguish outer Azure hosting VNet/NSG, nested Azure Local managed networking/NSGs, and guest OS firewall/service.
Read-only tour; do not edit shared NSGs, VLANs, host adapters, Network Controller or routing. Current disconnected portal limitations can require CLI NIC creation and local APIs for blades that do not load.
The supplied NSG rule screenshots and Win11 probes have different sources than the displayed allowed ranges; do not present them as causal before/after enforcement evidence.
PASS: actual configured IDs and address/DNS mapping; application reachable on the intended port when a guest service is prepared. A TCP failure alone does not distinguish NSG, routing, firewall or missing service.
'@
    $nodes = @('Managed VM','Managed NIC','Logical network','Guest service')
    for ($i = 0; $i -lt 4; $i++) {
        $x = 0.6 + 3.1 * $i
        $null = Add-Box $s $x 2.12 2.8 1.2 $colors.White
        $null = Add-Text $s $nodes[$i] ($x + 0.18) 2.48 2.44 0.65 22 $colors.Ink $true
        if ($i -lt 3) { $null = Add-Box $s ($x + 2.87) 2.6 0.18 0.25 $colors.Teal $colors.Teal 52 }
    }
    $null = Add-Text $s 'Three different traffic-control layers' 0.6 3.88 11.8 0.5 25 $colors.Teal $true
    $null = Add-Text $s "Outer Azure hosting network   /   Nested Azure Local network   /   Guest firewall" 0.6 4.65 11.8 0.95 23 $colors.Ink
    Add-Button $s 'Managed mapping backup' 'backup-network' 0.6 5.65 3.2
    Add-Takeaway $s 'Management authorization, network reachability and application health are different tests.'

    $s = New-Slide 'break' 'Pause / 10 minutes' 'Quick recap before governance + applications' 'BREAK' '' @'
BREAK, 10 minutes. Leave infrastructure untouched. Use this pause to confirm the prepared Policy assignment and image/registry readiness without changing shared configuration.
Recap the three statements on the slide. On return: Update Manager comparison -> Policy -> isolated Kubernetes application -> cleanup.
'@ $true
    $recaps = @('A local workload is not automatically locally managed.','Portal, CLI and Bicep are management clients.','Shared platform assets are never disposable demo resources.')
    for ($i = 0; $i -lt 3; $i++) {
        $null = Add-Box $s 0.6 (2.1 + 1.23 * $i) 0.65 0.65 $colors.Teal
        $null = Add-Text $s ([string]($i + 1)) 0.83 (2.24 + 1.23 * $i) 0.28 0.42 24 $colors.White $true
        $null = Add-Text $s $recaps[$i] 1.6 (2.15 + 1.23 * $i) 10.7 0.85 28 $colors.White $true
    }

    $s = New-Slide 'updates' '07 | Three different update lifecycles' 'Update visibility / 20 min' 'ONLINE COMPARISON' '07-update-manager' @'
LIVE, READ ONLY: public Azure Update Manager > Azure Local inventory and existing solution history, if available. Then compare the Machines view for guest assessment. Do not click Prepare/Install on shared infrastructure or create recurring maintenance assignments.
The supplied screenshot is Machines, not Azure Local solution update inventory. It shows the demo machine checking for updates, not a completed assessment or installation.
DISCONNECTED: infrastructure solution packages, guest Windows/Linux sources and control-plane appliance packages are separate workflows. Stage approved packages, plan maintenance, verify backups/readiness and use the selected release compatibility/order guidance.
Local WSUS or a Linux repository supplies guest content; it does not make public Azure Update Manager scheduling work offline. Agent/extension/network prerequisites must be rehearsed separately.
PASS: audience can distinguish the three update targets. No live shared-host updates, guest patch installs or reboots occur.
'@
    Add-Card $s 0.6 2.05 3.8 3.4 '1' 'Azure Local solution' "Platform lifecycle`r`nSupported local packages`r`nReadiness + update history"
    Add-Card $s 4.75 2.05 3.8 3.4 '2' 'Guest OS' "Windows / Linux patches`r`nLocal update sources`r`nGuest reboot policy"
    Add-Card $s 8.9 2.05 3.8 3.4 '3' 'Local control plane' "Appliance lifecycle`r`nSeparate package + procedure`r`nCompatibility + recovery"
    Add-Button $s 'Recorded inventory' 'backup-updates' 0.6 5.82 2.8
    Add-Takeaway $s 'Local update content does not turn a public Azure management service into an offline service.'

    $s = New-Slide 'policy' '08 | An allowed caller can still be denied' 'Azure Policy guardrail / 20 min' 'ONLINE POLICY PROBE' '08-azure-policy' @'
LIVE: selected built-in Require a tag on resources, Indexed mode, deny effect; assignment azldemo-require-policy-tag scoped to the exact disposable RG; tagName Workshop. This definition checks tag presence, not the value.
Rehearse propagation beforehand. Use a reserved unique empty StorageV2 Standard LRS probe with public network/anonymous access disabled and HTTPS/TLS. Missing Workshop -> expected policy rejection; same intended request with Workshop plus Purpose=Disposable -> successful resource. Record exact assignment/probe IDs.
Existing captures use rg-azldemo-policy-workshop, separate from the VM sandbox, and sa2work/FileStorage rather than the prescribed probe. Do not adopt or recreate those resources from screenshot names.
Distinguish supplied evidence: missing-tag CREATE portal validation; a successful tagged resource; explicit RequestDisallowedByPolicy on a later TAG UPDATE. The latter is not failed storage/RG DELETE and does not prove a backend CREATE denial.
DISCONNECTED: selected built-in definitions/local assignments are supported; current documented limitations exclude compliance dashboard, remediation and exemptions. The public cloud storage probe is not a local storage service.
RESET: exact demo assignment and probe only, in their actual RG; verify absence before chapter 10.
Reference: https://learn.microsoft.com/en-us/azure/azure-local/manage/disconnected-operations-policy
'@
    $null = Add-Box $s 0.6 2.05 5.85 1.0 $colors.Ink
    $null = Add-Text $s 'RBAC: may this caller act here?' 0.85 2.36 5.35 0.42 23 $colors.White $true
    $null = Add-Box $s 6.85 2.05 5.85 1.0 $colors.Teal
    $null = Add-Text $s 'Policy: is this request allowed?' 7.1 2.36 5.35 0.42 23 $colors.White $true
    $null = Add-Box $s 0.6 3.55 5.85 1.55 $colors.PaleAmber
    $null = Add-Text $s "Workshop tag missing`r`nExpected: policy rejection" 0.9 3.9 5.25 0.95 24 $colors.Ink $true
    $null = Add-Box $s 6.85 3.55 5.85 1.55 'E1F5EC'
    $null = Add-Text $s "Workshop tag present`r`nVerify successful provisioning" 7.15 3.9 5.25 0.95 24 $colors.Ink $true
    Add-Button $s 'Assignment + evidence' 'backup-policy' 0.6 5.55 3.1
    Add-Takeaway $s 'Policy constrains configuration. It does not grant access or repair existing resources.'

    $s = New-Slide 'aks' '09 | Same cluster. Only our application changes.' 'Existing AKS / part of the 30-min application demo' 'SHARED CLUSTER: READ ONLY' '09-local-kubernetes' @'
BEFORE COMMANDS: when using AllowLocalKubeProxy in LocalBoxConnected mode, start az connectedk8s proxy in Terminal 1 using exact subscription/RG/name, dedicated --file and --kube-context. Leave it running through final verification/cleanup. It is not kubectl proxy and is not an offline access path.
Terminal 2: verify the exact kubeconfig/context API and nodes. Invoke-AzureLocalAKS.ps1 -Action Inspect reads existing localbox-aks and pools only.
LIVE: Invoke-KubernetesDemo.ps1 -Action Deploy -WhatIf; Deploy; Verify; Scale -Replicas 3. All mutations stay in exclusively workshop-owned azldemo-workload, ownership label workshop=AzureLocalDisconnectedDemo.
No cluster creation, node-pool scaling/upgrades/deletion, cluster-wide secrets/roles/controllers, node trust changes or registry reconfiguration. Refuse an unowned existing namespace; do not relabel to adopt.
Image must be approved, staged locally and digest-pinned; nodes need working DNS/TLS/auth. The recorded three-ready-pod result is application scale-out, not proof of new workers, fault domains or offline pulls.
PASS: requested available replicas and image verified; not merely successful apply. Next slide shares this chapter's time.
'@
    $null = Add-Box $s 0.6 2.05 12.1 3.55 $colors.Ink
    $null = Add-Text $s 'EXISTING localbox-aks / nodes + pools unchanged' 0.95 2.38 11.4 0.55 26 $colors.White $true
    $null = Add-Box $s 0.95 3.28 7.3 2.0 '1C4351'
    $null = Add-Text $s 'azldemo-workload' 1.22 3.55 6.7 0.45 26 $colors.Mint $true
    $null = Add-Text $s 'Deployment + ConfigMap + Service' 1.22 4.22 6.7 0.4 22 $colors.White
    $null = Add-Text $s 'Application replicas: 1  >  3' 1.22 4.87 6.7 0.4 23 $colors.White $true
    $null = Add-Text $s "Approved local image`r`nPinned manifest digest`r`nReady pods, not just apply" 8.65 3.5 3.65 1.85 21 $colors.White
    Add-Button $s 'Cluster + app backup' 'backup-aks' 0.6 5.96 2.9
    $null = Add-Text $s 'Infrastructure lifecycle and Kubernetes application lifecycle are separate.' 3.8 6.02 8.8 0.55 18 $colors.Teal $true

    $s = New-Slide 'browser' '09 | Open the website, not the cluster API' 'Browser access / same 30-min application demo' 'VIP != PUBLIC INTERNET' '09-local-kubernetes' @'
LIVE optional: use KubernetesServiceType='LoadBalancer' only when the existing approved controller and address pool are already healthy with a spare address. This workshop installs no controller/pool and changes no shared network policy.
The helper verifies rollout and waits up to 120 seconds for ingress, then prints the actual browser URL. Open it from a jumpbox/demo machine routed to that VIP on TCP 80. Do not copy a recorded IP as a reservation.
Browser -> Service VIP -> ready application backends is direct data-plane traffic. The Arc proxy is only an online management/API access path; successful proxy use does not establish a browser route to the VIP.
ClusterIP is internal by default; optional loopback port-forward exists in the runbook, not required for this direct browser demo. Keep the unauthenticated HTTP page only on the approved demo network.
If EXTERNAL-IP is pending: inspect Service events and existing controller/pool with operator. If image pull fails: inspect pod events and registry DNS/trust/auth/digest/architecture; never substitute a public image or bypass TLS.
PASS: actual HTTP page, ready backend endpoints and current image provenance. Static page wording alone does not prove local image sourcing. Remove namespace and confirm VIP release later.
'@
    Add-Card $s 0.6 2.05 3.8 3.4 '1' 'Prepare' "Existing LB integration`r`nApproved address pool`r`nBrowser-to-VIP route"
    Add-Card $s 4.75 2.05 3.8 3.4 '2' 'Expose' "Service: LoadBalancer`r`nWait for actual ingress`r`nInspect ready backends"
    Add-Card $s 8.9 2.05 3.8 3.4 '3' 'Browse' "Open the reported URL`r`nVerify the served page`r`nNo port-forward required"
    Add-Button $s 'Service + browser backup' 'backup-browser' 0.6 5.82 3.2
    Add-Takeaway $s 'A Service address assignment is not an HTTP reachability test.'

    $s = New-Slide 'cleanup' '10 | Delete the project. Verify the rest.' 'Scoped cleanup / 15 min' 'EXACT OWNERSHIP + IDs' '10-scoped-cleanup' @'
LIVE ORDER: remove the exact Policy assignment/probe (possibly separate Policy RG); delete the owned azldemo-workload namespace while API/proxy still works; verify namespace absence and existing AKS/pools; confirm the Service VIP allocation is released.
Then run Remove-WorkshopResourceGroup.ps1 -ConfirmResourceGroupName $c.DemoResourceGroup -WhatIf, review full inventory and explicit context, run with confirmation, wait for verified exact RG absence. Do not delete the LocalBox hosting RG, Azure Local infrastructure RG or AKS.ResourceGroup.
ARM/provider deletion intentionally removes the real nested managed guest/NIC/provider-owned disks, not only cloud metadata. Confirm actual managed-resource absence. Do not use manual host/VHDX deletion as a fallback.
ONLY AFTER VM GONE: AD operator matches the recorded newly created computer object GUID/DN; default computer azlbicep01 differs from ARM name azldemo-bicep. Remove only demo-created AD/DNS records; preserve reused objects. Verify DNS A/AAAA/PTR, reservations and controller allocations as appropriate.
Finish demo-only kubeconfig/proxy/files/identity/image records; preserve shared assets and preexisting users/groups/content. Stop only the specific proxy after final checks. Entra groups/PIM eligibility and local artifacts survive RG deletion.
PASS: verified deletions plus preserved shared platform. The supplied RG capture is a confirmation form, not completed removal evidence.
'@
    $clean = @(@('1','Application + Policy','Own namespace, VIP allocation, exact assignment/probe'),
               @('2','Disposable resource group','Preview inventory; confirm; wait for verified absence'),
               @('3','External + local artifacts','AD / DNS after VM deletion; demo-only files + identities'))
    for ($i = 0; $i -lt 3; $i++) {
        $y = 2.03 + 1.16 * $i
        $null = Add-Box $s 0.6 $y 12.1 0.96 $colors.White
        $null = Add-Text $s $clean[$i][0] 0.85 ($y + 0.24) 0.6 0.5 28 $colors.Teal $true
        $null = Add-Text $s $clean[$i][1] 1.6 ($y + 0.14) 10.6 0.38 23 $colors.Ink $true
        $null = Add-Text $s $clean[$i][2] 1.6 ($y + 0.57) 10.6 0.3 18 $colors.Muted
    }
    Add-Button $s 'Confirmation / checklist' 'backup-cleanup' 0.6 5.72 3.1
    Add-Takeaway $s 'RG absence is necessary, but AD, DNS, Kubernetes and local artifacts need their own checks.'

    $s = New-Slide 'takeaways' 'The main takeaways' 'What should stay after the live demo?' 'DISCONNECTED-FIRST' '' @'
Use as a concise recap, not a new lecture. Ask the audience to restate the management/data-plane boundary in their own terms.
1 Local ARM is a real separately deployed management plane, not a cached cloud portal.
2 Use portal/API/IaC Azure Local resources rather than direct hypervisor operations.
3 Landing-zone principles, scoped RBAC and supported Policy guardrails serve different purposes; management/guest/Kubernetes authorization is separate.
4 Automation is repeatable only when images, networking, guest agents and secure credentials are prepared.
5 Existing AKS can host isolated applications without changing shared cluster infrastructure; image supply and direct local access matter for offline operation.
6 Clean up by exact ownership across management plane, guest directory/DNS and application/local artifacts, then verify shared infrastructure remains.
'@ $true
    $points = @(
        @('1','Local control','Local portal / ARM must actually exist.'),
        @('2','Managed resources','Portal, API and IaC; not host shortcuts.'),
        @('3','Scoped governance','RBAC grants; Policy constrains.'),
        @('4','Repeatable delivery','Stage dependencies; protect credentials.'),
        @('5','Local applications','Isolate apps; verify image + access paths.'),
        @('6','Verified cleanup','Delete only what the workshop owns.')
    )
    for ($i = 0; $i -lt 6; $i++) {
        $x = 0.6 + ($i % 3) * 4.15
        $y = 2.05 + [Math]::Floor($i / 3) * 2.13
        $null = Add-Box $s $x $y 3.8 1.83 '1C4351'
        $null = Add-Text $s $points[$i][0] ($x + 0.2) ($y + 0.22) 0.55 0.48 28 $colors.Mint $true
        $null = Add-Text $s $points[$i][1] ($x + 0.85) ($y + 0.25) 2.72 0.72 23 $colors.White $true
        $null = Add-Text $s $points[$i][2] ($x + 0.2) ($y + 1.03) 3.4 0.67 19 $colors.White
    }

    $s = New-Slide 'closing' 'From this demo to disconnected production' 'Discussion + buffer / 10 min' 'VALIDATE THE RELEASE' '' @'
Close by mapping the operating model to the customer's first workload. No roadmap or feature parity commitments are implied.
Confirm installed local portal/ARM endpoints, release support, local identity and workload subscription/RG model.
Plan import/staging of licensed images, tools, extensions, approved container manifests, trust and update content; public downloads used by this lab are not the disconnected supply chain.
Define routing/DNS/PKI, guest and Kubernetes authentication, supported local extension/remoting paths, monitoring, recovery, maintenance and ownership-based cleanup.
Use the main README's Authoritative references and the appliance release support matrix before commitments. Record unresolved feature/release questions as follow-up rather than guessing.
Final discussion prompt: Which workload would you onboard first, and which dependency would prevent it from running or being managed offline?
'@ $true
    $exit = @(@('01','Confirm the installed control plane + release'),
              @('02','Agree identity, subscriptions and workload ownership'),
              @('03','Stage images, packages, trust and local repositories'),
              @('04','Rehearse operations, recovery and verified cleanup'))
    for ($i = 0; $i -lt 4; $i++) {
        $null = Add-Text $s $exit[$i][0] 0.6 (2.05 + 0.8 * $i) 0.7 0.45 26 $colors.Mint $true
        $null = Add-Text $s $exit[$i][1] 1.6 (2.09 + 0.8 * $i) 10.6 0.55 25 $colors.White $true
    }
    $null = Add-Text $s 'Which workload would you onboard first?' 0.6 5.62 9.1 0.56 29 $colors.Mint $true
    Add-Button $s 'Backup index' 'backup-index' 10.3 6.08

    $s = New-Slide 'backup-index' 'Backup / recorded demonstration evidence' 'Optional appendix / hidden from normal slide advance' 'NOT LIVE / NOT OFFLINE' '' @'
NAVIGATION: all appendix slides are hidden from normal slide advance. Click a tile to jump to evidence; Return restores its corresponding main cue slide. Every appendix footer links to this index for switching between evidence slides. In editing view, these slides remain directly editable.
This appendix is not a claim that missing evidence exists. No current screenshot proves actual disconnected portal deployment, completed cleanup, full PIM access transitions or repeated/all-user BGInfo logins. Use the caveats and runbooks.
All images are embedded, so no online image fetch is needed during presentation. The linked chapter runbooks are relative to PPTX and require the repository alongside the deck. Live platform and Arc paths retain their documented connectivity requirements.
'@ $false $true
    $menu = @(
        @('Scope + group IAM','backup-scope'),@('Configured images','backup-images'),@('Bicep template','backup-template'),
        @('Deployment result','backup-deployment'),@('BGInfo desktop','backup-bginfo'),@('Running VM + SSH','backup-ssh'),
        @('NIC + logical network','backup-network'),@('Update inventory','backup-updates'),@('Policy assignment','backup-policy'),
        @('Missing-tag validation','backup-policy-validation'),@('Tagged resource','backup-policy-success'),@('Tag-update denial','backup-policy-update'),
        @('Existing AKS','backup-aks'),@('Pods + Service','backup-pods'),@('Browser result','backup-browser'),
        @('Cleanup confirmation','backup-cleanup'),@('If a demo stalls','backup-troubleshooting'),@('Main takeaways','takeaways')
    )
    for ($i = 0; $i -lt $menu.Count; $i++) {
        Add-Button $s $menu[$i][0] $menu[$i][1] (0.6 + ($i % 3) * 4.15) (2.05 + [Math]::Floor($i / 3) * 0.66) 3.8
    }
    $null = Add-Text $s 'Online lab evidence supports the discussion; it does not replace live verification.' 0.6 6.28 12.1 0.32 17 $colors.Muted

    $s = New-Slide 'backup-scope' 'Backup | Hierarchy and RG-scoped access' 'Recorded public Azure evidence' 'RECORDED / ONLINE LAB' '02-entra-rbac' @'
TOP: public Azure management-group/subscription hierarchy, not proof of disconnected management-group support.
BOTTOM: Reader and Contributor group RBAC assignments at sandbox scope. These are active group role assignments, not PIM eligible membership or user activation/effective access.
Missing proof: no-access baseline, successful group-member activation, fresh Reader AuthorizationFailed and Contributor create/change/delete. Use the chapter 02 live route if available.
Source images: Portal-ManagementGroups+Subscriptions.png; RG - IAM.png
'@ $false $true
    Add-ImageFit $s 'Portal-ManagementGroups+Subscriptions.png' 0.6 1.95 12.1 2.1
    Add-ImageFit $s 'RG - IAM.png' 0.6 4.28 12.1 1.73
    $null = Add-Text $s 'Group role assignments are visible; PIM activation and user access transitions are not.' 0.6 6.15 9.25 0.45 14 $colors.Muted
    Add-Button $s 'Return to RBAC' 'rbac' 10.3 6.12

    $null = Add-Backup 'backup-images' 'Backup | Configured Azure Local images' '03-cluster-portal-tour' 'tour' 'VM - VM images.png' 'Available catalogue entries are shown; this connected Marketplace source is not local image import evidence.' @'
Windows 11, Windows Server 2025 and Ubuntu Server 24.04 LTS are listed Available. Do not infer the selected Windows image ARM ID or guest agent compatibility from the list.
Capture selected image details, storage path, custom location and actual local import/source evidence separately. The demo references existing platform resources, not image downloads during provisioning.
'@
    $s = New-Slide 'backup-template' 'Backup | Bicep compiled into an ARM deployment' 'Recorded resource-list detail / enlarged for projection' 'RECORDED / ONLINE LAB' '04-bicep-automation' @'
The online template view shows parameters, workshopTags/bgInfoInstaller variables and six resources when domain join is included. This is the deployed ARM representation of the repository Bicep, not proof by itself that the resources succeeded.
Show secure inputs and resource dependencies. No credentials should be displayed. The template is not a native Hyper-V script or a separate Azure IaaS VM.
Next backup slide has completed deployment operations.
'@ $false $true
    Add-ImageFit $s 'VM create - Template (overview).png' 0.6 2.05 12.1 2.1 @(230,638,610,154)
    $null = Add-Text $s 'One declarative deployment' 0.6 4.5 5.6 0.45 26 $colors.Ink $true
    $null = Add-Text $s "Managed NIC + machine + instance`r`nGuest extensions follow explicit dependencies" 0.6 5.12 5.6 0.8 20 $colors.Muted
    $null = Add-Text $s 'Secure inputs, separate verification' 6.9 4.5 5.75 0.45 25 $colors.Ink $true
    $null = Add-Text $s "Passwords supplied only at runtime`r`nInspect completed operations next" 6.9 5.12 5.75 0.8 20 $colors.Muted
    Add-Button $s 'Next: deployment result' 'backup-deployment' 0.6 6.12 3.0
    Add-Button $s 'Return to Bicep' 'bicep' 10.3 6.12
    $null = Add-Backup 'backup-deployment' 'Backup | All six deployment operations report OK' '04-bicep-automation' 'bicep' 'VM - Bicep Deployment Success.png' 'Recorded completed deployment; verify current guest health, secure channel and login refresh separately.' @'
Capture dated 2 December 2026: azldemo-bicep-vm, rg-azldemo-workshop. Operations show OK for machine azldemo-bicep, NIC azldemo-bicep-nic, default VM instance, WindowsOpenSSH, configureBGInfo and domainJoinExtension.
Deployment completion proves recorded provisioning state, not ongoing application health, current extension state or a healthy domain secure channel.
'@
    $s = New-Slide 'backup-bginfo' 'Backup | BGInfo applied to the guest desktop' 'Recorded desktop + enlarged BGInfo detail' 'RECORDED / CONNECTED LAB' '04-bicep-automation' @'
Capture shows AZLBICEP01, Windows Server 2025 and the recorded IP 192.168.200.3. It proves an applied desktop background in that session.
One frame does not prove two-logon refresh or standard-user coverage. Rehearse the AzLDemoBGInfo machine-wide Run registration and fresh per-user logs on repeated interactive desktop logins, including an approved standard user.
The visible remote desktop bar is only the capture method; this deck does not demonstrate or reintroduce RDP over Arc SSH. SSH/service/network logons do not trigger the desktop startup entry.
Installation uses the public Microsoft BGInfo download in connected LocalBox; offline delivery requires a separate supported staged-content plan.
Source: VM create - RDP result incl. BGinfo.png
'@ $false $true
    Add-ImageFit $s 'VM create - RDP result incl. BGinfo.png' 0.6 1.95 5.0 2.82
    Add-ImageFit $s 'VM create - RDP result incl. BGinfo.png' 6.0 1.95 6.7 4.55 @(1335,520,570,470)
    Add-Button $s 'Return to Bicep' 'bicep' 0.6 5.0 2.8
    $null = Add-Text $s "One applied background is shown.`r`nStill verify two desktop logins, standard-user execution and fresh per-user logs." 0.6 5.55 5.0 0.95 19 $colors.Muted
    $s = New-Slide 'backup-ssh' 'Backup | Running resource and guest identity' 'Enlarged details from one recorded portal / guest frame' 'RECORDED / ONLINE LAB' '05-local-vm-lifecycle' @'
Online portal shows azldemo-bicep Running in rg-azldemo-workshop alongside guest hostname, whoami and ipconfig. ARM name differs from Windows computer name.
Initial connection invocation and host-key verification are not visible; do not claim this frame independently proves transport, Entra guest sign-in or a completed same-VM stop/start transition.
The runbook uses public Arc relay with separate Windows local-account authentication. No direct guest SSH or RDP-over-Arc demo is included.
'@ $false $true
    $null = Add-Text $s 'Managed resource' 0.6 1.95 5.55 0.45 24 $colors.Ink $true
    Add-ImageFit $s 'VM - operate - connect via arc ssh.png' 0.6 2.64 5.55 0.74 @(12,65,270,65)
    Add-ImageFit $s 'VM - operate - connect via arc ssh.png' 0.6 3.72 5.55 2.08 @(285,198,480,136)
    $null = Add-Text $s 'Guest hostname / local identity / IP' 6.55 1.95 6.15 0.45 23 $colors.Ink $true
    Add-ImageFit $s 'VM - operate - connect via arc ssh.png' 6.55 2.64 6.15 1.62 @(0,455,485,110)
    Add-ImageFit $s 'VM - operate - connect via arc ssh.png' 6.55 4.57 6.15 1.42 @(0,712,525,110)
    $null = Add-Text $s 'Detail crops preserve recorded values; the initial connection command is not shown.' 0.6 6.15 9.2 0.4 14 $colors.Muted
    Add-Button $s 'Return to lifecycle' 'vm' 10.3 6.12
    $s = New-Slide 'backup-network' 'Backup | The managed NIC-to-network mapping' 'Recorded Azure Local network inventory' 'RECORDED / ONLINE LAB' '06-local-networking' @'
Logical networks localbox-aks-lnet-vlan110 and localbox-vm-lnet-vlan200 are Succeeded. Names do not prove VLAN configuration.
NIC inventory maps azldemo-bicep-nic in rg-azldemo-workshop to localbox-vm-lnet-vlan200 and recorded address 192.168.200.3.
These lists do not show subnet/DNS/gateway details or exact NSG association/effective policy. They do not prove application health or causal NSG enforcement.
Source: AzL - Logical Networks.png; VM - Vm network interfaces.png
'@ $false $true
    Add-ImageFit $s 'AzL - Logical Networks.png' 0.6 2.05 12.1 1.55
    Add-ImageFit $s 'VM - Vm network interfaces.png' 0.6 3.95 12.1 1.55
    $null = Add-Text $s 'Inventory mapping is supplied. Inspect actual subnet / DNS / gateway / NSG IDs before conclusions.' 0.6 5.82 9.15 0.65 17 $colors.Muted
    Add-Button $s 'Return to networking' 'network' 10.3 6.12
    $s = New-Slide 'backup-updates' 'Backup | Update Manager machine inventory' 'Context + enlarged demo-machine row' 'RECORDED / ONLINE LAB' '07-update-manager' @'
This is not the Azure Local solution update inventory. Do not select shared hosts, domain controller or router for generic guest patching just because they are visible.
Other machine counts and banners are recorded state, not current compliance. No completed solution update, completed guest installation or disconnected scheduling is proven.
Use prepared current solution version/history and supported local update procedures for the production discussion.
'@ $false $true
    Add-ImageFit $s 'Azure Update Manager - Machine Overview.png' 0.6 1.95 5.7 2.45
    $null = Add-Text $s 'Machines is not solution-update history' 6.75 2.12 5.9 0.9 26 $colors.Ink $true
    $null = Add-Text $s "The demo guest is Checking for updates.`r`nNo completed assessment or installation is shown. Do not patch shared hosts." 6.75 3.2 5.9 1.2 21 $colors.Muted
    $null = Add-Text $s 'DEMO-MACHINE ROW / DETAIL CROP' 0.6 4.52 9.0 0.25 12 $colors.Muted $true
    Add-ImageFit $s 'Azure Update Manager - Machine Overview.png' 0.6 4.98 12.1 1.02 @(282,419,820,75)
    $null = Add-Text $s 'Recorded online status only; public Azure Update Manager does not work air-gapped.' 0.6 6.15 9.25 0.45 14 $colors.Muted
    Add-Button $s 'Return to updates' 'updates' 10.3 6.12
    $null = Add-Backup 'backup-policy' 'Backup | One scoped Policy assignment' '08-azure-policy' 'policy' 'AzPolicy - Details.png' 'Recorded scope: rg-azldemo-policy-workshop; Default enforcement; tagName is Workshop.' @'
Assignment display name azldemo-require-policy-tag, scope Sandbox/rg-azldemo-policy-workshop. Actual assignment ID is redacted; record it privately, never infer it from the display name.
The definition JSON/name/effect is not shown in this image. Confirm Require a tag on resources, Indexed, deny in View definition before a live demonstration.
This separate RG differs from the default VM sandbox. Compliance/remediation/exemption UI visible in public Azure is not proof of disconnected support. Current documented disconnected limitations exclude those features.
Use the backup index for separate validation, tagged result and tag-update error screenshots.
'@
    $null = Add-Backup 'backup-policy-validation' 'Backup | Missing-tag portal validation' '08-azure-policy' 'policy' 'AzPolicy - Create SA fail - Tags.png' 'The empty Tags form identifies the assignment. This is not a raw backend CREATE error response.' @'
The required-tags hint and Policy details reference azldemo-require-policy-tag. The separate Review/create overview screenshot in the runbook reports validation failed on Tags.
Do not substitute this for a raw submitted ARM create request error/assignment ID, and do not call it Reader AuthorizationFailed.
Rehearse scope/definition/enforcement/propagation and capture the actual outcome. Do not repeatedly create more probes if enforcement is absent.
'@
    $null = Add-Backup 'backup-policy-success' 'Backup | A tagged resource provisioned successfully' '08-azure-policy' 'policy' 'AzPolicy - Create SA work - Result.png' 'sa2work is Succeeded with Workshop set; this recorded FileStorage account is not the prescribed probe.' @'
Recorded RG rg-azldemo-policy-workshop; tag Workshop=AzureLocalDisconnectedDemo. Resource account kind FileStorage, rather than the runbook's secure empty StorageV2 Standard LRS probe.
No Purpose tag or network/TLS/security configuration is established by this view; neither is an identical caller/request across the failed and successful captures.
Do not adopt, recreate, retag or delete sa2work from screenshot evidence. For live work use a verified demo-owned resource with exact recorded IDs and follow the runbook.
'@
    $null = Add-Backup 'backup-policy-update' 'Backup | Policy rejected a tag update' '08-azure-policy' 'policy' 'AzPolicy - Error Tag Delete.png' 'RequestDisallowedByPolicy is a failed tag change, not a failed storage-account or resource-group DELETE.' @'
The notification says Failed to assign tags and names sa2work plus azldemo-require-policy-tag in RequestDisallowedByPolicy details. It illustrates a tag update rejected when it would leave the resource noncompliant.
The earlier green Deployment succeeded notification is a separate operation. This is not cleanup evidence and does not imply the deny policy blocks all DELETE requests.
Preserve the required tag during cleanup; delete only the recorded demo assignment/probe in their real scope. Do not repeat tag-removal attempts on existing resources.
'@
    $s = New-Slide 'backup-aks' 'Backup | Existing AKS on Azure Local' 'Cluster context + enlarged infrastructure / state detail' 'RECORDED / ONLINE LAB' '09-local-kubernetes' @'
Recorded online overview identifies Azure Local infrastructure, workload distribution, parent cluster, logical network and Kubernetes version. These are recorded values, not proof of direct offline API credentials.
The existing localbox-aks cluster and node pools remain shared. Do not use Delete or node-pool Update controls. Application replica changes are separate.
The runbook's node-pool screenshot shows an open form, not a completed scaling operation.
'@ $false $true
    Add-ImageFit $s 'AKS - Overveiw.png' 0.6 1.95 4.7 1.94
    Add-ImageFit $s 'AKS - Overveiw.png' 5.65 1.95 7.05 3.8 @(1080,135,490,210)
    $null = Add-Text $s 'Shared workload cluster' 0.6 4.24 4.7 0.45 25 $colors.Ink $true
    $null = Add-Text $s "Inspect placement and existing pools.`r`nDo not create, scale, upgrade or delete shared infrastructure." 0.6 4.94 4.7 1.1 21 $colors.Muted
    $null = Add-Text $s 'Context and detail crop from the same recorded overview; not offline API evidence.' 0.6 6.15 9.25 0.4 14 $colors.Muted
    Add-Button $s 'Return to application' 'aks' 10.3 6.12
    $s = New-Slide 'backup-pods' 'Backup | Application replicas and Service ingress' 'Recorded Kubernetes application result' 'RECORDED / LOCAL WORKLOAD' '09-local-kubernetes' @'
TOP: three web pods are 1/1 Ready, Running, zero restarts on distinct node names. This is application scale-out, not node-pool growth or proof of three fault domains.
BOTTOM: web Service has LoadBalancer ingress and TCP 80 exposure. Use the actual current ingress URL, never copy a recorded address as a reservation.
Still verify namespace ownership label, one-replica baseline, approved image manifest digest/registry provenance, current HTTP reachability and controller-managed VIP release.
The static served page does not itself verify the image source.
Source: AKS - Pods - Skaled.png; AKS - Service with External URL.png
'@ $false $true
    Add-ImageFit $s 'AKS - Pods - Skaled.png' 0.6 2.05 12.1 1.85
    Add-ImageFit $s 'AKS - Service with External URL.png' 0.6 4.2 12.1 1.68
    $null = Add-Text $s 'Ready replicas and a Service address are separate from image provenance and a browser test.' 0.6 6.15 9.15 0.45 14 $colors.Muted
    Add-Button $s 'Return to application' 'aks' 10.3 6.12
    $null = Add-Backup 'backup-browser' 'Backup | The website reached from the lab' '09-local-kubernetes' 'browser' 'AKS - internal Browser.png' 'A recorded browser result, not proof that the public Arc access path works disconnected or that the image was local.' @'
The page shows Azure Local - local workload at the recorded Service address. Browser traffic reaches the VIP directly from the demo network; the Arc proxy only serves the separate Kubernetes management/API connection.
Confirm current Service ingress, ready endpoints and routing before the live browser request. No public ingress exposure or new controller/pool is part of this demonstration.
The page's text is static configuration, not image-provenance evidence. Verify the deployment image digest and registry reachability separately.
'@
    $s = New-Slide 'backup-cleanup' 'Backup | Confirm the exact deletion scope' 'Recorded confirmation / not completed cleanup' 'NOT ABSENCE EVIDENCE' '10-scoped-cleanup' @'
The supplied image is a resource-group deletion confirmation, not evidence that deletion completed. Never label this as a cleaned environment.
Use the guarded repository cleanup script, full inventory and -WhatIf, exact confirmation name, then verify RG/managed guest absence and local/external checklist.
The Policy scope can be a separate RG. Namespace cleanup does not delete the shared AKS cluster. AD computer cleanup follows confirmed VM deletion and requires recorded GUID/DN ownership.
No fresh cleanup absence captures are supplied; say so if using this backup. Source: RG - Delete 01.png
'@ $false $true
    Add-ImageFit $s 'RG - Delete 01.png' 0.6 1.95 12.1 1.3 @(13,113,755,85)
    Add-ImageFit $s 'RG - Delete 01.png' 0.6 3.57 12.1 2.25 @(13,227,755,140)
    $null = Add-Text $s 'Enlarged confirmation details only. Verify RG / guest absence and the external cleanup checklist.' 0.6 6.12 9.25 0.5 15 $colors.Muted
    Add-Button $s 'Return to cleanup' 'cleanup' 10.3 6.12

    $s = New-Slide 'backup-troubleshooting' 'Backup | If a live demonstration stalls' 'Bound the investigation / use labelled evidence' 'NO UNSAFE FALLBACKS' '' @'
Use one short diagnostic branch, then the relevant recorded backup. State exactly what failed and which outcome remains unverified; do not manufacture success.
RBAC: verify exact identity/tenant/effective roles/PIM membership and use fresh tokens. AuthorizationFailed differs from RequestDisallowedByPolicy.
Policy: scope/selected built-in/effect/enforcement/propagation and actual assignment ID; do not weaken inherited governance.
VM/extension: inspect ARM operation and guest agent/extension logs. No native Hyper-V bypass, forced power-off or TLS bypass.
Image pull/rollout: pod describe/events, registry DNS/TLS/auth, digest/architecture. Do not silently substitute internet images or endlessly re-apply.
Pending VIP: inspect Service/events and existing controller/pool with operator. Do not install a controller or edit shared networking live.
Cleanup: review explicit lock/provider/dependency error; preserve protection/finalizers and record unresolved exact IDs. Never declare absence from a failed read.
'@ $false $true
    $trouble = @(
        @('Access denied','Identity + effective roles + fresh token'),
        @('Policy unexpected','Assignment ID + scope + propagation'),
        @('VM / extension fails','Deployment operation + guest agent logs'),
        @('Image pull / rollout','Pod events + registry trust/auth + digest'),
        @('VIP pending / HTTP fails','Service events + pool + route + endpoints'),
        @('Deletion blocked','Exact lock/provider error; verify absence')
    )
    for ($i = 0; $i -lt 6; $i++) {
        $x = 0.6 + ($i % 2) * 6.2
        $y = 2.05 + [Math]::Floor($i / 2) * 1.18
        $null = Add-Box $s $x $y 5.9 0.97 $colors.White
        $null = Add-Text $s $trouble[$i][0] ($x + 0.2) ($y + 0.12) 5.5 0.41 22 $colors.Teal $true
        $null = Add-Text $s $trouble[$i][1] ($x + 0.2) ($y + 0.56) 5.5 0.3 17 $colors.Muted
    }
    $null = Add-Text $s 'No TLS bypass. No host shortcuts. No shared-infrastructure changes.' 0.6 5.98 9.1 0.55 19 $colors.Ink $true
    Add-Button $s 'Backup index' 'backup-index' 10.3 6.12

    foreach ($link in $links) {
        if (-not $slides.Contains($link.Target)) { throw "Unknown slide link: $($link.Target)" }
        $target = $slides[$link.Target]
        $link.Shape.ActionSettings.Item(1).Action = 7
        $link.Shape.ActionSettings.Item(1).Hyperlink.SubAddress =
            "$($target.SlideID),$($target.SlideIndex),$($target.Name)"
    }
    $presentation.SlideShowSettings.RangeType = 1
    $presentation.SaveAs([IO.Path]::GetFullPath($OutputPath), 24)

    if ($PreviewDirectory) {
        $previewPath = [IO.Path]::GetFullPath($PreviewDirectory)
        $null = New-Item -ItemType Directory -Path $previewPath -Force
        $measurements = foreach ($slide in $presentation.Slides) {
            $slide.Export((Join-Path $previewPath ('slide-{0:00}.png' -f $slide.SlideIndex)), 'PNG', 1600, 900)
            foreach ($shape in $slide.Shapes) {
                if ($shape.HasTextFrame -eq -1 -and $shape.TextFrame2.HasText -eq -1) {
                    [pscustomobject]@{
                        Slide = $slide.SlideIndex
                        Text = $shape.TextFrame2.TextRange.Text
                        AvailableWidth = [Math]::Round($shape.Width - $shape.TextFrame2.MarginLeft - $shape.TextFrame2.MarginRight, 2)
                        AvailableHeight = [Math]::Round($shape.Height - $shape.TextFrame2.MarginTop - $shape.TextFrame2.MarginBottom, 2)
                        TextWidth = [Math]::Round($shape.TextFrame2.TextRange.BoundWidth, 2)
                        TextHeight = [Math]::Round($shape.TextFrame2.TextRange.BoundHeight, 2)
                    }
                }
            }
        }
        $measurements | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $previewPath 'text-bounds.json') -Encoding utf8
    }
    "Created $($presentation.Slides.Count) slides: 18 main-flow slides and 18 hidden appendix slides. Output: $OutputPath"
}
finally {
    # Close only this generated presentation, never other open PowerPoint work.
    if ($null -ne $presentation) {
        $presentation.Close()
        $null = [Runtime.InteropServices.Marshal]::FinalReleaseComObject($presentation)
    }
    if ($null -ne $application) {
        $null = [Runtime.InteropServices.Marshal]::FinalReleaseComObject($application)
    }
}
