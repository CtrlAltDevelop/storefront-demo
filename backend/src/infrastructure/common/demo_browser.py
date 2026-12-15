"""Return social browser sessions to the local Flutter demo through token exchange.

The package owns login, CSRF, second-factor handling and credential issuance.
This view only renders a same-origin exchange page and sends its result to one
of two explicitly allowed local frontend origins. No token travels in a URL.
"""

import json
import os

from django.conf import settings
from django.http import Http404, HttpRequest, HttpResponse
from django.middleware.csrf import get_token
from django.views.decorators.csrf import ensure_csrf_cookie


@ensure_csrf_cookie
def social_return(request: HttpRequest) -> HttpResponse:
    if not settings.DEBUG or os.getenv("STOREFRONT_DEMO_INBOX") != "true":
        raise Http404
    origin = request.GET.get("origin", "http://localhost:5173")
    if origin not in {"http://localhost:5173", "http://127.0.0.1:5173"}:
        raise Http404
    csrf = json.dumps(get_token(request))
    target = json.dumps(origin)
    return HttpResponse(
        """<!doctype html><html lang="en"><meta charset="utf-8">
<title>Return to The Edit</title><body><p id="status">Completing sign-in…</p>
<script>
(async () => {
  const response = await fetch('/api/v1/auth/token/exchange', {
    method: 'POST', credentials: 'same-origin',
    headers: {'Content-Type': 'application/json', 'X-CSRFToken': __CSRF__}, body: '{}'
  });
  const result = await response.json();
  if (window.opener) {
    const message = JSON.stringify({type:'storefront-social-result', result});
    window.opener.postMessage(message, __TARGET__);
    document.getElementById('status').textContent = 'Return to your storefront window.';
    if (response.ok) window.close();
  } else {
    document.getElementById('status').textContent = 'Open sign-in from the storefront.';
  }
})().catch(() => {
  document.getElementById('status').textContent='Sign-in failed. Return to the storefront.';
});
</script></body></html>""".replace("__CSRF__", csrf).replace("__TARGET__", target)
    )
