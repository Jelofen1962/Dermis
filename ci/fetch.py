"""Download with retries for temporary server and network errors."""
import time
from http.client import HTTPException
from urllib.error import HTTPError
from urllib.request import urlopen


def fetch(url, timeout, attempts=5):
    for attempt in range(1, attempts + 1):
        try:
            with urlopen(url, timeout=timeout) as response:
                return response.read()
        except (OSError, HTTPException) as error:
            permanent = (isinstance(error, HTTPError)
                         and error.code < 500 and error.code != 429)
            if permanent or attempt == attempts:
                raise
            print(f"Download failed ({error}), retry {attempt}", flush=True)
            time.sleep(10 * attempt)
