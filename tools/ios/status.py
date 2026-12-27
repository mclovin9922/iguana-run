"""Where each build stands with TestFlight. Only reads. Build logs are public, so it prints versions
and states, never names or addresses.   status.py <key.p8> <key id> <issuer id>"""
from app import ask
app = [a for a in ask("apps?limit=200") if "iguana" in (a["attributes"]["name"] + a["attributes"]["bundleId"]).lower()][0]["id"]
builds = ask("builds?filter[app]=%s&sort=-uploadedDate&limit=8" % app)
name = {}
for b in builds:
    a = b["attributes"]; i = b["id"]
    d = ask("builds/%s/buildBetaDetail" % i)["attributes"]; v = ask("builds/%s/preReleaseVersion" % i)["attributes"]
    name[i] = v["version"]
    print("BUILD", v["version"], a["version"], v["platform"], a["uploadedDate"], a["processingState"], "expired", a["expired"], "min iOS", a["minOsVersion"], "| internal", d["internalBuildState"], "| encryption", a["usesNonExemptEncryption"])
for k, g in enumerate(ask("apps/%s/betaGroups" % app)):
    a = g["attributes"]; got = "gets every build" if a.get("hasAccessToAllBuilds") else [name.get(b["id"], "?") for b in ask("betaGroups/%s/builds?limit=50" % g["id"])]
    print("GROUP", k + 1, "internal" if a["isInternalGroup"] else "external", "| testers", len(ask("betaGroups/%s/betaTesters?limit=50" % g["id"])), "| builds", got)
