#include "pbrtextures.h"

#include <QColor>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QMutexLocker>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

namespace {

constexpr int kDefaultDim = 512;

inline uint32_t hash2i(int x, int y, uint32_t seed) {
    uint32_t h = static_cast<uint32_t>(x) * 374761393u
               + static_cast<uint32_t>(y) * 668265263u
               + seed * 1442695041u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}

inline float hashFloat(int x, int y, uint32_t seed) {
    return static_cast<float>(hash2i(x, y, seed) & 0x00FFFFFFu) / 16777216.0f;
}

inline int wrapMod(int v, int period) {
    int r = v % period;
    return r < 0 ? r + period : r;
}

inline float smoothstep(float edge0, float edge1, float x) {
    const float t = std::clamp((x - edge0) / (edge1 - edge0), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}

inline float lerp(float a, float b, float t) {
    return a + (b - a) * t;
}

// Tileable value noise on [0, period)
float tileValueNoise(float u, float v, int period, uint32_t seed) {
    const float fx = u * static_cast<float>(period);
    const float fy = v * static_cast<float>(period);
    const int x0 = static_cast<int>(std::floor(fx));
    const int y0 = static_cast<int>(std::floor(fy));
    const float tx = fx - static_cast<float>(x0);
    const float ty = fy - static_cast<float>(y0);
    const float sx = tx * tx * (3.0f - 2.0f * tx);
    const float sy = ty * ty * (3.0f - 2.0f * ty);

    const int wx0 = wrapMod(x0, period);
    const int wy0 = wrapMod(y0, period);
    const int wx1 = wrapMod(x0 + 1, period);
    const int wy1 = wrapMod(y0 + 1, period);

    const float v00 = hashFloat(wx0, wy0, seed);
    const float v10 = hashFloat(wx1, wy0, seed);
    const float v01 = hashFloat(wx0, wy1, seed);
    const float v11 = hashFloat(wx1, wy1, seed);

    return lerp(lerp(v00, v10, sx), lerp(v01, v11, sx), sy);
}

float tileFbm(float u, float v, int basePeriod, int octaves, uint32_t seed) {
    float sum = 0.0f;
    float amp = 0.5f;
    float norm = 0.0f;
    int period = basePeriod;
    for (int i = 0; i < octaves; ++i) {
        sum += amp * tileValueNoise(u, v, period, seed + static_cast<uint32_t>(i * 97));
        norm += amp;
        amp *= 0.5f;
        period *= 2;
    }
    return norm > 0.0f ? (sum / norm) : 0.0f;
}

// Tileable Worley / Voronoi pebble field: returns (f1, f2 - f1)
struct WorleySample {
    float f1;
    float edge;
    float cellRand;
};

WorleySample tileWorley(float u, float v, int cells, uint32_t seed) {
    const float gx = u * static_cast<float>(cells);
    const float gy = v * static_cast<float>(cells);
    const int ix = static_cast<int>(std::floor(gx));
    const int iy = static_cast<int>(std::floor(gy));
    const float fx = gx - static_cast<float>(ix);
    const float fy = gy - static_cast<float>(iy);

    float d1 = 10.0f;
    float d2 = 10.0f;
    float randId = 0.5f;

    for (int dy = -1; dy <= 1; ++dy) {
        for (int dx = -1; dx <= 1; ++dx) {
            const int cx = wrapMod(ix + dx, cells);
            const int cy = wrapMod(iy + dy, cells);
            const float px = static_cast<float>(dx) + 0.14f + 0.72f * hashFloat(cx, cy, seed);
            const float py = static_cast<float>(dy) + 0.14f + 0.72f * hashFloat(cx, cy, seed + 131u);
            const float diffX = px - fx;
            const float diffY = py - fy;
            const float dist = std::sqrt(diffX * diffX + diffY * diffY);
            if (dist < d1) {
                d2 = d1;
                d1 = dist;
                randId = hashFloat(cx, cy, seed + 577u);
            } else if (dist < d2) {
                d2 = dist;
            }
        }
    }

    return WorleySample{d1, d2 - d1, randId};
}

struct LeatherField {
    int dim = 0;
    std::vector<float> height; // [0..1]
    std::vector<float> mottling; // [0..1]
    std::vector<float> crease; // [0..1]
};

LeatherField buildGoatskinField(int dim) {
    LeatherField f;
    f.dim = dim;
    const size_t total = static_cast<size_t>(dim) * static_cast<size_t>(dim);
    f.height.resize(total);
    f.mottling.resize(total);
    f.crease.resize(total);

    const float invDim = 1.0f / static_cast<float>(dim);
    for (int y = 0; y < dim; ++y) {
        const float v = static_cast<float>(y) * invDim;
        for (int x = 0; x < dim; ++x) {
            const float u = static_cast<float>(x) * invDim;

            // Gentle organic domain warp so goatskin pebbles flow naturally
            const float wx = (tileFbm(u, v, 6, 3, 11u) - 0.5f) * 0.028f;
            const float wy = (tileFbm(u + 0.37f, v + 0.61f, 6, 3, 29u) - 0.5f) * 0.028f;
            const float wu = u + wx;
            const float wv = v + wy;

            // Primary Moroccan goatskin pebble grain + secondary micro-pebble
            const WorleySample primary = tileWorley(wu, wv, 28, 101u);
            const WorleySample secondary = tileWorley(wu, wv, 64, 307u);

            // Smooth rounded pebble dome with crisp valley creases
            const float pebbleDome = smoothstep(0.02f, 0.28f, primary.edge)
                                   * (1.0f - 0.24f * primary.f1 * primary.f1);
            const float microDome = smoothstep(0.02f, 0.24f, secondary.edge);

            // Organic leather fold creases (ridged fBm)
            const float ridgeRaw = tileFbm(u * 1.0f + wy * 1.8f, v * 1.0f - wx * 1.8f, 8, 3, 709u);
            const float ridge = 1.0f - std::abs(ridgeRaw * 2.0f - 1.0f);
            const float creaseDepth = std::pow(ridge, 6.0f);

            // Fine pore micro-grain
            const float pores = tileValueNoise(u, v, 128, 919u);

            const float h = std::clamp(
                0.66f * pebbleDome
                + 0.18f * microDome
                + 0.08f * primary.cellRand
                + 0.06f * pores
                - 0.22f * creaseDepth,
                0.0f, 1.0f);

            const float mottle = tileFbm(u, v, 4, 3, 433u);

            const size_t idx = static_cast<size_t>(y) * static_cast<size_t>(dim) + static_cast<size_t>(x);
            f.height[idx] = h;
            f.mottling[idx] = mottle;
            f.crease[idx] = creaseDepth;
        }
    }
    return f;
}

const LeatherField &cachedDefaultLeatherField() {
    static const LeatherField s_field = buildGoatskinField(kDefaultDim);
    return s_field;
}

inline uint8_t toByte(float v) {
    return static_cast<uint8_t>(std::clamp(std::lround(v * 255.0f), 0l, 255l));
}

QImage renderLeatherAlbedo(const LeatherField &field, const QColor &topColor, const QColor &bottomColor) {
    const int dim = field.dim;
    QImage img(dim, dim, QImage::Format_RGBA8888);

    const float tr = topColor.redF();
    const float tg = topColor.greenF();
    const float tb = topColor.blueF();
    const float br = bottomColor.redF();
    const float bg = bottomColor.greenF();
    const float bb = bottomColor.blueF();

    for (int y = 0; y < dim; ++y) {
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            const size_t idx = static_cast<size_t>(y) * static_cast<size_t>(dim) + static_cast<size_t>(x);
            const float h = field.height[idx];
            const float mottle = field.mottling[idx];
            const float crease = field.crease[idx];

            // Aniline goatskin dye: deeper rich shade in crevices, brighter pull-up tone on raised pebble crowns
            const float t = std::clamp(h * 0.85f + (mottle - 0.5f) * 0.22f, 0.0f, 1.0f);
            float r = lerp(br, tr, t);
            float g = lerp(bg, tg, t);
            float b = lerp(bb, tb, t);

            // Cavity ambient occlusion in valleys and fold creases
            const float cavity = 0.72f + 0.34f * smoothstep(0.15f, 0.85f, h);
            const float creaseShade = 1.0f - 0.22f * crease;
            // Subtle warm wax sheen lift on highest pebble domes
            const float crownLift = 0.045f * smoothstep(0.72f, 0.96f, h);

            r = std::clamp(r * cavity * creaseShade + crownLift, 0.0f, 1.0f);
            g = std::clamp(g * cavity * creaseShade + crownLift * 0.94f, 0.0f, 1.0f);
            b = std::clamp(b * cavity * creaseShade + crownLift * 0.88f, 0.0f, 1.0f);

            row[x * 4 + 0] = toByte(r);
            row[x * 4 + 1] = toByte(g);
            row[x * 4 + 2] = toByte(b);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

QImage renderLeatherNormal(const LeatherField &field) {
    const int dim = field.dim;
    QImage img(dim, dim, QImage::Format_RGBA8888);

    auto sampleH = [&](int x, int y) -> float {
        const int wx = wrapMod(x, dim);
        const int wy = wrapMod(y, dim);
        return field.height[static_cast<size_t>(wy) * static_cast<size_t>(dim) + static_cast<size_t>(wx)];
    };

    const float strength = 3.6f;

    for (int y = 0; y < dim; ++y) {
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            // 3x3 Sobel gradient on periodic height field
            const float tl = sampleH(x - 1, y - 1);
            const float tc = sampleH(x,     y - 1);
            const float tr = sampleH(x + 1, y - 1);
            const float ml = sampleH(x - 1, y);
            const float mr = sampleH(x + 1, y);
            const float bl = sampleH(x - 1, y + 1);
            const float bc = sampleH(x,     y + 1);
            const float br = sampleH(x + 1, y + 1);

            const float gx = (tr + 2.0f * mr + br) - (tl + 2.0f * ml + bl);
            const float gy = (bl + 2.0f * bc + br) - (tl + 2.0f * tc + tr);

            float nx = -gx * strength;
            float ny = -gy * strength;
            float nz = 1.0f;
            const float invLen = 1.0f / std::sqrt(nx * nx + ny * ny + nz * nz);
            nx *= invLen;
            ny *= invLen;
            nz *= invLen;

            row[x * 4 + 0] = toByte(nx * 0.5f + 0.5f);
            row[x * 4 + 1] = toByte(ny * 0.5f + 0.5f);
            row[x * 4 + 2] = toByte(nz * 0.5f + 0.5f);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

QImage renderDeskEinkBlackPaper(int dim) {
    // Soft e-ink charcoal-black (#151614 -> rgb(21, 22, 20)) with tactile matte cotton-rag fibers & micro-tooth
    QImage img(dim, dim, QImage::Format_RGBA8888);
    std::vector<float> fiberAccum(static_cast<size_t>(dim) * static_cast<size_t>(dim), 0.0f);

    // Deterministic organic cotton-rag fibers scattered across the sheet (wrapping toroidally)
    const int fiberCount = std::max(420, (dim * dim) / 480);
    for (int i = 0; i < fiberCount; ++i) {
        const float startX = hashFloat(i, 17, 2001u) * static_cast<float>(dim);
        const float startY = hashFloat(i, 31, 2003u) * static_cast<float>(dim);
        const float angle = hashFloat(i, 47, 2011u) * 6.2831853f;
        const float len = 6.0f + hashFloat(i, 61, 2027u) * 18.0f;
        const float bend = (hashFloat(i, 79, 2039u) - 0.5f) * 0.45f;
        const float polarity = hashFloat(i, 97, 2053u) > 0.35f ? 1.0f : -0.7f;
        const float intensity = (0.012f + 0.018f * hashFloat(i, 113, 2069u)) * polarity;

        const int steps = static_cast<int>(std::ceil(len * 1.5f));
        for (int s = 0; s <= steps; ++s) {
            const float t = static_cast<float>(s) / static_cast<float>(std::max(1, steps));
            const float curAngle = angle + bend * (t - 0.5f);
            const float fx = startX + std::cos(curAngle) * (t * len);
            const float fy = startY + std::sin(curAngle) * (t * len);
            const int px = wrapMod(static_cast<int>(std::floor(fx)), dim);
            const int py = wrapMod(static_cast<int>(std::floor(fy)), dim);
            const float taper = std::sin(t * 3.14159265f);
            fiberAccum[static_cast<size_t>(py) * static_cast<size_t>(dim) + static_cast<size_t>(px)] += intensity * taper;
        }
    }

    const float baseR = 21.0f / 255.0f; // #15
    const float baseG = 22.0f / 255.0f; // #16
    const float baseB = 20.0f / 255.0f; // #14
    const float invDim = 1.0f / static_cast<float>(dim);

    for (int y = 0; y < dim; ++y) {
        const float v = static_cast<float>(y) * invDim;
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            const float u = static_cast<float>(x) * invDim;
            const size_t idx = static_cast<size_t>(y) * static_cast<size_t>(dim) + static_cast<size_t>(x);

            // Soft low-frequency mineral clouding + matte cotton-rag micro-tooth
            const float cloud = (tileFbm(u, v, 5, 3, 3001u) - 0.5f) * 0.016f;
            const float tooth = (tileValueNoise(u, v, 96, 3049u) - 0.5f) * 0.018f;
            const float fineGrain = (hashFloat(x, y, 3083u) - 0.5f) * 0.014f;
            const float fiber = std::clamp(fiberAccum[idx], -0.025f, 0.032f);

            const float delta = cloud + tooth + fineGrain + fiber;
            const float r = std::clamp(baseR + delta * 1.02f, 0.03f, 0.18f);
            const float g = std::clamp(baseG + delta * 1.00f, 0.03f, 0.18f);
            const float b = std::clamp(baseB + delta * 0.95f, 0.03f, 0.18f);

            row[x * 4 + 0] = toByte(r);
            row[x * 4 + 1] = toByte(g);
            row[x * 4 + 2] = toByte(b);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

QImage renderBiblePagePaper(int dim) {
    // Warm archival ivory India paper (#F6F1E5) with organic rag fibers & subtle warm deckle
    QImage img(dim, dim, QImage::Format_RGBA8888);
    std::vector<float> fiberAccum(static_cast<size_t>(dim) * static_cast<size_t>(dim), 0.0f);

    const int fiberCount = std::max(340, (dim * dim) / 600);
    for (int i = 0; i < fiberCount; ++i) {
        const float startX = hashFloat(i, 13, 4001u) * static_cast<float>(dim);
        const float startY = hashFloat(i, 29, 4007u) * static_cast<float>(dim);
        const float angle = hashFloat(i, 43, 4019u) * 6.2831853f;
        const float len = 5.0f + hashFloat(i, 59, 4027u) * 14.0f;
        const float intensity = -(0.008f + 0.014f * hashFloat(i, 71, 4049u));

        const int steps = static_cast<int>(std::ceil(len * 1.5f));
        for (int s = 0; s <= steps; ++s) {
            const float t = static_cast<float>(s) / static_cast<float>(std::max(1, steps));
            const int px = wrapMod(static_cast<int>(std::floor(startX + std::cos(angle) * (t * len))), dim);
            const int py = wrapMod(static_cast<int>(std::floor(startY + std::sin(angle) * (t * len))), dim);
            const float taper = std::sin(t * 3.14159265f);
            fiberAccum[static_cast<size_t>(py) * static_cast<size_t>(dim) + static_cast<size_t>(px)] += intensity * taper;
        }
    }

    const float baseR = 246.0f / 255.0f;
    const float baseG = 241.0f / 255.0f;
    const float baseB = 229.0f / 255.0f;
    const float invDim = 1.0f / static_cast<float>(dim);

    for (int y = 0; y < dim; ++y) {
        const float v = static_cast<float>(y) * invDim;
        // Very subtle horizontal laid-paper watermark lines
        const float laid = std::sin(v * 6.2831853f * 64.0f) * 0.004f;
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            const float u = static_cast<float>(x) * invDim;
            const size_t idx = static_cast<size_t>(y) * static_cast<size_t>(dim) + static_cast<size_t>(x);

            const float pulp = (tileFbm(u, v, 6, 4, 4111u) - 0.5f) * 0.032f;
            const float fine = (hashFloat(x, y, 4157u) - 0.5f) * 0.012f;
            const float fiber = std::clamp(fiberAccum[idx], -0.025f, 0.015f);

            // Gentle warm edge aging/deckle
            const float ex = std::abs(u - 0.5f) * 2.0f;
            const float ey = std::abs(v - 0.5f) * 2.0f;
            const float edge = smoothstep(0.75f, 1.0f, std::max(ex, ey));

            const float delta = pulp + fine + laid + fiber;
            const float r = std::clamp(baseR + delta - edge * 0.024f, 0.0f, 1.0f);
            const float g = std::clamp(baseG + delta * 1.02f - edge * 0.034f, 0.0f, 1.0f);
            const float b = std::clamp(baseB + delta * 1.08f - edge * 0.052f, 0.0f, 1.0f);

            row[x * 4 + 0] = toByte(r);
            row[x * 4 + 1] = toByte(g);
            row[x * 4 + 2] = toByte(b);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

QImage renderArtGiltEdge(int dim) {
    // Stacked fine Bible page striations: deep crimson-red (#A8262A) peeking under burnished metallic gold (#E5C168)
    QImage img(dim, dim, QImage::Format_RGBA8888);
    const float invDim = 1.0f / static_cast<float>(dim);

    const float crimR = 168.0f / 255.0f;
    const float crimG = 38.0f / 255.0f;
    const float crimB = 42.0f / 255.0f;

    const float goldR = 229.0f / 255.0f;
    const float goldG = 193.0f / 255.0f;
    const float goldB = 104.0f / 255.0f;

    for (int y = 0; y < dim; ++y) {
        const float v = static_cast<float>(y) * invDim;
        // Burnished vertical studio sheen across the gilded page block
        const float sheen = 0.78f + 0.34f * std::exp(-std::pow((v - 0.36f) * 3.2f, 2.0f))
                          + 0.16f * std::exp(-std::pow((v - 0.78f) * 4.5f, 2.0f));
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            const float u = static_cast<float>(x) * invDim;

            // Fine stacked page leaves along X (vertical striations like a standing/open page block)
            const float leafWave = 0.5f + 0.5f * std::sin(u * 6.2831853f * 128.0f + tileFbm(u, v, 8, 2, 5003u) * 1.4f);
            const float leafVar = tileValueNoise(u, v * 0.25f, 64, 5021u);
            const float micro = (hashFloat(x, y, 5051u) - 0.5f) * 0.04f;

            // Crimson shows deeper in the valleys between leaves; burnished gold catches the leaf crests
            const float goldMix = std::clamp(0.32f + 0.56f * leafWave * (0.65f + 0.35f * leafVar), 0.0f, 1.0f);

            float r = lerp(crimR, goldR, goldMix) * sheen + micro;
            float g = lerp(crimG, goldG, goldMix) * sheen + micro * 0.8f;
            float b = lerp(crimB, goldB, goldMix) * sheen + micro * 0.5f;

            // Specular metallic glint along gold crowns
            const float spec = std::pow(goldMix * std::clamp(sheen - 0.1f, 0.0f, 1.0f), 4.0f) * 0.26f;
            r = std::clamp(r + spec * 1.0f, 0.0f, 1.0f);
            g = std::clamp(g + spec * 0.90f, 0.0f, 1.0f);
            b = std::clamp(b + spec * 0.58f, 0.0f, 1.0f);

            row[x * 4 + 0] = toByte(r);
            row[x * 4 + 1] = toByte(g);
            row[x * 4 + 2] = toByte(b);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

QImage renderBookSpreadAo(int dim) {
    // 3D open-book spine gutter occlusion & curved page shading pass
    QImage img(dim, dim, QImage::Format_RGBA8888);
    const float invDim = 1.0f / static_cast<float>(dim);

    for (int y = 0; y < dim; ++y) {
        const float v = static_cast<float>(y) * invDim;
        const float vertVignette = 1.0f - 0.08f * std::pow(std::abs(v - 0.5f) * 2.0f, 3.0f);
        auto *row = img.scanLine(y);
        for (int x = 0; x < dim; ++x) {
            const float u = static_cast<float>(x) * invDim;

            // Distance from center stitched spine gutter (x = 0.5)
            const float dSpine = std::abs(u - 0.5f) * 2.0f; // 0 at center, 1 at outer fore-edge
            // Deep soft occlusion in the gutter + narrow stitched shadow valley
            const float gutterAo = 1.0f - 0.58f * std::exp(-dSpine * 11.5f)
                                        - 0.18f * std::exp(-dSpine * 3.8f);
            // Arching crown illumination around mid-page (dSpine ~ 0.45)
            const float crown = 1.0f + 0.06f * std::exp(-std::pow((dSpine - 0.44f) * 3.2f, 2.0f));
            // Subtle outer fore-edge drop-off
            const float foreEdge = 1.0f - 0.10f * smoothstep(0.84f, 1.0f, dSpine);

            const float shade = std::clamp(gutterAo * crown * foreEdge * vertVignette, 0.0f, 1.0f);
            const uint8_t s = toByte(shade);
            // Warm-neutral shading suitable for multiply blending or shader lookup
            row[x * 4 + 0] = s;
            row[x * 4 + 1] = toByte(shade * 0.99f);
            row[x * 4 + 2] = toByte(shade * 0.97f);
            row[x * 4 + 3] = 255;
        }
    }
    return img;
}

} // namespace

PbrTextureProvider::PbrTextureProvider(const QString &extraBlenderDir)
    : QQuickImageProvider(QQuickImageProvider::Image)
    , m_extraBlenderDir(extraBlenderDir) {}

QStringList PbrTextureProvider::supportedTextureNames() {
    return {
        QStringLiteral("leather_imperial_blue_albedo"),
        QStringLiteral("leather_british_tan_albedo"),
        QStringLiteral("leather_firebrick_red_albedo"),
        QStringLiteral("leather_black_goatskin_albedo"),
        QStringLiteral("leather_forest_green_albedo"),
        QStringLiteral("leather_pebble_normal"),
        QStringLiteral("desk_eink_black_paper"),
        QStringLiteral("bible_page_paper"),
        QStringLiteral("art_gilt_edge"),
        QStringLiteral("book_spread_ao")
    };
}

QString PbrTextureProvider::sanitizeName(const QString &id) {
    QString clean = id.trimmed();
    const int qIdx = clean.indexOf(QLatin1Char('?'));
    if (qIdx >= 0)
        clean = clean.left(qIdx);
    if (clean.endsWith(QStringLiteral(".png"), Qt::CaseInsensitive))
        clean.chop(4);

    // Strip any path separators or traversal components
    QString safe;
    safe.reserve(clean.size());
    for (const QChar c : clean) {
        if (c.isLetterOrNumber() || c == QLatin1Char('_') || c == QLatin1Char('-'))
            safe.append(c);
    }
    return safe;
}

QImage PbrTextureProvider::tryLoadBlenderAsset(const QString &safeName) const {
    if (safeName.isEmpty())
        return {};

    QStringList candidates;
    if (!m_extraBlenderDir.isEmpty()) {
        candidates.append(QDir(m_extraBlenderDir).filePath(safeName + QStringLiteral(".png")));
    }
    candidates.append(QDir::homePath() + QStringLiteral("/.local/share/seeker/assets/blender/") + safeName + QStringLiteral(".png"));
    candidates.append(QCoreApplication::applicationDirPath() + QStringLiteral("/../share/seeker/assets/blender/") + safeName + QStringLiteral(".png"));
    candidates.append(QDir::currentPath() + QStringLiteral("/assets/blender/") + safeName + QStringLiteral(".png"));

    for (const QString &path : candidates) {
        if (QFileInfo::exists(path)) {
            QImage loaded(path);
            if (!loaded.isNull())
                return loaded.convertToFormat(QImage::Format_RGBA8888);
        }
    }
    return {};
}

QImage PbrTextureProvider::generateProcedural(const QString &name, int dimension) {
    const QString safe = sanitizeName(name);
    const int dim = std::clamp(dimension, 64, 2048);

    const auto leatherFieldForDim = [dim]() -> const LeatherField & {
        if (dim == kDefaultDim)
            return cachedDefaultLeatherField();
        static thread_local LeatherField s_custom;
        if (s_custom.dim != dim)
            s_custom = buildGoatskinField(dim);
        return s_custom;
    };

    if (safe == QStringLiteral("leather_imperial_blue_albedo"))
        return renderLeatherAlbedo(leatherFieldForDim(), QColor(QStringLiteral("#1E3557")), QColor(QStringLiteral("#101E33")));
    if (safe == QStringLiteral("leather_british_tan_albedo"))
        return renderLeatherAlbedo(leatherFieldForDim(), QColor(QStringLiteral("#8F4F26")), QColor(QStringLiteral("#5B2F13")));
    if (safe == QStringLiteral("leather_firebrick_red_albedo"))
        return renderLeatherAlbedo(leatherFieldForDim(), QColor(QStringLiteral("#732026")), QColor(QStringLiteral("#451014")));
    if (safe == QStringLiteral("leather_black_goatskin_albedo"))
        return renderLeatherAlbedo(leatherFieldForDim(), QColor(QStringLiteral("#262629")), QColor(QStringLiteral("#101012")));
    if (safe == QStringLiteral("leather_forest_green_albedo"))
        return renderLeatherAlbedo(leatherFieldForDim(), QColor(QStringLiteral("#1E4534")), QColor(QStringLiteral("#0F261C")));
    if (safe == QStringLiteral("leather_pebble_normal"))
        return renderLeatherNormal(leatherFieldForDim());
    if (safe == QStringLiteral("desk_eink_black_paper"))
        return renderDeskEinkBlackPaper(dim);
    if (safe == QStringLiteral("bible_page_paper"))
        return renderBiblePagePaper(dim);
    if (safe == QStringLiteral("art_gilt_edge"))
        return renderArtGiltEdge(dim);
    if (safe == QStringLiteral("book_spread_ao"))
        return renderBookSpreadAo(dim);

    return {};
}

QImage PbrTextureProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize) {
    const QString safe = sanitizeName(id);
    if (safe.isEmpty())
        return {};

    QImage base;
    {
        QMutexLocker lock(&m_mutex);
        if (const auto it = m_cache.constFind(safe); it != m_cache.constEnd())
            base = it.value();
    }

    if (base.isNull()) {
        base = tryLoadBlenderAsset(safe);
        if (base.isNull())
            base = generateProcedural(safe, kDefaultDim);

        if (!base.isNull()) {
            QMutexLocker lock(&m_mutex);
            m_cache.insert(safe, base);
        }
    }

    if (base.isNull())
        return {};

    if (size)
        *size = base.size();

    if (requestedSize.isValid() && requestedSize.width() > 0 && requestedSize.height() > 0
        && requestedSize != base.size()) {
        return base.scaled(requestedSize, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }

    return base;
}
