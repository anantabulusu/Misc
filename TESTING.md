# Manual Test Log

## Scope
Validate that `Refresh-XMLA-Direct.ps1` triggers a successful refresh over the XMLA endpoint and that the operation is recorded in Power BI refresh history.

## Environment
- Host: Windows (PowerShell 5.1)
- Workspace: WinWire AppDev Practice (Premium capacity)
- Dataset: Poc (GUID 7fe01938-263d-4437-a1da-72772e984796)
- Branch: feature/xmla-refresh

## Test Steps
1. Execute the XMLA refresh script from the project root.

   ```powershell
   powershell.exe -ExecutionPolicy Bypass -File "C:\Users\AnantaBulusu\powerbi-refresh-app\Refresh-XMLA-Direct.ps1"
   ```

2. Observe console output for successful connection and refresh completion.
3. Open Power BI Service → Workspace **WinWire AppDev Practice** → Dataset **Poc** → **Refresh history** and confirm entry is marked *Via XMLA Endpoint* with status *Completed*.

## Evidence
- Terminal log excerpt:

  ```
  === Direct XMLA Endpoint Connection ===
  Authenticated
  ADOMD.NET loaded
  Workspace: WinWire AppDev Practice
  Dataset:  Poc
  ...
  SUCCESS: Refresh executed via direct XMLA/ADOMD connection!
  === Complete ===
  ```

- Screenshot: `Refresh history` panel (provided by user) showing the two most recent entries labeled **Via XMLA Endpoint** with status **Completed** and timestamps 11/17/2025 12:35:41 PM and 11/17/2025 4:51:57 PM.

## Result
- ✅ Pass – XMLA refresh completed end to end and status is persisted in Power BI history.

## Follow-Up Actions
- None required. Retest after any changes to service principal permissions or dataset configuration.
