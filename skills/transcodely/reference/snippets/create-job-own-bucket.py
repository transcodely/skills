"""Transcode into a bucket you own.

The Python resource layer accepts the simplified lowercase wire strings
directly, so there is no need to import the generated enum constants.

    pip install "transcodely>=0.3.14"
"""

import os

from transcodely import Transcodely

with Transcodely(api_key=os.environ["TRANSCODELY_API_KEY"]) as client:
    job = client.jobs.create(
        # Stable across retries, so a retry returns the original job instead
        # of creating a second one.
        idempotency_key="order-4711-transcode",
        input_url="https://example.com/source.mp4",
        output_origin_id=os.environ["TRANSCODELY_ORIGIN_ID"],
        output_path_template="videos/{job_id}/",
        outputs=[
            {
                "type": "adaptive",
                "video": [
                    {"codec": "h264", "resolution": "1080p", "quality": "standard"},
                    {"codec": "h264", "resolution": "720p", "quality": "standard"},
                    {"codec": "h264", "resolution": "480p", "quality": "economy"},
                ],
                "audio": [{"language": "eng", "is_default": True}],
            }
        ],
    )

    print(job.id)  # "job_a1b2c3d4e5f6"
