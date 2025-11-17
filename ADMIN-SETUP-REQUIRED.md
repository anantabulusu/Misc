# Enable Service Principal XMLA Access – Admin Runbook

This document is for the Power BI / Microsoft Entra administrators who must provision and secure the environment so the service principal `2b93362e-066d-49fd-bbda-3b92c5b52fe8` can execute long-running XMLA refreshes.

---

## 0. Roles Required

- **Azure AD Application Admin** or **Cloud Application Administrator** (to review the app registration)
- **Power BI Service Administrator** or **Global Administrator** (to update tenant settings)
- **Workspace Admin** (to confirm access on the target workspace)

---

## 1. Confirm/Configure Azure AD App Registration

1. Go to the [Azure portal](https://portal.azure.com) → **Microsoft Entra ID** → **App registrations**.
2. Locate the app **Poc** (client ID `2b93362e-066d-49fd-bbda-3b92c5b52fe8`).
3. Verify it has a current **client secret** or certificate; create a new one if required (`Certificates & secrets` → **New client secret** → copy the value and hand back to the automation team securely).
4. Under **API permissions**, ensure the app has *Application* permissions:
   - `Power BI Service → Dataset.ReadWrite.All`
   - `Power BI Service → Workspace.Read.All` (optional but recommended for discovery)
5. If permissions were added, click **Grant admin consent for <tenant>**.
6. (Optional) Add the app to a security group used for service-principal access control.

---

## 2. Power BI Admin Portal – Tenant Settings

1. Open the [Power BI Admin Portal](https://app.powerbi.com/admin-portal) → **Tenant settings**.
2. Under **Developer settings**:
   - Enable **Service principals can use Power BI APIs** → scope to *Entire organization* or a security group containing the app. Click **Apply**.
   - Enable **Service principals can access read-only admin APIs** (required for discovery scripts). Click **Apply**.
   - If Fabric features are enabled, also turn on **Service principals can use Fabric APIs** (same scoping) → **Apply**.
3. Under **Premium**:
   - Set **XMLA Endpoint** to **Read Write**.
   - Enable **Allow XMLA endpoints and Analyze in Excel with on-premises datasets**.
4. If you limit XMLA access by security group, add the service principal (or its security group) to the allow list.
5. Save all changes; propagation can take up to 10 minutes.

---

## 3. Workspace-Level Access

1. In the Power BI Service, browse to workspace **WinWire AppDev Practice**.
2. `Settings` → **Access** → **Add people or groups**.
3. Search for the app (`2b93362e-066d-49fd-bbda-3b92c5b52fe8`) and assign the **Admin** role. This grants build + manage permissions across all datasets in the workspace.
4. If policy requires least privilege, assign **Member** with **Allow contributors to update the app** and then grant dataset admin via XMLA role (next section).

---

## 4. Dataset-Level XMLA Role (when workspace admin is not permissible)

You must use an admin account (UPN) with XMLA write access to add the role.

1. Open **SQL Server Management Studio (SSMS)** → connect to `powerbi://api.powerbi.com/v1.0/myorg/WinWire%20AppDev%20Practice` using **Azure Active Directory - Universal with MFA**.
2. Expand **Databases** → locate dataset **Poc** (ID `7fe01938-263d-4437-a1da-72772e984796`).
3. Right-click **Roles** → **New Role**.
4. Name: `ServicePrincipalAdmin` → set **Model permission** to **Administrator**.
5. Membership → **Add** → enter `app:2b93362e-066d-49fd-bbda-3b92c5b52fe8@bdcfaa46-3f69-4dfd-b3f7-c582bdfbb820` → OK → Save.

This grants dataset-level admin without elevating workspace role.

---

## 5. Optional – Fabric Capacity Checks

To confirm the workspace is on a Premium/Fabric capacity that permits XMLA write operations:

1. Admin portal → **Capacity settings** → select the capacity hosting **WinWire AppDev Practice**.
2. Ensure **XMLA endpoint** is **ReadWrite** and the capacity is in a healthy state with sufficient memory limits for long refreshes.

---

## 6. Propagation & Validation Checklist

After the settings above are saved:

1. Wait 5–10 minutes for tenant settings to propagate.
2. Have the automation owner run:

   ```powershell
   ./Check-Permissions.ps1
   ./Refresh-XMLA-Direct.ps1
   ```

   Both should complete without permission errors.
3. In Power BI Service → dataset **Poc** → **Refresh history**, confirm a new entry marked *Via XMLA Endpoint*.
4. Review Task Scheduler or automation logs (if applicable) for success.

---

## 7. Contingency / Support Notes

- If tenant settings are locked down by security group, ensure the service principal or its group is added everywhere the toggle allows scoping.
- If the dataset role membership fails, confirm the XMLA endpoint is set to ReadWrite and you are connecting with a user who already has admin rights.
- Maintain lifecycle management for secrets (rotate, store in Azure Key Vault or Windows Credential Manager).
- Document any deviations (e.g., custom security groups) for audit purposes.

---

## Quick Reference – Service Principal Identifiers

- **App (client) ID**: `2b93362e-066d-49fd-bbda-3b92c5b52fe8`
- **Object ID**: `f7175584-dafd-4d01-a4b0-8bddd2d1e623`
- **Tenant ID**: `bdcfaa46-3f69-4dfd-b3f7-c582bdfbb820`
- **XMLA Role Membership format**: `app:2b93362e-066d-49fd-bbda-3b92c5b52fe8@bdcfaa46-3f69-4dfd-b3f7-c582bdfbb820`

---

### Sample Message to Admin Team

> Please enable the `Poc` service principal (App ID `2b93362e-066d-49fd-bbda-3b92c5b52fe8`) for Power BI XMLA automation.
> 
> Required actions:
> 1. Grant Power BI Service API permissions (`Dataset.ReadWrite.All`) and consent.
> 2. Power BI Admin portal → enable “Service principals can use Power BI APIs” and set XMLA endpoint to ReadWrite (include our security group if scoping is restricted).
> 3. Add the app as Admin to workspace “WinWire AppDev Practice” or grant dataset admin via XMLA role.
> 4. Confirm the workspace remains on Premium capacity with XMLA ReadWrite enabled.
> 
> After changes propagate we will validate with `Refresh-XMLA-Direct.ps1`.
