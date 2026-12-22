import sys
from pathlib import Path

import qrcode


def main() -> None:
    if len(sys.argv) < 2:
        print("Usage: show_qr.py <url> [output_png]")
        sys.exit(1)

    url = sys.argv[1].strip()
    out_path = Path(sys.argv[2]) if len(sys.argv) >= 3 else Path(__file__).parent / "qr_panierduo.png"

    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

    qr = qrcode.QRCode(
        version=None,
        error_correction=qrcode.constants.ERROR_CORRECT_M,
        box_size=10,
        border=4,
    )
    qr.add_data(url)
    qr.make(fit=True)

    # QR code net dans le terminal (fond clair pour scan mobile rapide)
    qr.print_ascii(invert=True, tty=False)

    # PNG haute netteté en secours (toujours scannable même si la police du terminal déforme les blocs)
    img = qr.make_image(fill_color="black", back_color="white")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


if __name__ == "__main__":
    main()
