from io import BytesIO
from pathlib import Path
import joblib
import numpy as np
from PIL import Image, ImageOps
from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from skimage.feature import hog
from skimage.filters import threshold_otsu
from skimage.morphology import dilation, square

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
    # perkecil dulu kalau foto kamera terlalu besar biar prosesnya cepat
    gray.thumbnail((256, 256), Image.Resampling.BILINEAR)
    arr = np.asarray(gray, dtype=np.float32)

    # kalau background terang (kertas putih), invert biar tulisan jadi putih di latar hitam
    if np.median(arr) > 127.0:
        arr = 255.0 - arr

    # bersihkan noise background pakai Otsu thresholding
    if arr.max() > arr.min():
        thresh = threshold_otsu(arr)
        mask = arr > thresh
        # tebalkan sedikit coretan tipis sebelum di-resize ke 20x20
        if min(arr.shape) >= 64:
            mask = dilation(mask, square(3))
        clean = np.where(mask, arr, 0.0)
    else:
        clean = arr

    # crop ke bounding box huruf lalu pusatkan di kanvas 28x28 (margin 4px, sama seperti EMNIST)
    coords = np.argwhere(clean > 0)
    if len(coords) > 0:
        y0, x0 = coords.min(axis=0)
        y1, x1 = coords.max(axis=0) + 1
        cropped = clean[y0:y1, x0:x1]

        h, w = cropped.shape
        side = max(h, w)
        square_canvas = np.zeros((side, side), dtype=np.float32)
        sy = (side - h) // 2
        sx = (side - w) // 2
        square_canvas[sy:sy + h, sx:sx + w] = cropped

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
