import time

MAX_ATTEMPTS = 3
DELAY_SECONDS = 900


def send_with_retry(client, payout, sleep=time.sleep):
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            return client.send(payout)
        except ConnectionError:
            if attempt == MAX_ATTEMPTS:
                raise
            sleep(DELAY_SECONDS)
