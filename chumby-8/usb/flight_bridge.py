#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Background ADS-B + Weather bridge for Chumby One Flash Lite 3.1 widget.
Runs inside Debian Wheezy chroot (/mnt/storage/deb, Python 2.7 + curl -sLk).
Writes /tmp/www/flight.xml, /tmp/www/flight.txt, and /tmp/www/crossdomain.xml
atomically for BusyBox httpd (http://127.0.0.1:8080/).
"""
import gc
import json
import math
import os
import subprocess
import sys
import time

try:
    from urllib import quote_plus
except ImportError:
    from urllib.parse import quote_plus

HOME_LAT, HOME_LON = 39.7392, -104.9903
RADIUS_NM, API_RADIUS_NM = 21.724, 22
WWW_DIR = os.environ.get("FLIGHT_WWW_DIR", "/tmp/www")
DEVNULL = open(os.devnull, "wb")
DOT = chr(46)

ENDPOINTS = [
    "https://opendata" + DOT + "adsb" + DOT + "fi/api/v3/lat/{}/lon/{}/dist/{}".format(HOME_LAT, HOME_LON, API_RADIUS_NM),
    "https://api" + DOT + "adsb" + DOT + "lol/v2/lat/{}/lon/{}/dist/{}".format(HOME_LAT, HOME_LON, API_RADIUS_NM),
    "https://api" + DOT + "airplanes" + DOT + "live/v2/point/{}/{}/{}".format(HOME_LAT, HOME_LON, API_RADIUS_NM),
]

CITY_OVERRIDES = {
    "DEN": "Denver", "FNL": "Fort Collins", "COS": "Colorado Springs",
    "EGE": "Vail / Eagle", "ASE": "Aspen", "HDN": "Steamboat", "GJT": "Grand Junction",
    "IAD": "Wash. Dulles", "DCA": "Wash. Reagan", "BWI": "Baltimore",
    "ORD": "Chicago O'Hare", "MDW": "Chicago Midway",
    "JFK": "New York JFK", "LGA": "LaGuardia", "EWR": "Newark",
    "DFW": "Dallas/Ft Worth", "DAL": "Dallas Love",
    "IAH": "Houston", "HOU": "Houston Hobby",
    "MSP": "Minneapolis", "SLC": "Salt Lake City", "SFO": "San Francisco",
    "LAX": "Los Angeles", "SEA": "Seattle", "PHX": "Phoenix", "LAS": "Las Vegas",
    "BOS": "Boston", "ATL": "Atlanta", "MIA": "Miami", "MCO": "Orlando",
    "DTW": "Detroit", "CLT": "Charlotte", "PHL": "Philadelphia", "SAN": "San Diego",
    "PDX": "Portland", "AUS": "Austin", "BNA": "Nashville", "STL": "St. Louis",
    "MCI": "Kansas City", "OMA": "Omaha", "ABQ": "Albuquerque", "BOI": "Boise",
    "RDM": "Redmond", "GUC": "Gunnison", "MTJ": "Montrose", "DRO": "Durango",
    "TEX": "Telluride", "PUB": "Pueblo", "BJC": "Broomfield", "APA": "Centennial",
    "CYS": "Cheyenne", "LAR": "Laramie", "RKS": "Rock Springs", "JAC": "Jackson Hole",
    "BZN": "Bozeman", "MSO": "Missoula", "FCA": "Kalispell", "BIL": "Billings",
    "RAP": "Rapid City", "FSD": "Sioux Falls", "ICT": "Wichita", "TUL": "Tulsa",
    "OKC": "Oklahoma City", "ELP": "El Paso", "TUS": "Tucson", "SNA": "Santa Ana",
    "ONT": "Ontario", "BUR": "Burbank", "PSP": "Palm Springs", "SJC": "San Jose",
    "OAK": "Oakland", "SMF": "Sacramento", "RNO": "Reno", "FAT": "Fresno",
}

AIRLINE_NAMES = {
    "UAL": "UNITED AIRLINES", "SWA": "SOUTHWEST AIRLINES", "DAL": "DELTA AIR LINES",
    "AAL": "AMERICAN AIRLINES", "FFT": "FRONTIER AIRLINES", "SKW": "SKYWEST AIRLINES",
    "JBU": "JETBLUE AIRWAYS", "ASA": "ALASKA AIRLINES", "NKS": "SPIRIT AIRLINES",
    "AAY": "ALLEGIANT AIR", "RPA": "REPUBLIC AIRWAYS", "ENY": "ENVOY AIR",
    "QXE": "HORIZON AIR", "ASH": "MESA AIRLINES", "SCX": "SUN COUNTRY",
    "FDX": "FEDEX EXPRESS", "UPS": "UPS AIRLINES", "GTI": "ATLAS AIR",
    "EJA": "NETJETS", "LXJ": "FLEXJET", "JSX": "JSX AIR",
}

WMO_DESC = {
    0: "Clear Skies", 1: "Mostly Clear", 2: "Partly Cloudy", 3: "Overcast",
    45: "Foggy", 48: "Freezing Fog", 51: "Light Drizzle", 53: "Drizzle",
    61: "Light Rain", 63: "Rain", 65: "Heavy Rain", 71: "Light Snow",
    73: "Snow", 75: "Heavy Snow", 80: "Rain Showers", 85: "Snow Showers", 95: "Thunderstorm",
}

HELI_PREFIXES = (
    "EC", "AS3", "AS5", "A109", "A119", "A139", "A169", "AW1",
    "B06", "B20", "B21", "B40", "B41", "B42", "B43", "B50", "BK17",
    "H12", "H13", "H14", "H15", "H16", "H17", "H21", "H22", "H60",
    "UH", "S70", "S76", "S92", "R22", "R44", "R66", "MD5", "MD6", "MD9",
    "EXPL", "BO10", "EN28", "EN48", "CABR", "G2CA",
)

CROSSDOMAIN_XML = (
    '<?xml version="1.0"?>\n'
    '<!DOCTYPE cross-domain-policy SYSTEM "http://www.adobe.com/xml/dtds/cross-domain-policy.dtd">\n'
    '<cross-domain-policy>\n'
    '  <site-control permitted-cross-domain-policies="all"/>\n'
    '  <allow-access-from domain="*" to-ports="*"/>\n'
    '</cross-domain-policy>\n'
)

AIRPORT_CACHE = {}
AIRPORTS_DB = {}
for _cand in (
    "/root/airports.json",
    "/tmp/airports.json",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "airports.json"),
):
    if os.path.exists(_cand):
        try:
            with open(_cand, "rb") as _f:
                _ap_raw = json.loads(_f.read().decode("utf-8", "ignore"))
            if isinstance(_ap_raw, dict):
                for _k, _v in _ap_raw.items():
                    AIRPORTS_DB[str(_k).upper()] = str(_v)
            break
        except Exception:
            pass

ROUTE_CACHE = {}
fr24_ts = 0.0
fr24_data = {}
weather_state = {
    "temp": "--",
    "cond": "Fetching...",
    "hilo": "",
    "wind": "",
    "hum": "",
    "isday": "1",
    "days": [],
}


def ensure_www_dir():
    if not os.path.isdir(WWW_DIR):
        os.makedirs(WWW_DIR)
    cd_path = os.path.join(WWW_DIR, "crossdomain.xml")
    if not os.path.exists(cd_path):
        atomic_write(cd_path, CROSSDOMAIN_XML.encode("ascii"))


def atomic_write(path, data_bytes):
    if not isinstance(data_bytes, bytes):
        data_bytes = data_bytes.encode("utf-8", "ignore")
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(data_bytes)
    os.rename(tmp, path)


def ascii_clean(val, max_len=32):
    if val is None:
        return ""
    try:
        if not isinstance(val, str):
            s = val.encode("ascii", "ignore")
            if isinstance(s, bytes):
                s = s.decode("ascii", "ignore")
        else:
            s = val.encode("ascii", "ignore").decode("ascii", "ignore")
    except Exception:
        s = str(val)
    s = " ".join(s.split())
    return s[:max_len]


def xml_attr(val, max_len=32):
    s = ascii_clean(val, max_len)
    return (s.replace("&", "&amp;")
             .replace('"', "&quot;")
             .replace("'", "&apos;")
             .replace("<", "&lt;")
             .replace(">", "&gt;"))


def curl_get(url, timeout=5, ua="Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/122.0.0.0"):
    try:
        return subprocess.check_output([
            "curl", "-sLk", "--max-time", str(timeout),
            "-H", "User-Agent: " + ua,
            "-H", "Accept: application/json",
            url,
        ], stderr=DEVNULL)
    except Exception:
        return b""


def https_get_json(host, path, timeout=5):
    raw = curl_get("https://" + host + path, timeout=timeout)
    if not raw:
        return {}
    try:
        parsed = json.loads(raw.decode("utf-8", "ignore"))
        return parsed if isinstance(parsed, dict) else {}
    except Exception:
        return {}


def haversine_nm(lat1, lon1, lat2, lon2):
    r = 3440.065
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = math.radians(lat2 - lat1), math.radians(lon2 - lon1)
    a = math.sin(dp / 2.0) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2.0) ** 2
    return 2.0 * r * math.atan2(math.sqrt(a), math.sqrt(max(0.0, 1.0 - a)))


def route_passes_near_home(olat, olon, dlat, dlon, max_cross_nm=180.0):
    try:
        if None in (olat, olon, dlat, dlon):
            return False
        olat, olon, dlat, dlon = float(olat), float(olon), float(dlat), float(dlon)
        total = haversine_nm(olat, olon, dlat, dlon)
        if total < 15.0:
            return haversine_nm(olat, olon, HOME_LAT, HOME_LON) <= max_cross_nm
        d_oh = haversine_nm(olat, olon, HOME_LAT, HOME_LON)
        d_hd = haversine_nm(HOME_LAT, HOME_LON, dlat, dlon)
        return (d_oh + d_hd) <= (total + max_cross_nm)
    except Exception:
        return False


def initial_bearing(lat1, lon1, lat2, lon2):
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dl = math.radians(lon2 - lon1)
    y = math.sin(dl) * math.cos(p2)
    x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
    return (math.degrees(math.atan2(y, x)) + 360.0) % 360.0


def angle_diff(a, b):
    return abs((a - b + 180.0) % 360.0 - 180.0)


def get_airport_city(code):
    c = (code or "").strip().upper()
    if len(c) == 4 and c.startswith("K"):
        c = c[1:]
    if not c or c in ("...", "AIR"):
        return ""
    if c == "LCL":
        return "Local Sky"
    if c in CITY_OVERRIDES:
        return CITY_OVERRIDES[c]
    if c in AIRPORT_CACHE:
        return AIRPORT_CACHE[c]
    if c in AIRPORTS_DB:
        return AIRPORTS_DB[c]
    return c


def is_heli_type(t):
    u = (t or "").strip().upper()
    return bool(u) and u.startswith(HELI_PREFIXES)


def is_medevac_cs(cs):
    u = (cs or "").strip().upper()
    if any(k in u for k in ("LIFE", "MED", "EVAC", "AIRL", "AIRM", "CARE", "HOSP", "REACH", "FLT4L", "UCH")):
        return True
    return u.startswith("LN") and len(u) >= 3 and u[2].isdigit()


def refresh_fr24(now):
    global fr24_ts, fr24_data
    if now - fr24_ts < 10.0 and fr24_data:
        return
    host = "data-cloud" + DOT + "flightradar24" + DOT + "com"
    path = "/zones/fcgi/feed.js?bounds=42.5,38.0,-107.5,-102.5&faa=1&satellite=1&mlat=1&flarm=1&adsb=1&gnd=0&air=1&estimated=1&maxage=14400&gliders=0&stats=0"
    fresh = https_get_json(host, path, timeout=5)
    if isinstance(fresh, dict) and len(fresh) > 2:
        fr24_data = fresh
        fr24_ts = now


def merge_with_fr24(raw_adsb):
    ac_list = []
    if raw_adsb:
        try:
            data = json.loads(raw_adsb.decode("utf-8", "ignore"))
            if isinstance(data, dict) and isinstance(data.get("ac"), list):
                ac_list = list(data["ac"])
        except Exception:
            ac_list = []

    if not fr24_data:
        return ac_list

    by_hex = {}
    seen_cs = set()
    for ac in ac_list:
        hx = str(ac.get("hex") or "").strip().lower()
        if hx:
            by_hex[hx] = ac
        for key in ("flight", "r"):
            val = str(ac.get(key) or "").strip().upper()
            if val:
                seen_cs.add(val)

    for _, v in fr24_data.items():
        if not (isinstance(v, list) and len(v) >= 17):
            continue
        lat, lon = v[1], v[2]
        if not isinstance(lat, (int, float)) or not isinstance(lon, (int, float)):
            continue
        if haversine_nm(HOME_LAT, HOME_LON, lat, lon) > RADIUS_NM:
            continue
        hx = str(v[0] or "").strip().lower()
        ac_type = str(v[8] or "").strip().upper()
        reg = str(v[9] or "").strip().upper()
        cs = str(v[16] or "").strip().upper()
        gs = v[5] if isinstance(v[5], (int, float)) else 0
        alt = v[4] if isinstance(v[4], (int, float)) else 0
        on_gnd = v[14]

        if hx and hx in by_hex:
            existing = by_hex[hx]
            if ac_type and not existing.get("t"):
                existing["t"] = ac_type
            if reg and not existing.get("r"):
                existing["r"] = reg
            if is_heli_type(ac_type) and not existing.get("category"):
                existing["category"] = "A7"
            continue

        if (cs and cs in seen_cs) or (reg and reg in seen_cs):
            continue
        if on_gnd == 1 and gs < 15:
            continue

        ac_list.append({
            "hex": hx or ("fr" + (cs or reg)),
            "flight": cs or reg or hx.upper() or "UNKNOWN",
            "r": reg,
            "t": ac_type,
            "category": "A7" if is_heli_type(ac_type) else "",
            "alt_baro": alt,
            "gs": gs,
            "track": v[3] if isinstance(v[3], (int, float)) else 0,
            "baro_rate": v[15] if isinstance(v[15], (int, float)) else 0,
            "lat": lat,
            "lon": lon,
        })
        if hx:
            by_hex[hx] = ac_list[-1]
        if cs:
            seen_cs.add(cs)
        if reg:
            seen_cs.add(reg)

    return ac_list


def lookup_fr24_local(cs):
    cs_up = cs.strip().upper()
    for _, v in fr24_data.items():
        if isinstance(v, list) and len(v) >= 17:
            f_cs = str(v[16] or "").strip().upper()
            f_num = str(v[13] or "").strip().upper()
            if f_cs == cs_up or (f_num and f_num == cs_up):
                orig = str(v[11] or "").strip().upper()
                dest = str(v[12] or "").strip().upper()
                if orig and dest:
                    return orig, dest
    return "", ""


def resolve_routes(parsed_list, now):
    if not parsed_list:
        return
    adsbdb_budget = 2

    if len(ROUTE_CACHE) > 200:
        for k in list(ROUTE_CACHE.keys()):
            if now - ROUTE_CACHE[k][0] > 1800:
                del ROUTE_CACHE[k]

    for ac in parsed_list[:10]:
        cs = (ac.get("callsign") or "").strip().upper()
        if not cs or len(cs) < 3:
            continue
        cached = ROUTE_CACHE.get(cs)
        if cached and (now - cached[0] < 1800):
            continue

        prefix = cs[:3]
        is_carrier = (len(cs) > 3 and prefix.isalpha() and cs[3].isdigit())
        airline = AIRLINE_NAMES.get(prefix, "COMMERCIAL FLIGHT" if is_carrier else "PRIVATE / GA")

        if is_medevac_cs(cs):
            orig, dest = lookup_fr24_local(cs)
            if orig and dest:
                orig_c = orig[1:] if len(orig) == 4 and orig.startswith("K") else orig
                dest_c = dest[1:] if len(dest) == 4 and dest.startswith("K") else dest
                ROUTE_CACHE[cs] = (now, [orig_c[:3], dest_c[:3], "AIR AMBULANCE / EMS", get_airport_city(orig_c), get_airport_city(dest_c)])
            else:
                ROUTE_CACHE[cs] = (now, ["EMS", "LCL", "AIR AMBULANCE / EMS", "Medevac", "Local Sky"])
            continue

        if cs.startswith("N") and len(cs) >= 3 and cs[1].isdigit():
            if is_heli_type(ac.get("type", "")):
                ROUTE_CACHE[cs] = (now, ["FNL", "LCL", "HELICOPTER", "Local Area", "Low Airspace"])
            else:
                ROUTE_CACHE[cs] = (now, ["FNL", "LCL", "PRIVATE / GA", "Fort Collins", "Local Sky"])
            continue

        orig, dest = lookup_fr24_local(cs)
        need_adsbdb = (not (orig and dest)) or (prefix not in AIRLINE_NAMES and is_carrier)

        if need_adsbdb:
            if adsbdb_budget <= 0:
                if orig and dest:
                    orig_c = orig[1:] if len(orig) == 4 and orig.startswith("K") else orig
                    dest_c = dest[1:] if len(dest) == 4 and dest.startswith("K") else dest
                    ROUTE_CACHE[cs] = (now, [orig_c[:3], dest_c[:3], airline[:24], get_airport_city(orig_c), get_airport_city(dest_c)])
                continue
            adsbdb_budget -= 1
            j = https_get_json("api" + DOT + "adsbdb" + DOT + "com", "/v0/callsign/" + cs, timeout=4)
            resp = j.get("response") if isinstance(j, dict) else None
            fr = resp.get("flightroute") if isinstance(resp, dict) else None
            if not isinstance(fr, dict):
                fr = {}
            al_obj = fr.get("airline")
            al_name = al_obj.get("name") if isinstance(al_obj, dict) else None
            if al_name:
                airline = ascii_clean(al_name, 24).upper()

            o_obj = fr.get("origin") if isinstance(fr.get("origin"), dict) else {}
            d_obj = fr.get("destination") if isinstance(fr.get("destination"), dict) else {}
            for _ap in (o_obj, d_obj):
                _code = (_ap.get("iata_code") or _ap.get("icao_code") or "").strip().upper()
                if len(_code) == 4 and _code.startswith("K"):
                    _code = _code[1:]
                _muni = ascii_clean(_ap.get("municipality") or "", 16)
                if _code and _muni:
                    AIRPORT_CACHE[_code] = _muni

            if not (orig and dest):
                cand_o = o_obj.get("iata_code") or o_obj.get("icao_code") or ""
                cand_d = d_obj.get("iata_code") or d_obj.get("icao_code") or ""
                olat, olon = o_obj.get("latitude"), o_obj.get("longitude")
                dlat, dlon = d_obj.get("latitude"), d_obj.get("longitude")
                if cand_o and cand_d and route_passes_near_home(olat, olon, dlat, dlon):
                    orig, dest = cand_o, cand_d
                    live_track = ac.get("track")
                    if live_track is not None and None not in (olat, olon, dlat, dlon):
                        fwd = initial_bearing(float(olat), float(olon), float(dlat), float(dlon))
                        rev = initial_bearing(float(dlat), float(dlon), float(olat), float(olon))
                        if angle_diff(float(live_track), rev) + 35.0 < angle_diff(float(live_track), fwd):
                            orig, dest = dest, orig

        if orig and dest:
            orig_c = orig[1:] if len(orig) == 4 and orig.startswith("K") else orig
            dest_c = dest[1:] if len(dest) == 4 and dest.startswith("K") else dest
            res = [orig_c[:3], dest_c[:3], airline[:24], get_airport_city(orig_c), get_airport_city(dest_c)]
        else:
            res = [cs[:6], "AIR", airline[:24], "En Route", "Airspace"] if is_carrier else ["FNL", "LCL", "LOCAL FLIGHT", "Fort Collins", "Local Sky"]

        ROUTE_CACHE[cs] = (now, res)


def get_route_tuple(cs):
    u = (cs or "").strip().upper()
    if u in ROUTE_CACHE:
        return ROUTE_CACHE[u][1]
    if u.startswith("N") and len(u) >= 3 and u[1].isdigit():
        return ["FNL", "LCL", "PRIVATE / GA", "Fort Collins", "Local Sky"]
    prefix = u[:3]
    return [u[:6] or "AIR", "...", AIRLINE_NAMES.get(prefix, "SCANNING ROUTE"), "", ""]


def parse_aircraft(ac_list):
    parsed = []
    for ac in ac_list:
        lat, lon = ac.get("lat"), ac.get("lon")
        if lat is None or lon is None:
            continue
        dist = haversine_nm(HOME_LAT, HOME_LON, lat, lon)
        if dist > RADIUS_NM:
            continue
        alt = ac.get("alt_baro", ac.get("alt_geom", 0))
        gs = ac.get("gs", 0) or 0
        if alt == "ground":
            alt_g = ac.get("alt_geom", 0)
            if isinstance(alt_g, (int, float)) and alt_g > 0 and gs >= 15:
                alt = alt_g
            elif gs >= 20:
                alt = 0
            else:
                continue
        cs = ascii_clean(ac.get("flight") or ac.get("r") or ac.get("hex") or "UNKNOWN", 10).upper()
        reg = ascii_clean(ac.get("r") or cs, 10).upper()
        ac_type = ascii_clean(ac.get("t") or "", 6).upper()
        cat = ascii_clean(ac.get("category") or "", 4).upper()
        sqk_raw = ascii_clean(ac.get("squawk") or "", 6)
        emerg_raw = ascii_clean(ac.get("emergency") or "", 12).lower()
        sqk_alert = ""
        if sqk_raw in ("7500", "7600", "7700"):
            sqk_alert = sqk_raw
        elif emerg_raw in ("general", "7700"):
            sqk_alert = "7700"
        elif emerg_raw in ("noradio", "7600"):
            sqk_alert = "7600"
        elif emerg_raw in ("unlawful", "7500"):
            sqk_alert = "7500"
        brg = initial_bearing(HOME_LAT, HOME_LON, lat, lon)
        bear = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int((brg + 22.5) // 45) % 8]
        parsed.append({
            "callsign": cs,
            "reg": reg,
            "type": ac_type,
            "cat": cat,
            "alt": int(alt) if isinstance(alt, (int, float)) else 0,
            "gs": float(gs) if isinstance(gs, (int, float)) else 0.0,
            "track": int(ac.get("track", 0) or 0),
            "vrate": int(ac.get("baro_rate", 0) or 0),
            "lat": float(lat),
            "lon": float(lon),
            "bear": bear,
            "dist": dist,
            "heli": 1 if (cat == "A7" or is_heli_type(ac_type)) else 0,
            "med": 1 if (emerg_raw == "lifeguard" or is_medevac_cs(cs)) else 0,
            "sqk": sqk_alert,
        })
    parsed.sort(key=lambda x: (0 if x["sqk"] else 1, x["dist"]))
    return parsed


def shorten_nws_cond(raw):
    s = ascii_clean(raw or "", 64)
    if not s:
        return "Clear"
    # If two-part forecast ("A then B"), prioritize precipitation/storm clause, else first clause
    if " then " in s:
        parts = [p.strip() for p in s.split(" then ") if p.strip()]
        chosen = parts[0]
        for p in parts:
            pl = p.lower()
            if any(k in pl for k in ("thunder", "snow", "sleet", "rain", "shower", "drizzle", "flurr")):
                chosen = p
                break
        s = chosen
    sl = s.lower()
    if "thunder" in sl or "t-storm" in sl:
        return "Thunderstorm"
    if "blizzard" in sl:
        return "Blizzard"
    if "sleet" in sl or "freezing" in sl:
        return "Freezing Mix"
    if "snow" in sl or "flurr" in sl:
        return "Snow Showers" if ("shower" in sl or "chance" in sl or "flurr" in sl) else "Snow"
    if "rain" in sl or "shower" in sl or "drizzle" in sl:
        if "slight" in sl or "chance" in sl or "isolated" in sl:
            return "Chance Rain"
        return "Rain Showers" if "shower" in sl else ("Light Rain" if ("light" in sl or "drizzle" in sl) else "Rain")
    if "fog" in sl:
        return "Foggy"
    if "haze" in sl or "smoke" in sl:
        return "Hazy"
    if "mostly sunny" in sl:
        return "Mostly Sunny"
    if "partly sunny" in sl:
        return "Partly Sunny"
    if "sunny" in sl:
        return "Sunny"
    if "mostly clear" in sl:
        return "Mostly Clear"
    if "clear" in sl:
        return "Clear Skies"
    if "partly cloudy" in sl:
        return "Partly Cloudy"
    if "mostly cloudy" in sl:
        return "Mostly Cloudy"
    if "cloudy" in sl or "overcast" in sl:
        return "Overcast"
    return s[:20]


def eff_cloud_desc(eff, is_day=True):
    if eff < 20.0:
        return "Sunny" if is_day else "Clear Skies"
    if eff < 45.0:
        return "Mostly Sunny" if is_day else "Mostly Clear"
    if eff < 70.0:
        return "Partly Sunny" if is_day else "Partly Cloudy"
    if eff < 88.0:
        return "Mostly Cloudy"
    return "Overcast"


def fetch_weather_nws():
    host = "api" + DOT + "weather" + DOT + "gov"
    nws_ua = "ChumbyWeather/1.0 (denver-co)"
    raw_fc = curl_get("https://" + host + "/gridpoints/BOU/66,90/forecast", timeout=8, ua=nws_ua)
    raw_hr = curl_get("https://" + host + "/gridpoints/BOU/66,90/forecast/hourly", timeout=8, ua=nws_ua)
    if not raw_fc or not raw_hr:
        return False
    try:
        j_fc = json.loads(raw_fc.decode("utf-8", "ignore"))
        j_hr = json.loads(raw_hr.decode("utf-8", "ignore"))
    except Exception:
        return False

    fc_periods = (j_fc.get("properties") or {}).get("periods") if isinstance(j_fc, dict) else None
    hr_periods = (j_hr.get("properties") or {}).get("periods") if isinstance(j_hr, dict) else None
    if not fc_periods or not hr_periods:
        return False

    cur = hr_periods[0]
    cur_temp = cur.get("temperature")
    if cur_temp is None:
        return False

    weather_state["temp"] = str(int(round(float(cur_temp))))
    weather_state["cond"] = shorten_nws_cond(cur.get("shortForecast"))
    weather_state["isday"] = "1" if cur.get("isDaytime", True) else "0"

    w_raw = ascii_clean(cur.get("windSpeed") or "", 24)
    w_nums = [int(tok) for tok in w_raw.split() if tok.isdigit()]
    weather_state["wind"] = "{} mph".format(max(w_nums) if w_nums else 0)

    hum_obj = cur.get("relativeHumidity")
    hum_val = hum_obj.get("value") if isinstance(hum_obj, dict) else None
    if hum_val is not None:
        weather_state["hum"] = "{}%".format(int(round(float(hum_val))))

    # Group NWS 7-day forecast periods by calendar date (YYYY-MM-DD)
    by_date = {}
    date_order = []
    for p in fc_periods:
        st = str(p.get("startTime") or "")
        if len(st) < 10:
            continue
        dkey = st[:10]
        if dkey not in by_date:
            by_date[dkey] = {"hi": None, "lo": None, "day_cond": None, "night_cond": None}
            date_order.append(dkey)
        tval = p.get("temperature")
        if p.get("isDaytime"):
            if by_date[dkey]["hi"] is None and tval is not None:
                by_date[dkey]["hi"] = int(round(float(tval)))
            if by_date[dkey]["day_cond"] is None:
                by_date[dkey]["day_cond"] = shorten_nws_cond(p.get("shortForecast"))
        else:
            if by_date[dkey]["lo"] is None and tval is not None:
                by_date[dkey]["lo"] = int(round(float(tval)))
            if by_date[dkey]["night_cond"] is None:
                by_date[dkey]["night_cond"] = shorten_nws_cond(p.get("shortForecast"))

    if date_order:
        today = by_date[date_order[0]]
        hi0 = today["hi"] if today["hi"] is not None else int(round(float(cur_temp)))
        lo0 = today["lo"] if today["lo"] is not None else hi0
        if lo0 > hi0:
            lo0 = min(hi0, int(round(float(cur_temp))))
        weather_state["hilo"] = "H:{}F  L:{}F".format(hi0, lo0)

        wdays = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
        fc_days = []
        for dkey in date_order[1:4]:
            info = by_date[dkey]
            try:
                tm = time.strptime(dkey, "%Y-%m-%d")
                d_lbl = wdays[tm.tm_wday]
            except Exception:
                d_lbl = dkey[5:]
            hi_d = info["hi"] if info["hi"] is not None else (info["lo"] if info["lo"] is not None else hi0)
            lo_d = info["lo"] if info["lo"] is not None else hi_d
            fc_days.append({
                "d": d_lbl,
                "hi": str(hi_d),
                "lo": str(lo_d),
                "cond": info["day_cond"] or info["night_cond"] or "Clear",
            })
        weather_state["days"] = fc_days
    return True


def fetch_weather_openmeteo():
    host = "api" + DOT + "open-meteo" + DOT + "com"
    path = (
        "/v1/forecast?latitude={}&longitude={}"
        "&current=temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,is_day,cloud_cover_low,cloud_cover_mid,cloud_cover_high"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min"
        "&hourly=weather_code,cloud_cover_low,cloud_cover_mid,cloud_cover_high"
        "&temperature_unit=fahrenheit&wind_speed_unit=mph&timezone=America%2FDenver&forecast_days=4"
    ).format(HOME_LAT, HOME_LON)
    j = https_get_json(host, path, timeout=8)
    cur = j.get("current") if isinstance(j, dict) else None
    daily = j.get("daily") if isinstance(j, dict) else None
    hourly = j.get("hourly") if isinstance(j, dict) else None
    if isinstance(cur, dict) and "temperature_2m" in cur:
        code = int(cur.get("weather_code", 0))
        is_day = (int(cur.get("is_day", 1)) != 0)
        hi_arr = daily.get("temperature_2m_max") if isinstance(daily, dict) else None
        lo_arr = daily.get("temperature_2m_min") if isinstance(daily, dict) else None
        dc_arr = daily.get("weather_code") if isinstance(daily, dict) else None
        dt_arr = daily.get("time") if isinstance(daily, dict) else None
        weather_state["temp"] = str(int(round(cur["temperature_2m"])))
        if code <= 3:
            c_lo = float(cur.get("cloud_cover_low", 0) or 0)
            c_mi = float(cur.get("cloud_cover_mid", 0) or 0)
            c_hi = float(cur.get("cloud_cover_high", 0) or 0)
            weather_state["cond"] = eff_cloud_desc(max(c_lo, c_mi * 0.75, c_hi * 0.35), is_day)
        else:
            weather_state["cond"] = WMO_DESC.get(code, "Clear")
        if hi_arr and lo_arr:
            weather_state["hilo"] = "H:{}F  L:{}F".format(int(round(hi_arr[0])), int(round(lo_arr[0])))
        weather_state["wind"] = "{} mph".format(int(round(cur.get("wind_speed_10m", 0))))
        weather_state["hum"] = "{}%".format(int(round(cur.get("relative_humidity_2m", 0))))
        weather_state["isday"] = "1" if is_day else "0"

        h_time = hourly.get("time") if isinstance(hourly, dict) else None
        h_wmo = hourly.get("weather_code") if isinstance(hourly, dict) else None
        h_lo = hourly.get("cloud_cover_low") if isinstance(hourly, dict) else None
        h_mi = hourly.get("cloud_cover_mid") if isinstance(hourly, dict) else None
        h_hi = hourly.get("cloud_cover_high") if isinstance(hourly, dict) else None

        wdays = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
        fc_days = []
        if dt_arr and hi_arr and lo_arr:
            for idx in range(1, min(4, len(dt_arr), len(hi_arr), len(lo_arr))):
                dstr = str(dt_arr[idx])
                try:
                    tm = time.strptime(dstr, "%Y-%m-%d")
                    d_lbl = wdays[tm.tm_wday]
                except Exception:
                    d_lbl = "D+" + str(idx)
                d_cond = None
                if h_time and h_wmo and h_lo and h_mi and h_hi:
                    eff_sum = 0.0
                    eff_cnt = 0
                    max_precip = 0
                    for hi_i in range(len(h_time)):
                        ts_s = str(h_time[hi_i])
                        if ts_s.startswith(dstr) and len(ts_s) >= 13:
                            hr = int(ts_s[11:13])
                            if 9 <= hr <= 17:
                                wv = int(h_wmo[hi_i] or 0)
                                if wv >= 51 and wv > max_precip:
                                    max_precip = wv
                                eff_sum += max(float(h_lo[hi_i] or 0), float(h_mi[hi_i] or 0) * 0.75, float(h_hi[hi_i] or 0) * 0.35)
                                eff_cnt += 1
                    if max_precip >= 51:
                        d_cond = WMO_DESC.get(max_precip, "Rain")
                    elif eff_cnt > 0:
                        d_cond = eff_cloud_desc(eff_sum / eff_cnt, True)
                if not d_cond:
                    d_code = int(dc_arr[idx]) if (dc_arr and idx < len(dc_arr) and dc_arr[idx] is not None) else 0
                    d_cond = WMO_DESC.get(d_code, "Clear")
                fc_days.append({
                    "d": d_lbl,
                    "hi": str(int(round(hi_arr[idx]))),
                    "lo": str(int(round(lo_arr[idx]))),
                    "cond": d_cond,
                })
        weather_state["days"] = fc_days
        return True
    return False


def fetch_weather():
    if fetch_weather_nws():
        return True
    return fetch_weather_openmeteo()


def format_commas(n):
    return "{:,}".format(int(n))


def write_outputs(parsed_list, now):
    ensure_www_dir()
    top = parsed_list[:10]
    lines = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<flights ts="{}" count="{}" temp="{}" cond="{}" hilo="{}" wind="{}" hum="{}" isday="{}">'.format(
            int(now),
            len(top),
            xml_attr(weather_state["temp"], 8),
            xml_attr(weather_state["cond"], 22),
            xml_attr(weather_state["hilo"], 20),
            xml_attr(weather_state["wind"], 12),
            xml_attr(weather_state["hum"], 8),
            xml_attr(weather_state.get("isday", "1"), 2),
        ),
    ]

    first_lv = {
        "ts": str(int(now)),
        "count": str(len(top)),
        "temp": weather_state["temp"],
        "cond": weather_state["cond"],
    }

    for idx, ac in enumerate(top):
        orig, dest, airline, o_city, d_city = get_route_tuple(ac["callsign"])
        alt_num = format_commas(ac["alt"])
        alt_str = "{} ft".format(alt_num)
        spd_str = "{} mph".format(int(round(ac["gs"] * 1.15078)))
        dist_mi_val = ac["dist"] * 1.15078
        dist_str = "{:.1f} mi".format(dist_mi_val)
        lines.append(
            '  <flight cs="{}" reg="{}" airline="{}" orig="{}" dest="{}" ocity="{}" dcity="{}" '
            'alt="{}" altnum="{}" altft="{}" spd="{}" kt="{}" dist="{}" distmi="{:.1f}" distnm="{:.1f}" bear="{}" '
            'lat="{:.5f}" lon="{:.5f}" type="{}" cat="{}" heli="{}" med="{}" sqk="{}" hdg="{}" vrate="{}"/>'.format(
                xml_attr(ac["callsign"], 10),
                xml_attr(ac["reg"], 10),
                xml_attr(airline, 24),
                xml_attr(orig, 6),
                xml_attr(dest, 6),
                xml_attr(o_city, 16),
                xml_attr(d_city, 16),
                xml_attr(alt_str, 14),
                xml_attr(alt_num, 10),
                int(ac["alt"]),
                xml_attr(spd_str, 12),
                int(round(ac["gs"])),
                xml_attr(dist_str, 12),
                dist_mi_val,
                ac["dist"],
                xml_attr(ac["bear"], 3),
                ac["lat"],
                ac["lon"],
                xml_attr(ac["type"], 6),
                xml_attr(ac["cat"], 4),
                ac["heli"],
                ac["med"],
                xml_attr(ac.get("sqk", ""), 6),
                ac["track"],
                ac["vrate"],
            )
        )
        if idx == 0:
            first_lv.update({
                "cs": ac["callsign"],
                "airline": airline,
                "orig": orig,
                "dest": dest,
                "ocity": o_city,
                "dcity": d_city,
                "alt": alt_str,
                "spd": spd_str,
                "dist": dist_str,
            })

    for fd in weather_state.get("days", [])[:3]:
        lines.append(
            '  <day d="{}" hi="{}" lo="{}" cond="{}"/>'.format(
                xml_attr(fd.get("d", ""), 6),
                xml_attr(fd.get("hi", "--"), 6),
                xml_attr(fd.get("lo", "--"), 6),
                xml_attr(fd.get("cond", "Clear"), 22),
            )
        )

    lines.append("</flights>\n")
    atomic_write(os.path.join(WWW_DIR, "flight.xml"), "\n".join(lines).encode("ascii", "ignore"))

    lv_pairs = ["{}={}".format(k, quote_plus(ascii_clean(v, 32))) for k, v in sorted(first_lv.items())]
    atomic_write(os.path.join(WWW_DIR, "flight.txt"), ("&".join(lv_pairs) + "\n").encode("ascii", "ignore"))


def run_once(ep_idx=0):
    fetched_raw = b""
    for attempt in range(len(ENDPOINTS)):
        url = ENDPOINTS[(ep_idx + attempt) % len(ENDPOINTS)]
        raw = curl_get(url, timeout=5, ua="ChumbyRadar/1.0")
        if raw and b'"ac"' in raw:
            fetched_raw = raw
            ep_idx = (ep_idx + attempt) % len(ENDPOINTS)
            break
    if not fetched_raw:
        ep_idx = (ep_idx + 1) % len(ENDPOINTS)

    now = time.time()
    refresh_fr24(now)
    merged = merge_with_fr24(fetched_raw)
    parsed = parse_aircraft(merged)
    resolve_routes(parsed, now)
    write_outputs(parsed, now)
    return ep_idx, len(parsed)


def main():
    ensure_www_dir()
    once_mode = "--once" in sys.argv
    cycle = 0
    ep_idx = 0
    last_weather_ts = 0.0
    weather_ok = False

    while True:
        loop_start = time.time()
        now = loop_start
        if (not weather_ok and (now - last_weather_ts >= 10.0)) or (now - last_weather_ts >= 600.0):
            try:
                if fetch_weather():
                    weather_ok = True
                last_weather_ts = now
            except Exception:
                last_weather_ts = now

        try:
            ep_idx, _ = run_once(ep_idx)
        except Exception:
            pass

        if once_mode:
            break

        cycle += 1
        if cycle % 10 == 0:
            gc.collect()

        elapsed = time.time() - loop_start
        time.sleep(max(1.0, 5.0 - elapsed))


if __name__ == "__main__":
    main()
