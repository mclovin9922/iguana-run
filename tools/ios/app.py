"""Asks App Store Connect which bundle ID the Iguana app uses and checks that
export_presets.cfg has the same one. Build logs are public, so only entries
with "iguana" in them are ever printed.   app.py <key.p8> <key id> <issuer id>"""
import base64, json, re, subprocess, sys, time, urllib.error, urllib.request
KEY, KID, ISS = sys.argv[1:4]
b64 = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=")

def token():
    now = int(time.time())
    msg = b64(json.dumps({"alg": "ES256", "kid": KID, "typ": "JWT"}).encode()) + b"." + b64(json.dumps({"iss": ISS, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}).encode())
    d = subprocess.run(["openssl", "dgst", "-sha256", "-sign", KEY], input=msg, capture_output=True, check=True).stdout
    i = 2; out = b""                       # DER to the two plain numbers JWT wants
    for _ in range(2):
        n = d[i + 1]; out += d[i + 2:i + 2 + n].lstrip(b"\0").rjust(32, b"\0"); i += 2 + n
    return (msg + b"." + b64(out)).decode()

def ask(path):
    r = urllib.request.Request("https://api.appstoreconnect.apple.com/v1/" + path, headers={"Authorization": "Bearer " + token()})
    try: return json.load(urllib.request.urlopen(r, timeout=30))["data"]
    except urllib.error.HTTPError as e:
        for x in json.load(e).get("errors", []): print("::error::Apple says %s: %s" % (e.code, x.get("title")))
        sys.exit(1)

if __name__ == "__main__":
    want = re.search(r'^application/bundle_identifier="(.+)"', open("export_presets.cfg").read(), re.M)[1]
    ig = lambda *a: any("iguana" in (x or "").lower() for x in a)
    apps = [a["attributes"] for a in ask("apps?limit=200")]; ids = [a["attributes"] for a in ask("bundleIds?limit=200")]
    mine = [a["bundleId"] for a in apps if ig(a["name"], a["bundleId"])]
    print("Game is set to:", want); print("Apps:", mine); print("Registered IDs:", [(a["identifier"], a["platform"]) for a in ids if ig(a["name"], a["identifier"])])
    if want not in [a["bundleId"] for a in apps]:
        print("::error::The game is set to %s but the app in App Store Connect uses %s" % (want, ", ".join(mine) or "something else")); sys.exit(1)
    print("The bundle ID matches")
