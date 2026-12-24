import logging
import smtplib
import ssl
from email.message import EmailMessage
from typing import Annotated

from fastapi import Depends

from voces.config import Settings, get_settings

logger = logging.getLogger(__name__)


class Mailer:
    def __init__(self, settings: Settings) -> None:
        self.settings = settings

    @property
    def ready(self) -> bool:
        return bool(self.settings.smtp_host) or self.settings.voces_env != "production"

    def send(self, to: str, subject: str, body: str) -> None:
        settings = self.settings
        if not settings.smtp_host:
            # El cuerpo puede llevar códigos: en producción nunca va al log.
            if settings.voces_env == "production":
                raise RuntimeError("No hay servidor de correo configurado")
            logger.warning("Correo sin enviar para %s: %s\n%s", to, subject, body)
            return

        message = EmailMessage()
        message["From"] = settings.mail_from
        message["To"] = to
        message["Subject"] = subject
        message.set_content(body)

        context = ssl.create_default_context()
        if settings.smtp_port == 465:
            client = smtplib.SMTP_SSL(
                settings.smtp_host, settings.smtp_port, timeout=10, context=context
            )
        else:
            client = smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=10)

        with client as smtp:
            if settings.smtp_port != 465 and settings.smtp_starttls:
                smtp.starttls(context=context)
            if settings.smtp_user:
                smtp.login(settings.smtp_user, settings.smtp_password or "")
            smtp.send_message(message)


def get_mailer(settings: Annotated[Settings, Depends(get_settings)]) -> Mailer:
    return Mailer(settings)
