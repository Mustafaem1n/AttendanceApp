"""Yük testi (Faz 8): 300 öğrencinin aynı anda QR okutması.

Hazırlık (boş veya demo veritabanında):

    uv run python -m app.cli seed-demo --students 300
    uv run uvicorn app.main:app --port 8000

Çalıştırma:

    uv run --group load locust -f loadtest/locustfile.py --host http://localhost:8000 \\
        --headless --users 300 --spawn-rate 300 --run-time 60s

Test başında demo öğretmeni DEMO101 için yoklama açar; her sanal öğrenci kendi cihazıyla
giriş yapar, aynı anda (bariyer) QR'ı okutur ve durur. Ölçülen asıl uç: POST /attendance/scan.
"""

import base64
import hashlib
import hmac
import os
import time
import uuid
from itertools import count
from typing import Any

import gevent
import requests
from gevent.event import Event
from locust import HttpUser, events, task
from locust.env import Environment
from locust.exception import StopUser

API = "/api/v1"
PASSWORD = os.environ.get("DEMO_PASSWORD", "demo1234")
TEACHER = os.environ.get("DEMO_TEACHER", "ogretmen@demo.edu.tr")
STUDENTS = int(os.environ.get("STUDENTS", "300"))

_numbers = count(1)
_session: dict[str, Any] = {}
_all_logged_in = Event()
_login_attempts = 0


def qr_payload(secret: bytes, session_id: int, unix_time: float) -> str:
    """Öğretmen cihazındaki üretimle aynı (PLAN.md §5.1)."""
    period = int(unix_time // 10)
    sig = hmac.new(secret, f"{session_id}:{period}".encode(), hashlib.sha256).digest()[:16]
    return f"YKL1|{session_id}|{period}|{base64.urlsafe_b64encode(sig).decode().rstrip('=')}"


@events.test_start.add_listener
def open_session(environment: Environment, **_: Any) -> None:
    host = environment.host
    r = requests.post(
        f"{host}{API}/auth/login",
        json={
            "identifier": TEACHER,
            "password": PASSWORD,
            "install_id": f"loadtest-teacher-{uuid.uuid4()}",
            "platform": "web",
        },
        timeout=30,
    )
    r.raise_for_status()
    headers = {"Authorization": f"Bearer {r.json()['access_token']}"}
    course = next(
        c
        for c in requests.get(f"{host}{API}/admin/courses", headers=headers, timeout=30).json()
        if c["code"] == "DEMO101"
    )
    section_id = course["sections"][0]["id"]
    body = {"section_id": section_id, "duration_min": 15}
    r = requests.post(f"{host}{API}/admin/sessions", json=body, headers=headers, timeout=30)
    if r.status_code == 409:  # önceki koşudan açık kalmış: kapatıp yeniden aç
        old = r.json()["error"]["details"]["session_id"]
        requests.post(f"{host}{API}/admin/sessions/{old}/close", headers=headers, timeout=30)
        r = requests.post(f"{host}{API}/admin/sessions", json=body, headers=headers, timeout=30)
    r.raise_for_status()
    session = r.json()
    _session.update(
        id=session["id"],
        secret=base64.urlsafe_b64decode(session["session_secret"]),
        headers=headers,
        host=host,
    )


@events.test_stop.add_listener
def close_session(**_: Any) -> None:
    if _session:
        r = requests.post(
            f"{_session['host']}{API}/admin/sessions/{_session['id']}/close",
            headers=_session["headers"],
            timeout=30,
        )
        if r.ok:
            d = r.json()
            print(f"\nYoklama kapandı: {d['present_count']}/{d['total_count']} katıldı")


class Student(HttpUser):
    # Her öğrenci bir kez okutur; bekleme yok.
    wait_time = staticmethod(lambda: 0)  # type: ignore[assignment]

    def on_start(self) -> None:
        n = next(_numbers)
        try:
            self._login(n)
        finally:
            # Bariyer: başarılı ya da değil, herkes denediğinde okutmalar başlar.
            global _login_attempts
            _login_attempts += 1
            if _login_attempts >= min(STUDENTS, self.environment.parsed_options.num_users):
                _all_logged_in.set()

    def _login(self, n: int) -> None:
        # Sabit: ilk koşuda cihaz bağlanır, sonraki koşularda aynı "telefon" kullanılır.
        install_id = f"loadtest-install-{n:04d}"
        r = self.client.post(
            f"{API}/auth/login",
            json={
                "identifier": f"DEMO{n:04d}",
                "password": PASSWORD,
                "install_id": install_id,
                "platform": "android",
            },
            name="/auth/login",
        )
        if r.status_code != 200:
            raise StopUser
        self.headers = {
            "Authorization": f"Bearer {r.json()['access_token']}",
            "X-Install-Id": install_id,
        }

    @task
    def scan(self) -> None:
        # Bariyer: herkes giriş yapınca aynı anda okutulur (sınıfta QR göründüğü an).
        _all_logged_in.wait(timeout=120)
        gevent.sleep(0)
        payload = qr_payload(_session["secret"], _session["id"], time.time())
        with self.client.post(
            f"{API}/attendance/scan",
            json={"qr_payload": payload},
            headers=self.headers,
            name="/attendance/scan",
            catch_response=True,
        ) as r:
            if r.status_code != 200:
                r.failure(f"{r.status_code} {r.text[:120]}")
        raise StopUser
