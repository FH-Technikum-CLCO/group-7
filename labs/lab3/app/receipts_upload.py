"""Receipt upload and processing.

GET  /api/upload-url  -> short-lived, write-only SAS URL for one new photo
POST /api/process     -> analyse the photo with Document Intelligence, save to Cosmos
"""
import io
import json
import os
import re
import uuid
from datetime import datetime, timedelta, timezone

import azure.functions as func
from azure.ai.documentintelligence import DocumentIntelligenceClient
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobSasPermissions, BlobServiceClient, generate_blob_sas

from receipts_list import get_container  # Lukas' Cosmos helper

bp = func.Blueprint()

# Managed identity in Azure, `az login` locally: no keys involved.
_credential = DefaultAzureCredential()

# Only accept blob names we generated ourselves (UUID + .jpg).
_BLOB_NAME = re.compile(r"^[0-9a-f-]{36}\.jpg$")


def _json(data, status: int = 200) -> func.HttpResponse:
    return func.HttpResponse(json.dumps(data), status_code=status, mimetype="application/json")


def _blob_service() -> BlobServiceClient:
    return BlobServiceClient(os.environ["PHOTOS_ACCOUNT_URL"], credential=_credential)


@bp.route(route="upload-url", methods=["GET"], auth_level=func.AuthLevel.ANONYMOUS)
def upload_url(req: func.HttpRequest) -> func.HttpResponse:
    service = _blob_service()
    container = os.environ["PHOTOS_CONTAINER"]
    blob_name = f"{uuid.uuid4()}.jpg"
    now = datetime.now(timezone.utc)

    # A user delegation key is signed by the function's identity, not by an
    # account key. The SAS below allows creating/writing this one blob only.
    delegation_key = service.get_user_delegation_key(
        key_start_time=now - timedelta(minutes=5),
        key_expiry_time=now + timedelta(minutes=10),
    )
    sas = generate_blob_sas(
        account_name=service.account_name,
        container_name=container,
        blob_name=blob_name,
        user_delegation_key=delegation_key,
        permission=BlobSasPermissions(create=True, write=True),
        start=now - timedelta(minutes=5),
        expiry=now + timedelta(minutes=5),
    )
    url = f"{service.url.rstrip('/')}/{container}/{blob_name}?{sas}"
    return _json({"uploadUrl": url, "blobName": blob_name})


def _field(fields, name, attr):
    """Safely read e.g. fields['Total'].value_currency; None if missing."""
    field = fields.get(name) if fields else None
    return getattr(field, attr, None) if field else None


@bp.route(route="process", methods=["POST"], auth_level=func.AuthLevel.ANONYMOUS)
def process(req: func.HttpRequest) -> func.HttpResponse:
    try:
        blob_name = (req.get_json() or {}).get("blobName", "")
    except ValueError:
        return _json({"error": "Body must be JSON"}, 400)
    if not _BLOB_NAME.match(blob_name):
        return _json({"error": "Invalid blobName"}, 400)

    # 1. Read the photo from private storage (managed identity).
    blob = _blob_service().get_blob_client(os.environ["PHOTOS_CONTAINER"], blob_name)
    if not blob.exists():
        return _json({"error": "Photo not found"}, 404)
    photo = blob.download_blob().readall()

    # 2. Extract the receipt with the prebuilt receipt model.
    client = DocumentIntelligenceClient(os.environ["DOCINTEL_ENDPOINT"], _credential)
    result = client.begin_analyze_document("prebuilt-receipt", body=io.BytesIO(photo)).result()
    if not result.documents:
        return _json({"error": "No receipt recognised on the photo"}, 422)
    fields = result.documents[0].fields

    total = _field(fields, "Total", "value_currency")
    receipt_date = _field(fields, "TransactionDate", "value_date")

    items = []
    for entry in _field(fields, "Items", "value_array") or []:
        obj = entry.value_object or {}
        price = _field(obj, "TotalPrice", "value_currency")
        items.append({
            "description": _field(obj, "Description", "value_string"),
            "price": price.amount if price else None,
        })

    # 3. Save in the agreed format and return it.
    receipt = {
        "id": str(uuid.uuid4()),
        "blobName": blob_name,
        "merchant": _field(fields, "MerchantName", "value_string"),
        "date": receipt_date.isoformat() if receipt_date else None,
        "total": total.amount if total else None,
        "currency": (total.currency_code if total and total.currency_code else "EUR"),
        "items": items,
        "createdAt": datetime.now(timezone.utc).isoformat(),
    }
    get_container().upsert_item(receipt)
    return _json(receipt, 201)
