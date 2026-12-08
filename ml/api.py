from io import BytesIO
from pathlib import Path
import joblib
import numpy as np
from PIL import Image, ImageOps
from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from skimage.feature import hog
from skimage.filters import threshold_otsu
from skimage.measure import label as cc_label, regionprops
from skimage.morphology import closing, dilation

MODEL_PATH = Path(__file__).resolve().parent / "artifacts" / "bubu_classical_model.joblib"

app = FastAPI(title="BUBU API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

model_bundle = None


@app.on_event("startup")
def load_model():
    global model_bundle
    if MODEL_PATH.exists():
        model_bundle = joblib.load(MODEL_PATH)
        print("Model loaded:", model_bundle["model_name"])
    else:
        print("Model belum ada, jalankan train_bubu_classical.py dulu.")


def preprocess_image(image_bytes, img_size=28):
    pil_img = Image.open(BytesIO(image_bytes))
    pil_img = ImageOps.exif_transpose(pil_img)

    # kalau PNG transparan, tempel di background putih dulu
    if pil_img.mode in ("RGBA", "LA") or (pil_img.mode == "P" and "transparency" in pil_img.info):
        bg = Image.new("RGBA", pil_img.size, (255, 255, 255, 255))
        pil_img = Image.alpha_composite(bg, pil_img.convert("RGBA"))

    gray = pil_img.convert("L")

    # kalau foto non-kotak (misal foto kamera HP/galeri penuh), ambil area tengah 75%
    gw, gh = gray.size
    if max(gw, gh) / max(1, min(gw, gh)) > 1.15:
        side = int(min(gw, gh) * 0.75)
        left = (gw - side) // 2
        top = (gh - side) // 2
        gray = gray.crop((left, top, left + side, top + side))

    gray.thumbnail((200, 200), Image.Resampling.BILINEAR)
    arr = np.asarray(gray, dtype=np.float32)

    h, w = arr.shape
    center = arr[h // 5: 4 * h // 5, w // 5: 4 * w // 5]
    border = np.concatenate([arr[0, :], arr[-1, :], arr[:, 0], arr[:, -1]])

    # tentukan apakah latar kertas terang atau gelap
    if np.percentile(center, 80) > 127.0:
        bg_val = float(np.percentile(border, 75))
        if bg_val < 127.0:
            bg_val = float(np.percentile(center, 90))
        diff = np.clip(bg_val - arr, 0.0, 255.0)
        # tangkap baik coretan tipis maupun isi huruf abu-abu/berwarna
        dyn_thresh = max(18.0, 0.12 * float(diff.max()))
        mask = diff > dyn_thresh
    else:
        bg_val = float(np.percentile(border, 25))
        diff = np.clip(arr - bg_val, 0.0, 255.0)
        thresh = threshold_otsu(diff) if diff.max() > diff.min() else 25.0
        mask = diff > max(18.0, float(thresh) * 0.7)

    # sambungkan garis tipis yang terputus
    mask = closing(mask, np.ones((3, 3), dtype=bool))

    # buang noise bintik kecil, pertahankan komponen utama yang dekat pusat
    labeled = cc_label(mask)
    props = regionprops(labeled)
    if props:
        cy_img, cx_img = h / 2.0, w / 2.0
        best_prop = max(
            props,
            key=lambda p: p.area / (1.0 + np.hypot(p.centroid[0] - cy_img, p.centroid[1] - cx_img) / 25.0),
        )
        keep_mask = np.zeros_like(mask, dtype=bool)
        for p in props:
            dist = np.hypot(p.centroid[0] - best_prop.centroid[0], p.centroid[1] - best_prop.centroid[1])
            if p.area >= best_prop.area * 0.08 and dist < max(h, w) * 0.5:
                keep_mask[labeled == p.label] = True
        mask = keep_mask

    if min(arr.shape) >= 48:
        mask = dilation(mask, np.ones((3, 3), dtype=bool))

    clean = mask.astype(np.float32) * 255.0

    # crop ke bounding box huruf lalu pusatkan di kanvas 28x28 (margin 4px, sama seperti EMNIST)
    coords = np.argwhere(clean > 0)
    if len(coords) > 0:
        y0, x0 = coords.min(axis=0)
        y1, x1 = coords.max(axis=0) + 1
        cropped = clean[y0:y1, x0:x1]

        ch, cw = cropped.shape
        side = max(ch, cw)
        square_canvas = np.zeros((side, side), dtype=np.float32)
        sy = (side - ch) // 2
        sx = (side - cw) // 2
        square_canvas[sy:sy + ch, sx:sx + cw] = cropped

        inner_size = img_size - 8  # 20x20
        pil_inner = Image.fromarray(square_canvas.astype(np.uint8), mode="L").resize(
            (inner_size, inner_size), Image.Resampling.BILINEAR
        )
        final_arr = np.zeros((img_size, img_size), dtype=np.float32)
        final_arr[4:4 + inner_size, 4:4 + inner_size] = np.asarray(pil_inner, dtype=np.float32)
    else:
        final_arr = np.asarray(
            Image.fromarray(clean.astype(np.uint8), mode="L").resize(
                (img_size, img_size), Image.Resampling.BILINEAR
            ),
            dtype=np.float32,
        )

    max_val = final_arr.max()
    if max_val > 0:
        final_arr = final_arr / max_val

    hog_feat = hog(
        final_arr,
        orientations=9,
        pixels_per_cell=(7, 7),
        cells_per_block=(2, 2),
        block_norm="L2-Hys",
        feature_vector=True,
    )
    return np.concatenate([hog_feat, final_arr.flatten()]).reshape(1, -1)


@app.get("/health")
def health():
    return {
        "status": "ok",
        "model_loaded": model_bundle is not None,
        "model_name": model_bundle["model_name"] if model_bundle else None,
        "num_classes": len(model_bundle["labels"]) if model_bundle else 0,
    }


@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    if model_bundle is None:
        raise HTTPException(status_code=503, detail="Model belum tersedia.")

    image_bytes = await file.read()
    features = preprocess_image(image_bytes, img_size=model_bundle["img_size"])
    clf = model_bundle["model"]
    labels = model_bundle["labels"]

    pred_idx = int(clf.predict(features)[0])
    confidence = 1.0
    if hasattr(clf, "predict_proba"):
        confidence = float(clf.predict_proba(features)[0][pred_idx])

    return {
        "label": labels[pred_idx],
        "confidence": confidence,
        "model_name": model_bundle["model_name"],
    }
