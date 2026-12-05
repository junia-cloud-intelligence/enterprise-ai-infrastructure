@echo off
REM Run ONCE from an authenticated Azure CLI session for a NEW environment.
REM This records the completed bootstrap; do not rerun on an existing state account.
setlocal
if "%~1"=="" (echo Usage: bootstrap.cmd globally_unique_storage_account_name & exit /b 1)
set "RG=rg-enterprise-ai-tfstate"
set "SA=%~1"
az group create --name %RG% --location francecentral --tags owner=cloud-team project=enterprise-ai environment=prod || exit /b 1
az storage account create --name %SA% --resource-group %RG% --location francecentral --sku Standard_LRS --kind StorageV2 --access-tier Hot --allow-blob-public-access false --min-tls-version TLS1_2 --allow-shared-key-access false --tags owner=cloud-team project=enterprise-ai environment=prod || exit /b 1
for /f "delims=" %%I in ('az ad signed-in-user show --query id -o tsv') do set "USER_ID=%%I"
for /f "delims=" %%I in ('az storage account show -n %SA% -g %RG% --query id -o tsv') do set "SCOPE=%%I"
az role assignment create --assignee-object-id %USER_ID% --assignee-principal-type User --role "Storage Blob Data Contributor" --scope %SCOPE% || exit /b 1
az storage account blob-service-properties update --account-name %SA% --resource-group %RG% --enable-versioning true --enable-delete-retention true --delete-retention-days 7 || exit /b 1
echo After role propagation, run: az storage container create --name tfstate --account-name %SA% --auth-mode login --public-access off
echo Update terraform/backend.tf with the new storage account name.
endlocal
