"""
Pesantren AI System - YOLOv8 Weights Downloader
Downloads Ultralytics YOLOv8 Nano weights for CPU inference.
"""
import os
import urllib.request
from pathlib import Path
from loguru import logger

BASE_DIR = Path(__file__).resolve().parent

YOLO_NANO_URL = "https://github.com/ultralytics/assets/releases/download/v8.3.0/yolov8n.pt"
YOLO_NANO_PATH = BASE_DIR / "yolov8n.pt"


def download_yolo_weights():
    """Download yolov8n.pt (~6.2 MB) if not present."""
    if YOLO_NANO_PATH.exists() and YOLO_NANO_PATH.stat().st_size > 1024 * 1024:
        logger.info(f"YOLOv8 Nano weights already present at: {YOLO_NANO_PATH} ({YOLO_NANO_PATH.stat().st_size / (1024*1024):.2f} MB)")
        return str(YOLO_NANO_PATH)

    logger.info(f"Downloading YOLOv8 Nano weights from {YOLO_NANO_URL}...")
    try:
        def report_progress(block_num, block_size, total_size):
            downloaded = block_num * block_size
            if total_size > 0:
                percent = min(100.0, (downloaded / total_size) * 100.0)
                if block_num % 50 == 0:
                    print(f"\rDownloading yolov8n.pt: {percent:.1f}% ({downloaded/(1024*1024):.2f}/{total_size/(1024*1024):.2f} MB)", end="", flush=True)

        urllib.request.urlretrieve(YOLO_NANO_URL, str(YOLO_NANO_PATH), reporthook=report_progress)
        print("\n")
        logger.info(f"Download complete: {YOLO_NANO_PATH} ({YOLO_NANO_PATH.stat().st_size / (1024*1024):.2f} MB)")
        return str(YOLO_NANO_PATH)
    except Exception as e:
        logger.error(f"Failed to download YOLOv8 weights: {e}")
        raise


if __name__ == "__main__":
    download_yolo_weights()
