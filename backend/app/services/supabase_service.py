"""Supabase repository & storage service.

Ported from src/services/supabaseRepository.ts and
flutter_app/lib/services/supabase_service.dart while strictly preserving the
existing Postgres schema and RLS (`owner_id = auth.uid()`).
"""

from __future__ import annotations

import re
import time
from datetime import date, datetime, timezone
from typing import Any, Dict, List, Optional

from supabase import Client

from app.config import Settings, get_settings
from app.models.tailor import (
    CustomerModel,
    FamilyMemberProfile,
    GarmentItem,
    OrderModel,
    StorageUploadResponse,
    TailorDataResponse,
)

ALLOWED_IMAGE_TYPES = {
    "image/jpeg": ".jpg",
    "image/jpg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
}


def _normalize_garment_dict(garment: Dict[str, Any]) -> Dict[str, Any]:
    data = dict(garment)
    legacy = data.pop("samplePhotoPathOrUrl", None)
    if data.get("samplePhotoUrl") is None and legacy is not None:
        data["samplePhotoUrl"] = legacy
    return data


def _row_to_order(row: Dict[str, Any]) -> OrderModel:
    garments_raw = row.get("garments") or []
    garments = [
        GarmentItem.model_validate(_normalize_garment_dict(g))
        for g in garments_raw
        if isinstance(g, dict)
    ]
    return OrderModel(
        id=str(row["id"]),
        phone=str(row["phone"]),
        familyMemberId=str(row["family_member_id"]),
        customerName=str(row["customer_name"]),
        category="alteration" if row.get("category") == "alteration" else "new_stitching",
        garments=garments,
        createdAt=str(row["created_at"]),
        deadlineDate=str(row["deadline_date"]),
        completedAt=str(row["completed_at"]) if row.get("completed_at") else None,
        pickedUpAt=str(row["picked_up_at"]) if row.get("picked_up_at") else None,
        status="completed" if row.get("status") == "completed" else "pending",
        paidAmount=float(row.get("paid_amount") or 0),
    )


def _order_to_row(order: OrderModel, owner_id: str) -> Dict[str, Any]:
    row: Dict[str, Any] = {
        "owner_id": owner_id,
        "id": order.id,
        "phone": order.phone,
        "family_member_id": order.familyMemberId,
        "customer_name": order.customerName,
        "category": order.category,
        "garments": [g.model_dump(exclude_none=True) for g in order.garments],
        "created_at": order.createdAt[:10],
        "deadline_date": order.deadlineDate[:10],
        "completed_at": order.completedAt[:10] if order.completedAt else None,
        "status": order.status,
        "paid_amount": order.paidAmount,
    }
    if order.pickedUpAt:
        row["picked_up_at"] = order.pickedUpAt[:10]
    return row


def _row_to_customer(row: Dict[str, Any]) -> CustomerModel:
    members_raw = row.get("family_members") or []
    members: List[FamilyMemberProfile] = []
    for member in members_raw:
        if not isinstance(member, dict):
            continue
        member_data = dict(member)
        saved_raw = member_data.get("savedGarments") or []
        member_data["savedGarments"] = [
            _normalize_garment_dict(g) for g in saved_raw if isinstance(g, dict)
        ]
        members.append(FamilyMemberProfile.model_validate(member_data))

    return CustomerModel(
        phone=str(row["phone"]),
        primaryContactName=str(row["primary_contact_name"]),
        familyMembers=members,
        updatedAt=str(row["updated_at"]),
    )


def _customer_to_row(customer: CustomerModel, owner_id: str) -> Dict[str, Any]:
    return {
        "owner_id": owner_id,
        "phone": customer.phone,
        "primary_contact_name": customer.primaryContactName,
        "family_members": [
            m.model_dump(exclude_none=True) for m in customer.familyMembers
        ],
        "updated_at": customer.updatedAt,
    }


def _sanitize_segment(value: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9_-]", "_", value.strip())
    return cleaned[:64] or "item"


class SupabaseRepository:
    """RLS-scoped repository operating on the authenticated user's data."""

    def __init__(
        self,
        client: Client,
        owner_id: str,
        settings: Optional[Settings] = None,
    ) -> None:
        self._client = client
        self._owner_id = owner_id
        self._settings = settings or get_settings()

    def load_tailor_data(self) -> TailorDataResponse:
        customers_res = (
            self._client.table("customers")
            .select("*")
            .eq("owner_id", self._owner_id)
            .execute()
        )
        orders_res = (
            self._client.table("orders")
            .select("*")
            .eq("owner_id", self._owner_id)
            .execute()
        )
        return TailorDataResponse(
            customers=[_row_to_customer(r) for r in (customers_res.data or [])],
            orders=[_row_to_order(r) for r in (orders_res.data or [])],
        )

    def list_customers(self, search: Optional[str] = None) -> List[CustomerModel]:
        res = (
            self._client.table("customers")
            .select("*")
            .eq("owner_id", self._owner_id)
            .execute()
        )
        customers = [_row_to_customer(r) for r in (res.data or [])]
        if not search or not search.strip():
            return customers
        q = search.strip().lower()
        return [
            c
            for c in customers
            if q in c.phone
            or q in c.primaryContactName.lower()
            or any(q in m.name.lower() for m in c.familyMembers)
        ]

    def get_customer(self, phone: str) -> Optional[CustomerModel]:
        digits = re.sub(r"\D", "", phone)[-10:]
        if len(digits) != 10:
            return None
        res = (
            self._client.table("customers")
            .select("*")
            .eq("owner_id", self._owner_id)
            .eq("phone", digits)
            .limit(1)
            .execute()
        )
        rows = res.data or []
        return _row_to_customer(rows[0]) if rows else None

    def save_customer(self, customer: CustomerModel) -> CustomerModel:
        row = _customer_to_row(customer, self._owner_id)
        self._client.table("customers").upsert(
            row, on_conflict="owner_id,phone"
        ).execute()
        return customer

    def delete_customer(self, phone: str) -> bool:
        digits = re.sub(r"\D", "", phone)[-10:]
        res = (
            self._client.table("customers")
            .delete()
            .eq("owner_id", self._owner_id)
            .eq("phone", digits)
            .execute()
        )
        return bool(res.data)

    def list_orders(self, status: Optional[str] = None) -> List[OrderModel]:
        query = (
            self._client.table("orders")
            .select("*")
            .eq("owner_id", self._owner_id)
        )
        if status in ("pending", "completed"):
            query = query.eq("status", status)
        res = query.order("deadline_date").execute()
        return [_row_to_order(r) for r in (res.data or [])]

    def get_order(self, order_id: str) -> Optional[OrderModel]:
        res = (
            self._client.table("orders")
            .select("*")
            .eq("owner_id", self._owner_id)
            .eq("id", order_id)
            .limit(1)
            .execute()
        )
        rows = res.data or []
        return _row_to_order(rows[0]) if rows else None

    def save_order(self, order: OrderModel) -> OrderModel:
        row = _order_to_row(order, self._owner_id)
        self._client.table("orders").upsert(
            row, on_conflict="owner_id,id"
        ).execute()
        return order

    def save_order_and_customer(
        self,
        order: OrderModel,
        customer: Optional[CustomerModel] = None,
        relation_label: str = "కుటుంబ సభ్యుడు",
    ) -> TailorDataResponse:
        """Upsert order and update/create matching customer family member record."""
        self.save_order(order)

        if customer is None:
            existing = self.get_customer(order.phone)
            members = list(existing.familyMembers) if existing else []
            updated_member = False
            for idx, member in enumerate(members):
                if member.memberId == order.familyMemberId:
                    members[idx] = FamilyMemberProfile(
                        memberId=member.memberId,
                        name=order.customerName,
                        relationLabel=member.relationLabel,
                        savedGarments=[*order.garments, *member.savedGarments],
                    )
                    updated_member = True
                    break
            if not updated_member:
                members.append(
                    FamilyMemberProfile(
                        memberId=order.familyMemberId,
                        name=order.customerName,
                        relationLabel=relation_label,
                        savedGarments=list(order.garments),
                    )
                )
            customer = CustomerModel(
                phone=order.phone,
                primaryContactName=(
                    existing.primaryContactName if existing else order.customerName
                ),
                familyMembers=members,
                updatedAt=datetime.now(timezone.utc).isoformat(),
            )

        self.save_customer(customer)
        return TailorDataResponse(customers=[customer], orders=[order])

    def mark_order_completed(self, order_id: str) -> Optional[OrderModel]:
        existing = self.get_order(order_id)
        if existing is None:
            return None
        completed = existing.model_copy(
            update={
                "status": "completed",
                "completedAt": date.today().isoformat(),
            }
        )
        return self.save_order(completed)

    def mark_order_picked_up(self, order_id: str) -> OrderModel:
        existing = self.get_order(order_id)
        if existing is None:
            raise LookupError("ఎంచుకున్న ఆర్డర్ కనుగొనబడలేదు.")
        if existing.status != "completed":
            raise ValueError(
                "కుట్టడం పూర్తయిన ఆర్డర్లనే తీసుకెళ్లినట్లు నమోదు చేయవచ్చు."
            )
        if existing.pickedUpAt:
            raise ValueError(
                "ఈ ఆర్డర్ ఇప్పటికే తీసుకెళ్లినట్లు నమోదు చేయబడింది."
            )
        picked_up = existing.model_copy(
            update={"pickedUpAt": date.today().isoformat()}
        )
        return self.save_order(picked_up)

    def delete_order(self, order_id: str) -> bool:
        res = (
            self._client.table("orders")
            .delete()
            .eq("owner_id", self._owner_id)
            .eq("id", order_id)
            .execute()
        )
        return bool(res.data)

    def upload_sample_photo(
        self,
        order_id: str,
        content: bytes,
        content_type: str,
    ) -> StorageUploadResponse:
        """Upload a garment sample photo to the configured Supabase Storage bucket."""
        normalized_type = (content_type or "").split(";", 1)[0].strip().lower()
        ext = ALLOWED_IMAGE_TYPES.get(normalized_type)
        if ext is None:
            raise ValueError(
                "Unsupported image type. Allowed types: JPEG, PNG, WebP."
            )
        if len(content) == 0:
            raise ValueError("Uploaded file is empty.")
        if len(content) > self._settings.max_upload_bytes:
            raise ValueError(
                f"File exceeds maximum allowed size of {self._settings.max_upload_bytes} bytes."
            )

        bucket = self._settings.supabase_storage_bucket
        safe_order = _sanitize_segment(order_id)
        storage_path = f"{self._owner_id}/{safe_order}/{int(time.time() * 1000)}{ext}"

        storage = self._client.storage.from_(bucket)
        storage.upload(
            path=storage_path,
            file=content,
            file_options={"content-type": normalized_type, "upsert": "true"},
        )
        url = storage.get_public_url(storage_path)
        return StorageUploadResponse(bucket=bucket, path=storage_path, url=url)
