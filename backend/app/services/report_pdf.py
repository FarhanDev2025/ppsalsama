"""
Pesantren AI System - Pure-Python PDF Report Generator
Generates valid, multi-page A4 Landscape PDF 1.4 attendance reports without external PDF dependencies.
"""
from __future__ import annotations

from typing import Iterable, List, Sequence, Tuple

PAGE_WIDTH = 842.0   # A4 Landscape width in points
PAGE_HEIGHT = 595.0  # A4 Landscape height in points
MARGIN_LEFT = 28.0
MARGIN_RIGHT = 28.0
MARGIN_TOP = 28.0
MARGIN_BOTTOM = 34.0
CONTENT_WIDTH = PAGE_WIDTH - MARGIN_LEFT - MARGIN_RIGHT  # 786.0 pt


def _sanitize_winansi(text: object) -> str:
    """Normalize text for Type1 WinAnsiEncoding PDF strings."""
    if text is None:
        return "-"
    s = str(text)
    replacements = {
        "\r\n": " ",
        "\n": " ",
        "\r": " ",
        "\t": " ",
        "\u2022": "-",
        "•": "-",
        "–": "-",
        "—": "-",
        "−": "-",
        "‘": "'",
        "’": "'",
        "“": '"',
        "”": '"',
        "…": "...",
        "\u00a0": " ",
    }
    for old, new in replacements.items():
        s = s.replace(old, new)
    return s.encode("latin-1", errors="replace").decode("latin-1").strip() or "-"


def _pdf_escape(text: object) -> str:
    s = _sanitize_winansi(text)
    return s.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


def _pdf_raw_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


def _wrap_cell(text: object, width_pt: float, font_size: float = 7.5, max_lines: int = 3) -> List[str]:
    clean = _sanitize_winansi(text)
    if clean == "":
        clean = "-"
    avg_char_pt = font_size * 0.49
    usable_pt = max(12.0, width_pt - 8.0)
    max_chars = max(4, int(usable_pt / avg_char_pt))

    words = clean.split(" ")
    lines: List[str] = []
    current = ""

    for word in words:
        if len(word) > max_chars:
            if current:
                lines.append(current)
                current = ""
            idx = 0
            while idx < len(word):
                chunk = word[idx : idx + max_chars]
                idx += max_chars
                if idx < len(word):
                    lines.append(chunk)
                else:
                    current = chunk
        elif not current:
            current = word
        elif len(current) + 1 + len(word) <= max_chars:
            current = f"{current} {word}"
        else:
            lines.append(current)
            current = word

    if current:
        lines.append(current)

    if not lines:
        lines = ["-"]

    if len(lines) > max_lines:
        lines = lines[:max_lines]
        tail = lines[-1]
        if len(tail) > 3:
            lines[-1] = tail[:-3].rstrip() + "..."
        else:
            lines[-1] = "..."

    return lines


def _compute_column_widths(columns: Sequence[str]) -> List[float]:
    weights: List[float] = []
    for col in columns:
        c = col.strip().lower()
        if c == "no":
            weights.append(26.0)
        elif c in ("tahun", "thn"):
            weights.append(40.0)
        elif c in ("hadir", "terlambat", "izin", "sakit", "alfa", "alpa", "total", "total log", "total sesi"):
            weights.append(46.0)
        elif c.startswith("%") or "persen" in c:
            weights.append(54.0)
        elif c == "hari":
            weights.append(50.0)
        elif c in ("tanggal", "jam", "jam masuk", "jam deteksi masuk"):
            weights.append(58.0)
        elif c in ("nis", "nip"):
            weights.append(58.0)
        elif c in ("bulan", "status", "status kehadiran", "tahun ajaran"):
            weights.append(64.0)
        elif "nilai" in c or c in ("skor", "predikat", "grade"):
            weights.append(70.0)
        elif "minggu" in c or "rentang" in c or "hari/tanggal" in c or "periode" in c:
            weights.append(88.0)
        elif "semester" in c:
            weights.append(62.0 if len(columns) >= 11 else 96.0)
        elif "kelas" in c:
            weights.append(66.0 if len(columns) >= 11 else 88.0)
        elif "kategori" in c:
            weights.append(74.0)
        elif "mata pelajaran" in c or c == "mapel":
            weights.append(88.0)
        elif "nama guru" in c or "pengajar" in c:
            weights.append(92.0)
        elif "nama" in c:
            weights.append(96.0)
        elif "keterangan" in c:
            weights.append(88.0 if len(columns) >= 11 else 110.0)
        else:
            weights.append(75.0)

    total_weight = sum(weights) or 1.0
    scale = CONTENT_WIDTH / total_weight
    return [w * scale for w in weights]


def _is_numeric_or_short_centered(col_name: str) -> bool:
    c = col_name.strip().lower()
    return (
        c
        in (
            "no",
            "tahun",
            "hadir",
            "terlambat",
            "izin",
            "sakit",
            "alfa",
            "alpa",
            "total",
            "total log",
            "total sesi",
            "status",
            "semester",
            "tahun ajaran",
            "nilai",
            "nilai (angka/huruf)",
            "skor",
        )
        or c.startswith("%")
    )


class _PageCanvas:
    def __init__(self) -> None:
        self.commands: List[str] = []

    def set_fill_rgb(self, r: float, g: float, b: float) -> None:
        self.commands.append(f"{r:.3f} {g:.3f} {b:.3f} rg")

    def set_stroke_rgb(self, r: float, g: float, b: float) -> None:
        self.commands.append(f"{r:.3f} {g:.3f} {b:.3f} RG")

    def fill_rect(self, x: float, y_top: float, w: float, h: float, r: float, g: float, b: float) -> None:
        y_bottom = PAGE_HEIGHT - y_top - h
        self.set_fill_rgb(r, g, b)
        self.commands.append(f"{x:.2f} {y_bottom:.2f} {w:.2f} {h:.2f} re f")

    def stroke_rect(
        self,
        x: float,
        y_top: float,
        w: float,
        h: float,
        r: float,
        g: float,
        b: float,
        line_width: float = 0.5,
    ) -> None:
        y_bottom = PAGE_HEIGHT - y_top - h
        self.set_stroke_rgb(r, g, b)
        self.commands.append(f"{line_width:.2f} w {x:.2f} {y_bottom:.2f} {w:.2f} {h:.2f} re S")

    def line(
        self,
        x1: float,
        y1_top: float,
        x2: float,
        y2_top: float,
        r: float,
        g: float,
        b: float,
        line_width: float = 0.5,
    ) -> None:
        y1 = PAGE_HEIGHT - y1_top
        y2 = PAGE_HEIGHT - y2_top
        self.set_stroke_rgb(r, g, b)
        self.commands.append(f"{line_width:.2f} w {x1:.2f} {y1:.2f} m {x2:.2f} {y2:.2f} l S")

    def text(
        self,
        x: float,
        baseline_top: float,
        value: object,
        *,
        font: str = "F1",
        size: float = 8.0,
        rgb: Tuple[float, float, float] = (0.06, 0.09, 0.16),
    ) -> None:
        y = PAGE_HEIGHT - baseline_top
        self.set_fill_rgb(*rgb)
        escaped = _pdf_escape(value)
        self.commands.append(f"BT /{font} {size:.1f} Tf 1 0 0 1 {x:.2f} {y:.2f} Tm ({escaped}) Tj ET")

    def raw_text(
        self,
        x: float,
        baseline_top: float,
        value: str,
        *,
        font: str = "F1",
        size: float = 8.0,
        rgb: Tuple[float, float, float] = (0.06, 0.09, 0.16),
    ) -> None:
        y = PAGE_HEIGHT - baseline_top
        self.set_fill_rgb(*rgb)
        self.commands.append(f"BT /{font} {size:.1f} Tf 1 0 0 1 {x:.2f} {y:.2f} Tm ({_pdf_raw_escape(value)}) Tj ET")

    def to_stream_bytes(self) -> bytes:
        return "\n".join(self.commands).encode("latin-1", errors="replace")


def _assemble_pdf(page_streams: List[bytes]) -> bytes:
    """Assemble valid PDF 1.4 binary bytes from page content streams."""
    # Object layout:
    # 1: Catalog
    # 2: Pages
    # 3: Helvetica (/F1)
    # 4: Helvetica-Bold (/F2)
    # Then pairs per page: page_obj_id, content_obj_id
    objects: List[Tuple[int, bytes]] = []
    num_pages = max(1, len(page_streams))
    page_obj_ids = [5 + i * 2 for i in range(num_pages)]

    objects.append((1, b"<< /Type /Catalog /Pages 2 0 R >>"))
    kids_str = " ".join(f"{pid} 0 R" for pid in page_obj_ids)
    objects.append((2, f"<< /Type /Pages /Kids [{kids_str}] /Count {num_pages} >>".encode("ascii")))
    objects.append((3, b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>"))
    objects.append((4, b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>"))

    for i, stream_bytes in enumerate(page_streams):
        page_id = 5 + i * 2
        content_id = page_id + 1
        page_dict = (
            f"<< /Type /Page /Parent 2 0 R "
            f"/MediaBox [0 0 {int(PAGE_WIDTH)} {int(PAGE_HEIGHT)}] "
            f"/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> "
            f"/Contents {content_id} 0 R >>"
        ).encode("ascii")
        content_dict = (
            f"<< /Length {len(stream_bytes)} >>\nstream\n".encode("ascii")
            + stream_bytes
            + b"\nendstream"
        )
        objects.append((page_id, page_dict))
        objects.append((content_id, content_dict))

    out = bytearray()
    out.extend(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")

    offsets = [0] * (len(objects) + 1)
    for obj_id, body in objects:
        offsets[obj_id] = len(out)
        out.extend(f"{obj_id} 0 obj\n".encode("ascii"))
        out.extend(body)
        out.extend(b"\nendobj\n")

    xref_pos = len(out)
    total_objs = len(objects) + 1
    out.extend(f"xref\n0 {total_objs}\n".encode("ascii"))
    out.extend(b"0000000000 65535 f \n")
    for obj_id in range(1, total_objs):
        out.extend(f"{offsets[obj_id]:010d} 00000 n \n".encode("ascii"))

    out.extend(
        f"trailer\n<< /Size {total_objs} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode("ascii")
    )
    return bytes(out)


def build_attendance_report_pdf(
    *,
    title: str,
    subtitle: str,
    metadata: Sequence[Tuple[str, str]],
    columns: Sequence[str],
    rows: Sequence[Sequence[object]],
    summary_items: Sequence[Tuple[str, object]],
    empty_message: str = "Tidak ada data presensi pada rentang filter yang dipilih.",
    summary_title: str = "RINGKASAN TOTAL KEHADIRAN",
) -> bytes:
    """Render structured multi-page Landscape A4 PDF bytes."""
    pages: List[_PageCanvas] = []
    col_widths = _compute_column_widths(columns)

    EMERALD_DARK = (0.024, 0.306, 0.231)   # #064E3B
    EMERALD_HEAD = (0.024, 0.373, 0.275)   # #065F46
    SLATE_LIGHT = (0.973, 0.980, 0.988)    # #F8FAFC
    BORDER_GRAY = (0.796, 0.835, 0.882)    # #CBD5E1
    TEXT_DARK = (0.059, 0.090, 0.165)      # #0F172A
    TEXT_MUTED = (0.278, 0.333, 0.412)     # #475569
    WHITE = (1.0, 1.0, 1.0)

    max_y = PAGE_HEIGHT - MARGIN_BOTTOM

    def draw_table_header(canvas: _PageCanvas, y_top: float) -> float:
        header_lines = [_wrap_cell(col, col_widths[idx], font_size=7.3, max_lines=2) for idx, col in enumerate(columns)]
        max_hdr_lines = max((len(lines) for lines in header_lines), default=1)
        hdr_height = 8.0 + max_hdr_lines * 9.5

        canvas.fill_rect(MARGIN_LEFT, y_top, CONTENT_WIDTH, hdr_height, *EMERALD_HEAD)
        canvas.stroke_rect(MARGIN_LEFT, y_top, CONTENT_WIDTH, hdr_height, *EMERALD_DARK, line_width=0.6)

        cur_x = MARGIN_LEFT
        for idx, lines in enumerate(header_lines):
            w = col_widths[idx]
            if idx > 0:
                canvas.line(cur_x, y_top, cur_x, y_top + hdr_height, *EMERALD_DARK, line_width=0.45)
            for l_idx, line_txt in enumerate(lines):
                baseline = y_top + 11.0 + l_idx * 9.5
                canvas.text(cur_x + 4.0, baseline, line_txt, font="F2", size=7.3, rgb=WHITE)
            cur_x += w

        return y_top + hdr_height

    # Start Page 1 with Title Banner + Metadata Box
    canvas = _PageCanvas()
    pages.append(canvas)
    y = MARGIN_TOP

    # Banner
    banner_h = 44.0
    canvas.fill_rect(MARGIN_LEFT, y, CONTENT_WIDTH, banner_h, *EMERALD_DARK)
    canvas.text(MARGIN_LEFT + 14.0, y + 19.0, title, font="F2", size=12.5, rgb=WHITE)
    canvas.text(MARGIN_LEFT + 14.0, y + 34.0, subtitle, font="F1", size=8.5, rgb=(0.82, 0.98, 0.90))
    y += banner_h + 8.0

    # Metadata 2-column grid
    if metadata:
        meta_rows = (len(metadata) + 1) // 2
        meta_h = 10.0 + meta_rows * 13.5
        canvas.fill_rect(MARGIN_LEFT, y, CONTENT_WIDTH, meta_h, *SLATE_LIGHT)
        canvas.stroke_rect(MARGIN_LEFT, y, CONTENT_WIDTH, meta_h, *BORDER_GRAY, line_width=0.55)
        half_w = CONTENT_WIDTH / 2.0
        for idx, (k, v) in enumerate(metadata):
            col_i = idx % 2
            row_i = idx // 2
            x_base = MARGIN_LEFT + 10.0 + col_i * half_w
            baseline = y + 15.0 + row_i * 13.5
            canvas.text(x_base, baseline, f"{k}:", font="F2", size=7.8, rgb=TEXT_MUTED)
            val_lines = _wrap_cell(v, half_w - 115.0, font_size=7.8, max_lines=1)
            canvas.text(x_base + 105.0, baseline, val_lines[0], font="F1", size=7.8, rgb=TEXT_DARK)
        y += meta_h + 10.0

    # Draw Table Header
    y = draw_table_header(canvas, y)

    if not rows:
        empty_h = 28.0
        canvas.fill_rect(MARGIN_LEFT, y, CONTENT_WIDTH, empty_h, *WHITE)
        canvas.stroke_rect(MARGIN_LEFT, y, CONTENT_WIDTH, empty_h, *BORDER_GRAY, line_width=0.5)
        canvas.text(MARGIN_LEFT + 12.0, y + 17.0, empty_message, font="F1", size=8.5, rgb=TEXT_MUTED)
        y += empty_h
    else:
        for row_idx, row in enumerate(rows):
            wrapped_cells: List[List[str]] = []
            for col_idx in range(len(columns)):
                val = row[col_idx] if col_idx < len(row) else "-"
                wrapped_cells.append(_wrap_cell(val, col_widths[col_idx], font_size=7.2, max_lines=3))

            max_lines = max((len(c) for c in wrapped_cells), default=1)
            row_h = 6.5 + max_lines * 9.2

            if y + row_h > max_y:
                canvas = _PageCanvas()
                pages.append(canvas)
                y = MARGIN_TOP
                canvas.text(
                    MARGIN_LEFT,
                    y + 10.0,
                    f"{title} (Lanjutan)",
                    font="F2",
                    size=9.5,
                    rgb=EMERALD_DARK,
                )
                y += 16.0
                y = draw_table_header(canvas, y)

            bg_rgb = SLATE_LIGHT if (row_idx % 2 == 1) else WHITE
            canvas.fill_rect(MARGIN_LEFT, y, CONTENT_WIDTH, row_h, *bg_rgb)
            canvas.stroke_rect(MARGIN_LEFT, y, CONTENT_WIDTH, row_h, *BORDER_GRAY, line_width=0.45)

            cur_x = MARGIN_LEFT
            for col_idx, cell_lines in enumerate(wrapped_cells):
                w = col_widths[col_idx]
                if col_idx > 0:
                    canvas.line(cur_x, y, cur_x, y + row_h, *BORDER_GRAY, line_width=0.35)
                col_name = columns[col_idx]
                for l_idx, line_txt in enumerate(cell_lines):
                    baseline = y + 10.5 + l_idx * 9.2
                    text_x = cur_x + 4.0
                    is_bold = col_name.strip().lower() in ("status", "no", "nilai (angka/huruf)", "nilai")
                    if _is_numeric_or_short_centered(col_name):
                        est_w = len(line_txt) * 7.2 * 0.49
                        text_x = max(cur_x + 3.0, cur_x + (w - est_w) / 2.0)
                    canvas.text(
                        text_x,
                        baseline,
                        line_txt,
                        font="F2" if is_bold else "F1",
                        size=7.2,
                        rgb=TEXT_DARK,
                    )
                cur_x += w

            y += row_h

    # Summary Footer Card
    if summary_items:
        sum_rows = len(summary_items)
        sum_box_h = 18.0 + sum_rows * 13.5
        if y + 12.0 + sum_box_h > max_y:
            canvas = _PageCanvas()
            pages.append(canvas)
            y = MARGIN_TOP

        y += 12.0
        box_w = 340.0
        canvas.fill_rect(MARGIN_LEFT, y, box_w, 18.0, *EMERALD_HEAD)
        canvas.stroke_rect(MARGIN_LEFT, y, box_w, sum_box_h, *BORDER_GRAY, line_width=0.55)
        canvas.text(MARGIN_LEFT + 10.0, y + 12.0, summary_title, font="F2", size=8.0, rgb=WHITE)

        cur_sum_y = y + 18.0
        for s_idx, (label, val) in enumerate(summary_items):
            if s_idx % 2 == 1:
                canvas.fill_rect(MARGIN_LEFT + 0.5, cur_sum_y, box_w - 1.0, 13.5, *SLATE_LIGHT)
            canvas.line(MARGIN_LEFT, cur_sum_y, MARGIN_LEFT + box_w, cur_sum_y, *BORDER_GRAY, line_width=0.35)
            canvas.text(MARGIN_LEFT + 10.0, cur_sum_y + 9.5, label, font="F1", size=7.8, rgb=TEXT_DARK)
            canvas.text(MARGIN_LEFT + 230.0, cur_sum_y + 9.5, str(val), font="F2", size=7.8, rgb=EMERALD_DARK)
            cur_sum_y += 13.5
        canvas.stroke_rect(MARGIN_LEFT, y, box_w, sum_box_h, *BORDER_GRAY, line_width=0.55)

    # Footers on all pages
    total_pages = len(pages)
    for page_num, p_canvas in enumerate(pages, 1):
        footer_line_y = PAGE_HEIGHT - 24.0
        p_canvas.line(MARGIN_LEFT, footer_line_y, PAGE_WIDTH - MARGIN_RIGHT, footer_line_y, *BORDER_GRAY, line_width=0.45)
        p_canvas.text(
            MARGIN_LEFT,
            PAGE_HEIGHT - 12.0,
            "Dicetak otomatis oleh Pesantren AI System",
            font="F1",
            size=7.5,
            rgb=TEXT_MUTED,
        )
        p_canvas.text(
            PAGE_WIDTH - MARGIN_RIGHT - 72.0,
            PAGE_HEIGHT - 12.0,
            f"Halaman {page_num} dari {total_pages}",
            font="F1",
            size=7.5,
            rgb=TEXT_MUTED,
        )

    return _assemble_pdf([p.to_stream_bytes() for p in pages])
