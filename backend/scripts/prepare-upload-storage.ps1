[CmdletBinding()]
param([ValidateSet('prod', 'test')][string]$Environment = 'prod')

$ErrorActionPreference = 'Stop'
$containerName = if ($Environment -eq 'test') { 'SI_test_backend' } else { 'SI_backend_app' }
$postgresName = if ($Environment -eq 'test') { 'SI_test_postgres' } else { 'SI_postgres' }
$volumeName = if ($Environment -eq 'test') { 'backend_test_uploads_data' } else { 'backend_uploads_data' }
$envFileName = if ($Environment -eq 'test') { '../.env.test' } else { '../.env' }
$envFile = Join-Path $PSScriptRoot $envFileName
$defaultDbName = if ($Environment -eq 'test') { 'system_internal_test_db' } else { 'system_internal_db' }

function Get-EnvFileValue([string]$Path, [string[]]$Keys) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $lines = Get-Content -LiteralPath $Path
    foreach ($key in $Keys) {
        $match = $lines | Where-Object { $_ -match "^\s*$([regex]::Escape($key))\s*=" } | Select-Object -First 1
        if ($match) {
            $value = ($match -replace "^\s*$([regex]::Escape($key))\s*=\s*", '').Trim()
            return $value.Trim("'").Trim('"')
        }
    }
    return $null
}

$expectedDbKeys = if ($Environment -eq 'test') { @('TEST_DB_NAME', 'DB_NAME') } else { @('DB_NAME') }
$expectedDbName = Get-EnvFileValue -Path $envFile -Keys $expectedDbKeys
if ([string]::IsNullOrWhiteSpace($expectedDbName)) { $expectedDbName = $defaultDbName }

$containers = @(docker ps -a --format '{{.Names}}')
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Docker containers.' }
if ($containers -contains $containerName) {
    $info = @(docker inspect $containerName | ConvertFrom-Json)[0]
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect $containerName" }
    $mounted = @($info.Mounts | Where-Object { $_.Destination -eq '/app/uploads' -and $_.Type -eq 'volume' -and $_.Name -eq $volumeName })
    if ($mounted.Count -ne 1) {
        throw "STOP: $containerName has legacy/unexpected upload storage. Export /app/uploads and migrate it to $volumeName before recreating this container. Do not delete the old container. See backend/UPLOAD_STORAGE.md."
    }
    if ($info.State.Running) {
        $destination = Join-Path $PSScriptRoot "../backups/$Environment-storage"
        & (Join-Path $PSScriptRoot 'backup-upload-storage.ps1') `
            -ContainerName $containerName `
            -PostgresContainer $postgresName `
            -DatabaseName $expectedDbName `
            -Destination $destination | Out-Host
    }
}
& (Join-Path $PSScriptRoot 'initialize-upload-storage.ps1') -Environment $Environment
