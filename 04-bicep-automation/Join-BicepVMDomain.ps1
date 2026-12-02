[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidateSet('Join', 'Verify')][string]$Action = 'Join',
    [pscredential]$LocalAdminCredential,
    [pscredential]$DomainCredential,
    [switch]$SkipDirectoryChecks,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\Workshop.local.psd1')
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
. (Join-Path $PSScriptRoot 'Common.ps1')
$config = Read-WorkshopConfig $ConfigPath
Assert-BicepVMConfig $config
Assert-DomainJoinConfig $config
$uri = $null
if (-not [uri]::TryCreate($config.DomainJoin.GuestConnectionUri, [UriKind]::Absolute, [ref]$uri) -or
    $uri.Scheme -ne 'https' -or $uri.IsLoopback -or $uri.UserInfo -or
    $uri.Host.Split('.')[0] -ine $config.BicepVM.ComputerName -or
    $uri.AbsolutePath -ne '/wsman' -or $uri.Query -or $uri.Fragment) {
    throw 'DomainJoin.GuestConnectionUri must be the expected guest HTTPS /wsman endpoint with a trusted matching TLS certificate.'
}
if ($Action -eq 'Join' -and -not $PSCmdlet.ShouldProcess(
    "$uri -> $($config.DomainJoin.DomainName), $($config.DomainJoin.OUPath)",
    'Join the Windows guest OS to local AD and schedule a guest reboot'
)) { return }
if ($SkipDirectoryChecks) {
    Write-Warning 'Client AD lookups are disabled: OU existence and exact computer OU placement will not be verified. The guest still joins the configured OU and must reach AD.'
}
else {
    foreach ($command in 'Get-ADOrganizationalUnit', 'Get-ADComputer') {
        if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
            throw "Missing $command on the client. Install client RSAT Active Directory tools, or use -SkipDirectoryChecks if this client cannot reach AD. See the Bicep runbook."
        }
    }
}
if (-not $LocalAdminCredential) {
    $LocalAdminCredential = Get-Credential -UserName $config.BicepVM.AdminUsername -Message 'Existing local administrator of the Azure Local demo VM'
}
if (-not $DomainCredential) {
    $DomainCredential = Get-Credential -UserName $config.DomainJoin.Username -Message 'Local AD account delegated to join computers in the configured OU'
}
if (-not $LocalAdminCredential -or $LocalAdminCredential.UserName -cne $config.BicepVM.AdminUsername -or
    -not $DomainCredential -or $DomainCredential.UserName -ine $config.DomainJoin.Username) {
    throw 'Supply the configured local administrator and domain joiner credentials.'
}
$guestCredential = [pscredential]::new(
    "$($config.BicepVM.ComputerName)\$($config.BicepVM.AdminUsername)", $LocalAdminCredential.Password)
if (-not $SkipDirectoryChecks) {
    $null = Get-ADOrganizationalUnit -Identity $config.DomainJoin.OUPath `
        -Server $config.DomainJoin.DomainName -Credential $DomainCredential -ErrorAction Stop
}
$session = New-PSSession -ConnectionUri $uri -Credential $guestCredential -Authentication Negotiate -ErrorAction Stop
try {
    $status = Invoke-Command -Session $session -ArgumentList $config -ScriptBlock {
        param($settings)
        $ErrorActionPreference = 'Stop'
        $system = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        if ($system.Name -ine $settings.BicepVM.ComputerName -or $system.DomainRole -ge 4) {
            throw 'Unexpected guest computer name or domain-controller role; refusing domain operations.'
        }
        $secureChannel = $false
        if ($system.PartOfDomain) { $secureChannel = Test-ComputerSecureChannel -ErrorAction Stop }
        [pscustomobject]@{
            Name = $system.Name
            Domain = $system.Domain
            PartOfDomain = $system.PartOfDomain
            SecureChannel = $secureChannel
        }
    } -ErrorAction Stop
    if ($status.PartOfDomain) {
        if ($status.Domain -ine $config.DomainJoin.DomainName -or -not $status.SecureChannel) {
            throw 'Guest is in a different domain or its secure channel is unhealthy. No automatic unjoin/repair was attempted.'
        }
        if (-not $SkipDirectoryChecks) {
            $computer = Get-ADComputer -Identity $config.BicepVM.ComputerName -Server $config.DomainJoin.DomainName `
                -Credential $DomainCredential -ErrorAction Stop
            $parentOu = $computer.DistinguishedName.Substring($computer.DistinguishedName.IndexOf(',') + 1)
            if ($parentOu -ine $config.DomainJoin.OUPath) {
                throw "AD computer is not in the configured OU: $($computer.DistinguishedName)"
            }
            Write-Host "VERIFIED: $($status.Name) is joined to $($status.Domain), in the configured OU, with a healthy secure channel."
        }
        else {
            Write-Host "VERIFIED: $($status.Name) is joined to $($status.Domain) with a healthy secure channel. OU placement was NOT verified."
        }
    }
    elseif ($Action -eq 'Verify') {
        throw 'The guest is not domain joined. Complete Join and wait for its reboot before verifying.'
    }
    else {
        Invoke-Command -Session $session -ArgumentList $config, $DomainCredential -ScriptBlock {
            param($settings, $credential)
            $ErrorActionPreference = 'Stop'
            $system = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
            if ($system.Name -ine $settings.BicepVM.ComputerName -or $system.DomainRole -ge 4 -or $system.PartOfDomain) {
                throw 'Guest identity/membership changed since inspection; refusing domain join.'
            }
            $joined = Add-Computer -DomainName $settings.DomainJoin.DomainName `
                -OUPath $settings.DomainJoin.OUPath -Credential $credential -PassThru -ErrorAction Stop
            if (-not $joined.HasSucceeded) { throw 'Add-Computer did not report success.' }
            $restart = Start-Process -FilePath "$env:SystemRoot\System32\shutdown.exe" `
                -ArgumentList '/r /t 15 /c "Azure Local workshop: AD domain join"' `
                -Wait -PassThru -NoNewWindow -ErrorAction Stop
            if ($restart.ExitCode -ne 0) { throw 'Domain join was accepted, but scheduling the guest reboot failed.' }
        } -ErrorAction Stop
        Write-Host 'AD join accepted; guest reboot scheduled in 15 seconds. Completion is NOT yet verified.'
        Write-Host 'After reboot, rerun with -Action Verify. AD joiner credentials were not sent to ARM or saved to configuration.'
    }
}
finally {
    Remove-PSSession -Session $session -ErrorAction Stop
}
