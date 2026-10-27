"""Ingest a remote URL and host it, then wait for it to be playable.

    pip install "transcodely>=0.3.14"

app_id is REQUIRED on this RPC even with an ak_ key.
"""

import os

from transcodely import Transcodely

with Transcodely(api_key=os.environ["TRANSCODELY_API_KEY"]) as client:
    video = client.videos.create_from_url(
        app_id=os.environ["TRANSCODELY_APP_ID"],
        url="https://example.com/source.mp4",
        title="Launch demo",
        visibility="public",
    )
    print(video.id, video.status)  # "vid_a1b2c3d4e5f6g7" "processing"

    # embed_url is the page to hand a person. It is populated only once the
    # video is ready and is never populated for a private video.
    for event in client.videos.watch(video.id):
        v = event.video
        print(v.status)
        if v.status == "ready":
            print(v.embed_url)
            break
        if v.status == "error":
            raise RuntimeError(f"video {v.id} failed")
