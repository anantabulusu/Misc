# Power BI Report Refresh Automation via XMLA

This project automates the refresh of Power BI datasets using the XMLA endpoint with Azure AD Service Principal authentication.

## 📋 Prerequisites

1. **PowerShell 5.1 or later**
2. **SqlServer PowerShell Module** (will be installed automatically if missing)
3. **Power BI Premium or Premium Per User (PPU)** workspace (required for XMLA endpoint access)
4. **Azure AD Service Principal** with appropriate permissions

## 🔧 Setup

### 1. Service Principal Permissions

Your Service Principal needs the following permissions:

- **Power BI Service**: Added as a member or admin of the workspace
- **Azure AD**: Application must have API permissions:
  - `Dataset.ReadWrite.All` (Power BI Service)
  
### 2. Enable XMLA Read-Write

In Power BI Admin Portal:
1. Go to **Tenant settings**
2. Navigate to **Premium** section
3. Enable **XMLA Endpoint** with **Read Write** access

### 3. Configure Workspace Settings

1. Go to your Power BI workspace
2. Click **Settings** → **Access**
3. Add your Service Principal as a **Member** or **Admin**

## 📦 Installation

1. Clone or download this repository
2. Update `config.json` with your credentials (already configured)

## 🚀 Usage

### Basic Usage

Run the script from PowerShell:

```powershell
./Refresh-XMLA-Direct.ps1
```

### Using a Custom Config File

```powershell
./Refresh-XMLA-Direct.ps1 -ConfigFile "custom-config.json"
```

## 📁 Files

- `Refresh-XMLA-Direct.ps1` - Direct XMLA refresh script (supports 10+ hour refresh)
- `Register-XMLARefreshTask.ps1` - Helper to register a Windows Scheduled Task
- `Refresh-PowerBIDataset.ps1` - Original XMLA sample (superseded by direct script)
- `config.json` - Configuration file with credentials (DO NOT commit to Git)
- `.gitignore` - Protects sensitive files from being committed
- `README.md` - This file

## 🔒 Security Notes

⚠️ **IMPORTANT**: 
- The `config.json` file contains sensitive credentials
- Never commit `config.json` to version control
- Consider using Azure Key Vault or environment variables for production
- Rotate client secrets regularly

### Alternative: Using Environment Variables

You can modify the script to read from environment variables:

```powershell
$tenantId = $env:PBI_TENANT_ID
$clientId = $env:PBI_CLIENT_ID
$clientSecret = $env:PBI_CLIENT_SECRET
# ... etc
```

## 🔄 Automation Options

### 1. Windows Task Scheduler (local automation)

Use the helper script to create or update a scheduled task:

```powershell
.Register-XMLARefreshTask.ps1 -TaskName "PowerBI-XMLA-Refresh" -Frequency Daily -StartTime "06:00" -Interval 1
```

The script prompts for Windows credentials that the task should run under and wires up the action to `Refresh-XMLA-Direct.ps1`. After registration, confirm the schedule:

```powershell
Get-ScheduledTask -TaskName "PowerBI-XMLA-Refresh" | Get-ScheduledTaskInfo
```

For environments where secrets must not live in `config.json`, move the client secret into Windows Credential Manager and modify `Refresh-XMLA-Direct.ps1` to read the secure value before scheduling.

### 2. Azure Automation

1. Create an Azure Automation Account
2. Upload `Refresh-XMLA-Direct.ps1` as a PowerShell runbook
3. Store credentials (tenant, client ID, secret) in Automation variables or Azure Key Vault
4. Schedule the runbook execution

### 3. Azure Logic Apps

1. Create a Logic App
2. Add a recurrence trigger
3. Use an HTTP action to call an Azure Automation webhook linked to the runbook above
4. Monitor execution logs

## 🐛 Troubleshooting

### Error: "SqlServer module not found"
The script will automatically install it. If that fails, run manually:
```powershell
Install-Module -Name SqlServer -Scope CurrentUser -Force
```

### Error: "Dataset not found"
- Verify the DatasetId is correct
- Ensure the Service Principal has access to the workspace
- Check that XMLA endpoint is enabled

### Error: "Authentication failed"
- Verify Tenant ID, Client ID, and Client Secret
- Ensure the Service Principal is not expired
- Check that the client secret hasn't expired

### Error: "Connection timeout"
- Verify network connectivity
- Check firewall settings
- Ensure Power BI service is accessible

## 📊 What the Script Does

1. ✅ Authenticates with Azure AD using Service Principal
2. ✅ Connects to Power BI XMLA endpoint
3. ✅ Retrieves dataset information
4. ✅ Triggers full dataset refresh using TMSL commands
5. ✅ Displays refresh status and messages
6. ✅ Handles errors gracefully

## 🔗 Resources

- [Power BI XMLA Endpoint Documentation](https://learn.microsoft.com/power-bi/enterprise/service-premium-connect-tools)
- [TMSL Reference](https://learn.microsoft.com/analysis-services/tmsl/tabular-model-scripting-language-tmsl-reference)
- [Service Principal Setup](https://learn.microsoft.com/power-bi/enterprise/service-premium-service-principal)

## 📝 License

This project is provided as-is for educational and automation purposes.

## 🤝 Contributing

Feel free to submit issues or pull requests for improvements.
