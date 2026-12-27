"""Pydantic schemas for customers, orders, and garments.

Preserves exact camelCase keys used by both React (src/types/tailor.ts) and
Flutter (flutter_app/lib/models/*.dart) and normalizes samplePhotoUrl vs
samplePhotoPathOrUrl transparently.
"""

from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

OrderCategory = Literal["new_stitching", "alteration"]
OrderStatus = Literal["pending", "completed"]


class GarmentMeasurements(BaseModel):
    # Upper-body measurements
    chest: str = ""
    waist: str = ""
    length: str = ""
    sleeve: str = ""
    # Bottom-wear measurements (optional for backwards compatibility)
    hip: str = ""
    bottomLength: str = ""
    thigh: str = ""
    knee: str = ""
    ankle: str = ""
    inseam: str = ""


class GarmentItem(BaseModel):
    id: str
    garmentTypeAndModel: str
    useSampleGarment: bool = False
    samplePhotoUrl: Optional[str] = None
    measurements: GarmentMeasurements = Field(default_factory=GarmentMeasurements)
    price: float = 0.0
    alterationType: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def _normalize_photo_key(cls, values: object) -> object:
        if isinstance(values, dict):
            data = dict(values)
            legacy_photo = data.pop("samplePhotoPathOrUrl", None)
            if data.get("samplePhotoUrl") is None and legacy_photo is not None:
                data["samplePhotoUrl"] = legacy_photo
            return data
        return values


class FamilyMemberProfile(BaseModel):
    memberId: str
    name: str
    relationLabel: str = "కుటుంబ సభ్యుడు"
    savedGarments: List[GarmentItem] = Field(default_factory=list)


class CustomerModel(BaseModel):
    phone: str
    primaryContactName: str
    familyMembers: List[FamilyMemberProfile] = Field(default_factory=list)
    updatedAt: str

    @field_validator("phone")
    @classmethod
    def _validate_phone(cls, value: str) -> str:
        digits = "".join(ch for ch in value if ch.isdigit())
        if len(digits) != 10:
            raise ValueError("Phone number must contain exactly 10 digits.")
        return digits


class OrderModel(BaseModel):
    id: str
    phone: str
    familyMemberId: str
    customerName: str
    category: OrderCategory = "new_stitching"
    garments: List[GarmentItem] = Field(default_factory=list)
    createdAt: str
    deadlineDate: str
    completedAt: Optional[str] = None
    pickedUpAt: Optional[str] = None
    status: OrderStatus = "pending"
    paidAmount: float = Field(default=0.0, ge=0.0)

    @field_validator("phone")
    @classmethod
    def _validate_phone(cls, value: str) -> str:
        digits = "".join(ch for ch in value if ch.isdigit())
        if len(digits) != 10:
            raise ValueError("Phone number must contain exactly 10 digits.")
        return digits

    @field_validator("category", mode="before")
    @classmethod
    def _normalize_category(cls, value: object) -> str:
        if value in ("alteration", "OrderCategory.alteration"):
            return "alteration"
        return "new_stitching"

    @field_validator("status", mode="before")
    @classmethod
    def _normalize_status(cls, value: object) -> str:
        if value in ("completed", "OrderStatus.completed"):
            return "completed"
        return "pending"


class SaveOrderRequest(BaseModel):
    order: OrderModel
    customer: Optional[CustomerModel] = None
    relationLabel: str = "కుటుంబ సభ్యుడు"


class TailorDataResponse(BaseModel):
    customers: List[CustomerModel]
    orders: List[OrderModel]


class WhatsAppNotificationResponse(BaseModel):
    message: str
    whatsappUrl: str


class StorageUploadResponse(BaseModel):
    bucket: str
    path: str
    url: str
