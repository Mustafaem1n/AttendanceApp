from datetime import date, datetime, time

from sqlalchemy import (
    BigInteger,
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Identity,
    Index,
    SmallInteger,
    String,
    Time,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.user import User


class Term(Base):
    __tablename__ = "terms"
    __table_args__ = (
        # Aktif dönem tek tanedir (FR-20).
        Index("uq_terms_active", "is_active", unique=True, postgresql_where=text("is_active")),
        CheckConstraint("start_date < end_date", name="dates"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    name: Mapped[str] = mapped_column(String(100), unique=True)
    start_date: Mapped[date] = mapped_column(Date)
    end_date: Mapped[date] = mapped_column(Date)
    is_active: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")


class Course(Base):
    __tablename__ = "courses"
    __table_args__ = (
        # Aynı öğretmenin aynı koddaki şubeleri tek ders altında toplanır (FR-22).
        UniqueConstraint("term_id", "teacher_id", "code"),
        CheckConstraint("absence_limit >= 0", name="absence_limit"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    term_id: Mapped[int] = mapped_column(ForeignKey("terms.id", ondelete="RESTRICT"), index=True)
    teacher_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"), index=True)
    code: Mapped[str] = mapped_column(String(16), index=True)
    name: Mapped[str] = mapped_column(String(150))
    # Devamsızlık hakkı (oturum sayısı). NULL = sınır yok; devamsızlıklar yine sayılır.
    absence_limit: Mapped[int | None] = mapped_column(SmallInteger)
    # Kayıtlı olmayan öğrenci yoklama QR'ını okutunca derse otomatik kaydedilsin mi?
    qr_auto_enroll: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")
    is_archived: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    term: Mapped[Term] = relationship()
    teacher: Mapped[User] = relationship()
    sections: Mapped[list["Section"]] = relationship(
        back_populates="course", order_by="Section.id", cascade="all, delete-orphan"
    )


class Section(Base):
    """Şube. `name` boşsa ders şubesizdir."""

    __tablename__ = "sections"
    __table_args__ = (
        # Aynı derste aynı adlı iki aktif şube olamaz (NULL = şubesiz de tek olur).
        Index(
            "uq_sections_active_name",
            "course_id",
            text("coalesce(name, '')"),
            unique=True,
            postgresql_where=text("NOT is_archived"),
        ),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    course_id: Mapped[int] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"), index=True)
    name: Mapped[str | None] = mapped_column(String(20))
    classroom: Mapped[str | None] = mapped_column(String(50))
    is_archived: Mapped[bool] = mapped_column(Boolean, default=False, server_default="false")

    course: Mapped[Course] = relationship(back_populates="sections")
    slots: Mapped[list["ScheduleSlot"]] = relationship(
        back_populates="section",
        order_by="(ScheduleSlot.weekday, ScheduleSlot.start_time)",
        cascade="all, delete-orphan",
    )


class ScheduleSlot(Base):
    __tablename__ = "schedule_slots"
    __table_args__ = (
        CheckConstraint("weekday BETWEEN 0 AND 6", name="weekday"),
        CheckConstraint("start_time < end_time", name="times"),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    section_id: Mapped[int] = mapped_column(
        ForeignKey("sections.id", ondelete="CASCADE"), index=True
    )
    weekday: Mapped[int] = mapped_column(SmallInteger)  # 0 = Pazartesi
    start_time: Mapped[time] = mapped_column(Time)
    end_time: Mapped[time] = mapped_column(Time)

    section: Mapped[Section] = relationship(back_populates="slots")


class Enrollment(Base):
    __tablename__ = "enrollments"
    __table_args__ = (
        # Bir öğrenci bir derste yalnızca bir şubeye kayıtlı olabilir (FR-32).
        Index(
            "uq_enrollments_active_course",
            "student_id",
            "course_id",
            unique=True,
            postgresql_where=text("left_at IS NULL"),
        ),
    )

    id: Mapped[int] = mapped_column(BigInteger, Identity(), primary_key=True)
    student_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    section_id: Mapped[int] = mapped_column(
        ForeignKey("sections.id", ondelete="CASCADE"), index=True
    )
    # Denormalize: "bir derste tek şube" kuralı için.
    course_id: Mapped[int] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"), index=True)
    enrolled_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    left_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    student: Mapped[User] = relationship()
    section: Mapped[Section] = relationship()


__all__ = ["Course", "Enrollment", "ScheduleSlot", "Section", "Term"]
