"""Read-only: print App Store review status of the app versions and the
price-test in-app purchases / subscriptions. Uses the helpers in
submit_review.py (token + call)."""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from submit_review import call, log, state_of  # noqa: E402

bundle_id = os.environ["BUNDLE_ID"]
apps = [a for a in call("GET", f"apps?filter[bundleId]={bundle_id}")["data"]
        if a["attributes"]["bundleId"] == bundle_id]
app_id = apps[0]["id"]
log(f"== {apps[0]['attributes']['name']} ({bundle_id})")

versions = call("GET", f"apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=3")["data"]
for v in versions:
    log(f"VERSION {v['attributes']['versionString']}: {state_of(v)}")

try:
    iaps = call("GET", f"apps/{app_id}/inAppPurchasesV2?limit=50")["data"]
    for i in iaps:
        log(f"IAP {i['attributes']['productId']}: {i['attributes'].get('state')}")
except Exception as exc:  # noqa: BLE001
    log(f"IAP lookup failed: {exc}")

try:
    groups = call("GET", f"apps/{app_id}/subscriptionGroups?limit=20")["data"]
    for g in groups:
        subs = call("GET", f"subscriptionGroups/{g['id']}/subscriptions?limit=50")["data"]
        for s in subs:
            log(f"SUB {s['attributes']['productId']}: {s['attributes'].get('state')}")
except Exception as exc:  # noqa: BLE001
    log(f"Subscription lookup failed: {exc}")
