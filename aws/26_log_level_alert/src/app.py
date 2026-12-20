import json
from datetime import datetime, timezone

# ログレベルを軽い順に並べたもの。locals.tf の log_levels と同じ内容にする。
LEVELS = ["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"]

# 1 回の呼び出しで出せる件数の上限。誤って大量に出さないための歯止めである。
MAX_COUNT = 100


def handler(event, context):
    """ペイロードで指定されたレベルのログを、指定された件数だけ出す。

    ペイロードの例: {"level": "ERROR", "count": 3, "message": "db timeout"}
    """
    level = str(event.get("level", "INFO")).upper()
    if level not in LEVELS:
        raise ValueError(f"level must be one of {LEVELS}")

    count = max(1, min(int(event.get("count", 1)), MAX_COUNT))
    message = event.get("message", "sample log")

    for i in range(count):
        # 1 行の JSON を print する。print した 1 行が 1 件のログイベントになる。
        # フィルターパターンは、ここで決めた level キーの値を見る。
        print(
            json.dumps(
                {
                    "timestamp": datetime.now(timezone.utc).isoformat(
                        timespec="milliseconds"
                    ),
                    "level": level,
                    "message": f"{message} ({i + 1}/{count})",
                    "request_id": context.aws_request_id,
                }
            )
        )

    return {"level": level, "emitted": count}
