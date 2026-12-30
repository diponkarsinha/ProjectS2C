#!/usr/bin/env bash
# Proof 07: the identity GitHub Actions uses to reach Azure, with OIDC (no secret, nothing to leak).
# Run on your Mac after `az login`. Safe to re-run: it reuses what exists and fixes what is wrong.
set -euo pipefail

OWNER="diponkarsinha"
REPO="ProjectS2C"
APP_NAME="gh-ps2c-terraform"
STATE_RG="rg-s2c-tfstate"

# GitHub sends the subject with fixed IDs: repo:<owner>@<owner_id>/<repo>@<repo_id>:<context>
INFO=$(curl -fsS "https://api.github.com/repos/$OWNER/$REPO")
OWNER_ID=$(printf '%s' "$INFO" | python3 -c 'import json,sys; print(json.load(sys.stdin)["owner"]["id"])')
REPO_ID=$(printf '%s' "$INFO" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
PREFIX="repo:${OWNER}@${OWNER_ID}/${REPO}@${REPO_ID}"

SUB_ID=$(az account show --query id -o tsv)
STATE_SA_ID=$(az storage account list -g "$STATE_RG" --query "[?starts_with(name,'sts2ctfstate')].id | [0]" -o tsv)
if [ -z "$STATE_SA_ID" ]; then echo "state storage not found in $STATE_RG"; exit 1; fi

# 1. The app registration and its service principal (the robot's account in Entra ID)
APP_ID=$(az ad app list --display-name "$APP_NAME" --query "[0].appId" -o tsv)
if [ -z "$APP_ID" ]; then
  APP_ID=$(az ad app create --display-name "$APP_NAME" --query appId -o tsv)
  echo "app created: $APP_NAME"
fi
SP_ID=$(az ad sp show --id "$APP_ID" --query id -o tsv 2>/dev/null || az ad sp create --id "$APP_ID" --query id -o tsv)

# 2. One federated credential per GitHub environment that may log in
for ENVNAME in dev test prod-plan prod; do
  NAME="gh-$ENVNAME"
  SUBJECT="$PREFIX:environment:$ENVNAME"
  CURRENT=$(az ad app federated-credential list --id "$APP_ID" --query "[?name=='$NAME'].subject | [0]" -o tsv)
  if [ -n "$CURRENT" ] && [ "$CURRENT" != "$SUBJECT" ]; then
    az ad app federated-credential delete --id "$APP_ID" --federated-credential-id "$NAME" -o none
    CURRENT=""
  fi
  if [ -z "$CURRENT" ]; then
    az ad app federated-credential create --id "$APP_ID" --parameters "{
      \"name\": \"$NAME\",
      \"issuer\": \"https://token.actions.githubusercontent.com\",
      \"subject\": \"$SUBJECT\",
      \"audiences\": [\"api://AzureADTokenExchange\"]
    }" -o none
    echo "$NAME: created"
  else
    echo "$NAME: ok"
  fi
done

# 3. Roles: build resource groups (Contributor), read and write the Terraform state (Storage Blob Data Contributor)
assign() {
  for TRY in 1 2 3 4 5; do
    if az role assignment create --assignee-object-id "$SP_ID" --assignee-principal-type ServicePrincipal \
         --role "$1" --scope "$2" -o none 2>/dev/null; then
      echo "role ok: $1"; return 0
    fi
    sleep 15
  done
  echo "could not assign $1 (you need Owner on the subscription)"; return 1
}
assign "Contributor" "/subscriptions/$SUB_ID"
assign "Storage Blob Data Contributor" "$STATE_SA_ID"

assign "Role Based Access Control Administrator" "/subscriptions/$SUB_ID/resourceGroups/rg-ps2c-dev"

printf '%s' "$APP_ID" | pbcopy
echo "identity ready: $APP_NAME. Its client ID is now in your clipboard: paste it as the secret AZURE_CLIENT_ID."
