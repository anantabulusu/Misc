# Install SQL Server Management Studio (SSMS)
# This includes all required Analysis Services libraries for XMLA connectivity

Write-Host "`n=== Installing SQL Server Management Studio ===" -ForegroundColor Cyan
Write-Host "This will download and install SSMS which includes:" -ForegroundColor Yellow
Write-Host "  - Microsoft.AnalysisServices.AdomdClient" -ForegroundColor Cyan
Write-Host "  - Microsoft.AnalysisServices.Tabular" -ForegroundColor Cyan
Write-Host "  - SQL Server Management Tools" -ForegroundColor Cyan
Write-Host "`nDownload size: ~600 MB" -ForegroundColor Yellow
Write-Host "Installation may take 10-15 minutes`n" -ForegroundColor Yellow

$confirmation = Read-Host "Do you want to proceed? (Y/N)"

if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
    Write-Host "Installation cancelled." -ForegroundColor Yellow
    exit 0
}

# Download SSMS installer
$ssmsUrl = "https://aka.ms/ssmsfullsetup"
$installerPath = "$env:TEMP\SSMS-Setup-ENU.exe"

Write-Host "`nDownloading SSMS installer..." -ForegroundColor Yellow
Write-Host "URL: $ssmsUrl" -ForegroundColor Cyan

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    
    # Download with progress
    $webClient = New-Object System.Net.WebClient
    $webClient.DownloadFile($ssmsUrl, $installerPath)
    
    Write-Host "Download complete!" -ForegroundColor Green
    Write-Host "Location: $installerPath" -ForegroundColor Cyan
    
} catch {
    Write-Host "Error downloading SSMS: $_" -ForegroundColor Red
    exit 1
}

# Install SSMS silently
Write-Host "`nInstalling SSMS..." -ForegroundColor Yellow
Write-Host "This will run silently in the background. Please wait..." -ForegroundColor Cyan

try {
    $arguments = "/install /quiet /norestart"
    $process = Start-Process -FilePath $installerPath -ArgumentList $arguments -Wait -PassThru
    
    if ($process.ExitCode -eq 0 -or $process.ExitCode -eq 3010) {
        Write-Host "`nSSMS installed successfully!" -ForegroundColor Green
        
        # Verify installation
        $ssmsPath = "C:\Program Files (x86)\Microsoft SQL Server Management Studio 19"
        if (Test-Path $ssmsPath) {
            Write-Host "Installation verified at: $ssmsPath" -ForegroundColor Green
        }
        
        # Check for ADOMD library
        $adomdPath = "C:\Program Files\Microsoft.NET\ADOMD.NET\160\Microsoft.AnalysisServices.AdomdClient.dll"
        if (Test-Path $adomdPath) {
            Write-Host "ADOMD.NET library found: $adomdPath" -ForegroundColor Green
        } else {
            Write-Host "Note: ADOMD.NET library location may vary" -ForegroundColor Yellow
        }
        
        if ($process.ExitCode -eq 3010) {
            Write-Host "`nNote: A restart may be required to complete installation" -ForegroundColor Yellow
        }
        
    } else {
        Write-Host "Installation completed with exit code: $($process.ExitCode)" -ForegroundColor Yellow
    }
    
} catch {
    Write-Host "Error during installation: $_" -ForegroundColor Red
    exit 1
}

# Cleanup
Write-Host "`nCleaning up installer..." -ForegroundColor Yellow
Remove-Item $installerPath -Force -ErrorAction SilentlyContinue

Write-Host "`n=== Installation Complete ===" -ForegroundColor Cyan
Write-Host "You can now use the direct XMLA connection script." -ForegroundColor Green
Write-Host "`nNext steps:" -ForegroundColor Yellow
Write-Host "  1. Close and reopen PowerShell" -ForegroundColor Cyan
Write-Host "  2. Run: .\Refresh-XMLA-TOM.ps1" -ForegroundColor Cyan
