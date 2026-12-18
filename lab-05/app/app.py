"""
Marsik's spaceship shop, now with more than one of it.

Lab 4 ran this somewhere. Lab 5 runs it TWICE, in two environments, from one
image, and the only difference between the two is what the environment handed
it. So this file's job is to make that difference visible:

    /health    nothing            is the process alive
    /ready     THE CONFIGURATION  a hash of what this copy was started with
    /whoami    WHICH COPY         the hostname answering
    /version   WHICH BYTES        the digest this image was deployed as
    /visits    OUR state          a counter, in this environment's own database
    /cats      the shop           the catalogue, with this environment's greeting
    /metrics   HOW IT IS DOING    requests by route and status, errors, latency
    /error     A 500 ON PURPOSE  so the error counter is seen to move

Nothing here reads a file to decide how to behave and nothing here knows the
name of a machine. Everything comes from the environment, which is the whole
reason one image can be two environments.

Do not change this file in lab 5. Lab 6 changes it, and that is lab 6.
"""
import hashlib
import json
import logging
import os
import socket
import time
import uuid
from pathlib import Path

import flask.cli
from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from werkzeug.exceptions import HTTPException

app = Flask(__name__)

logging.getLogger("werkzeug").disabled = True
flask.cli.show_server_banner = lambda *args, **kwargs: None

# ── what the environment decides ─────────────────────────────────────────────
# The name of the environment. Deliberately NOT part of the configuration hash
# below: a name is not a configuration. Two environments that differ only by
# their name are one environment wearing two labels, and the hash is what says
# so.
APP_ENV = os.environ.get("APP_ENV", "local")

# Three ordinary settings. These are the kind of thing an environment VARIABLE
# holds: not secret, and different per environment on purpose.
LOG_LEVEL = os.environ.get("LOG_LEVEL", "info")
CAT_GREETING = os.environ.get("CAT_GREETING", "meow")
CATS_PER_PAGE = int(os.environ.get("CATS_PER_PAGE", "3"))

# Two credentials. These are the kind of thing an environment SECRET holds, and
# neither is ever printed: what is printed is a fingerprint, which is enough to
# prove two environments hold different values and useless to anyone who reads
# it.
APP_SECRET = os.environ.get("APP_SECRET", "")
DATABASE_URL = os.environ.get("DATABASE_URL", "")

# Baked in at build time (--build-arg), not set at run time. A version that can
# be changed without rebuilding is not telling you which code is running.
GIT_SHA = os.environ.get("GIT_SHA", "unknown")
# Set by the deployment, because the image cannot know its own digest: the
# digest is of the image, so it exists only after the build finished.
IMAGE_DIGEST = os.environ.get("IMAGE_DIGEST", "unknown")

DB_RETRIES = int(os.environ.get("DB_RETRIES", "30"))
COUNTER_FILE = Path(os.environ.get("COUNTER_FILE", "/tmp/visits.txt"))

CATALOGUE = [
    {"sku": "cat-001", "name": "Marsik", "price": 42.0},
    {"sku": "cat-002", "name": "Sirko", "price": 37.5},
    {"sku": "cat-003", "name": "Barsik", "price": 55.0},
    {"sku": "cat-004", "name": "Murchyk", "price": 29.0},
    {"sku": "cat-005", "name": "Lapka", "price": 61.0},
]


def fingerprint(value):
    """A value you can compare and cannot read back.

    sha256 of the value, first twelve hex characters, and an empty value is
    reported as empty rather than as the hash of nothing — otherwise every
    environment that forgot the secret would agree with every other one.
    """
    if not value:
        return "unset"
    return hashlib.sha256(value.encode()).hexdigest()[:12]


def config_hash():
    """What this copy was configured with, as one comparable number.

    The point of this function is the SET it hashes. APP_ENV is not in it, and
    neither is anything the machine decided — the hostname, the port, the
    container id. What is in it is exactly what an environment supplied, with
    secrets entering as fingerprints so this can be served to anybody.

    Two environments with the same hash were configured identically, whatever
    their names say.
    """
    material = {
        "log_level": LOG_LEVEL,
        "cat_greeting": CAT_GREETING,
        "cats_per_page": CATS_PER_PAGE,
        "app_secret": fingerprint(APP_SECRET),
        "database": fingerprint(DATABASE_URL),
    }
    blob = json.dumps(material, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(blob.encode()).hexdigest()[:16]


# ── storage ──────────────────────────────────────────────────────────────────
def _db():
    import psycopg

    return psycopg.connect(DATABASE_URL, connect_timeout=3)


def init_db():
    """The database is a separate container and starts at its own pace."""
    for attempt in range(1, DB_RETRIES + 1):
        try:
            with _db() as conn:
                conn.execute(
                    "CREATE TABLE IF NOT EXISTS visits ("
                    "  id serial PRIMARY KEY, at timestamptz DEFAULT now())"
                )
            log("info", "db ready", attempts=attempt)
            return True
        except Exception as exc:  # noqa: BLE001 — any driver error means "not yet"
            log("warning", "db not ready", attempt=attempt, of=DB_RETRIES, error=str(exc)[:200])
            time.sleep(1)
    log("error", "giving up on the database, /visits will answer 503")
    return False


def bump_db():
    with _db() as conn:
        conn.execute("INSERT INTO visits DEFAULT VALUES")
        return conn.execute("SELECT count(*) FROM visits").fetchone()[0]


def bump_file():
    COUNTER_FILE.parent.mkdir(parents=True, exist_ok=True)
    n = int(COUNTER_FILE.read_text().strip() or 0) if COUNTER_FILE.exists() else 0
    n += 1
    COUNTER_FILE.write_text(str(n))
    return n

LEVELS = {"debug": 10, "info": 20, "warning": 30, "error": 40}


def log(level, msg, **kw):
    if LEVELS.get(level, 20) < LEVELS.get(LOG_LEVEL, 20):
        return
    line = {"ts": round(time.time(), 3), "level": level, "msg": msg, "env": APP_ENV}
    rid = g.get("request_id") if g else None
    if rid:
        line["request_id"] = rid
    line.update(kw)
    print(json.dumps(line), flush=True)


REQUESTS = Counter("app_requests", "Requests served.", ["route", "status"])
ERRORS = Counter("app_errors", "Requests that answered 5xx.", ["route"])
LATENCY = Histogram(
    "app_request_seconds",
    "Request latency.",
    ["route"],
    buckets=[0.0005, 0.001, 0.0025, 0.005, 0.01, 0.05, 0.1, 0.5, 1.0, 3.5]
)


def route_label():
    return request.url_rule.rule if request.url_rule else "unmatched"


@app.before_request
def start_request():
    g.request_id = (request.headers.get("X-Request-ID") or uuid.uuid4().hex)[:64]
    g.start = time.perf_counter()


@app.after_request
def finish_request(response):
    response.headers["X-Request-ID"] = g.request_id
    route = route_label()
    if route == "/metrics":
        return response
    took = time.perf_counter() - g.start
    status = response.status_code
    REQUESTS.labels(route=route, status=str(status)).inc()
    LATENCY.labels(route=route).observe(took)
    if status >= 500:
        ERRORS.labels(route=route).inc()
    log("error" if status >= 500 else "info", "request finished",
        method=request.method, route=route, status=status, seconds=round(took, 4))
    return response


@app.errorhandler(Exception)
def unhandled(exc):
    if isinstance(exc, HTTPException):
        return exc
    log("error", "unhandled exception", error=type(exc).__name__, detail=str(exc)[:200])
    return jsonify(error="internal error", request_id=g.get("request_id")), 500


# ── routes ───────────────────────────────────────────────────────────────────
@app.get("/health")
def health():
    """Liveness. Says nothing about the database, on purpose."""
    return "ok\n"


@app.get("/ready")
def ready():
    """Readiness, and the evidence that this environment is its own environment.

    `config` is the hash; `secret` and `database` are fingerprints. Nothing here
    is a secret, and all of it is comparable between two running copies.
    """
    body = {
        "env": APP_ENV,
        "config": config_hash(),
        "greeting": CAT_GREETING,
        "log_level": LOG_LEVEL,
        "cats_per_page": CATS_PER_PAGE,
        "secret": fingerprint(APP_SECRET),
        "database": fingerprint(DATABASE_URL),
        "store": "postgres" if DATABASE_URL else "file",
    }
    try:
        if DATABASE_URL:
            with _db() as conn:
                conn.execute("SELECT 1")
        return jsonify(ready=True, **body)
    except Exception as exc:  # noqa: BLE001
        return jsonify(ready=False, error=str(exc)[:200], **body), 503


@app.get("/whoami")
def whoami():
    """Which copy answered. With one replica this is noise; with two it is the lesson."""
    return jsonify(
        host=socket.gethostname(),
        env=APP_ENV,
        instance=os.environ.get("INSTANCE_ID", socket.gethostname()),
        forwarded_for=request.headers.get("X-Forwarded-For"),
        request_id=request.headers.get("X-Request-ID"),
    )


@app.get("/version")
def version():
    """Which bytes are running. The promotion check reads this."""
    return jsonify(sha=GIT_SHA, digest=IMAGE_DIGEST, env=APP_ENV)


@app.get("/visits")
def visits():
    """This environment's own state, in this environment's own database."""
    try:
        n = bump_db() if DATABASE_URL else bump_file()
        return jsonify(visits=n, store="postgres" if DATABASE_URL else "file", env=APP_ENV)
    except Exception as exc:  # noqa: BLE001
        return jsonify(error=str(exc)[:200], store="postgres" if DATABASE_URL else "file"), 503


@app.get("/cats")
def cats():
    """The shop. Paged by a number the environment chose."""
    try:
        page = max(1, int(request.args.get("page", "1")))
    except ValueError:
        return jsonify(error="page must be a number"), 400
    start = (page - 1) * CATS_PER_PAGE
    return jsonify(
        greeting=CAT_GREETING,
        env=APP_ENV,
        page=page,
        per_page=CATS_PER_PAGE,
        total=len(CATALOGUE),
        cats=CATALOGUE[start : start + CATS_PER_PAGE],
    )

@app.get("/metrics")
def metrics():
    return Response(generate_latest(), content_type=CONTENT_TYPE_LATEST)


@app.get("/error")
def error():
    raise RuntimeError("Oh nooo, there is an error!!!")


if __name__ == "__main__":
    if DATABASE_URL:
        init_db()
    port = int(os.environ.get("PORT", "8080"))
    log("info", "catshop up", port=port, config=config_hash(),
        store="postgres" if DATABASE_URL else str(COUNTER_FILE))
    # Threaded, single process. One process is why a counter in memory is a
    # counter, which matters the moment lab 6 adds one.
    app.run(host="0.0.0.0", port=port, threaded=True)
