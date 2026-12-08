// Same-origin upload relay for proof images.
//
// Pomf sends no CORS headers, so the browser cannot read a direct upload to
// pomf.lain.la: every in-browser upload fails even though the file gets there.
// This function forwards the upload to Pomf server-side and returns the
// public URL, so the page never has to read a cross-origin response.
module.exports = async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).json({ error: "Method not allowed" });
    return;
  }
  try {
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    const body = Buffer.concat(chunks);
    if (!body.length) {
      res.status(400).json({ error: "Empty upload" });
      return;
    }
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    let pomf;
    try {
      pomf = await fetch("https://pomf.lain.la/upload.php", {
        method: "POST",
        headers: { "content-type": req.headers["content-type"] || "application/octet-stream" },
        body,
        signal: controller.signal,
      });
    } finally {
      clearTimeout(timer);
    }
    const text = await pomf.text();
    let data;
    try { data = JSON.parse(text); } catch (e) { data = null; }
    if (data && data.success && data.files && data.files[0] && data.files[0].url) {
      res.status(200).json({ url: data.files[0].url });
      return;
    }
    res.status(502).json({ error: "Pomf rejected the upload", status: pomf.status, body: text.slice(0, 200) });
  } catch (e) {
    res.status(500).json({ error: "Upload failed", detail: String((e && e.message) || e) });
  }
};
