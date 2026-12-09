// Set by index.html (rendered by Terraform), so no URL is hard-coded here.
const API = window.APP_CONFIG.api;

// ---------- Icons (24x24 thin outline, stroke = currentColor) ----------
const ICONS = {
  receipt: '<path d="M5 3h14v18l-3-2-2 2-2-2-2 2-2-2-3 2z"/><path d="M9 8h6M9 12h6M9 16h4"/>',
  camera:  '<path d="M3 8a2 2 0 0 1 2-2h2l2-2h6l2 2h2a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><circle cx="12" cy="13" r="4"/>',
  image:   '<rect x="3" y="4" width="18" height="16"/><circle cx="9" cy="10" r="2"/><path d="M21 16l-5-5-9 9"/>',
  chevron: '<path d="M9 6l6 6-6 6"/>',
  check:   '<path d="M5 12l5 5 9-10"/>',
  alert:   '<path d="M12 4v10M12 19h.01"/>',
  loader:  '<path d="M12 3a9 9 0 1 0 9 9"/>',
};

function icon(name, size = 18) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor"
    stroke-width="1.5" stroke-linecap="square" stroke-linejoin="miter" aria-hidden="true">${ICONS[name]}</svg>`;
}

document.querySelectorAll("[data-icon]").forEach((el) => {
  el.insertAdjacentHTML("afterbegin", icon(el.dataset.icon, el.dataset.size));
});

// ---------- Helpers ----------
// Text from receipts is escaped, so OCR output can never inject HTML (XSS).
function esc(s) {
  const d = document.createElement("div");
  d.textContent = s ?? "";
  return d.innerHTML;
}

function money(n, currency = "EUR") {
  if (n == null) return "–";
  return new Intl.NumberFormat("en-IE", { style: "currency", currency }).format(n);
}

function niceDate(s) {
  if (!s) return "No date";
  return new Date(`${s}T00:00:00`).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });
}

// ---------- Status line ----------
const statusEl = document.getElementById("status");
const uploader = document.getElementById("uploader");

function setStatus(kind, text) {
  const ic = { ok: "check", err: "alert", busy: "loader" }[kind];
  statusEl.className = `status show ${kind}${kind === "busy" ? " spin" : ""}`;
  statusEl.innerHTML = `${icon(ic, 14)}<span>${esc(text)}</span>`;
  uploader.classList.toggle("busy", kind === "busy");
}

// ---------- Receipt list ----------
async function loadReceipts() {
  const list = document.getElementById("list");
  const sum = document.getElementById("sum");

  try {
    const data = await (await fetch(`${API}/receipts`)).json();

    if (!data.length) {
      sum.textContent = "";
      list.innerHTML = '<p class="empty">No receipts yet. Scan the first one above.</p>';
      return;
    }

    const total = data.reduce((acc, r) => acc + (r.total || 0), 0);
    sum.textContent = `${data.length} ${data.length === 1 ? "receipt" : "receipts"} · ${money(total)}`;

    list.innerHTML = data.map((r) => {
      const items = r.items || [];
      const rows = items
        .map((i) => `<tr><td>${esc(i.description)}</td><td class="p">${money(i.price, r.currency)}</td></tr>`)
        .join("");

      return `
        <details class="receipt">
          <summary>
            <div class="info">
              <div class="merchant">${esc(r.merchant || "Unknown merchant")}</div>
              <div class="meta">${niceDate(r.date)} · ${items.length} ${items.length === 1 ? "item" : "items"}</div>
            </div>
            <div class="amount">${money(r.total, r.currency)}</div>
            <div class="chev">${icon("chevron", 16)}</div>
          </summary>
          <table>${rows}</table>
        </details>`;
    }).join("");
  } catch (err) {
    list.innerHTML = '<p class="empty">Could not load receipts.</p>';
  }
}

// ---------- Upload + processing ----------
async function handleFile(file) {
  try {
    // 1. Ask the function for a short-lived, write-only upload link (SAS)
    setStatus("busy", "Preparing upload");
    const up = await (await fetch(`${API}/upload-url`)).json();

    // 2. Upload the photo directly to private storage
    setStatus("busy", "Uploading photo");
    const put = await fetch(up.uploadUrl, {
      method: "PUT",
      headers: { "x-ms-blob-type": "BlockBlob", "Content-Type": file.type || "image/jpeg" },
      body: file,
    });
    if (!put.ok) throw new Error(`Upload failed (${put.status})`);

    // 3. Let the function read the receipt with Document Intelligence and save it
    setStatus("busy", "Reading receipt");
    const pr = await fetch(`${API}/process`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ blobName: up.blobName }),
    });
    const result = await pr.json().catch(() => ({}));
    if (!pr.ok) throw new Error(result.error || `Processing failed (${pr.status})`);

    setStatus("ok", `${result.merchant || "Receipt"} · ${money(result.total, result.currency)}`);
    await loadReceipts();
  } catch (err) {
    setStatus("err", err.message);
  }
}

// Both inputs (camera + gallery) use the same upload flow
["camera", "gallery"].forEach((id) => {
  document.getElementById(id).addEventListener("change", (e) => {
    const file = e.target.files[0];
    e.target.value = ""; // allow choosing the same file again
    if (file) handleFile(file);
  });
});

loadReceipts();