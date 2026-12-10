#!/usr/bin/env bash
# BOM weather for Acacia Gardens, NSW via the new api.bom.gov.au/apikey/v1 API (legacy api.weather.bom.gov.au/v1 returns 403 since 2026-12-09).
# Forecast grid cell 653/225 (place o117143118). Observations: Horsley Park (station 67119), fallback Richmond (67105).
# Exits non-zero only if BOTH forecast and observations fail.
set -u
echo "Current Sydney date/time: $(TZ=Australia/Sydney date '+%A, %d %B %Y %I:%M %p %Z')"
echo "Source: Bureau of Meteorology"
echo ""
exec python3 - <<'PY'
import json, sys, time, urllib.request
from datetime import datetime
from zoneinfo import ZoneInfo
tz = ZoneInfo("Australia/Sydney")
B = "https://api.bom.gov.au/apikey/v1"
H = {"User-Agent": "MakeThisAPIOpenSource/1.0.0", "Accept": "application/json"}
ICON = {1:"Sunny",2:"Clear",3:"Partly cloudy",4:"Cloudy",6:"Haze",8:"Light showers",9:"Windy",10:"Fog",11:"Showers",12:"Rain",13:"Dust",14:"Frost",15:"Snow",16:"Storms",17:"Light showers"}
def get(path):
    err = None
    for i in range(3):
        try:
            return json.load(urllib.request.urlopen(urllib.request.Request(B + path, headers=H), timeout=30))
        except Exception as e:
            err = e; time.sleep(5)
    raise err
ok = 0
print("== CURRENT CONDITIONS (BOM observation) ==")
for stn in (67119, 67105):
    try:
        d = get(f"/observations/latest/{stn}/atm/surf_air?include_qc_results=false")
        o, s = d["obs"], d["stn"]["identity"]
        t, w, p = o["temp"], o["wind"], o["precip"]
        when = datetime.fromisoformat(o["datetime_utc"].replace("Z", "+00:00")).astimezone(tz).strftime("%I:%M %p")
        print(f"Station: {s['bom_stn_name']} (observed {when})")
        print(f"Temperature: {t['dry_bulb_1min_cel']} C | Feels like: {t['apparent_1min_cel']} C | Humidity: {t['rel_hum_percent']:.0f}%")
        print(f"Wind: {w['dirn_10m_ord']} {w['speed_10m_mps']*3.6:.0f} km/h (gusts {w['gust_speed_10m_mps']*3.6:.0f} km/h)")
        print(f"Rain since 9am: {p['since_0900lct_total_mm']} mm")
        if t.get("dry_bulb_max_cel") is not None: print(f"Highest so far today: {t['dry_bulb_max_cel']} C")
        if t.get("dry_bulb_min_cel") is not None: print(f"Lowest so far today: {t['dry_bulb_min_cel']} C")
        ok += 1
        break
    except Exception as e:
        print(f"ERROR: observations unavailable from station {stn} ({e})")
print("\n== DAILY FORECAST (BOM, Acacia Gardens) ==")
try:
    days = get("/forecasts/daily/653/225?timezone=Australia%2FSydney")["fcst"]["daily"]
    now = datetime.now(tz).date()
    rows = []
    for d in days:
        dt = datetime.fromisoformat(d["date_utc"].replace("Z", "+00:00")).astimezone(tz)
        if dt.date() < now: continue
        a = d["atm"]["surf_air"]; r = a["precip"]
        tmax, tmin = a.get("temp_max_cel"), a.get("temp_min_cel")
        code = a.get("weather", {}).get("icon_code")
        uv = a.get("radiation", {}).get("uv_clear_sky_max_code")
        rows.append(" | ".join([dt.strftime("%A %d %B"),
            f"Max {tmax:.0f} C" if tmax is not None else "Max n/a",
            f"Min {tmin:.0f} C" if tmin is not None else "Min n/a",
            f"Chance of rain {r.get('any_probability_percent', 'n/a'):.0f}%" if r.get("any_probability_percent") is not None else "Chance of rain n/a",
            f"Rain likely {r.get('exceeding_50percentchance_total_mm', 0):g} mm, up to {r.get('exceeding_10percentchance_total_mm', 0):g} mm possible",
            f"Icon: {ICON.get(code, 'Unknown (code %s)' % code)}",
            f"UV {uv:.0f}" if uv is not None else "UV n/a"]))
    if not rows: raise ValueError("no forecast days returned")
    print("\n".join(rows[:4])); print("(First line is today.)"); ok += 1
except Exception as e:
    print(f"ERROR: forecast unavailable ({e})")
sys.exit(0 if ok else 1)
PY
