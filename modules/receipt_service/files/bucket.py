import http.client
import json
import os
import urllib.error
import urllib.parse
import urllib.request

OBJECTS_URL = f"https://storage.googleapis.com/storage/v1/b/{os.environ['DOCUMENTS_BUCKET']}/o/"
TOKEN_URL = "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token"
TIMEOUT_SECONDS = 10


class BucketUnavailable(Exception):
    pass


def get_token():
    request = urllib.request.Request(TOKEN_URL, headers={"Metadata-Flavor": "Google"})
    with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as response:
        return json.load(response)["access_token"]


def get_object(name, query):
    try:
        request = urllib.request.Request(
            f"{OBJECTS_URL}{urllib.parse.quote(name, safe='')}?{query}",
            headers={"Authorization": f"Bearer {get_token()}"},
        )
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as response:
                return response.read()
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return None
            raise
    except (OSError, http.client.HTTPException, ValueError, KeyError) as error:
        raise BucketUnavailable(f"{name}: {error}") from error


def read_document(name):
    return get_object(name, "alt=media")


def read_md5(name):
    metadata = get_object(name, "fields=md5Hash")
    return None if metadata is None else json.loads(metadata).get("md5Hash")
