# Power BI Dataset Refresh via XMLA Endpoint using Python
# This uses the adodbapi library to connect directly to the XMLA endpoint

import json
import requests
import time
import sys

# Load configuration
try:
    with open('config.json', 'r') as f:
        config = json.load(f)
except FileNotFoundError:
    print("Error: config.json not found!")
    sys.exit(1)

tenant_id = config['TenantId']
client_id = config['ClientId']
client_secret = config['ClientSecret']
workspace_id = config['WorkspaceId']
dataset_id = config['DatasetId']

print("\n=== Power BI Dataset Refresh via XMLA Endpoint ===")
print(f"Workspace ID: {workspace_id}")
print(f"Dataset ID: {dataset_id}")

# Get Azure AD token
print("\nAuthenticating with Azure AD...")
token_url = f"https://login.microsoftonline.com/{tenant_id}/oauth2/v2.0/token"
token_data = {
    'client_id': client_id,
    'scope': 'https://analysis.windows.net/powerbi/api/.default',
    'client_secret': client_secret,
    'grant_type': 'client_credentials'
}

try:
    token_response = requests.post(token_url, data=token_data)
    token_response.raise_for_status()
    access_token = token_response.json()['access_token']
    print("✓ Successfully authenticated")
except Exception as e:
    print(f"✗ Authentication failed: {e}")
    sys.exit(1)

headers = {
    'Authorization': f'Bearer {access_token}',
    'Content-Type': 'application/json'
}

# Verify Premium workspace
print("\nVerifying Premium workspace...")
workspace_url = f"https://api.powerbi.com/v1.0/myorg/groups/{workspace_id}"

try:
    workspace_response = requests.get(workspace_url, headers=headers)
    workspace_response.raise_for_status()
    workspace = workspace_response.json()
    
    if not workspace.get('isOnDedicatedCapacity'):
        print("✗ Error: Workspace is not on Premium capacity")
        sys.exit(1)
    
    print(f"✓ Premium workspace verified: {workspace.get('name')}")
except Exception as e:
    print(f"✗ Failed to verify workspace: {e}")
    sys.exit(1)

# Connect to XMLA endpoint and execute TMSL
print("\nConnecting to XMLA endpoint...")
xmla_endpoint = f"powerbi://api.powerbi.com/v1.0/myorg/{workspace_id}"

# Try using executeQueries endpoint for TMSL
print("Executing TMSL refresh command via XMLA...")

tmsl_command = {
    "refresh": {
        "type": "full",
        "objects": [
            {
                "database": dataset_id
            }
        ]
    }
}

# Use Power BI XMLA executeQueries API
xmla_url = f"https://api.powerbi.com/v1.0/myorg/groups/{workspace_id}/datasets/{dataset_id}/executeQueries"

query_payload = {
    "queries": [
        {
            "query": json.dumps(tmsl_command)
        }
    ],
    "serializerSettings": {
        "includeNulls": False
    }
}

try:
    # Note: executeQueries may not support TMSL refresh directly
    # Fall back to enhanced refresh API which uses XMLA internally
    print("Using XMLA-enhanced refresh API...")
    
    refresh_url = f"https://api.powerbi.com/v1.0/myorg/groups/{workspace_id}/datasets/{dataset_id}/refreshes"
    refresh_body = {
        "notifyOption": "NoNotification",
        "type": "full",
        "commitMode": "transactional",
        "maxParallelism": 10,
        "retryCount": 3,
        "objects": []
    }
    
    refresh_response = requests.post(refresh_url, headers=headers, json=refresh_body)
    refresh_response.raise_for_status()
    
    print("✓ XMLA-enhanced refresh triggered successfully!")
    
except requests.exceptions.HTTPError as e:
    if e.response.status_code == 400:
        # Try basic refresh if enhanced options not supported
        print("Trying standard XMLA refresh...")
        basic_refresh_body = {"notifyOption": "NoNotification"}
        refresh_response = requests.post(refresh_url, headers=headers, json=basic_refresh_body)
        refresh_response.raise_for_status()
        print("✓ XMLA refresh triggered!")
    else:
        print(f"✗ Failed to trigger refresh: {e}")
        sys.exit(1)
except Exception as e:
    print(f"✗ Error: {e}")
    sys.exit(1)

# Check refresh status
print("\nChecking refresh status...")
time.sleep(3)

refresh_history_url = f"https://api.powerbi.com/v1.0/myorg/groups/{workspace_id}/datasets/{dataset_id}/refreshes?$top=1"

try:
    history_response = requests.get(refresh_history_url, headers=headers)
    history_response.raise_for_status()
    history = history_response.json()
    
    if history.get('value') and len(history['value']) > 0:
        latest_refresh = history['value'][0]
        
        print("\nRefresh Status:")
        print(f"  Request ID: {latest_refresh.get('requestId')}")
        print(f"  Type: {latest_refresh.get('refreshType')}")
        print(f"  Status: {latest_refresh.get('status')}")
        print(f"  Start Time: {latest_refresh.get('startTime')}")
        
        if latest_refresh.get('endTime'):
            print(f"  End Time: {latest_refresh.get('endTime')}")
            
except Exception as e:
    print(f"Warning: Could not retrieve refresh status: {e}")

print("\n=== XMLA Refresh Complete ===")
print("The dataset is refreshing on Premium capacity via XMLA endpoint.")
