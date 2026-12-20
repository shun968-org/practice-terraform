"""ALB から呼ばれ、Aurora DSQL に訪問記録を読み書きする API。

GET  /api/visits: 訪問回数を返す。
POST /api/visits: 訪問を 1 件記録し、訪問回数を返す。
"""

import json
import os
import ssl

import boto3
import pg8000.native

ENDPOINT = os.environ["DSQL_ENDPOINT"]
# AWS_REGION は Lambda のランタイムが自動で設定する環境変数である。
REGION = os.environ["AWS_REGION"]

dsql = boto3.client("dsql", region_name=REGION)

# テーブル作成は実行環境(コンテナ)ごとに 1 回だけ行う。
table_ready = False


def connect():
    # 実行ロールの認証情報で署名したトークンを、パスワードの代わりに渡す。
    token = dsql.generate_db_connect_admin_auth_token(ENDPOINT, REGION)
    return pg8000.native.Connection(
        user="admin",
        host=ENDPOINT,
        port=5432,
        database="postgres",
        password=token,
        ssl_context=ssl.create_default_context(),
    )


def ensure_table(conn):
    global table_ready
    if table_ready:
        return
    # DSQL は DDL と DML を同じトランザクションに混ぜられない。
    # pg8000.native は run() ごとに別のトランザクションになる。
    conn.run(
        "CREATE TABLE IF NOT EXISTS visits ("
        "id UUID PRIMARY KEY, visited_at TIMESTAMPTZ NOT NULL)"
    )
    table_ready = True


def response(status, body):
    # ALB が Lambda に期待する応答の形式である。
    return {
        "statusCode": status,
        "headers": {
            "Content-Type": "application/json",
            "Cache-Control": "no-store",
        },
        "body": json.dumps(body),
        "isBase64Encoded": False,
    }


def handler(event, context):
    method = event.get("httpMethod")
    path = event.get("path")

    if path != "/api/visits":
        return response(404, {"message": "not found", "path": path})
    if method not in ("GET", "POST"):
        return response(405, {"message": "method not allowed"})

    conn = connect()
    try:
        ensure_table(conn)
        if method == "POST":
            conn.run(
                "INSERT INTO visits (id, visited_at) "
                "VALUES (gen_random_uuid(), now())"
            )
        rows = conn.run("SELECT count(*), max(visited_at) FROM visits")
    finally:
        conn.close()

    count, last_visited_at = rows[0]
    return response(
        200,
        {
            "visit_count": count,
            "last_visited_at": (
                last_visited_at.isoformat() if last_visited_at else None
            ),
        },
    )
