# Lab 2 · Azure static website with Terraform

Deploys a static website to Azure with Terraform, from the terminal or through the GitHub Actions pipeline in [`.github/workflows/lab2-terraform.yml`](../../.github/workflows/lab2-terraform.yml).

## What gets deployed

| Resource | Purpose |
|---|---|
| `rg-g7lab2` | Resource group for everything in this lab |
| `stg7lab2<random>` | Storage account, Standard, LRS, Austria East |
| Static website | Serves the `$web` container over HTTPS |
| `index.html` | The page itself ([`site/index.html`](site/index.html)) |

**The service:** an Azure Storage account stores files (blobs), queues, tables and file shares. With static website hosting enabled it serves HTML, CSS, JS and images directly from the `$web` container, with no web server to run. Typical uses are landing pages, documentation, single-page apps that call an API elsewhere, and file hosting or backups.

**Cost:** a few KB in Standard LRS storage, effectively €0.00 per month. Destroy it after use anyway.

## Remote state

State lives in the storage account from the Lecture 2 how-to: `rg-tf-state` / `sttfstateg7clco` / container `tfstatelabs`, key `lab2.tfstate`. The backend uses Entra ID auth (`use_azuread_auth = true`), so whoever runs Terraform needs **Storage Blob Data Contributor** on `sttfstateg7clco`.

## From the terminal

```sh
az login
export ARM_SUBSCRIPTION_ID=<subscription id>
terraform init
terraform plan
terraform apply
terraform destroy   # when done
```

## Through the pipeline

The pipeline logs in to Azure as the managed identity `id-group7-github` through a federated credential (environment `azure`). It reads `AZURE_CLIENT_ID`, `AZURE_SUBSCRIPTION_ID` and `AZURE_TENANT_ID` from the repository variables, so no secrets are involved.

| Trigger | Jobs |
|---|---|
| Pull request to `main` | Lint (fmt + TFLint) → Plan, plan posted as a PR comment |
| Push / merge to `main` | Lint → Plan → Apply |
| Manual run (Actions → Run workflow) | `plan`, `apply` (main only) or `destroy` |
