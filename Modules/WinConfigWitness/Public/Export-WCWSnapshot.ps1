function Export-WCWSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [object] $Snapshot,
        [Parameter(Mandatory)]
        [string] $Path
    )
    process {
        Assert-WCWSnapshot $Snapshot
        $json = ConvertTo-Json -InputObject $Snapshot -Depth 20
        Set-Content -LiteralPath $Path -Value $json -Encoding UTF8 -ErrorAction Stop
    }
}
