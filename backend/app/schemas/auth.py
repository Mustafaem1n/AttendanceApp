from typing import Annotated

from pydantic import AfterValidator, BaseModel, EmailStr, Field, StringConstraints

from app.models import Platform, UserRole

Name = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
Password = Annotated[str, Field(min_length=8, max_length=128)]
StudentNo = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=3, max_length=32, pattern=r"^\w+$")
]
LowerEmail = Annotated[EmailStr, AfterValidator(str.lower)]


class DeviceInfo(BaseModel):
    install_id: Annotated[
        str, StringConstraints(strip_whitespace=True, min_length=8, max_length=64)
    ]
    hardware_id: Annotated[str | None, Field(max_length=128)] = None
    platform: Platform
    model: Annotated[str | None, Field(max_length=100)] = None


class RegisterRequest(BaseModel):
    first_name: Name
    last_name: Name
    student_no: StudentNo
    email: LowerEmail
    password: Password


class LoginRequest(DeviceInfo):
    identifier: Annotated[
        str, StringConstraints(strip_whitespace=True, min_length=1, max_length=254)
    ]
    password: Annotated[str, Field(min_length=1, max_length=128)]


class RefreshRequest(BaseModel):
    refresh_token: str


class LogoutRequest(BaseModel):
    refresh_token: str
    # Çıkış yapan cihaz artık bildirim almasın
    fcm_token: str | None = None


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"  # noqa: S105


class DeviceOut(BaseModel):
    id: int
    platform: Platform
    model: str | None


class UserOut(BaseModel):
    id: int
    role: UserRole
    first_name: str
    last_name: str
    email: str
    student_no: str | None
    locale: str


class AdminUserOut(UserOut):
    """Yönetim listelerinde: hesabın durumu da görünür."""

    is_active: bool


class SetActiveRequest(BaseModel):
    is_active: bool


class TemporaryPassword(BaseModel):
    """Bir kez gösterilir; kullanıcı giriş yapınca Profil'den değiştirmeli."""

    temporary_password: str


class LoginResponse(TokenPair):
    user: UserOut


class MeResponse(UserOut):
    device: DeviceOut | None = None


class CreateTeacherRequest(BaseModel):
    first_name: Name
    last_name: Name
    email: LowerEmail
    password: Password


class PasswordChange(BaseModel):
    current_password: Annotated[str, Field(min_length=1, max_length=128)]
    new_password: Password


class EmailChange(BaseModel):
    current_password: Annotated[str, Field(min_length=1, max_length=128)]
    email: LowerEmail
