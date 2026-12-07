
"""Verifica la disponibilidad de Flask después del despliegue."""

import json
import os
import sys
import time
from urllib.error import HTTPError, URLError
from urllib.request import urlopen


# Permite verificar Flask localmente o desde GitHub Actions.
BASE_URL = os.getenv(
    "FLASK_BASE_URL", "http://127.0.0.1:5000"
).rstrip("/")

URL_SALUD = f"{BASE_URL}/salud"

RESPUESTA_ESPERADA = {
    "estado": "ok",
    "servicio": "Flask"
}


def verificar_flask():
    """Comprueba el código HTTP y el JSON recibido."""

    for intento in range(1, 11):
        try:
            with urlopen(URL_SALUD, timeout=5) as respuesta:
                codigo_http = respuesta.status
                contenido = json.load(respuesta)

            if codigo_http != 200:
                raise ValueError(
                    f"Código HTTP inesperado: {codigo_http}"
                )

            if contenido != RESPUESTA_ESPERADA:
                raise ValueError(
                    f"Respuesta JSON inesperada: {contenido}"
                )

            print(f"OK: Flask respondió HTTP 200 en {URL_SALUD}")
            print(f"Respuesta: {contenido}")
            return 0

        except (HTTPError, URLError, TimeoutError, ConnectionError, ValueError) as error:
            print(
                f"Intento {intento}/10: "
                f"Flask aún no está listo ({error})"
            )

            if intento < 10:
                time.sleep(2)

    print("ERROR: no se pudo verificar el servicio Flask.")
    return 1


if __name__ == "__main__":
    sys.exit(verificar_flask())
