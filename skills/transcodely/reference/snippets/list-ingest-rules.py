"""List the app's ingest rules. Start here when an upload did not become a job.

list() returns a Page; auto_paging_iter() walks every page for you.

    pip install "transcodely>=0.3.14"
"""

import os

from transcodely import StorageEventStatus, Transcodely

with Transcodely(api_key=os.environ["TRANSCODELY_API_KEY"]) as client:
    for rule in client.ingest_rules.list().auto_paging_iter():
        print(rule.id, rule.origin_id, "enabled" if rule.enabled else "DISABLED")

    # Then read what actually arrived. Each event carries the outcome
    # (received, matched, created, skipped, failed) and, for a skip or a
    # failure, the reason.
    for event in client.ingest_rules.list_events().auto_paging_iter():
        print(
            event.id,
            event.object_key,
            StorageEventStatus.Name(event.status),
            event.reason,
            event.job_id,
        )
