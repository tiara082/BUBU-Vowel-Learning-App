import gzip
import random
import struct
import time
import urllib.request
from pathlib import Path
import joblib
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from PIL import Image
from skimage.feature import hog
from skimage.morphology import dilation
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.decomposition import PCA
from sklearn.pipeline import Pipeline
from sklearn.svm import SVC
from sklearn.ensemble import RandomForestClassifier
from sklearn.neighbors import KNeighborsClassifier
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix

# 10 kelas vokal: kapital dan huruf kecil
VOWELS = ["A", "E", "I", "O", "U", "a", "e", "i", "o", "u"]
IMG_SIZE = 28
SEED = 42
MAX_PER_CLASS = 2500

# Mapping label standar EMNIST ByClass (0-9: 0..9, A-Z: 10..35, a-z: 36..61)
EMNIST_BYCLASS_VOWELS = {
    10: 0,  # A
    14: 1,  # E
    18: 2,  # I
    24: 3,  # O
    30: 4,  # U
    36: 5,  # a
    40: 6,  # e
    44: 7,  # i
    50: 8,  # o
    56: 9,  # u
}

BASE_DIR = Path(__file__).resolve().parent
DATA_DIR = BASE_DIR / "data"
DATA_DIR.mkdir(parents=True, exist_ok=True)
ARTIFACTS_DIR = BASE_DIR / "artifacts"
ARTIFACTS_DIR.mkdir(parents=True, exist_ok=True)

HF_BASE = "https://huggingface.co/datasets/Royc30ne/emnist-byclass/resolve/main"
IDX_FILES = [
    "emnist-byclass-train-images-idx3-ubyte.gz",
    "emnist-byclass-train-labels-idx1-ubyte.gz",
    "emnist-byclass-test-images-idx3-ubyte.gz",
    "emnist-byclass-test-labels-idx1-ubyte.gz",
]


def download_if_needed(filename):
    dest = DATA_DIR / filename
    if dest.exists() and dest.stat().st_size > 0:
        return dest

    url = f"{HF_BASE}/{filename}"
    print(f"Downloading {filename}...")
    for attempt in range(5):
        try:
            urllib.request.urlretrieve(url, dest)
            return dest
        except Exception as e:
            wait = 2 ** attempt
            print(f"Download gagal ({e}), coba lagi dalam {wait}s...")
            time.sleep(wait)
    raise RuntimeError(f"Gagal mengunduh {filename}")


def read_idx_images(gz_path):
    with gzip.open(gz_path, "rb") as f:
        _, num, rows, cols = struct.unpack(">IIII", f.read(16))
        data = np.frombuffer(f.read(), dtype=np.uint8)
        return data.reshape(num, rows, cols)


def read_idx_labels(gz_path):
    with gzip.open(gz_path, "rb") as f:
        _, num = struct.unpack(">II", f.read(8))
        return np.frombuffer(f.read(), dtype=np.uint8)


def augment_img(arr, rng):
    pil_img = Image.fromarray((arr * 255).astype(np.uint8), mode="L")
    angle = rng.uniform(-12, 12)
    tx = rng.uniform(-2, 2)
    ty = rng.uniform(-2, 2)
    scale = rng.uniform(0.92, 1.08)

    rotated = pil_img.rotate(angle, resample=Image.Resampling.BILINEAR, fillcolor=0)
    new_size = int(round(IMG_SIZE * scale))
    resized = rotated.resize((new_size, new_size), Image.Resampling.BILINEAR)

    canvas = Image.new("L", (IMG_SIZE, IMG_SIZE), color=0)
    px = int((IMG_SIZE - new_size) / 2 + tx)
    py = int((IMG_SIZE - new_size) / 2 + ty)
    canvas.paste(resized, (px, py))
    out = np.asarray(canvas, dtype=np.float32) / 255.0
    # sesekali tebalkan coretan agar mirip tulisan spidol / hasil kamera
    if rng.random() < 0.35:
        out = dilation(out, np.ones((2, 2), dtype=bool))
    return out


def extract_hog_features(images):
    feats = []
    for img in images:
        h = hog(
            img,
            orientations=9,
            pixels_per_cell=(7, 7),
            cells_per_block=(2, 2),
            block_norm="L2-Hys",
            feature_vector=True,
        )
        feats.append(np.concatenate([h, img.flatten()]))
    return np.asarray(feats, dtype=np.float32)


def prepare_dataset():
    tr_img_path = download_if_needed(IDX_FILES[0])
    tr_lbl_path = download_if_needed(IDX_FILES[1])
    all_imgs = read_idx_images(tr_img_path)
    all_lbls = read_idx_labels(tr_lbl_path)

    # kalau file test juga tersedia/berhasil diunduh, gabungkan
    try:
        te_img_path = download_if_needed(IDX_FILES[2])
        te_lbl_path = download_if_needed(IDX_FILES[3])
        all_imgs = np.concatenate([all_imgs, read_idx_images(te_img_path)], axis=0)
        all_lbls = np.concatenate([all_lbls, read_idx_labels(te_lbl_path)], axis=0)
    except Exception as e:
        print(f"Info: Pakai data train saja karena file test belum bisa diunduh ({e}).")

    by_class = {i: [] for i in range(len(VOWELS))}
    for img, lbl in zip(all_imgs, all_lbls):
        lbl_int = int(lbl)
        if lbl_int in EMNIST_BYCLASS_VOWELS:
            c = EMNIST_BYCLASS_VOWELS[lbl_int]
            if len(by_class[c]) < MAX_PER_CLASS:
                # file IDX asli EMNIST tersimpan dalam posisi transpose, jadi di-transpose agar tegak
                upright = np.transpose(img).astype(np.float32) / 255.0
                by_class[c].append(upright)

    X_list, y_list = [], []
    for c, imgs in by_class.items():
        print(f"Kelas '{VOWELS[c]}': {len(imgs)} sampel")
        X_list.extend(imgs)
        y_list.extend([c] * len(imgs))

    X = np.stack(X_list)
    y = np.array(y_list, dtype=np.int32)

    # split 70% train, 15% val, 15% test
    x_train, x_temp, y_train, y_temp = train_test_split(
        X, y, test_size=0.30, random_state=SEED, stratify=y
    )
    x_val, x_test, y_val, y_test = train_test_split(
        x_temp, y_temp, test_size=0.50, random_state=SEED, stratify=y_temp
    )

    # augmentasi data training
    rng = random.Random(SEED)
    aug_imgs = np.stack([augment_img(img, rng) for img in x_train])
    x_train = np.concatenate([x_train, aug_imgs], axis=0)
    y_train = np.concatenate([y_train, y_train], axis=0)

    print(f"Train: {x_train.shape}, Val: {x_val.shape}, Test: {x_test.shape}")
    return (x_train, y_train), (x_val, y_val), (x_test, y_test)


def plot_confusion_matrix(y_true, y_pred, model_name):
    cm = confusion_matrix(y_true, y_pred)
    plt.figure(figsize=(8, 6))
    sns.heatmap(cm, annot=True, fmt="d", cmap="Blues", xticklabels=VOWELS, yticklabels=VOWELS)
    plt.title(f"Confusion Matrix (10 Kelas) - {model_name}")
    plt.xlabel("Prediksi")
    plt.ylabel("Aktual")
    plt.tight_layout()
    plt.savefig(ARTIFACTS_DIR / "confusion_matrix.png", dpi=150)
    plt.close()


def main():
    (x_train, y_train), (x_val, y_val), (x_test, y_test) = prepare_dataset()

    print("Ekstraksi fitur HOG...")
    f_train = extract_hog_features(x_train)
    f_val = extract_hog_features(x_val)
    f_test = extract_hog_features(x_test)

    models = {
        "SVM": Pipeline([
            ("scaler", StandardScaler()),
            ("pca", PCA(n_components=256, random_state=SEED)),
            ("clf", SVC(kernel="rbf", C=8.0, gamma="scale", random_state=SEED)),
        ]),
        "Random Forest": Pipeline([
            ("clf", RandomForestClassifier(n_estimators=300, random_state=SEED, n_jobs=-1)),
        ]),
        "KNN": Pipeline([
            ("scaler", StandardScaler()),
            ("pca", PCA(n_components=256, random_state=SEED)),
            ("clf", KNeighborsClassifier(n_neighbors=5, weights="distance", n_jobs=-1)),
        ]),
    }

    best_name, best_model, best_val = None, None, -1.0
    scores = {}

    for name, model in models.items():
        print(f"Training {name}...")
        model.fit(f_train, y_train)
        acc = accuracy_score(y_val, model.predict(f_val))
        scores[name] = acc
        print(f"Akurasi validasi {name}: {acc:.4f}")
        if acc > best_val:
            best_val = acc
            best_name = name
            best_model = model

    print(f"\nModel terbaik: {best_name} (Val Acc: {best_val:.4f})")
    test_pred = best_model.predict(f_test)
    print(f"Test Accuracy (10 Kelas): {accuracy_score(y_test, test_pred):.4f}")
    # Akurasi vokal (A/a, E/e, I/i, O/o, U/u digabung sesuai tampilan aplikasi)
    vowel_acc = accuracy_score(y_test % 5, test_pred % 5)
    print(f"Test Accuracy (5 Huruf Vokal): {vowel_acc:.4f}")
    print(classification_report(y_test, test_pred, target_names=VOWELS))

    plot_confusion_matrix(y_test, test_pred, best_name)

    plt.figure(figsize=(6, 4))
    plt.bar(scores.keys(), scores.values(), color=["#FF7043", "#29B6F6", "#66BB6A"])
    plt.ylim(0, 1.0)
    plt.ylabel("Validation Accuracy")
    plt.title("Perbandingan Model Classical ML (10 Kelas)")
    plt.tight_layout()
    plt.savefig(ARTIFACTS_DIR / "model_comparison.png", dpi=150)
    plt.close()

    bundle = {
        "model": best_model,
        "model_name": best_name,
        "labels": VOWELS,
        "img_size": IMG_SIZE,
    }
    out_path = ARTIFACTS_DIR / "bubu_classical_model.joblib"
    joblib.dump(bundle, out_path)
    print("Model disimpan di:", out_path)


if __name__ == "__main__":
    main()
