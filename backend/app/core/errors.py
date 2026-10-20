from typing import Any

from fastapi import FastAPI, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse


class AppError(Exception):
    """İstemcinin `code` alanına göre TR/EN mesaj gösterdiği iş hatası.

    Yanıt gövdesi: ``{"error": {"code": ..., "message": ..., "details": {...}}}``
    """

    def __init__(
        self,
        status_code: int,
        code: str,
        message: str = "",
        details: dict[str, Any] | None = None,
    ) -> None:
        super().__init__(code)
        self.status_code = status_code
        self.code = code
        self.message = message or code
        self.details = details


def unauthorized(code: str = "UNAUTHORIZED", message: str = "") -> AppError:
    return AppError(status.HTTP_401_UNAUTHORIZED, code, message)


def forbidden(code: str = "FORBIDDEN", message: str = "") -> AppError:
    return AppError(status.HTTP_403_FORBIDDEN, code, message)


def _body(code: str, message: str, details: Any = None) -> dict[str, Any]:
    error: dict[str, Any] = {"code": code, "message": message}
    if details is not None:
        error["details"] = details
    return {"error": error}


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError) -> JSONResponse:
        headers = {"WWW-Authenticate": "Bearer"} if exc.status_code == 401 else None
        return JSONResponse(
            _body(exc.code, exc.message, exc.details), exc.status_code, headers=headers
        )

    @app.exception_handler(RequestValidationError)
    async def _validation_error(_: Request, exc: RequestValidationError) -> JSONResponse:
        details = [
            {"field": ".".join(str(p) for p in err["loc"][1:]), "type": err["type"]}
            for err in exc.errors()
        ]
        return JSONResponse(
            _body("VALIDATION_ERROR", "Geçersiz istek", details),
            status.HTTP_422_UNPROCESSABLE_CONTENT,
        )
