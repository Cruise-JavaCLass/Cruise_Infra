<#
.SYNOPSIS
    Cruise Infrastructure Management PowerShell Utility.
.DESCRIPTION
    Native Windows / Cross-platform helper script to manage Cruise-infra docker containers.
.EXAMPLE
    .\manage.ps1 init
    .\manage.ps1 up-all
    .\manage.ps1 up-prod
    .\manage.ps1 status-all
#>

param (
    [Parameter(Position = 0, Mandatory = $false)]
    [ValidateSet(
        "init",
        "up", "up-backend", "up-all", "up-prod",
        "pull-prod",
        "build-backend", "build-all",
        "down", "down-backend", "down-all", "down-prod",
        "restart",
        "status", "status-backend", "status-all", "status-prod",
        "logs", "logs-backend", "logs-all", "logs-prod",
        "clean", "help"
    )]
    [string]$Command = "help"
)

$BaseCompose = "compose/docker-compose.base.yml"
$AppCompose  = "compose/docker-compose.app.yml"
$WebCompose  = "compose/docker-compose.web.yml"
$ProdCompose = "compose/docker-compose.prod.yml"
$EnvFile     = ".env"

function Show-Help {
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host " Cruise Management System - Infra Manager (PowerShell)   " -ForegroundColor Cyan
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "Usage: .\manage.ps1 [command]`n"
    Write-Host "Commands:"
    Write-Host "  init           - Copy .env.example to .env and generate secure unique credentials"
    Write-Host "  up             - Start core infrastructure (PostgreSQL & Redis)"
    Write-Host "  up-backend     - Build & start full backend stack (DB + Redis + 5 API services)"
    Write-Host "  up-all         - Build & start FULL local stack (DB + Redis + 5 APIs + Web + Nginx Proxy)"
    Write-Host "  up-prod        - Pull & start production stack from container registry (GHCR/Docker Hub)"
    Write-Host "  pull-prod      - Pull pre-built production images from container registry"
    Write-Host "  build-backend  - Build Docker images for all 5 backend services"
    Write-Host "  build-all      - Build Docker images for all 5 backend services + Cruise-web"
    Write-Host "  down           - Stop core infrastructure containers"
    Write-Host "  down-backend   - Stop full backend stack"
    Write-Host "  down-all       - Stop full local stack (API + Web + Proxy + DB + Redis)"
    Write-Host "  down-prod      - Stop production registry stack"
    Write-Host "  restart        - Restart core infrastructure services"
    Write-Host "  status         - View core container health and status"
    Write-Host "  status-backend - View full backend container health and status"
    Write-Host "  status-all     - View full local stack container health and status"
    Write-Host "  status-prod    - View production stack container health and status"
    Write-Host "  logs           - Stream core container logs"
    Write-Host "  logs-backend   - Stream full backend container logs"
    Write-Host "  logs-all       - Stream full local stack container logs"
    Write-Host "  logs-prod      - Stream production stack container logs"
    Write-Host "  clean          - Tear down stack and remove orphan containers"
    Write-Host "  help           - Show this help message"
}

function New-CryptographicPassword([int]$length = 32) {
    $chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    $bytes = [byte[]]::new($length)
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    $pass = [char[]]::new($length)
    for ($i = 0; $i -lt $length; $i++) {
        $pass[$i] = $chars[$bytes[$i] % $chars.Length]
    }
    return [string]::new($pass)
}

function Assert-NoPlaceholderPasswords {
    if (Test-Path $EnvFile) {
        $rawEnv = Get-Content $EnvFile -Raw
        if ($rawEnv -match 'POSTGRES_PASSWORD=.*change_me' -or
            $rawEnv -match 'REDIS_PASSWORD=.*change_me' -or
            $rawEnv -match 'JWT_SECRET=.*change_me' -or
            $rawEnv -match 'CRUISE_QR_SECRET=.*change_me' -or
            $rawEnv -match 'BANK_WEBHOOK_SECRET=.*change_me' -or
            $rawEnv -match 'SEED_ADMIN_PASSWORD=.*change_me') {
            Write-Error "[ERROR] Default placeholder passwords/secrets detected in $EnvFile. Please configure secure unique credentials or re-run '.\manage.ps1 init' before starting the stack."
            exit 1
        }
    }
}

function Ensure-EnvReady {
    if (-not (Test-Path $EnvFile)) {
        Write-Host "[INFO] .env not found. Running init..." -ForegroundColor Yellow
        & $PSCommandPath init
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } else {
        $rawEnv = Get-Content $EnvFile -Raw
        if ($rawEnv -notmatch '(?m)^BANK_WEBHOOK_SECRET=') {
            $bankSecret = New-CryptographicPassword 64
            Add-Content -Path $EnvFile -Value "`nBANK_WEBHOOK_SECRET=$bankSecret" -Encoding UTF8
            Write-Host "[INFO] Added generated BANK_WEBHOOK_SECRET to existing $EnvFile." -ForegroundColor Yellow
        }
        if ($rawEnv -notmatch '(?m)^SEED_ADMIN_PASSWORD=') {
            $seedAdminPass = "Cruise@" + (New-CryptographicPassword 12)
            Add-Content -Path $EnvFile -Value "`nSEED_ADMIN_PASSWORD=$seedAdminPass" -Encoding UTF8
            Write-Host "[INFO] Added generated SEED_ADMIN_PASSWORD to existing $EnvFile (check .env for initial admin password)." -ForegroundColor Yellow
        }
    }
    Assert-NoPlaceholderPasswords
}

function Set-RestrictedFilePermissions([string]$filePath) {
    if ($PSVersionTable.Platform -eq "Unix") {
        try {
            & chmod 600 $filePath 2>$null
        } catch {
            Write-Warning "Could not apply chmod 600 to $filePath`: $_"
        }
    } else {
        try {
            $acl = Get-Acl -Path $filePath
            $acl.SetAccessRuleProtection($true, $false)
            $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule($currentUser, "FullControl", "Allow")
            $acl.AddAccessRule($rule)
            Set-Acl -Path $filePath -AclObject $acl
        } catch {
            Write-Warning "Could not apply restricted Windows ACL on $filePath`: $_"
        }
    }
}

switch ($Command) {
    "init" {
        if (-not (Test-Path $EnvFile)) {
            try {
                $fullPath = Join-Path (Get-Location) $EnvFile
                [System.IO.File]::WriteAllText($fullPath, "")
                Set-RestrictedFilePermissions $fullPath

                $content = Get-Content ".env.example" -Raw
                $pgPass = New-CryptographicPassword 32
                $redisPass = New-CryptographicPassword 32
                $replPass = New-CryptographicPassword 32
                $grafanaPass = New-CryptographicPassword 32
                $jwtSecret = New-CryptographicPassword 64
                $qrSecret = New-CryptographicPassword 64
                $bankSecret = New-CryptographicPassword 64
                $seedAdminPass = "Cruise@" + (New-CryptographicPassword 12)

                $content = $content -replace 'POSTGRES_PASSWORD=cruise_secret_password_change_me', "POSTGRES_PASSWORD=$pgPass"
                $content = $content -replace 'REDIS_PASSWORD=redis_secret_password_change_me', "REDIS_PASSWORD=$redisPass"
                $content = $content -replace 'POSTGRES_REPL_PASSWORD=repl_secret_password_change_me', "POSTGRES_REPL_PASSWORD=$replPass"
                $content = $content -replace 'GRAFANA_ADMIN_PASSWORD=grafana_admin_password_change_me', "GRAFANA_ADMIN_PASSWORD=$grafanaPass"
                $content = $content -replace 'JWT_SECRET=jwt_secret_key_change_me_must_be_at_least_32_bytes', "JWT_SECRET=$jwtSecret"
                $content = $content -replace 'CRUISE_QR_SECRET=cruise_qr_secret_change_me_must_be_at_least_32_bytes', "CRUISE_QR_SECRET=$qrSecret"
                $content = $content -replace 'BANK_WEBHOOK_SECRET=bank_webhook_secret_change_me_must_be_at_least_32_bytes', "BANK_WEBHOOK_SECRET=$bankSecret"
                $content = $content -replace 'SEED_ADMIN_PASSWORD=seed_admin_password_change_me', "SEED_ADMIN_PASSWORD=$seedAdminPass"

                [System.IO.File]::WriteAllText($fullPath, $content, [System.Text.Encoding]::UTF8)
                Write-Host "[OK] Created $EnvFile with restricted permissions and cryptographically secure credentials." -ForegroundColor Green
            } catch {
                Write-Error "[ERROR] Failed to initialize $EnvFile`: $_"
                exit 1
            }
        } else {
            Write-Host "[INFO] $EnvFile already exists." -ForegroundColor Yellow
        }
    }
    "up" {
        Ensure-EnvReady
        Write-Host "[INFO] Starting core infrastructure containers..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose up -d
        exit $LASTEXITCODE
    }
    "up-backend" {
        Ensure-EnvReady
        Write-Host "[INFO] Building and starting full backend stack (DB + Redis + 5 API services)..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose up -d --build
        exit $LASTEXITCODE
    }
    "up-all" {
        Ensure-EnvReady
        Write-Host "[INFO] Building and starting FULL stack (DB + Redis + 5 API services + Web + Nginx Proxy)..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose up -d --build
        exit $LASTEXITCODE
    }
    "pull-prod" {
        Ensure-EnvReady
        Write-Host "[INFO] Pulling pre-built production images..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose pull
        exit $LASTEXITCODE
    }
    "up-prod" {
        Ensure-EnvReady
        Write-Host "[INFO] Pulling & starting production stack from registry..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose pull
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose up -d
        exit $LASTEXITCODE
    }
    "build-backend" {
        Ensure-EnvReady
        Write-Host "[INFO] Building backend service Docker images..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose build
        exit $LASTEXITCODE
    }
    "build-all" {
        Ensure-EnvReady
        Write-Host "[INFO] Building backend and web Docker images..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose build
        exit $LASTEXITCODE
    }
    "down" {
        Write-Host "[INFO] Stopping infrastructure containers..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose down
        exit $LASTEXITCODE
    }
    "down-backend" {
        Write-Host "[INFO] Stopping full backend stack..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose down
        exit $LASTEXITCODE
    }
    "down-all" {
        Write-Host "[INFO] Stopping full local stack..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose down
        exit $LASTEXITCODE
    }
    "down-prod" {
        Write-Host "[INFO] Stopping production stack..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose down
        exit $LASTEXITCODE
    }
    "restart" {
        Ensure-EnvReady
        Write-Host "[INFO] Restarting infrastructure containers..." -ForegroundColor Cyan
        docker compose --env-file $EnvFile -f $BaseCompose down
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        docker compose --env-file $EnvFile -f $BaseCompose up -d
        exit $LASTEXITCODE
    }
    "status" {
        docker compose --env-file $EnvFile -f $BaseCompose ps
        exit $LASTEXITCODE
    }
    "status-backend" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose ps
        exit $LASTEXITCODE
    }
    "status-all" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose ps
        exit $LASTEXITCODE
    }
    "status-prod" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose ps
        exit $LASTEXITCODE
    }
    "logs" {
        docker compose --env-file $EnvFile -f $BaseCompose logs -f --tail=100
        exit $LASTEXITCODE
    }
    "logs-backend" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose logs -f --tail=100
        exit $LASTEXITCODE
    }
    "logs-all" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose logs -f --tail=100
        exit $LASTEXITCODE
    }
    "logs-prod" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $ProdCompose logs -f --tail=100
        exit $LASTEXITCODE
    }
    "clean" {
        docker compose --env-file $EnvFile -f $BaseCompose -f $AppCompose -f $WebCompose down --remove-orphans
        exit $LASTEXITCODE
    }
    Default {
        Show-Help
    }
}
