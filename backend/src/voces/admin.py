"""Cambio del rol de una cuenta desde el servidor.

`PYTHONPATH=src python -m voces.admin <email> [admin|curator|contributor]` (admin
por defecto) cambia el rol de una cuenta que ya existe.
"""

import sys

from sqlalchemy import text
from sqlalchemy.orm import Session

from voces.db import session_scope

ROLES = ("admin", "curator", "contributor")


def set_role(session: Session, email: str, role: str) -> bool:
    """Devuelve False si no hay ninguna cuenta con ese correo."""
    result = session.execute(
        text("UPDATE users SET role = :role WHERE email = :email"),
        {"role": role, "email": email.strip().lower()},
    )
    session.commit()
    return result.rowcount > 0


def main(args: list[str]) -> int:
    if len(args) not in (1, 2) or (len(args) == 2 and args[1] not in ROLES):
        print(f"Uso: python -m voces.admin <email> [{'|'.join(ROLES)}]", file=sys.stderr)
        return 2
    email = args[0].strip().lower()
    role = args[1] if len(args) == 2 else "admin"
    with session_scope() as session:
        found = set_role(session, email, role)
    if not found:
        print(f"No existe ninguna cuenta con el correo {email}.", file=sys.stderr)
        return 1
    print(f"La cuenta {email} ahora tiene el rol {role}.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
