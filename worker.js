import release from "./release.json" with { type: "json" };
export default {
  async fetch(request) {
    const githubRawUrl = `https://raw.githubusercontent.com/evranumut/UmutEvranTool/main/UmutEvranTools.ps1?t=${Date.now()}`;
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), 20000);

    const commonHeaders = {
      "content-type": "text/plain; charset=utf-8",
      "cache-control": "no-store, no-cache, must-revalidate, max-age=0",
      "x-content-type-options": "nosniff"
    };

    try {
      const response = await fetch(githubRawUrl, {
        headers: { "User-Agent": "PowerShell-Worker-Proxy" },
        signal: controller.signal
      });

      if (!response.ok) return new Response("PETRA download failed", { status: 502, headers: commonHeaders });

      const body = await response.arrayBuffer();
      const digest = await crypto.subtle.digest("SHA-256", body);
      const hash = Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, "0")).join("");
      if (hash !== release.sha256.toLowerCase()) {
        return new Response("PETRA SHA-256 mismatch", { status: 502, headers: commonHeaders });
      }
      return new Response(body, { status: 200, headers: commonHeaders });
    } catch (error) {
      const reason = error && error.name === "AbortError"
        ? "Istek zaman asimina ugradi."
        : "Sunucuya baglanilamadi.";
      return new Response(reason, { status: 504, headers: commonHeaders });
    } finally {
      clearTimeout(timeoutId);
    }
  }
};
