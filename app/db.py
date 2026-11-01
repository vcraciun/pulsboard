"""Acces PostgreSQL centralizat pentru API și worker."""

from __future__ import annotations

import os
from typing import Any

import psycopg
from psycopg.rows import dict_row


class TargetAlreadyExistsError(Exception):
    """Semnalat când URL-ul există deja în lista de ținte."""


def database_url() -> str:
    return os.environ.get(
        "DATABASE_URL",
        "postgresql://pulsboard:pulsboard_dev@localhost:5432/pulsboard",
    )


def connect() -> psycopg.Connection:
    return psycopg.connect(
        database_url(),
        connect_timeout=int(os.environ.get("DB_CONNECT_TIMEOUT_SECONDS", "5")),
        row_factory=dict_row,
    )


def init_db() -> None:
    """Creează schema minimală; operațiile sunt sigure la repornire."""
    with connect() as connection:
        with connection.cursor() as cursor:
            # Serializează inițializarea când web și worker pornesc simultan.
            cursor.execute("SELECT pg_advisory_xact_lock(88442119745001)")
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS targets (
                    id BIGSERIAL PRIMARY KEY,
                    name TEXT NOT NULL,
                    url TEXT NOT NULL UNIQUE,
                    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
                )
                """
            )
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS checks (
                    id BIGSERIAL PRIMARY KEY,
                    target_id BIGINT NOT NULL REFERENCES targets(id) ON DELETE CASCADE,
                    checked_at TIMESTAMPTZ NOT NULL DEFAULT now(),
                    ok BOOLEAN NOT NULL,
                    status_code INTEGER,
                    latency_ms DOUBLE PRECISION NOT NULL,
                    error TEXT
                )
                """
            )
            cursor.execute(
                """
                CREATE INDEX IF NOT EXISTS checks_target_checked_at_idx
                ON checks (target_id, checked_at DESC)
                """
            )


def check_ready() -> None:
    with connect() as connection:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()


def list_targets() -> list[dict[str, Any]]:
    with connect() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                "SELECT id, name, url, created_at FROM targets ORDER BY id"
            )
            return list(cursor.fetchall())


def get_target(target_id: int) -> dict[str, Any] | None:
    with connect() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                "SELECT id, name, url, created_at FROM targets WHERE id = %s",
                (target_id,),
            )
            return cursor.fetchone()


def create_target(name: str, url: str) -> dict[str, Any]:
    try:
        with connect() as connection:
            with connection.cursor() as cursor:
                cursor.execute(
                    """
                    INSERT INTO targets (name, url)
                    VALUES (%s, %s)
                    RETURNING id, name, url, created_at
                    """,
                    (name, url),
                )
                row = cursor.fetchone()
                if row is None:  # protecție pentru un driver/proxy neașteptat
                    raise RuntimeError("Inserarea țintei nu a returnat un rând")
                return row
    except psycopg.errors.UniqueViolation as error:
        raise TargetAlreadyExistsError("URL-ul este deja monitorizat") from error


def list_checks(target_id: int, limit: int = 50) -> list[dict[str, Any]]:
    with connect() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                SELECT id, target_id, checked_at, ok, status_code, latency_ms, error
                FROM checks
                WHERE target_id = %s
                ORDER BY checked_at DESC, id DESC
                LIMIT %s
                """,
                (target_id, limit),
            )
            return list(cursor.fetchall())


def insert_check(
    target_id: int,
    ok: bool,
    latency_ms: float,
    status_code: int | None = None,
    error: str | None = None,
) -> None:
    with connect() as connection:
        with connection.cursor() as cursor:
            cursor.execute(
                """
                INSERT INTO checks (target_id, ok, status_code, latency_ms, error)
                VALUES (%s, %s, %s, %s, %s)
                """,
                (target_id, ok, status_code, latency_ms, error),
            )
