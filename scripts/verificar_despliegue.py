"""Pruebas de despliegue del Gestor de Incidencias.

Comprueba, contra el despliegue ya levantado con Docker Compose, que la
aplicacion opere de principio a fin: crear una incidencia, verla en el
listado, cambiarle el estado, rechazar una peticion invalida y eliminarla.

Usa solo la biblioteca estandar para no instalar dependencias en el runner.

Variables de entorno:
    BASE_URL  Direccion del despliegue (por omision http://127.0.0.1:5000).
"""

import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request


BASE_URL = os.getenv("BASE_URL", "http://127.0.0.1:5000").rstrip("/")

SALUD_ESPERADA = {"estado": "ok", "servicio": "Flask"}

MARCA = f"Prueba de despliegue {int(time.time())}"

PATRON_IDS = re.compile(r"/incidencias/(\d+)/estado")


class SinRedirecciones(urllib.request.HTTPRedirectHandler):
    """Impide seguir los redirect, para poder comprobar el codigo 302."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


NAVEGADOR = urllib.request.build_opener(SinRedirecciones)


def peticion(metodo, ruta, datos=None):
    """Envia una peticion y devuelve (codigo, cuerpo) sin lanzar excepcion."""
    cuerpo = None
    if datos is not None:
        cuerpo = urllib.parse.urlencode(datos).encode("utf-8")

    solicitud = urllib.request.Request(f"{BASE_URL}{ruta}", data=cuerpo, method=metodo)
    if cuerpo is not None:
        solicitud.add_header("Content-Type", "application/x-www-form-urlencoded")

    try:
        with NAVEGADOR.open(solicitud, timeout=10) as respuesta:
            return respuesta.status, respuesta.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode("utf-8", "replace")


def esperar_servicio():
    """Espera a que /salud responda antes de empezar a comprobar."""
    for intento in range(1, 31):
        try:
            codigo, cuerpo = peticion("GET", "/salud")
            if codigo == 200 and json.loads(cuerpo) == SALUD_ESPERADA:
                return True, f"/salud respondio 200 con {SALUD_ESPERADA}"
            motivo = f"codigo {codigo}"
        except (urllib.error.URLError, TimeoutError, ConnectionError,
                json.JSONDecodeError) as error:
            motivo = str(error)

        print(f"Intento {intento}/30: el despliegue aun no responde ({motivo})")
        time.sleep(2)

    return False, "el servicio no respondio tras 30 intentos"


def ids_del_listado():
    """Devuelve los identificadores que muestra la interfaz y su HTML."""
    codigo, cuerpo = peticion("GET", "/")
    if codigo != 200:
        raise AssertionError(f"el listado respondio {codigo} en lugar de 200")
    return {int(i) for i in PATRON_IDS.findall(cuerpo)}, cuerpo


def main():
    resultados = []

    def registrar(nombre, exito, detalle):
        resultados.append({"prueba": nombre, "exito": exito, "detalle": detalle})
        print(f"[{'OK   ' if exito else 'FALLO'}] {nombre}: {detalle}")
        return exito

    exito, detalle = esperar_servicio()
    registrar("El servicio Flask responde en /salud", exito, detalle)
    if not exito:
        return informe(resultados)

    try:
        ids_iniciales, cuerpo = ids_del_listado()
        registrar(
            "La interfaz principal carga leyendo PostgreSQL",
            "Gestor de Incidencias" in cuerpo or "incidencia" in cuerpo.lower(),
            f"/ respondio 200 con {len(ids_iniciales)} incidencias en el listado",
        )

        codigo, _ = peticion("POST", "/incidencias", {
            "titulo": MARCA,
            "descripcion": "Incidencia creada por las pruebas de despliegue",
            "prioridad": "Alta",
        })
        registrar("Crear una incidencia redirige al listado",
                  codigo == 302, f"POST /incidencias respondio {codigo}")

        # El identificador se deduce comparando el listado antes y despues, en
        # lugar de suponer que sera 1, para que la prueba sirva igual si la
        # base ya tiene datos.
        ids_tras_crear, cuerpo = ids_del_listado()
        nuevos = ids_tras_crear - ids_iniciales
        registrar("La incidencia creada aparece en el listado",
                  len(nuevos) == 1 and MARCA in cuerpo,
                  f"identificadores nuevos: {sorted(nuevos) or 'ninguno'}")
        if len(nuevos) != 1:
            return informe(resultados)
        identificador = nuevos.pop()

        codigo, _ = peticion("POST", f"/incidencias/{identificador}/estado",
                             {"estado": "Resuelta"})
        _, cuerpo = ids_del_listado()
        registrar("Cambiar el estado se refleja en la interfaz",
                  codigo == 302 and "Resuelta" in cuerpo,
                  f"POST .../estado respondio {codigo} y el listado muestra 'Resuelta'")

        codigo, _ = peticion("POST", "/incidencias", {
            "titulo": "Prioridad invalida",
            "descripcion": "No deberia guardarse",
            "prioridad": "Urgentisima",
        })
        registrar("El despliegue rechaza una prioridad invalida",
                  codigo == 400, f"POST /incidencias respondio {codigo} (se esperaba 400)")

        codigo, _ = peticion("POST", f"/incidencias/{identificador}/eliminar")
        ids_finales, cuerpo = ids_del_listado()
        registrar("Eliminar la incidencia la retira del listado",
                  codigo == 302 and identificador not in ids_finales and MARCA not in cuerpo,
                  f"POST .../eliminar respondio {codigo} y el identificador "
                  f"{identificador} ya no aparece")

    except (AssertionError, urllib.error.URLError, TimeoutError,
            ConnectionError) as error:
        registrar("Ejecucion completa de las pruebas", False, f"interrumpida: {error}")

    return informe(resultados)


def informe(resultados):
    """Escribe los resultados en JSON y en una tabla Markdown."""
    superadas = sum(1 for r in resultados if r["exito"])
    total = len(resultados)

    with open("resultados-despliegue.json", "w", encoding="utf-8") as archivo:
        json.dump(
            {
                "base_url": BASE_URL,
                "pruebas": resultados,
                "superadas": superadas,
                "total": total,
                "resultado": "correcto" if superadas == total else "con fallos",
            },
            archivo,
            ensure_ascii=False,
            indent=2,
        )

    with open("resultados-despliegue.md", "w", encoding="utf-8") as archivo:
        archivo.write("| Comprobacion | Resultado | Detalle |\n")
        archivo.write("| --- | --- | --- |\n")
        for r in resultados:
            marca = "correcto" if r["exito"] else "fallo"
            archivo.write(f"| {r['prueba']} | {marca} | {r['detalle']} |\n")
        archivo.write(f"\n**{superadas} de {total} comprobaciones superadas.**\n")

    print(f"\n{superadas}/{total} comprobaciones superadas.")
    return 0 if superadas == total and total > 0 else 1


if __name__ == "__main__":
    sys.exit(main())
