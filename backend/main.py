"""
Pesantren AI System - Root FastAPI Entry Point Delegator
Memungkinkan eksekusi langsung via:
  uvicorn main:app --host 0.0.0.0 --port 8000 --reload
maupun
  uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
"""
from app.main import app

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)

