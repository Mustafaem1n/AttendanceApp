from fastapi import APIRouter

from app.api.v1 import (
    admin,
    attendance,
    auth,
    courses,
    devices,
    export,
    health,
    me,
    student,
    super_admin,
    terms,
    ws,
)

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(me.router)
api_router.include_router(devices.router)
api_router.include_router(terms.router)
api_router.include_router(courses.router)
api_router.include_router(student.router)
api_router.include_router(attendance.router)
api_router.include_router(ws.router)
api_router.include_router(admin.router)
api_router.include_router(export.router)
api_router.include_router(super_admin.router)
