import boto3
from botocore.exceptions import ClientError

# OAC は Authorization ヘッダーを CloudFront の署名で上書きする。
# そのため、利用者のトークンは別の名前のヘッダーで受け取る。
TOKEN_HEADER = "x-access-token"

# トークンが正しくないときに Cognito が返すエラーである。
REJECTED = {
    "InvalidParameterException",
    "NotAuthorizedException",
    "PasswordResetRequiredException",
    "UserNotConfirmedException",
    "UserNotFoundException",
}

cognito = boto3.client("cognito-idp")


def authenticate(event):
    """トークンを確かめ、利用者の ID(sub)を返す。確かめられなければ None を返す。

    Cognito の GetUser にアクセストークンを渡し、Cognito に確かめてもらう。
    署名、期限、失効のすべてを Cognito が見る。呼び出しのたびに通信が 1 回増える。
    """
    # 関数 URL は、ヘッダーの名前を小文字にして渡す。
    token = (event.get("headers") or {}).get(TOKEN_HEADER, "")
    if not token:
        return None

    try:
        user = cognito.get_user(AccessToken=token)
    except ClientError as error:
        if error.response["Error"]["Code"] in REJECTED:
            return None
        raise

    for attribute in user.get("UserAttributes", []):
        if attribute["Name"] == "sub":
            return attribute["Value"]
    return None
