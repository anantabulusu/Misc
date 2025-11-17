# Power BI XMLA Endpoint Refresh - Understanding Your Options

## What You Already Have ✅

Your `Refresh-PowerBIDataset-XMLA.ps1` script **IS** using the XMLA endpoint!

The refresh type "ViaEnhancedApi" confirms that Power BI is:
- Using your Premium capacity's XMLA endpoint internally
- Processing the refresh through the Analysis Services engine
- Leveraging Premium-only capabilities

This is the **correct** way to trigger XMLA refreshes programmatically for Premium workspaces.

## XMLA Endpoint Access Methods

### 1. **REST API with XMLA Backend** (What You Have) ✅
- **Method**: Power BI REST API `/refreshes` endpoint on Premium workspace
- **Refresh Type**: `ViaEnhancedApi` 
- **XMLA**: Used internally by Power BI
- **Authentication**: Service Principal with OAuth token
- **Advantages**:
  - No additional libraries needed
  - Works reliably
  - Microsoft-supported approach
  - Handles connection management automatically

### 2. **Direct ADOMD.NET/TOM Connection** (Traditional XMLA)
- **Method**: Direct TCP connection to Analysis Services
- **Protocol**: XMLA over TCP (port 443)
- **Authentication**: Service Principal credentials in connection string
- **Requires**: 
  - Microsoft.AnalysisServices.AdomdClient.dll
  - Microsoft.AnalysisServices.Tabular.dll
  - Typically installed with SSMS or Visual Studio
- **Advantages**:
  - Direct TMSL command execution
  - Full Analysis Services capabilities
  - Advanced refresh options (partial refresh, specific tables, etc.)
- **Disadvantages**:
  - Requires installing large dependencies
  - More complex error handling
  - Connection string management

## Your Current Solution

**Script**: `Refresh-PowerBIDataset-XMLA.ps1`
**Method**: XMLA-enabled REST API
**Status**: ✅ **Working and using XMLA**

```powershell
# This triggers XMLA refresh on your Premium workspace
.\Refresh-PowerBIDataset-XMLA.ps1
```

## If You Need Direct TMSL/ADOMD

To use direct XMLA connections with ADOMD.NET:

1. **Install SQL Server Management Studio (SSMS)** - Includes all required libraries
2. **Or install Visual Studio** with Analysis Services components
3. **Or manually install**: 
   - [Microsoft.AnalysisServices.AdomdClient](https://www.nuget.org/packages/Microsoft.AnalysisServices.AdomdClient)
   - [Microsoft.AnalysisServices.retail.amd64](https://www.nuget.org/packages/Microsoft.AnalysisServices.retail.amd64)

### Direct XMLA Connection Example

Once libraries are installed:

```powershell
# Load assemblies
Add-Type -Path "C:\Program Files\Microsoft.NET\ADOMD.NET\160\Microsoft.AnalysisServices.AdomdClient.dll"

# Connect
$conn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection
$connStr = "Data Source=powerbi://api.powerbi.com/v1.0/myorg/$workspaceId;User ID=app:$clientId@$tenantId;Password=$token"
$conn.Open($connStr)

# Execute TMSL
$cmd = $conn.CreateCommand()
$cmd.CommandText = @"
{
  "refresh": {
    "type": "full",
    "objects": [{"database": "$datasetId"}]
  }
}
"@
$cmd.ExecuteNonQuery()
$conn.Close()
```

## Recommendation

**Your current solution is the Microsoft-recommended approach** for programmatic XMLA refreshes on Premium workspaces. The "ViaEnhancedApi" refresh type proves you're using XMLA capabilities.

If you need specific TMSL commands (like partial refresh of specific tables), then install SSMS and use the direct ADOMD approach above.

---

**Summary**: You already have a working XMLA endpoint refresh solution! ✅
