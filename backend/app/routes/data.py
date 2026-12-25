"""Authenticated Supabase database routes for customers and orders."""

from __future__ import annotations

from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query

from app.config import Settings, get_settings
from app.database.supabase_client import create_user_supabase_client, get_current_user
from app.models.auth import AuthenticatedUser
from app.models.tailor import (
    CustomerModel,
    OrderModel,
    SaveOrderRequest,
    TailorDataResponse,
)
from app.services.supabase_service import SupabaseRepository

router = APIRouter(prefix="/api", tags=["supabase-data"])


def get_repository(
    user: AuthenticatedUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> SupabaseRepository:
    client = create_user_supabase_client(user.access_token, settings=settings)
    return SupabaseRepository(client=client, owner_id=user.id, settings=settings)


@router.get("/data", response_model=TailorDataResponse)
def load_data(repo: SupabaseRepository = Depends(get_repository)) -> TailorDataResponse:
    """Load all customers and orders owned by the authenticated user."""
    try:
        return repo.load_tailor_data()
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.get("/customers", response_model=List[CustomerModel])
def list_customers(
    q: Optional[str] = Query(default=None, description="Search by phone or name"),
    repo: SupabaseRepository = Depends(get_repository),
) -> List[CustomerModel]:
    try:
        return repo.list_customers(search=q)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.get("/customers/{phone}", response_model=CustomerModel)
def get_customer(
    phone: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> CustomerModel:
    customer = repo.get_customer(phone)
    if customer is None:
        raise HTTPException(status_code=404, detail="Customer not found.")
    return customer


@router.put("/customers/{phone}", response_model=CustomerModel)
def upsert_customer(
    phone: str,
    customer: CustomerModel,
    repo: SupabaseRepository = Depends(get_repository),
) -> CustomerModel:
    normalized = "".join(ch for ch in phone if ch.isdigit())
    if normalized != customer.phone:
        raise HTTPException(
            status_code=400,
            detail="Path phone number does not match request body phone.",
        )
    try:
        return repo.save_customer(customer)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.delete("/customers/{phone}")
def delete_customer(
    phone: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> dict[str, bool]:
    deleted = repo.delete_customer(phone)
    if not deleted:
        raise HTTPException(status_code=404, detail="Customer not found.")
    return {"deleted": True}


@router.get("/orders", response_model=List[OrderModel])
def list_orders(
    status: Optional[str] = Query(default=None, pattern="^(pending|completed)$"),
    repo: SupabaseRepository = Depends(get_repository),
) -> List[OrderModel]:
    try:
        return repo.list_orders(status=status)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.get("/orders/{order_id}", response_model=OrderModel)
def get_order(
    order_id: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> OrderModel:
    order = repo.get_order(order_id)
    if order is None:
        raise HTTPException(status_code=404, detail="Order not found.")
    return order


@router.post("/orders", response_model=TailorDataResponse)
def create_or_update_order(
    payload: SaveOrderRequest,
    repo: SupabaseRepository = Depends(get_repository),
) -> TailorDataResponse:
    """Save an order and update/create its linked customer record."""
    try:
        return repo.save_order_and_customer(
            order=payload.order,
            customer=payload.customer,
            relation_label=payload.relationLabel,
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.put("/orders/{order_id}", response_model=OrderModel)
def update_order(
    order_id: str,
    order: OrderModel,
    repo: SupabaseRepository = Depends(get_repository),
) -> OrderModel:
    if order_id != order.id:
        raise HTTPException(
            status_code=400,
            detail="Path order_id does not match request body id.",
        )
    try:
        return repo.save_order(order)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.post("/orders/{order_id}/complete", response_model=OrderModel)
def complete_order(
    order_id: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> OrderModel:
    try:
        completed = repo.mark_order_completed(order_id)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    if completed is None:
        raise HTTPException(status_code=404, detail="ఎంచుకున్న ఆర్డర్ కనుగొనబడలేదు.")
    return completed


@router.post("/orders/{order_id}/pickup", response_model=OrderModel)
def pickup_order(
    order_id: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> OrderModel:
    try:
        return repo.mark_order_picked_up(order_id)
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@router.delete("/orders/{order_id}")
def delete_order(
    order_id: str,
    repo: SupabaseRepository = Depends(get_repository),
) -> dict[str, bool]:
    deleted = repo.delete_order(order_id)
    if not deleted:
        raise HTTPException(status_code=404, detail="Order not found.")
    return {"deleted": True}
