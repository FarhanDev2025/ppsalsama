"""
Pesantren AI System - Email & OTP Service
Mengirim kode OTP 6-digit melalui Gmail SMTP (smtp.gmail.com:587 TLS / 465 SSL).
"""
import asyncio
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
import os
import smtplib
from loguru import logger

from app.core.config import settings


class SmtpConfigurationError(RuntimeError):
    """Raised when Gmail SMTP credentials are missing or still placeholder values."""


class SmtpDeliveryError(RuntimeError):
    """Raised when Gmail SMTP connection, auth, or email delivery fails."""


_PLACEHOLDER_MARKERS = (
    "your_gmail",
    "your-email",
    "your_email",
    "your-app-password",
    "your_app_password",
    "isi_email",
    "isi_app_password",
    "email_pengirim",
    "app_password_gmail",
    "changeme",
    "example.com",
)


def _is_placeholder_or_empty(value: str) -> bool:
    cleaned = (value or "").strip()
    if not cleaned:
        return True
    lower = cleaned.lower()
    if lower.startswith("<") and lower.endswith(">"):
        return True
    return any(marker in lower for marker in _PLACEHOLDER_MARKERS)


def _parse_bool(raw: object, default: bool = True) -> bool:
    if isinstance(raw, bool):
        return raw
    if raw is None:
        return default
    return str(raw).strip().lower() in ("1", "true", "yes", "on")


def _resolve_smtp_config() -> dict:
    smtp_user = (
        settings.SMTP_USER
        or settings.SMTP_EMAIL
        or os.getenv("SMTP_USER")
        or os.getenv("SMTP_EMAIL")
        or ""
    ).strip()
    smtp_password = (settings.SMTP_PASSWORD or os.getenv("SMTP_PASSWORD") or "").strip()
    smtp_host = (settings.SMTP_HOST or os.getenv("SMTP_HOST") or "smtp.gmail.com").strip()
    from_name = (
        settings.SMTP_FROM_NAME
        or os.getenv("SMTP_FROM_NAME")
        or "Pesantren AI System"
    ).strip()
    use_tls = _parse_bool(
        os.getenv("SMTP_USE_TLS") if os.getenv("SMTP_USE_TLS") is not None else settings.SMTP_USE_TLS,
        default=True,
    )
    try:
        smtp_port = int(settings.SMTP_PORT or os.getenv("SMTP_PORT") or 587)
    except Exception:
        smtp_port = 587

    if _is_placeholder_or_empty(smtp_user) or _is_placeholder_or_empty(smtp_password):
        raise SmtpConfigurationError(
            "Layanan email SMTP Gmail belum dikonfigurasi pada server (.env). "
            "Harap isi SMTP_USER (alamat Gmail) dan SMTP_PASSWORD (App Password 16 karakter) terlebih dahulu."
        )

    from_header = (
        settings.SMTP_FROM
        or os.getenv("SMTP_FROM")
        or f"{from_name} <{smtp_user}>"
    ).strip()

    return {
        "host": smtp_host,
        "port": smtp_port,
        "user": smtp_user,
        "password": smtp_password,
        "from_header": from_header,
        "use_tls": use_tls,
    }


def _send_smtp_email_sync(to_email: str, subject: str, html_content: str, text_content: str) -> None:
    """Synchronous SMTP delivery via smtplib using STARTTLS (587) or SSL (465)."""
    cfg = _resolve_smtp_config()

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = cfg["from_header"]
    msg["To"] = to_email

    msg.attach(MIMEText(text_content, "plain", "utf-8"))
    msg.attach(MIMEText(html_content, "html", "utf-8"))

    try:
        if cfg["port"] == 465 and not cfg["use_tls"]:
            with smtplib.SMTP_SSL(cfg["host"], cfg["port"], timeout=12) as server:
                server.login(cfg["user"], cfg["password"])
                server.sendmail(cfg["user"], [to_email], msg.as_string())
        else:
            with smtplib.SMTP(cfg["host"], cfg["port"], timeout=12) as server:
                server.ehlo()
                if cfg["use_tls"]:
                    server.starttls()
                    server.ehlo()
                server.login(cfg["user"], cfg["password"])
                server.sendmail(cfg["user"], [to_email], msg.as_string())

        logger.info(f"Email OTP berhasil dikirim melalui SMTP ({cfg['host']}:{cfg['port']}) ke {to_email}")
    except smtplib.SMTPAuthenticationError as exc:
        logger.error(f"Autentikasi Gmail SMTP gagal: {exc}")
        raise SmtpDeliveryError(
            "Autentikasi Gmail SMTP gagal. Pastikan SMTP_USER dan Gmail App Password 16 karakter pada backend/.env sudah benar."
        ) from exc
    except (smtplib.SMTPException, OSError) as exc:
        logger.error(f"Gagal mengirim email melalui Gmail SMTP ({cfg['host']}:{cfg['port']}): {exc}")
        raise SmtpDeliveryError(
            f"Gagal mengirim email OTP melalui server Gmail SMTP ({cfg['host']}:{cfg['port']}). Periksa koneksi jaringan server."
        ) from exc


async def send_otp_email(to_email: str, otp_code: str, expired_minutes: int = 5) -> None:
    """Kirim email kode OTP 6 digit untuk pengaturan ulang kata sandi melalui Gmail SMTP."""
    subject = "Kode Verifikasi OTP Atur Ulang Kata Sandi - Pesantren AI System"
    text_content = (
        "Assalamu'alaikum Wr. Wb.\n\n"
        "Berikut adalah kode verifikasi OTP 6 digit untuk mengatur ulang kata sandi akun Pesantren AI Anda:\n\n"
        f"Kode OTP: {otp_code}\n"
        f"Masa Berlaku: {expired_minutes} menit\n\n"
        "Demi keamanan, jangan bagikan kode ini kepada siapa pun. "
        "Jika Anda tidak meminta pengaturan ulang kata sandi, silakan abaikan email ini.\n\n"
        "Wassalamu'alaikum Wr. Wb.\n"
        "Admin Pesantren AI System\n"
    )
    html_content = f"""
    <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 540px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 16px; padding: 28px; background-color: #ffffff;">
      <div style="text-align: center; margin-bottom: 20px;">
        <h2 style="color: #065f46; margin: 0; font-size: 22px;">Pesantren AI System</h2>
        <p style="color: #64748b; font-size: 13px; margin: 4px 0 0 0;">Sistem Informasi &amp; Presensi Terpadu</p>
      </div>
      <p style="color: #334155; font-size: 15px; margin-bottom: 8px;"><strong>Assalamu'alaikum Wr. Wb.</strong></p>
      <p style="color: #475569; font-size: 14px; line-height: 1.6; margin-top: 0;">
        Kami menerima permintaan pengaturan ulang kata sandi untuk akun dengan alamat email: <strong>{to_email}</strong>.
        Masukkan kode OTP 6 digit berikut pada aplikasi:
      </p>
      <div style="text-align: center; margin: 26px 0;">
        <div style="font-size: 34px; font-weight: 800; letter-spacing: 8px; color: #047857; background: #ecfdf5; padding: 14px 28px; border-radius: 12px; border: 2px dashed #059669; display: inline-block;">
          {otp_code}
        </div>
      </div>
      <p style="color: #b45309; font-size: 13px; text-align: center; font-weight: 600; margin: 12px 0;">
        Kode OTP ini berlaku selama {expired_minutes} menit dan hanya dapat digunakan satu kali.
      </p>
      <hr style="border: none; border-top: 1px solid #f1f5f9; margin: 24px 0;" />
      <p style="color: #94a3b8; font-size: 12px; line-height: 1.5; margin: 0; text-align: center;">
        Jangan bagikan kode ini kepada siapa pun. Jika Anda tidak meminta reset kata sandi, abaikan email ini.
      </p>
    </div>
    """

    await asyncio.to_thread(_send_smtp_email_sync, to_email, subject, html_content, text_content)
