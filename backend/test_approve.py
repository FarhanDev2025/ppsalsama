import asyncio
import httpx
from app.main import app
from app.core.security import allow_admin

app.dependency_overrides[allow_admin] = lambda: {'sub': '1', 'role': 'admin'}

async def run():
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url='http://test') as c:
        r_stats = await c.get('/api/v1/dashboard/stats')
        print('DASHBOARD STATS:', r_stats.status_code, r_stats.json())
        
        r_santri = await c.get('/api/v1/santri/')
        print('SANTRI LIST:', r_santri.status_code, len(r_santri.json().get('items', [])) if isinstance(r_santri.json(), dict) else r_santri.json())

asyncio.run(run())
