import json


def respond(status, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body, ensure_ascii=False),
    }


def handler(event, context):
    """GET /api/health: ログインの前に呼べる操作である。トークンを確かめない。"""
    # 関数 URL はどのメソッドでも関数を呼び出す。メソッドの確認は自分で行う。
    method = event["requestContext"]["http"]["method"]
    if method != "GET":
        return respond(405, {"error": "method not allowed"})

    # 認証なしの経路である。誰でも呼べるため、返す内容は最小限にする。
    return respond(200, {"status": "ok"})
