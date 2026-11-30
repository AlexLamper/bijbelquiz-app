#!/usr/bin/env python3
"""Check App Store status and, when MODE=submit, put the newest TestFlight
build up for App Store review.

Steps (submit mode):
  1. Find the newest processed (VALID) build and its version string.
  2. Stop if that version is already live, waiting for review or in review.
  3. Reuse the editable App Store version (renaming it if needed) or create one.
  4. Attach the build, fill "What's new" for every localization.
  5. Create a review submission, add the version and submit it.

Environment:
  APP_STORE_CONNECT_KEY_ID, APP_STORE_CONNECT_ISSUER_ID, APP_STORE_CONNECT_API_KEY_P8
  BUNDLE_ID       - e.g. com.bijbelquiz.app
  MODE            - "check" (default, read-only) or "submit"
  WHATS_NEW_NL    - release notes for Dutch localizations
  WHATS_NEW_EN    - release notes for all other localizations
"""

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com/v1"
LIVE = {"READY_FOR_SALE", "READY_FOR_DISTRIBUTION"}
BUSY = {
    "WAITING_FOR_REVIEW", "IN_REVIEW", "PENDING_DEVELOPER_RELEASE",
    "PENDING_APPLE_RELEASE", "PROCESSING_FOR_APP_STORE", "PROCESSING_FOR_DISTRIBUTION",
    "WAITING_FOR_EXPORT_COMPLIANCE", "ACCEPTED", "PENDING_CONTRACT",
}
EDITABLE = {
    "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED",
    "METADATA_REJECTED", "INVALID_BINARY",
}

_token = {"value": None, "at": 0}


def log(msg):
    print(msg, flush=True)


def token():
    if _token["value"] and time.time() - _token["at"] < 600:
        return _token["value"]
    key = base64.b64decode(os.environ["APP_STORE_CONNECT_API_KEY_P8"]).decode()
    now = int(time.time())
    _token["value"] = jwt.encode(
        {"iss": os.environ["APP_STORE_CONNECT_ISSUER_ID"], "iat": now,
         "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key, algorithm="ES256",
        headers={"kid": os.environ["APP_STORE_CONNECT_KEY_ID"]},
    )
    _token["at"] = now
    return _token["value"]


def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        f"{API}/{path}", data=data, method=method,
        headers={"Authorization": f"Bearer {token()}",
                 "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode(errors="replace")
        log(f"::error::{method} {path} -> HTTP {exc.code}: {detail}")
        raise


def state_of(version):
    attrs = version["attributes"]
    return attrs.get("appVersionState") or attrs.get("appStoreState")


def main():
    mode = os.environ.get("MODE", "check").strip().lower()
    bundle_id = os.environ["BUNDLE_ID"]
    log(f"== {bundle_id} (mode: {mode})")

    apps = [a for a in call("GET", f"apps?filter[bundleId]={bundle_id}")["data"]
            if a["attributes"]["bundleId"] == bundle_id]
    if not apps:
        log(f"::error::No app found for {bundle_id}")
        return 1
    app = apps[0]
    app_id = app["id"]
    log(f"App: {app['attributes']['name']} ({app_id})")

    versions = call("GET", f"apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=20")["data"]
    for v in versions:
        log(f"  App Store version {v['attributes']['versionString']}: {state_of(v)}")
    live = [v for v in versions if state_of(v) in LIVE]
    if live:
        log(f"Live on the App Store: {live[0]['attributes']['versionString']}")

    builds_resp = call(
        "GET",
        f"builds?filter[app]={app_id}&filter[processingState]=VALID"
        f"&filter[expired]=false&sort=-uploadedDate&limit=10&include=preReleaseVersion",
    )
    trains = {i["id"]: i["attributes"]["version"]
              for i in builds_resp.get("included", []) if i["type"] == "preReleaseVersions"}
    builds = builds_resp["data"]
    if not builds:
        log("::error::No processed TestFlight build found.")
        return 1
    build = builds[0]
    train_id = build["relationships"]["preReleaseVersion"]["data"]["id"]
    target = trains[train_id]
    build_no = build["attributes"]["version"]
    log(f"Newest TestFlight build: {target} ({build_no}), "
        f"uploaded {build['attributes']['uploadedDate']}")

    want = os.environ.get("TARGET_VERSION", "").strip()
    if want and target != want:
        log(f"::error::Newest processed build is {target} ({build_no}), not {want}. "
            "Apple is probably still processing the upload; run again later.")
        return 1

    same = [v for v in versions if v["attributes"]["versionString"] == target]
    if same and state_of(same[0]) in LIVE | BUSY:
        log(f"RESULT: {target} is already {state_of(same[0])} - nothing to do.")
        return 0

    editable = [v for v in versions if state_of(v) in EDITABLE]
    if mode != "submit":
        what = (f"would reuse editable version {editable[0]['attributes']['versionString']}"
                if editable else "would create a new App Store version")
        log(f"RESULT (check only): {target} ({build_no}) is not submitted yet; {what}.")
        return 0

    # ── Version ────────────────────────────────────────────────────────────
    if editable:
        version = editable[0]
        if version["attributes"]["versionString"] != target:
            log(f"Renaming editable version {version['attributes']['versionString']} -> {target}")
            call("PATCH", f"appStoreVersions/{version['id']}", {"data": {
                "type": "appStoreVersions", "id": version["id"],
                "attributes": {"versionString": target}}})
    else:
        log(f"Creating App Store version {target}")
        version = call("POST", "appStoreVersions", {"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "IOS", "versionString": target},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
    version_id = version["id"]

    # ── Build + export compliance ──────────────────────────────────────────
    if build["attributes"].get("usesNonExemptEncryption") is None:
        log("Setting export compliance: no non-exempt encryption")
        call("PATCH", f"builds/{build['id']}", {"data": {
            "type": "builds", "id": build["id"],
            "attributes": {"usesNonExemptEncryption": False}}})
    log(f"Attaching build {build_no}")
    call("PATCH", f"appStoreVersions/{version_id}/relationships/build",
         {"data": {"type": "builds", "id": build["id"]}})

    # ── What's new ─────────────────────────────────────────────────────────
    nl = os.environ.get("WHATS_NEW_NL", "").strip()
    en = os.environ.get("WHATS_NEW_EN", "").strip() or nl
    locs = call("GET", f"appStoreVersions/{version_id}/appStoreVersionLocalizations")["data"]
    for loc in locs:
        locale = loc["attributes"]["locale"]
        text = nl if locale.lower().startswith("nl") else en
        if text:
            log(f"Setting What's new for {locale}")
            call("PATCH", f"appStoreVersionLocalizations/{loc['id']}", {"data": {
                "type": "appStoreVersionLocalizations", "id": loc["id"],
                "attributes": {"whatsNew": text}}})

    # ── Review submission ──────────────────────────────────────────────────
    open_subs = call(
        "GET",
        f"reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS"
        f"&filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES",
    )["data"]
    if open_subs:
        sub_id = open_subs[0]["id"]
        log(f"Reusing open review submission {sub_id} ({open_subs[0]['attributes']['state']})")
    else:
        sub_id = call("POST", "reviewSubmissions", {"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]["id"]
        log(f"Created review submission {sub_id}")

    items = call("GET", f"reviewSubmissions/{sub_id}/items?include=appStoreVersion")["data"]
    has_version = any(
        (i.get("relationships", {}).get("appStoreVersion", {}).get("data") or {}).get("id") == version_id
        for i in items)
    if not has_version:
        call("POST", "reviewSubmissionItems", {"data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}}}}})
        log("Added version to the review submission")

    result = call("PATCH", f"reviewSubmissions/{sub_id}", {"data": {
        "type": "reviewSubmissions", "id": sub_id, "attributes": {"submitted": True}}})
    log(f"RESULT: {target} ({build_no}) submitted for review - "
        f"state {result['data']['attributes'].get('state')}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
