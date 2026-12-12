# Seeker Linux — Photorealistic 3D Asset Renderer (Blender + Google Colab GPU)

Seeker Linux ships with crisp procedural shaders out of the box so it launches fast on modest Linux hardware. Whenever you want studio-grade, ray-traced **Cycles 3D PBR assets**—real goatskin pebble displacement, baked tangent-space leather normals, 3D red-under-gold art-gilt page striations, curved open-book gutter AO, archival India paper, and a matte e-ink charcoal-black cotton-rag desk—you can render the full pack on a free **Google Colab GPU** in ~1–3 minutes and drop it into your local data folder.

---

## Quick Start (Google Colab GPU)

1. **Upload the notebook to Google Colab**
   - Open [colab.research.google.com](https://colab.research.google.com/) and upload [`Seeker_3D_Asset_Renderer_Colab.ipynb`](./Seeker_3D_Asset_Renderer_Colab.ipynb).
   - It is **100% standalone**—`render_seeker_assets.py` is embedded directly inside Cell 2.
2. **Select a GPU runtime**
   - Go to **Runtime → Change runtime type → T4 GPU** (or L4 / A100 if available).
   - *(If no GPU is attached, the script automatically falls back to CPU.)*
3. **Run all cells** (`Ctrl+F9` / **Runtime → Run all**)
   - **Cell 1** checks `nvidia-smi` and installs headless **Blender 4.2 LTS**.
   - **Cell 2** writes `render_seeker_assets.py`.
   - **Cell 3** renders all 10 Cycles passes at your chosen resolution (`1024` or `2048`) and sample count (`32`, `64`, or `128`).
   - **Cell 4** previews all 10 textures inline in a 2×5 contact sheet.
   - **Cell 5** bundles `seeker-blender-assets.zip` and downloads it to your browser.
4. **Install into Seeker Linux** (1-line command):
   ```bash
   mkdir -p ~/.local/share/seeker/assets/blender && \
   unzip -o ~/Downloads/seeker-blender-assets.zip -d ~/.local/share/seeker/assets/blender/
   ```
   Restart Seeker Linux—it automatically detects the Cycles PNGs in `~/.local/share/seeker/assets/blender/` and upgrades its procedural surfaces in place.

---

## Rendered Asset Contract

| File | Description |
| --- | --- |
| `leather_imperial_blue_albedo.png` | Seamless navy goatskin (`#1E3557` → `#101E33`), 4D Voronoi pebble displacement + studio lighting |
| `leather_british_tan_albedo.png` | Seamless British tan goatskin (`#8F4F26` → `#5B2F13`) |
| `leather_firebrick_red_albedo.png` | Seamless firebrick crimson goatskin (`#732026` → `#451014`) |
| `leather_black_goatskin_albedo.png` | Seamless jet-charcoal goatskin (`#262629` → `#101012`) |
| `leather_forest_green_albedo.png` | Seamless forest green goatskin (`#1E4534` → `#0F261C`) |
| `leather_pebble_normal.png` | Pixel-aligned baked tangent-space normal map (`Non-Color`, seamless 4D pebble + crease relief) |
| `desk_eink_black_paper.png` | Soft e-ink matte charcoal-black (`#151614`) cotton-rag desk with gentle overhead studio falloff |
| `bible_page_paper.png` | Seamless archival cream India Bible paper with fine cellulose micro-fibers |
| `art_gilt_edge.png` | 3D modeled stacked page-block striations with crimson red-under-gold metallic reflections |
| `book_spread_ao.png` | 3D modeled curved open-book spread rendered to a smooth gutter AO & curvature shading pass |

---

## Running Locally via CLI (Optional)

If you have Blender 4.x installed locally on a workstation with a GPU (or want to re-render a single pass):

```bash
blender --background --python blender/render_seeker_assets.py -- \
  --output ~/.local/share/seeker/assets/blender \
  --samples 64 \
  --res 1024
```

Optional flags:
- `--device auto|gpu|cpu` — Force Cycles backend (default: `auto`, tries OptiX → CUDA → HIP → oneAPI → Metal → CPU).
- `--only art_gilt_edge,book_spread_ao` — Re-render a comma-separated subset of assets.
