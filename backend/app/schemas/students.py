from pydantic import BaseModel

from app.schemas.absence import MyCourseAttendanceDetail
from app.schemas.common import StudentBrief
from app.schemas.devices import DeviceHistoryItem


class StudentDetail(BaseModel):
    student: StudentBrief
    is_active: bool
    # Aktif dönem; öğretmen yalnızca kendi derslerini görür
    courses: list[MyCourseAttendanceDetail]
    devices: list[DeviceHistoryItem]  # en yeni önce
