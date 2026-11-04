"""
Pesantren AI System - Email & OTP Service
Mengirim kode OTP 6-digit via Gmail SMTP dengan batas waktu 5 menit.
Mendukung smtplib TLS (smtp.gmail.com:587) dan fallback logging terminal.
"""
import sys
import smtplib
import asyncio
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from loguru import logger
from app.core.config import settings


def _send_smtp_email_sync(to_email: str, subject: str, html_content: str, text_content: str) -> bool:
    """
    Synchronous SMTP email delivery function.
    Mendukung konfigurasi dari .env: SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_EMAIL, SMTP_PASSWORD, SMTP_FROM.
    Mendukung koneksi TLS (Port 587) dan SSL (Port 465).
    """
    import os
    smtp_email = settings.SMTP_EMAIL or settings.SMTP_USER or os.getenv("SMTP_EMAIL") or os.getenv("SMTP_USER") or ""
    smtp_password = settings.SMTP_PASSWORD or os.getenv("SMTP_PASSWORD") or ""
    smtp_host = settings.SMTP_HOST or os.getenv("SMTP_HOST") or "smtp.gmail.com"
    try:
        smtp_port = int(settings.SMTP_PORT or os.getenv("SMTP_PORT") or 587)
    except Exception:
        smtp_port = 587

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    from_name = settings.SMTP_FROM or os.getenv("SMTP_FROM") or f"Pesantren AI System <{smtp_email or 'noreply@pesantren.id'}>"
    msg["From"] = from_name
    msg["To"] = to_email

    msg.attach(MIMEText(text_content, "plain", "utf-8"))
    msg.attach(MIMEText(html_content, "html", "utf-8"))

    # Jika kredensial belum diisi atau masih placeholder dummy, log peringatan
    if not smtp_email or not smtp_password or "your_gmail" in smtp_password:
        logger.warning(
            f"⚠️ SMTP belum dikonfigurasi dengan password asli di .env (Host: {smtp_host}:{smtp_port}, User: {smtp_email}). "
            f"Kode OTP dicatat di terminal server untuk verifikasi."
        )
        return False

    try:
        if smtp_port == 465:
            with smtplib.SMTP_SSL(smtp_host, smtp_port, timeout=4) as server:
                server.login(smtp_email, smtp_password)
                server.sendmail(smtp_email, [to_email], msg.as_string())
        else:
            with smtplib.SMTP(smtp_host, smtp_port, timeout=4) as server:
                server.ehlo()
                server.starttls()
                server.ehlo()
                server.login(smtp_email, smtp_password)
                server.sendmail(smtp_email, [to_email], msg.as_string())

        logger.info(f"✅ Email OTP berhasil dikirim via SMTP ({smtp_host}:{smtp_port}) ke {to_email}")
        return True
    except Exception as e:
        logger.warning(f"⚠️ Gagal mengirim email via SMTP ke {to_email}: {e} (Abaikan pada mode development)")
        return False


async def send_otp_email(to_email: str, otp_code: str, expired_minutes: int = 5) -> bool:
    """
    Kirim email verifikasi OTP 6-digit untuk Lupa Password.
    Juga mencetak banner OTP di terminal agar mudah dicek saat pengujian.
    """
    subject = f"Kode OTP Lupa Password: {otp_code} - Pesantren AI System"
    text_content = f"""Assalamu'alaikum Wr. Wb.

Berikut adalah kode verifikasi OTP 6-digit untuk mengatur ulang kata sandi akun Pesantren AI Anda:

KODE OTP: {otp_code}
Batas Waktu: {expired_minutes} Menit

Jangan berikan kode ini kepada siapapun demi keamanan akun Anda.
Jika Anda tidak meminta perubahan kata sandi, abaikan pesan ini.

Wassalamu'alaikum Wr. Wb.
Admin Pesantren AI System
"""
    html_content = f"""
    <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; max-width: 540px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 16px; padding: 28px; background-color: #ffffff; box-shadow: 0 4px 16px rgba(0,0,0,0.06);">
      <div style="text-align: center; margin-bottom: 20px;">
        <span style="font-size: 28px;">🕌</span>
        <h2 style="color: #065f46; margin: 8px 0 0 0; font-size: 22px;">Pesantren AI System</h2>
        <p style="color: #64748b; font-size: 13px; margin: 4px 0 0 0;">Sistem Informasi & Presensi Terpadu</p>
      </div>
      <p style="color: #334155; font-size: 15px; margin-bottom: 8px;"><strong>Assalamu'alaikum Wr. Wb.</strong></p>
      <p style="color: #475569; font-size: 14px; line-height: 1.6; margin-top: 0;">
        Kami menerima permintaan pengaturan ulang kata sandi untuk akun dengan alamat email: <strong>{to_email}</strong>.
        Gunakan kode OTP berikut untuk melanjutkan proses verifikasi:
      </p>
      <div style="text-align: center; margin: 26px 0;">
        <div style="font-size: 34px; font-weight: 800; letter-spacing: 8px; color: #047857; background: #ecfdf5; padding: 14px 28px; border-radius: 12px; border: 2px dashed #059669; display: inline-block;">
          {otp_code}
        </div>
      </div>
      <p style="color: #b45309; font-size: 13px; text-align: center; font-weight: 600; margin: 12px 0;">
        ⏱️ Kode OTP ini berlaku selama {expired_minutes} menit.
      </p>
      <hr style="border: none; border-top: 1px solid #f1f5f9; margin: 24px 0;" />
      <p style="color: #94a3b8; font-size: 12px; line-height: 1.5; margin: 0; text-align: center;">
        Jika Anda tidak meminta perubahan kata sandi, abaikan email ini dengan aman. Akun Anda tetap terlindungi.
      </p>
    </div>
    """

    # Cetak banner OTP di terminal agar selalu mudah ditinjau oleh pengembang
    try:
        if sys.stdout.encoding != 'utf-8':
            sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass

    otp_banner = f"""
================================================================================
  📧  PESANTREN AI - PENGIRIMAN KODE OTP LUPA PASSWORD
================================================================================
  ▸ Tujuan Email   : {to_email}
  ▸ Kode OTP       : {otp_code}
  ▸ Masa Berlaku   : {expired_minutes} Menit
================================================================================
"""
    print(otp_banner)
    logger.info(f"📧 [OTP DISPATCH] {to_email} -> {otp_code} (Expired in {expired_minutes}m)")

    # Async execute SMTP
    return await asyncio.to_thread(_send_smtp_email_sync, to_email, subject, html_content, text_content)
