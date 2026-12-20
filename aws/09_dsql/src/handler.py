"""Aurora DSQL に IAM 認証トークンで接続し、簡単な SQL を実行する。"""

import os
import ssl

import boto3
import pg8000.native

ENDPOINT = os.environ["DSQL_ENDPOINT"]
# AWS_REGION は Lambda のランタイムが自動で設定する環境変数である。
REGION = os.environ["AWS_REGION"]

dsql = boto3.client("dsql", region_name=REGION)


def connect():
    # トークンは API を呼ばずに手元で作る署名付きの文字列である。
    # Lambda の実行ロールの認証情報で署名し、パスワードの代わりに渡す。
    # 既定の有効期限は 15 分で、接続を確立するときにだけ使われる。
    token = dsql.generate_db_connect_admin_auth_token(ENDPOINT, REGION)

    return pg8000.native.Connection(
        user="admin",
        host=ENDPOINT,
        port=5432,
        # DSQL のデータベースは postgres の 1 つだけである。
        database="postgres",
        password=token,
        # DSQL は TLS 必須である。サーバー証明書とホスト名を検証する。
        ssl_context=ssl.create_default_context(),
    )


def handler(event, context):
    conn = connect()
    try:
        # pg8000.native は BEGIN を自動で発行しないため、run() ごとに
        # 別のトランザクションになる。DSQL は DDL と DML を同じ
        # トランザクションに混ぜられないので、この動作が都合がよい。
        conn.run(
            "CREATE TABLE IF NOT EXISTS visits ("
            "id UUID PRIMARY KEY, visited_at TIMESTAMPTZ NOT NULL)"
        )
        # DSQL では連番より UUID の主キーが推奨される。
        conn.run(
            "INSERT INTO visits (id, visited_at) "
            "VALUES (gen_random_uuid(), now())"
        )
        rows = conn.run("SELECT count(*), max(visited_at) FROM visits")
    finally:
        conn.close()

    count, last_visited_at = rows[0]
    return {
        "endpoint": ENDPOINT,
        "visit_count": count,
        "last_visited_at": last_visited_at.isoformat(),
    }
