# Grant Service Principal Access for Direct XMLA Refresh

Your Service Principal needs admin permissions on the dataset to use direct XMLA connections that support 10+ hour refreshes.

## Service Principal Details
- **App ID**: `2b93362e-066d-49fd-bbda-3b92c5b52fe8`
- **Tenant ID**: `bdcfaa46-3f69-4dfd-b3f7-c582bdfbb820`

## Option 1: Grant Workspace Admin Access (Easiest)

1. Go to Power BI Service: https://app.powerbi.com
2. Navigate to your workspace: **WinWire AppDev Practice**
3. Click **Workspace settings** (gear icon)
4. Go to **Access** tab
5. Click **Add** → **Add people or groups**
6. Search for: `2b93362e-066d-49fd-bbda-3b92c5b52fe8`
7. Select role: **Admin**
8. Click **Add**

## Option 2: Grant Dataset Build Permission

1. Go to Power BI Service: https://app.powerbi.com
2. Navigate to workspace: **WinWire AppDev Practice**
3. Find dataset: **Poc**
4. Click **More options (...)** → **Manage permissions**
5. Click **Add user**
6. Enter: `2b93362e-066d-49fd-bbda-3b92c5b52fe8`
7. Check: **Build** permission
8. Click **Grant access**

## Option 3: Via SSMS (If you have personal access)

1. Open **SQL Server Management Studio (SSMS)**
2. Connect to XMLA endpoint:
   - Server: `powerbi://api.powerbi.com/v1.0/myorg/WinWire%20AppDev%20Practice`
   - Authentication: **Azure Active Directory - Universal with MFA**
3. Expand **Databases** → Find dataset `7fe01938-263d-4437-a1da-72772e984796`
4. Right-click → **Roles** → **New Role**
5. Name: `ServicePrincipalAdmin`
6. Check: **Administrator**
7. Go to **Membership** tab
8. Add member: `app:2b93362e-066d-49fd-bbda-3b92c5b52fe8@bdcfaa46-3f69-4dfd-b3f7-c582bdfbb820`
9. Click **OK**

## After Granting Access

Run this command to test the direct XMLA connection:

```powershell
.\Refresh-XMLA-Direct.ps1
```

This will enable:
- ✅ Direct XMLA/ADOMD.NET connection
- ✅ 10+ hour refresh support (just like SSMS)
- ✅ No REST API timeout limits
- ✅ Full TMSL command capabilities

## Verify Service Principal is Added

After adding via UI, verify with:

```powershell
# Check workspace access
$headers = @{ "Authorization" = "Bearer $token" }
Invoke-RestMethod -Method Get -Uri "https://api.powerbi.com/v1.0/myorg/groups/6766c038-2cfa-4ef4-8f9a-b87413a5947a/users" -Headers $headers
```

---

**Note**: Option 1 (Workspace Admin) is recommended as it grants necessary permissions for all datasets in the workspace.
