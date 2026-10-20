from fastapi import APIRouter

from app.api.v1 import auth, health, super_admin

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(super_admin.router)
