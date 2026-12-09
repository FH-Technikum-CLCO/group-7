"""GET /api/receipts: list all scanned receipts, newest first."""
import json
import os

import azure.functions as func
from azure.cosmos import CosmosClient
from azure.identity import DefaultAzureCredential

bp = func.Blueprint()

_container = None


def get_container():
    """Cosmos container client, created once and reused.

    DefaultAzureCredential uses the function's managed identity in Azure
    (and your `az login` locally), so no key is needed.
    Also imported by receipts_upload.py (Sebastian) to save receipts.
    """
    global _container
    if _container is None:
        client = CosmosClient(os.environ["COSMOS_ENDPOINT"], credential=DefaultAzureCredential())
        _container = (
            client.get_database_client(os.environ["COSMOS_DATABASE"])
            .get_container_client(os.environ["COSMOS_CONTAINER"])
        )
    return _container


@bp.route(route="receipts", methods=["GET"], auth_level=func.AuthLevel.ANONYMOUS)
def list_receipts(req: func.HttpRequest) -> func.HttpResponse:
    items = list(
        get_container().query_items(
            query="SELECT * FROM c ORDER BY c.createdAt DESC",
            enable_cross_partition_query=True,
        )
    )
    # Drop Cosmos-internal fields (_rid, _etag, _ts ...) from the response.
    cleaned = [{k: v for k, v in item.items() if not k.startswith("_")} for item in items]
    return func.HttpResponse(json.dumps(cleaned), mimetype="application/json")
