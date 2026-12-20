import json


def handler(event, context):
    """関数 URL から呼ばれ、挨拶を JSON で返す。"""
    # print した内容は CloudWatch Logs のロググループに出力される。
    print(json.dumps({"path": event.get("rawPath"), "request_id": context.aws_request_id}))

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"message": "Hello from Lambda"}),
    }
