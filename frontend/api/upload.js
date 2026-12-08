// Same-origin upload relay for proof images.
//
// Pomf sends no CORS headers, so the browser cannot read a direct upload to
// pomf.lain.la: every in-browser upload fails even though the file gets there.
// This function forwards the upload to several free hosts server-side and
// returns the first public URL it gets, so the page never has to read a
// cross-origin response. The browser sends one form with the fields every
// host needs; each host reads only its own fields.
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
    const contentType = req.headers["content-type"] || "application/octet-stream";
    const hosts = [
      {
        name: "pomf",
        url: "https://pomf.lain.la/upload.php",
        parse: (t) => {
          try { const d = JSON.parse(t); return d && d.success && d.files && d.files[0] && d.files[0].url; } catch (e) { return null; }
        },
      },
      {
        name: "catbox",
        url: "https://catbox.moe/user/api.php",
        parse: (t) => (t && t.startsWith("http") ? t.trim() : null),
      },
      {
        name: "uguu",
        url: "https://uguu.se/upload.php",
        parse: (t) => {
          try { const d = JSON.parse(t); return d && d.success && d.files && d.files[0] && d.files[0].url; } catch (e) { return null; }
        },
      },
      {
        name: "pixeldrain",
        url: "https://pixeldrain.com/api/file",
        parse: (t) => {
          try { const d = JSON.parse(t); return d && d.id ? "https://pixeldrain.com/u/" + d.id : null; } catch (e) { return null; }
        },
      },
      {
        name: "tmpfiles",
        url: "https://tmpfiles.org/api/v1/upload",
        parse: (t) => {
          try { const d = JSON.parse(t); return d && d.data && d.data.url; } catch (e) { return null; }
        },
      },
    ];
    const attempts = [];
    for (const host of hosts) {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 6000);
      try {
        const r = await fetch(host.url, {
          method: "POST",
          headers: { "content-type": contentType },
          body,
          signal: controller.signal,
        });
        const text = await r.text();
        const url = host.parse(text);
        if (url) {
          res.status(200).json({ url, host: host.name });
          return;
        }
        attempts.push({ host: host.name, status: r.status, body: text.slice(0, 120) });
      } catch (e) {
        attempts.push({ host: host.name, error: String((e && e.message) || e) });
      } finally {
        clearTimeout(timer);
      }
    }
    res.status(502).json({ error: "All upload hosts failed", attempts });
  } catch (e) {
    res.status(500).json({ error: "Upload failed", detail: String((e && e.message) || e) });
  }
};
