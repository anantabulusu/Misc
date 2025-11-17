param([string]$ConfigFile = "config.json")

$config = Get-Content $ConfigFile | ConvertFrom-Json

# Authenticate
$tokenEndpoint = "https://login.microsoftonline.com/$($config.TenantId)/oauth2/v2.0/token"
$tokenBody = @{
    client_id = $config.ClientId
    scope = "https://analysis.windows.net/powerbi/api/.default"
    client_secret = $config.ClientSecret
    grant_type = "client_credentials"
}

$tokenResponse = Invoke-RestMethod -Method Post -Uri $tokenEndpoint -Body $tokenBody -ContentType "application/x-www-form-urlencoded"
$headers = @{ "Authorization" = "Bearer $($tokenResponse.access_token)" }

Write-Host "`n=== Checking Service Principal Permissions ===" -ForegroundColor Cyan

# Check workspace users
Write-Host "`nWorkspace Users:" -ForegroundColor Yellow
try {
    $wsUsers = Invoke-RestMethod -Method Get -Uri "https://api.powerbi.com/v1.0/myorg/groups/$($config.WorkspaceId)/users" -Headers $headers
    foreach ($user in $wsUsers.value) {
        $highlight = if ($user.identifier -like "*$($config.ClientId)*") { "Green" } else { "White" }
        Write-Host "  $($user.identifier) - $($user.groupUserAccessRight)" -ForegroundColor $highlight
    }
} catch {
    Write-Host "  Could not retrieve workspace users" -ForegroundColor Red
}

# Check dataset users
Write-Host "`nDataset Users:" -ForegroundColor Yellow
try {
    $dsUsers = Invoke-RestMethod -Method Get -Uri "https://api.powerbi.com/v1.0/myorg/groups/$($config.WorkspaceId)/datasets/$($config.DatasetId)/users" -Headers $headers
    foreach ($user in $dsUsers.value) {
        $highlight = if ($user.identifier -like "*$($config.ClientId)*") { "Green" } else { "White" }
        Write-Host "  $($user.identifier) - $($user.datasetUserAccessRight)" -ForegroundColor $highlight
    }
} catch {
    Write-Host "  Could not retrieve dataset users" -ForegroundColor Red
}

Write-Host "`nService Principal App ID: $($config.ClientId)" -ForegroundColor Cyan
