import json
import azure.functions as func

app = func.FunctionApp(http_auth_level=func.AuthLevel.ANONYMOUS)


@app.route(route="health", methods=["GET"])
def health(req: func.HttpRequest) -> func.HttpResponse:
    """Simple check that the function app is deployed and running."""
    return func.HttpResponse(
        json.dumps({"status": "ok", "service": "receipt-scanner"}),
        mimetype="application/json",
    )

from receipts_list import bp as receipts_list_bp  # noqa: E402
app.register_functions(receipts_list_bp)

from receipts_upload import bp as receipts_upload_bp  # noqa: E402
app.register_functions(receipts_upload_bp)
