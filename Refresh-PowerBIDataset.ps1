<#
.SYNOPSIS
    Refreshes a Power BI dataset using XMLA endpoint
.DESCRIPTION
    This script authenticates using Azure AD Service Principal and triggers a dataset refresh
    via the XMLA endpoint using Analysis Services management library
.NOTES
    Requires: Install-Module -Name SqlServer
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$ConfigFile = "config.json"
)

# Import required modules
try {
    Import-Module SqlServer -ErrorAction Stop
    Write-Host "Success: SqlServer module loaded successfully" -ForegroundColor Green
} catch {
    Write-Host "Warning: SqlServer module not found. Installing..." -ForegroundColor Yellow
    Install-Module -Name SqlServer -Scope CurrentUser -Force -AllowClobber
    Import-Module SqlServer
}

# Load configuration
if (-not (Test-Path $ConfigFile)) {
    Write-Host "Error: Configuration file '$ConfigFile' not found!" -ForegroundColor Red
    exit 1
}

$config = Get-Content $ConfigFile | ConvertFrom-Json

# Extract configuration
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId
$datasetId = $config.DatasetId

Write-Host "`n=== Power BI Dataset Refresh via XMLA ===" -ForegroundColor Cyan
Write-Host "Workspace ID: $workspaceId"
Write-Host "Dataset ID: $datasetId"

# Get Azure AD token
Write-Host "`nAuthenticating with Azure AD..." -ForegroundColor Yellow

$tokenEndpoint = "https://login.microsoftonline.com/$tenantId/oauth2/v2.0/token"
$tokenBody = @{
    client_id     = $clientId
    scope         = "https://analysis.windows.net/powerbi/api/.default"
    client_secret = $clientSecret
    grant_type    = "client_credentials"
}

try {
    $tokenResponse = Invoke-RestMethod -Method Post -Uri $tokenEndpoint -Body $tokenBody -ContentType "application/x-www-form-urlencoded"
    $accessToken = $tokenResponse.access_token
    Write-Host "Success: Successfully authenticated" -ForegroundColor Green
} catch {
    Write-Host "Error: Authentication failed: $_" -ForegroundColor Red
    exit 1
}

# Get workspace details to verify capacity
Write-Host "`nVerifying workspace capacity..." -ForegroundColor Yellow
$workspaceUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId"
$headers = @{
    "Authorization" = "Bearer $accessToken"
}

try {
    $workspace = Invoke-RestMethod -Method Get -Uri $workspaceUrl -Headers $headers
    if (-not $workspace.isOnDedicatedCapacity) {
        Write-Host "Error: Workspace is not on Premium capacity. XMLA endpoint requires Premium (P SKU) or Premium Per User (PPU)" -ForegroundColor Red
        exit 1
    }
    Write-Host "Success: Workspace is on Premium capacity" -ForegroundColor Green
} catch {
    Write-Host "Warning: Could not verify workspace capacity" -ForegroundColor Yellow
}

# Construct XMLA endpoint
$xmlaEndpoint = "powerbi://api.powerbi.com/v1.0/myorg/$workspaceId"
Write-Host "`nConnecting to XMLA endpoint: $xmlaEndpoint" -ForegroundColor Yellow

# Create connection string with access token
$connectionString = "Data Source=$xmlaEndpoint;Initial Catalog=$datasetId;User ID=app:$clientId@$tenantId;Password=$accessToken;"

try {
    # Load Analysis Services library
    [System.Reflection.Assembly]::LoadWithPartialName("Microsoft.AnalysisServices") | Out-Null
    
    # Create server connection
    $server = New-Object Microsoft.AnalysisServices.Server
    $server.Connect($connectionString)
    
    Write-Host "Success: Connected to Analysis Services" -ForegroundColor Green
    
    # Get the database (dataset)
    $database = $server.Databases[$datasetId]
    
    if ($null -eq $database) {
        Write-Host "Error: Dataset not found: $datasetId" -ForegroundColor Red
        $server.Disconnect()
        exit 1
    }
    
    Write-Host "`nDataset Name: $($database.Name)" -ForegroundColor Cyan
    Write-Host "Last Processed: $($database.LastProcessed)" -ForegroundColor Cyan
    
    # Trigger refresh
    Write-Host "`nTriggering dataset refresh..." -ForegroundColor Yellow
    
    # Create TMSL (Tabular Model Scripting Language) refresh command
    $tmslJson = @{
        refresh = @{
            type = "full"
            objects = @(
                @{
                    database = $datasetId
                }
            )
        }
    }
    
    $tmslRefresh = $tmslJson | ConvertTo-Json -Depth 10
    
    # Execute refresh command
    $result = $server.Execute($tmslRefresh)
    
    Write-Host "Success: Refresh command executed successfully!" -ForegroundColor Green
    
    # Check for messages/errors
    if ($result.Messages.Count -gt 0) {
        Write-Host "`nRefresh Messages:" -ForegroundColor Yellow
        foreach ($message in $result.Messages) {
            $color = switch ($message.Severity) {
                "Error" { "Red" }
                "Warning" { "Yellow" }
                default { "White" }
            }
            Write-Host "  [$($message.Severity)] $($message.Description)" -ForegroundColor $color
        }
    }
    
    # Disconnect
    $server.Disconnect()
    Write-Host "`nSuccess: Refresh completed successfully!" -ForegroundColor Green
    
} catch {
    Write-Host "Error: Error during refresh: $_" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    if ($server -and $server.Connected) {
        $server.Disconnect()
    }
    exit 1
}

Write-Host "`n=== Refresh Complete ===" -ForegroundColor Cyan
