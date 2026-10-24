from pydantic import BaseModel


class UserBrief(BaseModel):
    id: int
    first_name: str
    last_name: str
    email: str


class StudentBrief(BaseModel):
    id: int
    first_name: str
    last_name: str
    student_no: str | None
    email: str
