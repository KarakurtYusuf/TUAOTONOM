import tifffile
import cv2
import numpy as np
import json
import os


def generate_sensor_data(tif_name):
    # Dosya yollarını ayarla
    base_path = os.path.dirname(os.path.dirname(__file__))
    tif_path = os.path.join(base_path, "data", tif_name)
    output_json = os.path.join(base_path, "src", "lunar_mission.json")

    # 1. VERİYİ OKU (NASA'nın 16/32 bit verisini olduğu gibi alır)
    img = tifffile.imread(tif_path)

    # Eğer renkli geldiyse (bazen TIF'ler öyle olur) Gri'ye çevir
    if len(img.shape) > 2:
        img = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)

    # 2. NORMALİZASYON (Kritik Nokta!)
    # NASA'nın metre değerlerini (0-255) arasına sıkıştırıyoruz.
    # Bu sayede Flutter ekranında kraterleri görebileceksin.
    img_8bit = cv2.normalize(img, None, 0, 255, cv2.NORM_MINMAX, dtype=cv2.CV_8U)

    # Boyutu ayarla
    world_map = cv2.resize(img_8bit, (512, 512))

    # 3. İSTATİSTİKSEL ANALİZ (Eşik değerleri)
    avg = np.mean(world_map)
    std = np.std(world_map)

    # Bu katsayıları (0.4) gerekirse 0.6 veya 0.8 yaparak hassasiyeti değiştirebilirsin
    peak_th = avg + std * 0.2
    pit_th = avg - std * 0.2

    peaks, pits = [], []

    # Haritayı tara (Engelleri belirle)
    for y in range(0, 512, 20):
        for x in range(0, 512, 20):
            val = world_map[y, x]
            if val > peak_th:
                peaks.append({"x": x, "y": y})
            elif val < pit_th:
                pits.append({"x": x, "y": y})

    # 4. JSON KAYIT
    data = {
        "world_size": 512,
        "peaks": peaks,
        "pits": pits,
        "elevation": world_map.tolist()
    }

    with open(output_json, "w") as f:
        json.dump(data, f)

    print(f"--- NASA Verisi İşlendi ---")
    print(f"Dosya: {tif_name}")
    print(f"Sensor hazır: {len(peaks)} tepe, {len(pits)} çukur (krater)")


if __name__ == "__main__":
    # Burayı yeni indirdiğin dosya ismiyle güncelle
    generate_sensor_data("uzay.tif")