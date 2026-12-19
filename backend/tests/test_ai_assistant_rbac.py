"""Tests for formal Indonesian intent parser & PostgreSQL RBAC on AI Assistant."""
import asyncio
import httpx

from app.core.security import create_access_token
from app.main import app
from app.services.ai_assistant_service import (
    detect_intent,
    normalize_question,
    parse_target_date,
)


def test_intent_parser_formal_indonesian():
    q1 = normalize_question("Siapa saja yang sudah hadir hari ini di kelas 10A?")
    assert detect_intent(q1, "10A", None) == "LIST_PRESENT"

    q2 = normalize_question("Berapa jumlah santri yang tidak hadir atau terlambat hari ini?")
    assert detect_intent(q2, None, None) == "LIST_ABSENT_OR_LATE"

    q3 = normalize_question("Apakah santri bernama fargan sudah tercatat hadir hari ini?")
    assert detect_intent(q3, None, "fargan") == "CHECK_STUDENT_ATTENDANCE"

    q4 = normalize_question("Tampilkan rekap presensi hari ini.")
    assert detect_intent(q4, None, None) == "ATTENDANCE_RECAP"

    _, label_kemarin = parse_target_date(normalize_question("Rekap kehadiran kemarin"))
    assert label_kemarin == "kemarin"


async def test_ai_assistant_rbac_live_postgres():
    admin_token = create_access_token({"sub": "4", "role": "admin"})
    santri_token = create_access_token({"sub": "48", "role": "santri"})
    guru_token = create_access_token({"sub": "1", "role": "guru"})

    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://testserver") as client:
        # Admin full access
        r_admin = await client.post(
            "/api/v1/ai-assistant/ask",
            json={"pertanyaan": "Tampilkan rekap presensi hari ini."},
            headers={"Authorization": f"Bearer {admin_token}"},
        )
        assert r_admin.status_code == 200
        d_admin = r_admin.json()
        assert d_admin["role"] == "admin"
        assert (d_admin.get("data") or {}).get("access_denied") is not True
        assert "Rekap Presensi Pondok Pesantren" in d_admin["jawaban"]

        # Santri allowed own data
        r_self = await client.post(
            "/api/v1/ai-assistant/ask",
            json={"pertanyaan": "Bagaimana status presensi saya hari ini?"},
            headers={"Authorization": f"Bearer {santri_token}"},
        )
        assert r_self.status_code == 200
        assert (r_self.json().get("data") or {}).get("access_denied") is not True

        # Santri denied class/global/other student even if role='admin' spoofed in JSON body
        for blocked_q in [
            "Siapa saja yang sudah hadir hari ini di kelas 10A?",
            "Tampilkan rekap presensi hari ini.",
            "Apakah santri bernama Ahmad sudah tercatat hadir hari ini?",
        ]:
            r_blk = await client.post(
                "/api/v1/ai-assistant/ask",
                json={"pertanyaan": blocked_q, "role": "admin"},
                headers={"Authorization": f"Bearer {santri_token}"},
            )
            assert r_blk.status_code == 200
            d_blk = r_blk.json()
            assert d_blk["role"] == "santri"
            assert (d_blk.get("data") or {}).get("access_denied") is True

        # Guru self attendance allowed, out-of-scope global denied
        r_guru_self = await client.post(
            "/api/v1/ai-assistant/ask",
            json={"pertanyaan": "Apakah presensi guru saya hari ini sudah tercatat?"},
            headers={"Authorization": f"Bearer {guru_token}"},
        )
        assert r_guru_self.status_code == 200
        assert (r_guru_self.json().get("data") or {}).get("access_denied") is not True

        r_guru_blk = await client.post(
            "/api/v1/ai-assistant/ask",
            json={"pertanyaan": "Tampilkan rekap presensi seluruh santri hari ini."},
            headers={"Authorization": f"Bearer {guru_token}"},
        )
        assert r_guru_blk.status_code == 200
        assert (r_guru_blk.json().get("data") or {}).get("access_denied") is True


if __name__ == "__main__":
    test_intent_parser_formal_indonesian()
    asyncio.run(test_ai_assistant_rbac_live_postgres())
    print("ALL_AI_ASSISTANT_RBAC_TESTS_PASS")
