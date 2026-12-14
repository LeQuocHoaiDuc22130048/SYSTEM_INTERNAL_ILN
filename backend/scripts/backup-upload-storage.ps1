[CmdletBinding()]
param(
    [string]$ContainerName = 'SI_backend_app',
    [string]$PostgresContainer = 'SI_postgres',
    [string]$Destination,
    [string]$DatabaseName
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Destination)) {
    $Destination = Join-Path $PSScriptRoot '../backups/persistent-storage'
}
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
$backupId = [guid]::NewGuid().ToString('N')
$destinationPath = [System.IO.Path]::GetFullPath($Destination)
$backupPath = Join-Path $destinationPath "$stamp-$backupId"
$archiveInContainer = "/tmp/uploads-backup-$backupId.tar.gz"
$dumpInContainer = "/tmp/database-backup-$backupId.dump"

function Get-ContainerInfo([string]$Name, [switch]$RequireRunning) {
    $raw = docker inspect $Name
    if ($LASTEXITCODE -ne 0) { throw "Cannot inspect container $Name" }
    $info = @($raw | ConvertFrom-Json)[0]
    if ($RequireRunning -and (-not $info.State.Running -or $info.State.Restarting)) {
        throw "Container $Name must be running (not restarting) to make a verified backup."
    }
    return $info
}

function Invoke-QuietDocker([string[]]$DockerArgs) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & docker @DockerArgs 2>$null
        return [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output) }
    }
    finally {
        $ErrorActionPreference = $previous
    }
}

function Test-PostgresDatabaseExists([string]$Container, [string]$User, [string]$DbName) {
    if ([string]::IsNullOrWhiteSpace($DbName)) { return $false }
    $escaped = $DbName.Replace("'", "''")
    $res = Invoke-QuietDocker @('exec', $Container, 'psql', '-U', $User, '-d', 'postgres', '-tAc', "SELECT 1 FROM pg_database WHERE datname = '$escaped';")
    return ($res.ExitCode -eq 0 -and (($res.Output -join '').Trim() -eq '1'))
}

function Resolve-PostgresDatabaseName([string]$Container, [string]$User, [string]$PreferredDb, [string]$EnvDb) {
    if (-not [string]::IsNullOrWhiteSpace($PreferredDb) -and (Test-PostgresDatabaseExists $Container $User $PreferredDb)) {
        if (-not [string]::IsNullOrWhiteSpace($EnvDb) -and $EnvDb -ne $PreferredDb) {
            Write-Warning "Container $Container has POSTGRES_DB='$EnvDb', but using existing configured database '$PreferredDb'."
        }
        return $PreferredDb
    }
    if (-not [string]::IsNullOrWhiteSpace($EnvDb) -and (Test-PostgresDatabaseExists $Container $User $EnvDb)) {
        return $EnvDb
    }
    $listRes = Invoke-QuietDocker @('exec', $Container, 'psql', '-U', $User, '-d', 'postgres', '-tAc', "SELECT datname FROM pg_database WHERE datistemplate = false AND datname <> 'postgres' ORDER BY datname;")
    $userDbs = @($listRes.Output | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($listRes.ExitCode -eq 0 -and $userDbs.Count -eq 1) {
        Write-Warning "Configured database ('$PreferredDb' / POSTGRES_DB='$EnvDb') was not found in $Container; using sole user database '$($userDbs[0])'."
        return $userDbs[0]
    }
    throw "PostgreSQL database could not be resolved in $Container (preferred='$PreferredDb', POSTGRES_DB='$EnvDb', available=$($userDbs -join ', '))."
}

$backend = Get-ContainerInfo $ContainerName
$postgres = Get-ContainerInfo $PostgresContainer -RequireRunning
$envDatabaseName = ($postgres.Config.Env | Where-Object { $_.StartsWith('POSTGRES_DB=') } | Select-Object -First 1) -replace '^POSTGRES_DB=', ''
$databaseUser = ($postgres.Config.Env | Where-Object { $_.StartsWith('POSTGRES_USER=') } | Select-Object -First 1) -replace '^POSTGRES_USER=', ''
if (-not $databaseUser) { throw 'PostgreSQL user could not be determined.' }
$databaseName = Resolve-PostgresDatabaseName -Container $PostgresContainer -User $databaseUser -PreferredDb $DatabaseName -EnvDb $envDatabaseName

$uploadVolumeMount = @($backend.Mounts | Where-Object { $_.Destination -eq '/app/uploads' -and $_.Type -eq 'volume' -and $_.Name }) | Select-Object -First 1
if (-not $uploadVolumeMount -and (-not $backend.State.Running -or $backend.State.Restarting)) {
    throw "Container $ContainerName must be running (not restarting) to back up non-volume /app/uploads."
}

New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
$usedBackendExec = $false
$createdDumpInContainer = $false
$succeeded = $false

try {
    # Capture database references first, then immutable uploaded files. Never redirect binary dumps through PowerShell.
    docker exec $PostgresContainer pg_dump -U $databaseUser -d $databaseName -Fc -f $dumpInContainer
    if ($LASTEXITCODE -ne 0) { throw 'Database backup failed; no deployment should proceed.' }
    $createdDumpInContainer = $true
    docker exec $PostgresContainer pg_restore --list $dumpInContainer | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Database backup verification failed.' }
    docker cp "${PostgresContainer}:$dumpInContainer" (Join-Path $backupPath 'database.dump')
    if ($LASTEXITCODE -ne 0) { throw 'Could not copy database backup to host.' }

    if ($uploadVolumeMount) {
        docker run --rm --entrypoint sh `
            --mount "type=volume,source=$($uploadVolumeMount.Name),target=/app/uploads,readonly" `
            --mount "type=bind,source=$backupPath,target=/backup" `
            $backend.Image -c 'tar -czf /backup/uploads.tar.gz -C /app/uploads .'
        if ($LASTEXITCODE -ne 0) { throw 'Uploaded file volume backup failed; no deployment should proceed.' }
    }
    else {
        $usedBackendExec = $true
        docker exec $ContainerName tar -czf $archiveInContainer -C /app/uploads .
        if ($LASTEXITCODE -ne 0) { throw 'Uploaded file backup failed; no deployment should proceed.' }
        docker exec $ContainerName tar -tzf $archiveInContainer | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Uploaded file archive verification failed.' }
        docker cp "${ContainerName}:$archiveInContainer" (Join-Path $backupPath 'uploads.tar.gz')
        if ($LASTEXITCODE -ne 0) { throw 'Could not copy uploaded file backup to host.' }
    }

    tar.exe -tzf (Join-Path $backupPath 'uploads.tar.gz') | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Host copy of uploaded file backup is invalid.' }

    $files = @('database.dump', 'uploads.tar.gz') | ForEach-Object {
        $path = Join-Path $backupPath $_
        [pscustomobject]@{ Name = $_; Bytes = (Get-Item -LiteralPath $path).Length; SHA256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
    }
    [pscustomobject]@{
        CreatedAtUtc = (Get-Date).ToUniversalTime().ToString('o')
        BackendContainer = $ContainerName
        DatabaseName = $databaseName
        UploadMounts = @($backend.Mounts | Where-Object { $_.Destination -eq '/app/uploads' } | Select-Object Type, Name, Destination)
        Files = @($files)
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $backupPath 'manifest.json') -Encoding UTF8
    $succeeded = $true
    Write-Host "Verified backup saved to $backupPath"
    # Emit the path for callers; backups are never automatically deleted.
    return $backupPath
}
finally {
    if ($usedBackendExec) {
        Invoke-QuietDocker @('exec', $ContainerName, 'rm', '-f', '--', $archiveInContainer) | Out-Null
    }
    if ($createdDumpInContainer) {
        Invoke-QuietDocker @('exec', $PostgresContainer, 'rm', '-f', '--', $dumpInContainer) | Out-Null
    }
    if (-not $succeeded -and (Test-Path -LiteralPath $backupPath)) {
        Remove-Item -LiteralPath $backupPath -Recurse -Force -ErrorAction SilentlyContinue
    }
}
