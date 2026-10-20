from fastapi import APIRouter

from app.api.v1 import admin, auth, devices, health, super_admin

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(devices.router)
api_router.include_router(admin.router)
api_router.include_router(super_admin.router)
