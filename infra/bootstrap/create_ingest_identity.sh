#!/usr/bin/env bash
# Proof 22: the identity Data-S2C's robots use to deliver data, with OIDC (no secret).
# Run after the deploy has built the sources in rg-ps2c-dev. Safe to re-run:
# run it again after turning Event Hubs on (Proof 08) to add the send role.
set -euo pipefail

OWNER="diponkarsinha"
SRC_REPO="Data-S2C"
APP_NAME="gh-ps2c-ingest"
RG="rg-ps2c-dev"

# GitHub sends the subject with fixed IDs: repo:<owner>@<owner_id>/<repo>@<repo_id>:ref:refs/heads/main
INFO=$(curl -fsS "https://api.github.com/repos/$OWNER/$SRC_REPO")
OWNER_ID=$(printf '%s' "$INFO" | python3 -c 'import json,sys; print(json.load(sys.stdin)["owner"]["id"])')
REPO_ID=$(printf '%s' "$INFO" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
REPO_NAME=$(printf '%s' "$INFO" | python3 -c 'import json,sys; print(json.load(sys.stdin)["name"])')
SUBJECT="repo:${OWNER}@${OWNER_ID}/${REPO_NAME}@${REPO_ID}:ref:refs/heads/main"

# 1. The app registration and its service principal
APP_ID=$(az ad app list --display-name "$APP_NAME" --query "[0].appId" -o tsv)
if [ -z "$APP_ID" ]; then
  APP_ID=$(az ad app create --display-name "$APP_NAME" --query appId -o tsv)
  echo "app created: $APP_NAME"
fi
SP_ID=$(az ad sp show --id "$APP_ID" --query id -o tsv 2>/dev/null || az ad sp create --id "$APP_ID" --query id -o tsv)

# 2. One federated credential: Data-S2C's workflows on its main branch
CURRENT=$(az ad app federated-credential list --id "$APP_ID" --query "[?name=='gh-main'].subject | [0]" -o tsv)
if [ "$CURRENT" != "$SUBJECT" ]; then
  if [ -n "$CURRENT" ]; then
    az ad app federated-credential delete --id "$APP_ID" --federated-credential-id gh-main -o none
  fi
  az ad app federated-credential create --id "$APP_ID" --parameters "{
    \"name\": \"gh-main\",
    \"issuer\": \"https://token.actions.githubusercontent.com\",
    \"subject\": \"$SUBJECT\",
    \"audiences\": [\"api://AzureADTokenExchange\"]
  }" -o none
  echo "gh-main: created"
else
  echo "gh-main: ok"
fi

# 3. Roles: only what each delivery needs
assign() {
  for TRY in 1 2 3 4 5; do
    if az role assignment create --assignee-object-id "$SP_ID" --assignee-principal-type ServicePrincipal \
         --role "$1" --scope "$2" -o none 2>/dev/null; then
      echo "role ok: $1"; return 0
    fi
    sleep 15
  done
  echo "could not assign $1"; return 1
}
LAKE_ID=$(az storage account show -g "$RG" -n stps2clakedev --query id -o tsv)
SQL_ID=$(az sql server show -g "$RG" -n sql-ps2c-source-dev --query id -o tsv)
FUNC_ID=$(az functionapp show -g "$RG" -n func-ps2c-ariba-dev --query id -o tsv)
assign "Storage Blob Data Contributor" "$LAKE_ID/blobServices/default/containers/landing" # write to landing only
assign "SQL Server Contributor" "$SQL_ID" # open and close a firewall rule for its runner (no data access)
assign "Website Contributor" "$FUNC_ID" # deploy the API code
EVH_ID=$(az eventhubs namespace show -g "$RG" -n evhns-ps2c-dev --query id -o tsv 2>/dev/null || true)
if [ -n "$EVH_ID" ]; then
  assign "Azure Event Hubs Data Sender" "$EVH_ID" # send risk events
else
  echo "Event Hubs is off: run this script again after turning it on (Proof 08)"
fi

printf '%s' "$APP_ID" | pbcopy
echo "identity ready: $APP_NAME. Its client ID is in your clipboard: paste it as Data-S2C's variable INGEST_CLIENT_ID."
