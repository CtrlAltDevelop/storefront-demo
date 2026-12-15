"""Run the demo's outgoing-webhook queue with the package delivery service."""

import time

from django.core.management.base import BaseCommand

from apps.webhooks.services import deliver_due


class Command(BaseCommand):
    help = "Deliver queued demo webhooks until interrupted."

    def handle(self, *args: object, **options: object) -> None:
        self.stdout.write("Webhook delivery worker started.")
        try:
            while True:
                deliver_due(limit=50)
                time.sleep(10)
        except KeyboardInterrupt:
            self.stdout.write("Webhook delivery worker stopped.")
