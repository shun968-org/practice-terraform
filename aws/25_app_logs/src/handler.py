"""構造化ログ(JSON)を出すだけの最小のアプリケーション。

関数のログ形式を JSON にすると、標準の logging が出したログは
timestamp / level / message / logger / requestId を持つ JSON になる。
extra に渡した値は、同じ JSON のトップレベルのキーとして追加される。
"""

import logging

# レベルは関数の設定(application_log_level)で決める。
# ここで setLevel() を呼ぶと、コード側の指定が優先されてしまう。
logger = logging.getLogger("practice-app")

LEVELS = {
    "DEBUG": logging.DEBUG,
    "INFO": logging.INFO,
    "WARNING": logging.WARNING,
    "ERROR": logging.ERROR,
    "CRITICAL": logging.CRITICAL,
}


def handler(event, context):
    # イベントの例: {"level": "ERROR", "message": "payment failed"}
    level = str(event.get("level", "INFO")).upper()
    message = event.get("message", "request processed")
    order_id = event.get("order_id", "order-0001")

    # 設定したレベルより低いログが捨てられることを確かめるための 1 行。
    logger.debug("handler started", extra={"order_id": order_id})

    if event.get("exception"):
        # 例外を記録すると stackTrace / errorType / errorMessage が付く。
        try:
            raise ValueError(message)
        except ValueError:
            logger.exception("unhandled error", extra={"order_id": order_id})
        level = "ERROR"
    else:
        level = level if level in LEVELS else "INFO"
        logger.log(LEVELS[level], message, extra={"order_id": order_id})

    return {"logged_level": level, "order_id": order_id}
