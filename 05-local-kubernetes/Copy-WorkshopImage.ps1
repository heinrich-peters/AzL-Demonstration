[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$SourceImage,
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9.:-]*$')][string]$LocalRegistry
)
. (Join-Path $PSScriptRoot '..\shared\Common.ps1')
if ($SourceImage -notmatch '^[a-zA-Z0-9][a-zA-Z0-9./:_-]*@sha256:[a-f0-9]{64}$') {
    throw 'SourceImage must be a reviewed digest-pinned reference (...@sha256:<64 lowercase hex characters>).'
}
Get-Command docker -ErrorAction Stop | Out-Null
$target = "$LocalRegistry/azldemo/web:workshop"
if ($PSCmdlet.ShouldProcess($target, "ONLINE preparation: pull $SourceImage, tag, push and verify")) {
    $PSNativeCommandUseErrorActionPreference = $false
    foreach ($arguments in @(
        @('pull', $SourceImage),
        @('tag', $SourceImage, $target),
        @('push', $target),
        @('pull', $target)
    )) {
        & docker @arguments
        if ($LASTEXITCODE -ne 0) { throw "docker $($arguments[0]) failed ($LASTEXITCODE)." }
    }
    $json = & docker image inspect $target --format '{{json .RepoDigests}}'
    if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect the mirrored image digest.' }
    $digests = @(($json | ConvertFrom-Json) |
        Where-Object { $_ -clike "$LocalRegistry/azldemo/web@sha256:*" })
    if ($digests.Count -ne 1) { throw 'Expected exactly one verified local-registry digest.' }
    Write-Host 'Set ContainerImage in your private workshop config to:'
    $digests[0]
}
