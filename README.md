# Canting AI: functional prototype

Batik motif design platform for UMKM, built with a FastAPI backend and the Gemini API.

**Live demo:** https://canting-ai.vercel.app (works without a key in mock mode; add your own Gemini key for real images)

**Bring your own key:** the app has no API key of its own. Each visitor enters their own Gemini key in the
"API key" dialog; it is kept only in their browser (localStorage) and sent with each request to call Gemini,
never stored or logged on the server. Without a key everything runs in **mock mode** (free sample images).
Designs and custom templates are saved in the visitor's browser (IndexedDB), so the server is stateless.

## Run locally

Requires Python 3.10+.

```bash
cd canting-ai
pip install -r backend/requirements.txt
python -m uvicorn app:app --reload --port 8000
```

Open http://localhost:8000 and click **Masukkan API key** to add your key (from https://aistudio.google.com/apikey).

Optional for local development: put `GEMINI_API_KEY=...` in `backend/.env` (copy `backend/.env.example`) so the
server uses it when a visitor has not entered one. `MOCK_AI=1` forces mock mode. Never commit `.env`; it is gitignored.

## Deploy to Vercel

The repo is ready for Vercel's FastAPI support: `app.py` is the entry point, `public/` is served by the CDN,
`requirements.txt` lists the dependencies, and `vercel.json` raises the function time limit to 120 s (a 4K image
takes about 40 s).

1. Import the GitHub repo in Vercel (New Project), framework preset FastAPI, root directory = this folder.
2. Do **not** add `GEMINI_API_KEY`: visitors bring their own key. (`IMAGE_MODEL` / `TEXT_MODEL` are optional.)
3. Deploy.

Limits: a Vercel function response is at most 4.5 MB, so images are returned as WebP (quality drops automatically
for very large 4K results), and inputs are shrunk in the browser before sending.

## Host on gpu3.petra.ac.id (rootless Docker)

The app runs in a rootless Docker container bound to `127.0.0.2:<port>`, and the gpu3 reverse proxy
(`reverse-proxy-publish`) gives it an HTTPS address. Guides: saturn.petra.ac.id → gpu3-specific guides →
SSH access, Rootless Docker, Reverse Proxy, Systemd User Services. Everything below runs **over SSH**: the guides
require it for Docker and `systemctl --user`.

1. **SSH access (once).** In JupyterLab on gpu3, run `whoami` to get your username and add your public key
   (`ssh-keygen -t ed25519` on your laptop, then the `.pub` line) to `~/.ssh/authorized_keys`. Then connect:
   `ssh <username>@gpu3.petra.ac.id -p 1022`.
2. **Rootless Docker (once).** Follow the gpu3 *Rootless Docker* guide until `docker run --rm hello-world` works, then
   `systemctl --user enable docker`.
3. **Deploy.** Pick a port `2xxx`–`65xxx`, where `xxx` = the last 3 digits of your NRP (e.g. `3256`):
   ```bash
   git clone https://github.com/Asep-Ireng/canting-ai.git
   cd canting-ai
   bash deploy/gpu3/docker.sh 3256 canting-ai
   ```
   It builds the image from `deploy/gpu3/Dockerfile`, runs it with `--restart unless-stopped -p 127.0.0.2:3256:8000`,
   checks `/api/status`, adds the service to `~/services.toml` and runs `reverse-proxy-publish apply`, which prints the
   public link, e.g. `https://u1234-canting-ai.gpu3.petra.ac.id`.
4. **No `GEMINI_API_KEY` on the server.** Visitors enter their own key in the app (or use mock mode). The image never
   contains `.env` (`.dockerignore` plus a delete step in the Dockerfile).
5. **Lingering.** Run `loginctl enable-linger` once (it worked without the admin on gpu3). Without it, rootless
   Docker and the app stop as soon as your last SSH session closes (the proxy then shows 502 Bad Gateway).

Docker Hub's login server is blocked from gpu3, so `docker.sh` falls back to Google's Hub mirror
(`mirror.gcr.io`) for the Python base image.

Update to the latest code: `git pull && bash deploy/gpu3/docker.sh 3256 canting-ai`.
Logs: `docker logs canting-ai`. Stop: `docker rm -f canting-ai`.

**Backup route without Docker** (if Docker isn't allowed): `bash deploy/gpu3/setup.sh 3256 canting-ai` makes a Python
venv, runs `uvicorn` on `127.0.0.2:3256` as the systemd user service `canting-ai`, and publishes it the same way.
Update with `bash deploy/gpu3/update.sh`, logs with `journalctl --user -u canting-ai -n 50`. Use only one of the two
routes: they share the port and the name.

## What works

| Feature | How |
|---|---|
| Generate from a **template** (Kawung, Parang, Mega Mendung, Truntum, Sekar Jagad, Ceplok, or your own) | Gemini image model, 1–4 variations in parallel, each with a different composition hint |
| Generate from **text**, a **reference photo**, and/or a **marker sketch** | All sent to Gemini as labelled images + a structured prompt (`backend/prompts.py`) |
| **Formats** | Ubin / tile (1:1 seamless repeat), Kain panjang (16:9 full cloth with tumpal end panel), Selendang (9:16 shawl with a central motif), Pinggiran (21:9 border strip that repeats sideways). Sent to Gemini as the aspect ratio + a layout rule. Edits keep the original shape. |
| **Creativity** slider + **web search** | Creativity (Faithful → Wild) sets the temperature (0.3–1.7) and switches to bolder variation directions; "Search the web" turns on Google Search grounding (web + image search) so Gemini looks up real motifs, flowers or animals first, with the sources listed under each result (Nano Banana 2 / 2.1 only) |
| **Tanya Canting** (discussion friend) | Floating chat on every app page: brainstorm motifs, get feedback on the open design (sent as an image), ask about meaning and history. Gemini text model with Google Search; replies can carry "Try in Studio" / "Apply as edit" buttons. **"Let Canting edit directly"** (off by default) lets it apply its own edit proposals to the open design; every edit, manual or automatic, has an Undo. History stays in the browser |
| **Sketch over** a design | From the Collection or Editor: the design becomes black outlines (the tracing-pattern line art) inside the sketch pad, bold or faded; draw over or erase, and it becomes the Studio's sketch input |
| **Collection actions** | Each saved design has **Print** (real-size tracing pattern) and **Sketch over** |
| **Sharper tracing patterns** | Line art can be made at 2K or 4K (default 4K where the model supports it); the window shows the source sharpness in px per cm and warns when it is too low. "Sharpen lines" smoothly upscales and turns the lines pure black on white for printing and for the downloaded PNG (up to 2×, max 8192 px) |
| **Upscale** (Editor) | A paid, explicit button: Gemini redraws the open design at 2K or 4K with a "same image, sharper" prompt; it asks first, only offers sizes larger than the current one, shows "Already 4K" when there is nothing to gain, and adds the result as a new version. Mock mode resizes locally for free |
| **Saved sketches** | "Save sketch" in the sketch pad (named, saving again updates it); the Collection has two tabs, **Designs** and **Sketches**; a sketch can be reopened to keep drawing (outlines included) or used again in the Studio. Stored in the browser (IndexedDB) |
| **Model and resolution** | Nano Banana 2.1 / 2 / 2 Lite, 1K / 2K / 4K; sizes a model can't do are greyed out |
| **Templates** | Create, edit, delete, "New style" from a built-in, "Make template" from any design; saved in the browser |
| **Edit with AI** + **mark what to change** | Gemini image editing; marker strokes limit the change to the marked area; version history |
| Colour / scale / rotation / mirror, watermark, PNG export, product mockups | In the browser (SVG + canvas); SHA-256 fingerprint of the image |
| **Order assistant (chatbot)** | Customer chats in plain Bahasa/English; Gemini (JSON schema) asks purpose, product, motif, colours, natural vs synthetic dye, size, deadline and fills an **order brief**; 2 AI previews from the brief |
| **Approval + revisions** | Watermarked approval sheet (preview, mockup, brief) to send on WhatsApp; change requests are logged and become the AI edit instruction in the Editor; the edited version goes back into the order |
| **Customer link** | `#/pesan?toko=…&wa=…`: phone-first page where a customer makes their own brief and sends it to the shop's WhatsApp |
| **Tracing pattern (pola nyorek)** | Gemini turns a design into black line art (mock: edge detection); printed at real cloth size over A4/A3 sheets with labels, overlap lines and a 5 cm scale check, or just one repeat |
| **Natural vs synthetic dye** | Dye toggle in the Studio; natural palettes (soga, nila, mahoni, tegeran, tingi) and a dye rule in the prompt |
| Captions | Gemini text model, with a local template as fallback |
| Dashboard metrics | Generation count and average time, kept per browser |

**Still simulated:** the invisible watermark and copy detection.

## Layout

```
app.py          entry point (Vercel and local); loads backend/main.py
backend/
  main.py       FastAPI routes (stateless)
  gemini.py     every Gemini call, per-request keys, the mock, model list
  prompts.py    motif descriptions + prompt templates (tune quality here)
public/         index.html, styles.css, core.js (rendering, API, storage, modals), pages.js
vercel.json     function time limit, "/" -> index.html
docs/screenshots/
```

## Models

| Model | ID | Resolutions | Measured (1 tile) |
|---|---|---|---|
| Nano Banana 2.1 | `gemini-nano-banana-2.1` | 1K, 2K, 4K | 1K ~17 s, 2K ~20 s, 4K ~40 s; best batik detail |
| Nano Banana 2 | `gemini-3.1-flash-image` | 1K, 2K, 4K | 1K ~12 s, 2K ~21 s, 4K ~31 s; clearly batik |
| Nano Banana 2 Lite | `gemini-3.1-flash-lite-image` | 1K only | ~4–7 s; looks more like a generic tile |

To offer another model, add it to `IMAGE_MODELS` in `backend/gemini.py`.
