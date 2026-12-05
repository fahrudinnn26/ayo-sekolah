#!/usr/bin/env python3
"""Skrip bantu unggah massal foto asli gedung sekolah ke Cloudinary (Ayo Sekolah v2.2).

Petunjuk Penggunaan Singkat:
1. Buat folder lokal `tools/school_photos/` (atau jalankan skrip ini sekali agar
   dibuat otomatis).
2. Letakkan foto asli sekolah dengan nama file sesuai `idSchool` pada
   `lib/data/seed/lampung_schools_data.dart` (format `.jpg`, `.jpeg`, `.png`,
   atau `.webp`, ukuran maks. 10 MB), contoh:
     - tools/school_photos/sch_sman2_bdl.jpg
     - tools/school_photos/sch_sman9_bdl.jpg
     - tools/school_photos/sch_sman1_metro.png
3. Jalankan dari root repositori (tanpa perlu install library tambahan):
     python tools/upload_real_school_photos.py
   Opsi tambahan:
     - `--dir <path>`   : pakai folder sumber foto lain.
     - `--apply`        : langsung memperbarui `fotoUtama` & `isPhotoVerified: true`
                          di `lib/data/seed/lampung_schools_data.dart`.
     - `--list-ids`     : tampilkan daftar lengkap 24 `idSchool` resmi.
     - `--dry-run`      : cek file yang terdeteksi tanpa mengunggah.
4. Setelah selesai, salin URL `res.cloudinary.com/x4dvinpt/...` yang dicetak
   (atau gunakan `--apply`), lalu jalankan tombol "Sinkronkan 24 Sekolah Lampung"
   di Dashboard Admin aplikasi.
"""

from __future__ import annotations

import argparse
import json
import mimetypes
import re
import ssl
import sys
import urllib.error
import urllib.request
import uuid
from pathlib import Path

CLOUD_NAME = "x4dvinpt"
UPLOAD_PRESET = "ayo_sekolah_upload"
UPLOAD_FOLDER = "ayo_sekolah/schools"
UPLOAD_URL = f"https://api.cloudinary.com/v1_1/{CLOUD_NAME}/image/upload"
MAX_IMAGE_BYTES = 10 * 1024 * 1024  # 10 MB
SUPPORTED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PHOTOS_DIR = REPO_ROOT / "tools" / "school_photos"
SEED_DART_PATH = REPO_ROOT / "lib" / "data" / "seed" / "lampung_schools_data.dart"

KNOWN_SCHOOL_IDS: dict[str, str] = {
    "sch_sman2_bdl": "SMAN 2 Bandar Lampung",
    "sch_sman9_bdl": "SMAN 9 Bandar Lampung",
    "sch_sman1_bdl": "SMAN 1 Bandar Lampung",
    "sch_smpn1_bdl": "SMPN 1 Bandar Lampung",
    "sch_smpn2_bdl": "SMPN 2 Bandar Lampung",
    "sch_smpn22_bdl": "SMPN 22 Bandar Lampung",
    "sch_smkn2_bdl": "SMKN 2 Bandar Lampung",
    "sch_smkn4_bdl": "SMKN 4 Bandar Lampung",
    "sch_sdn2_rawalaut": "SDN 2 Rawa Laut",
    "sch_sdn1_sukarame": "SDN 1 Sukarame",
    "sch_sman1_metro": "SMAN 1 Metro",
    "sch_sman1_kalianda": "SMAN 1 Kalianda",
    "sch_sman1_terbanggibesar": "SMAN 1 Terbanggi Besar",
    "sch_sman1_kotabumi": "SMAN 1 Kotabumi",
    "sch_sman1_sukadana": "SMAN 1 Sukadana",
    "sch_sman1_liwa": "SMAN 1 Liwa",
    "sch_sman1_menggala": "SMAN 1 Menggala",
    "sch_sman1_tumijajar": "SMAN 1 Tumijajar",
    "sch_sman1_kotaagung": "SMAN 1 Kota Agung",
    "sch_sman1_blambanganumpu": "SMAN 1 Blambangan Umpu",
    "sch_sman1_gedongtataan": "SMAN 1 Gedong Tataan",
    "sch_sman1_pringsewu": "SMAN 1 Pringsewu",
    "sch_sman1_tanjungraya": "SMAN 1 Tanjung Raya",
    "sch_sman1_pesisirtengah": "SMAN 1 Pesisir Tengah",
}


def build_multipart_body(
    fields: dict[str, str],
    file_field: str,
    filename: str,
    content_type: str,
    file_bytes: bytes,
) -> tuple[bytes, str]:
    """Menyusun body `multipart/form-data` tanpa dependensi eksternal."""
    boundary = f"----AyoSekolahBoundary{uuid.uuid4().hex}"
    parts: list[bytes] = []

    for key, value in fields.items():
        parts.append(f"--{boundary}\r\n".encode("utf-8"))
        parts.append(
            f'Content-Disposition: form-data; name="{key}"\r\n\r\n'.encode("utf-8")
        )
        parts.append(f"{value}\r\n".encode("utf-8"))

    parts.append(f"--{boundary}\r\n".encode("utf-8"))
    parts.append(
        (
            f'Content-Disposition: form-data; name="{file_field}"; '
            f'filename="{filename}"\r\n'
        ).encode("utf-8")
    )
    parts.append(f"Content-Type: {content_type}\r\n\r\n".encode("utf-8"))
    parts.append(file_bytes)
    parts.append(f"\r\n--{boundary}--\r\n".encode("utf-8"))

    return b"".join(parts), boundary


def upload_to_cloudinary(image_path: Path, timeout: int = 45) -> str:
    """Mengunggah satu file gambar ke Cloudinary dan mengembalikan `secure_url`."""
    raw_bytes = image_path.read_bytes()
    if not raw_bytes:
        raise ValueError(f"File kosong: {image_path.name}")
    if len(raw_bytes) > MAX_IMAGE_BYTES:
        mb = len(raw_bytes) / (1024 * 1024)
        raise ValueError(
            f"Ukuran {image_path.name} ({mb:.2f} MB) melebihi batas maksimal 10 MB."
        )

    mime_type, _ = mimetypes.guess_type(str(image_path))
    if not mime_type or not mime_type.startswith("image/"):
        mime_type = "image/jpeg"

    body, boundary = build_multipart_body(
        fields={
            "upload_preset": UPLOAD_PRESET,
            "folder": UPLOAD_FOLDER,
        },
        file_field="file",
        filename=image_path.name,
        content_type=mime_type,
        file_bytes=raw_bytes,
    )

    request = urllib.request.Request(
        UPLOAD_URL,
        data=body,
        method="POST",
        headers={
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "Content-Length": str(len(body)),
            "User-Agent": "AyoSekolahUploader/2.2",
        },
    )

    ctx = ssl.create_default_context()
    try:
        with urllib.request.urlopen(request, timeout=timeout, context=ctx) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        detail = err.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {err.code} dari Cloudinary: {detail}") from err

    secure_url = payload.get("secure_url")
    if not isinstance(secure_url, str) or not secure_url.strip():
        raise RuntimeError(f"Respons Cloudinary tidak memuat secure_url: {payload}")
    return secure_url.strip()


def apply_urls_to_seed_dart(uploaded: dict[str, str], seed_path: Path) -> int:
    """Memperbarui `fotoUtama` dan `isPhotoVerified: true` pada `lampung_schools_data.dart`."""
    content = seed_path.read_text(encoding="utf-8")
    updated_count = 0

    for school_id, url in uploaded.items():
        pattern = re.compile(
            rf"(idSchool:\s*'{re.escape(school_id)}'.*?"
            rf"fotoUtama:\s*)'[^']*'(,\s*isPhotoVerified:\s*)(?:false|true)(,)",
            re.DOTALL,
        )
        new_content, replacements = pattern.subn(
            rf"\1'{url}'\2true\3",
            content,
            count=1,
        )
        if replacements == 1:
            content = new_content
            updated_count += 1
        else:
            print(
                f"  [PERINGATAN] Gagal mencocokkan blok `{school_id}` di {seed_path.name}.",
                file=sys.stderr,
            )

    if updated_count > 0:
        seed_path.write_text(content, encoding="utf-8")
    return updated_count


def print_known_ids() -> None:
    print("Daftar 24 idSchool resmi (letakkan file di tools/school_photos/<idSchool>.jpg):")
    for sid, nama in KNOWN_SCHOOL_IDS.items():
        print(f"  - {sid:<28} ({nama})")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Unggah massal foto asli sekolah Ayo Sekolah ke Cloudinary."
    )
    parser.add_argument(
        "--dir",
        type=Path,
        default=DEFAULT_PHOTOS_DIR,
        help=f"Folder berisi file <idSchool>.jpg (default: {DEFAULT_PHOTOS_DIR})",
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Langsung tulis URL hasil unggah ke lib/data/seed/lampung_schools_data.dart",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Hanya tampilkan file yang akan diunggah tanpa mengirim ke Cloudinary",
    )
    parser.add_argument(
        "--list-ids",
        action="store_true",
        help="Tampilkan daftar lengkap 24 idSchool resmi lalu keluar",
    )
    args = parser.parse_args(argv)

    if args.list_ids:
        print_known_ids()
        return 0

    photos_dir: Path = args.dir
    if not photos_dir.exists():
        photos_dir.mkdir(parents=True, exist_ok=True)
        print(f"Folder `{photos_dir}` berhasil dibuat.")
        print(
            "Taruh file foto asli dengan nama `<idSchool>.jpg` (atau .jpeg/.png/.webp), "
            "lalu jalankan ulang skrip ini."
        )
        print("Gunakan `--list-ids` untuk melihat seluruh 24 nama ID sekolah.")
        return 0

    candidates = sorted(
        p
        for p in photos_dir.iterdir()
        if p.is_file() and p.suffix.lower() in SUPPORTED_EXTENSIONS
    )
    if not candidates:
        print(f"Tidak ada file gambar (.jpg/.jpeg/.png/.webp) di `{photos_dir}`.")
        print("Gunakan `--list-ids` untuk melihat daftar nama file `<idSchool>`.")
        return 0

    print(
        f"Target Cloudinary: cloudName={CLOUD_NAME}, "
        f"uploadPreset={UPLOAD_PRESET}, folder={UPLOAD_FOLDER}"
    )
    print(f"Ditemukan {len(candidates)} file gambar di `{photos_dir}`:\n")

    uploaded: dict[str, str] = {}
    failed: list[tuple[str, str]] = []

    for img_path in candidates:
        school_id = img_path.stem.strip()
        label = KNOWN_SCHOOL_IDS.get(school_id, "ID kustom / di luar 24 seed")
        size_kb = img_path.stat().st_size / 1024

        if args.dry_run:
            print(f"  [DRY-RUN] {img_path.name} ({size_kb:.1f} KB) -> {school_id} ({label})")
            continue

        print(f"  Mengunggah {img_path.name} ({size_kb:.1f} KB) [{label}]...", end=" ", flush=True)
        try:
            url = upload_to_cloudinary(img_path)
            uploaded[school_id] = url
            print("OK")
            print(f"    -> {url}")
        except Exception as exc:  # noqa: BLE001
            failed.append((img_path.name, str(exc)))
            print(f"GAGAL ({exc})")

    if args.dry_run:
        return 0

    print("\n" + "=" * 72)
    print(f"Ringkasan: {len(uploaded)} berhasil, {len(failed)} gagal.")
    if uploaded:
        print("\nHasil URL Cloudinary (siap ditempel ke `lampung_schools_data.dart`):")
        for sid, url in uploaded.items():
            print(f"  '{sid}': '{url}',")

        if args.apply:
            if not SEED_DART_PATH.exists():
                print(f"\n[ERROR] File tidak ditemukan: {SEED_DART_PATH}", file=sys.stderr)
                return 1
            applied = apply_urls_to_seed_dart(uploaded, SEED_DART_PATH)
            print(
                f"\nBerhasil memperbarui {applied} sekolah pada "
                f"`{SEED_DART_PATH.relative_to(REPO_ROOT)}`."
            )

    if failed:
        print("\nDaftar file gagal:", file=sys.stderr)
        for fname, reason in failed:
            print(f"  - {fname}: {reason}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
