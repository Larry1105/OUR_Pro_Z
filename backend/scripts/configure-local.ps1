$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

$cli = Get-Command supabase -ErrorAction SilentlyContinue
$cliPrefix = @()
if (!$cli) {
    $cli = Get-Command npx.cmd -ErrorAction SilentlyContinue
    $cliPrefix = @('--no-install', 'supabase')
}
if (!$cli) { throw 'Install the Supabase CLI or make npx.cmd available in PATH.' }

function Invoke-SupabaseCli {
    & $cli @cliPrefix @args
}

$helpText = (Invoke-SupabaseCli status --help | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not read Supabase CLI status help.' }
if ($helpText -match '--env(?:\s|,|$)') {
    $statusLines = Invoke-SupabaseCli status --env
} else {
    $statusLines = Invoke-SupabaseCli status -o env
}
if ($LASTEXITCODE -ne 0) { throw 'Start Supabase with supabase start or npx.cmd supabase start before configuring .env.' }

$status = @{}
foreach ($line in $statusLines) {
    if ($line -match '^([A-Z][A-Z0-9_]*)=(.*)$') {
        $status[$Matches[1]] = $Matches[2].Trim().Trim('"').Trim("'")
    }
}
if (!$status['API_URL'] -or !$status['DB_URL']) {
    throw 'Supabase CLI status did not include API_URL and DB_URL.'
}
$publicKey = $status['PUBLISHABLE_KEY']
if (!$publicKey) { $publicKey = $status['ANON_KEY'] }
$adminKey = $status['SERVICE_ROLE_KEY']
if (!$adminKey) { $adminKey = $status['SECRET_KEY'] }
if (!$publicKey -or !$adminKey) { throw 'Supabase CLI status did not include local Auth keys.' }

$authUri = [uri]$status['API_URL']
$dbUri = [uri]$status['DB_URL']
foreach ($address in @($authUri, $dbUri)) {
    if ($address.Host -notin @('127.0.0.1', 'localhost', '[::1]')) {
        throw 'Expected local Supabase loopback addresses.'
    }
}
$dbUrl = $status['DB_URL'] -replace '^postgres(?:ql)?://', 'postgresql+psycopg://'
$dbUrl = $dbUrl -replace '@(?:localhost|127\.0\.0\.1|\[::1\])(?=:)', '@host.docker.internal'
$authHost = $authUri.Scheme + '://host.docker.internal:' + $authUri.Port
$defaults = [ordered]@{
    DATABASE_URL = $dbUrl
    SUPABASE_URL = $authHost
    SUPABASE_PUBLIC_KEY = $publicKey
    SUPABASE_ADMIN_KEY = $adminKey
    SUPABASE_JWT_ISSUER = $status['API_URL'].TrimEnd('/') + '/auth/v1'
    SUPABASE_JWT_AUDIENCE = 'authenticated'
    SUPABASE_JWT_SECRET = $status['JWT_SECRET']
    MODEL_MODE = 'stub'
    WORKER_POLL_SECONDS = '1'
    DEMO_API_URL = 'http://127.0.0.1:8000'
}

$lines = [System.Collections.Generic.List[string]]::new()
if (Test-Path -LiteralPath '.env') {
    foreach ($line in Get-Content -LiteralPath '.env') { $lines.Add($line) }
}
foreach ($key in $defaults.Keys) {
    $index = -1
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        if ($lines[$i] -match "^\s*$key\s*=") { $index = $i; break }
    }
    if ($index -eq -1) {
        $lines.Add("$key=$($defaults[$key])")
    } elseif ($lines[$index] -match "^\s*$key\s*=\s*$") {
        $lines[$index] = "$key=$($defaults[$key])"
    }
}

$target = Join-Path (Get-Location) '.env'
[System.IO.File]::WriteAllLines($target, $lines, [System.Text.UTF8Encoding]::new($false))
Write-Output 'Updated missing settings in .env from the local Supabase stack.'
