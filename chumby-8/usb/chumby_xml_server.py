#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Lightweight local www.chumby.com / xml.chumby.com XAPI server (port 80) for Chumby 8 (800x600).
Implements Chumby Control Panel 5.0 XAPI (/xapis/...) + /xml/controlpanel + legacy /xml/...
Serves 4 native Chumby channels (All Widgets, Chumby 8 Classics, Flight Tracker, Clocks & Weather)
with 10 unique widget UUIDs and 80x60 JPEG thumbnails, with zero writes to /psp.
"""
import BaseHTTPServer
import SocketServer
import hashlib
import os
import random
import sys
import time
import urlparse

PORT = int(os.environ.get("CHUMBY_XML_PORT", "80"))
SWF_BASE = "http://127.0.0.1:8080"
WWW_DIR = "/tmp/www"
CHUMBY_GUID = "00000000-0000-0000-0000-000000000008"
USER_GUID = "00000000-0000-0000-0000-000000000000"

CROSSDOMAIN_XML = (
    '<?xml version="1.0"?>\n'
    '<!DOCTYPE cross-domain-policy SYSTEM "http://www.adobe.com/xml/dtds/cross-domain-policy.dtd">\n'
    '<cross-domain-policy>\n'
    '  <site-control permitted-cross-domain-policies="all"/>\n'
    '  <allow-access-from domain="*" to-ports="*"/>\n'
    '</cross-domain-policy>\n'
)

# Unique UUID per widget (CRITICAL: WidgetCache keys on <widget id="..."/>)
WIDGETS = {
    "radar": {
        "wid": "28000000-0000-0000-0000-000000000001",
        "name": "Denver OSM Radar",
        "desc": "Live 20nm dark OSM radar with animated aircraft, POIs, clock and weather",
        "swf": "radar.swf",
        "thumb": "thumb_radar.jpg",
        "time": 30,
        "data": True,
    },
    "flight": {
        "wid": "28000000-0000-0000-0000-000000000005",
        "name": "AvioMini Flight Card",
        "desc": "Sky-card nearby aircraft view with architectural airline livery and route",
        "swf": "flight.swf",
        "thumb": "thumb_flight.jpg",
        "time": 30,
        "data": True,
    },
    "duo": {
        "wid": "28000000-0000-0000-0000-000000000003",
        "name": "Overhead Duo Spotlight",
        "desc": "Side-by-side spotlight cards for the two closest overhead aircraft",
        "swf": "duo.swf",
        "thumb": "thumb_duo.jpg",
        "time": 30,
        "data": True,
    },
    "ledwall": {
        "wid": "28000000-0000-0000-0000-000000000002",
        "name": "Dot-Matrix LED Wall",
        "desc": "5x7 dot-matrix LED wall with giant airline emblem and live telemetry",
        "swf": "ledwall.swf",
        "thumb": "thumb_ledwall.jpg",
        "time": 30,
        "data": True,
    },
    "ledboard": {
        "wid": "28000000-0000-0000-0000-000000000006",
        "name": "LED Departure Board",
        "desc": "High-contrast airport LED departure board with airline logos",
        "swf": "ledboard.swf",
        "thumb": "thumb_ledboard.jpg",
        "time": 30,
        "data": True,
    },
    "overhead": {
        "wid": "28000000-0000-0000-0000-000000000007",
        "name": "Overhead Flight Table",
        "desc": "8-row nearby aircraft arrival and departure table",
        "swf": "overhead.swf",
        "thumb": "thumb_overhead.jpg",
        "time": 30,
        "data": True,
    },
    "weather": {
        "wid": "28000000-0000-0000-0000-000000000008",
        "name": "Denver Weather Clock",
        "desc": "Live clock, date, and 3-day Denver weather card",
        "swf": "weather.swf",
        "thumb": "thumb_weather.jpg",
        "time": 30,
        "data": True,
    },
    "gehry": {
        "wid": "28000000-0000-0000-0000-000000000009",
        "name": "Frank Gehry Watch Clock",
        "desc": "Fossil x Frank Gehry LCD watch face",
        "swf": "gehry.swf",
        "thumb": "thumb_gehry.jpg",
        "time": 30,
        "data": False,
    },
    # Optional third-party SWF clocks (drop your own .swf + thumb_*.jpg into /tmp/www/ and uncomment):
    # "industrious": {
    #     "wid": "28000000-0000-0000-0000-000000000010",
    #     "name": "Industrious Clock",
    #     "desc": "Classic Yugo Nakamura hand-drawn time-sketching clock",
    #     "swf": "industrious.swf",
    #     "thumb": "thumb_industrious.jpg",
    #     "time": 30,
    #     "data": False,
    # },
    # "clockblock": {
    #     "wid": "28000000-0000-0000-0000-000000000012",
    #     "name": "ClockBlock",
    #     "desc": "Classic wooden-block stacking clock",
    #     "swf": "clockblock.swf",
    #     "thumb": "thumb_clockblock.jpg",
    #     "time": 30,
    #     "data": False,
    # },
}

CHANNELS = [
    {
        "id": "18111111-1111-1111-1111-111111111101",
        "name": "All Widgets",
        "desc": "All 8 custom Chumby 8 flight, weather, and clock apps",
        "widgets": [
            "radar", "flight", "duo", "ledwall", "ledboard", "overhead",
            "weather", "gehry"
        ],
    },
    {
        "id": "18111111-1111-1111-1111-111111111102",
        "name": "Chumby 8 Classics",
        "desc": "OSM Radar, AvioMini, Duo Spotlight, LED Wall, and Gehry Clock",
        "widgets": ["radar", "flight", "duo", "ledwall", "gehry"],
    },
    {
        "id": "18111111-1111-1111-1111-111111111103",
        "name": "Flight Tracker",
        "desc": "All 6 live ADS-B flight tracking apps",
        "widgets": ["radar", "flight", "duo", "ledwall", "ledboard", "overhead"],
    },
    {
        "id": "18111111-1111-1111-1111-111111111104",
        "name": "Clocks & Weather",
        "desc": "Denver Weather Clock and Frank Gehry Watch Clock",
        "widgets": ["weather", "gehry"],
    },
    {
        "id": "18111111-1111-1111-1111-111111111105",
        "name": "Shuffled Mix",
        "desc": "Randomized 24-app rotation of all 8 flight, weather, and clock apps",
        "widgets": [
            "radar", "flight", "duo", "ledwall", "ledboard", "overhead",
            "weather", "gehry"
        ],
        "shuffle": True,
    },
]

CHANNELS_BY_ID = dict((c["id"], c) for c in CHANNELS)
active_channel_id = CHANNELS[0]["id"]
_cp_md5_cache = None


def xml_esc(s):
    return (str(s)
            .replace("&", "&amp;")
            .replace("<", "&lt;")
            .replace(">", "&gt;")
            .replace('"', "&quot;"))


def get_local_cp_md5():
    global _cp_md5_cache
    if _cp_md5_cache:
        return _cp_md5_cache
    cp_path = os.path.join(WWW_DIR, "controlpanel.swf")
    if os.path.exists(cp_path):
        try:
            h = hashlib.md5()
            with open(cp_path, "rb") as f:
                while True:
                    chunk = f.read(65536)
                    if not chunk:
                        break
                    h.update(chunk)
            _cp_md5_cache = h.hexdigest()
            return _cp_md5_cache
        except Exception:
            pass
    return "dc8f87d22dccaaac92c516cb28b7329c"


def render_xapi_authorize(guid):
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<chumby id="{guid}" subscribed="true"><name>Chumby 8</name></chumby>\n'
    ).format(guid=xml_esc(guid or CHUMBY_GUID))


def render_xapi_device(guid):
    ch = CHANNELS_BY_ID.get(active_channel_id, CHANNELS[0])
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<chumby updated="2026-12-29 19:00:00 UTC" authorized="2026-12-29 19:00:00 UTC" '
        'created="2014-03-09 23:27:26 UTC" id="{guid}">'
        '<name>Chumby 8</name>'
        '<user id="{uid}">chumby</user>'
        '<profile id="{cid}">{cname}</profile>'
        '</chumby>\n'
    ).format(
        guid=xml_esc(guid or CHUMBY_GUID),
        uid=USER_GUID,
        cid=ch["id"],
        cname=xml_esc(ch["name"]),
    )


def render_xapi_profile_list():
    items = []
    for c in CHANNELS:
        first_w = WIDGETS[c["widgets"][0]]
        items.append(
            '  <profile id="{cid}">\n'
            '    <name>{cname}</name>\n'
            '    <description>{cdesc}</description>\n'
            '    <user id="{uid}">chumby</user>\n'
            '    <info type="Profile" updated="2026-12-29 19:00:00 UTC" pending="0" master="false"/>\n'
            '    <widget_instances count="{cnt}" thumbnail="{base}/{thumb}"/>\n'
            '  </profile>'.format(
                cid=c["id"],
                cname=xml_esc(c["name"]),
                cdesc=xml_esc(c["desc"]),
                uid=USER_GUID,
                cnt=len(c["widgets"]),
                base=SWF_BASE,
                thumb=first_w["thumb"],
            )
        )
    return '<?xml version="1.0" encoding="UTF-8"?>\n<profiles>\n' + "\n".join(items) + '\n</profiles>\n'


def render_xapi_profile_show(channel_id):
    ch = CHANNELS_BY_ID.get(channel_id)
    if ch is None:
        ch = CHANNELS_BY_ID.get(active_channel_id, CHANNELS[0])

    instances_xml = []
    ch_suffix = ch["id"][-2:]
    widget_keys = list(ch["widgets"])
    if ch.get("shuffle"):
        # Build 3 freshly shuffled passes (30 rotations) with no back-to-back repeats
        seq = []
        for _pass in range(3):
            bag = list(widget_keys)
            random.shuffle(bag)
            if seq and len(bag) > 1 and bag[0] == seq[-1]:
                bag[0], bag[-1] = bag[-1], bag[0]
            seq.extend(bag)
        widget_keys = seq

    for idx, key in enumerate(widget_keys):
        w = WIDGETS[key]
        inst_id = "38000000-0000-0000-00{}-0000000000{:02d}".format(ch_suffix, idx + 1)
        params = [
            '        <parameter name="PREVENT_CACHING" value="true"/>'
        ]
        if w["data"]:
            params.append(
                '        <parameter name="dataUrl" value="{}/flight.xml"/>'.format(SWF_BASE)
            )
        instances_xml.append(
            '    <widget_instance id="{inst_id}" sort_order="{order}">\n'
            '      <name>{name}</name>\n'
            '      <info access="private" created="2026-12-29 19:00:00 UTC" updated="2026-12-29 19:00:00 UTC"/>\n'
            '      <play mode="timeout" time="{time}"/>\n'
            '      <rating value="5"/>\n'
            '      <buddy accepted="true" forward="false"/>\n'
            '      <widget id="{wid}">\n'
            '        <name>{name}</name>\n'
            '        <description>{desc}</description>\n'
            '        <version>2.12</version>\n'
            '        <play mode="timeout" time="{time}"/>\n'
            '        <security approval="approved" access="publicplus" sendable="false" deleteable="false" virtualable="true" previewable="true"/>\n'
            '        <user id="{uid}" username="chumby">chumby</user>\n'
            '        <thumbnail href="{base}/{thumb}" contenttype="image/jpeg"/>\n'
            '        <movie href="{base}/{swf}" contenttype="application/x-shockwave-flash"/>\n'
            '        <rating value="5" count="10"/>\n'
            '      </widget>\n'
            '      <parameters>\n'
            '{params}\n'
            '      </parameters>\n'
            '    </widget_instance>'.format(
                inst_id=inst_id,
                order=idx + 1,
                wid=w["wid"],
                name=xml_esc(w["name"]),
                desc=xml_esc(w["desc"]),
                time=w["time"],
                uid=USER_GUID,
                base=SWF_BASE,
                swf=w["swf"],
                thumb=w["thumb"],
                params="\n".join(params),
            )
        )

    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<profile id="{cid}">\n'
        '  <name>{cname}</name>\n'
        '  <description>{cdesc}</description>\n'
        '  <user id="{uid}">chumby</user>\n'
        '  <info type="Profile" updated="2026-12-29 19:00:00 UTC" pending="0" master="false"/>\n'
        '  <widget_instances>\n'
        '{instances}\n'
        '  </widget_instances>\n'
        '</profile>\n'
    ).format(
        cid=ch["id"],
        cname=xml_esc(ch["name"]),
        cdesc=xml_esc(ch["desc"]),
        uid=USER_GUID,
        instances="\n".join(instances_xml),
    )


def render_download_cp():
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<controlpanel>\n'
        '  <url>{base}/controlpanel.swf</url>\n'
        '  <compressed>false</compressed>\n'
        '  <filename>controlpanel.swf</filename>\n'
        '  <md5>{md5}</md5>\n'
        '  <location>/tmp</location>\n'
        '  <launchname>controlpanel.swf</launchname>\n'
        '  <parameters></parameters>\n'
        '</controlpanel>\n'
    ).format(base=SWF_BASE, md5=get_local_cp_md5())


class ThreadedHTTPServer(SocketServer.ThreadingMixIn, BaseHTTPServer.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


class ChumbyXMLHandler(BaseHTTPServer.BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        sys.stdout.write("[xml] %s - %s\n" % (self.address_string(), fmt % args))
        sys.stdout.flush()

    def _send(self, body, content_type="text/xml; charset=utf-8", status=200):
        data = body.encode("utf-8") if not isinstance(body, bytes) else body
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        self.wfile.write(data)

    def _handle(self, post_body=""):
        global active_channel_id
        parsed = urlparse.urlparse(self.path)
        path = parsed.path or "/"
        qs = urlparse.parse_qs(parsed.query)
        if post_body and "=" in post_body and not post_body.lstrip().startswith("<"):
            pqs = urlparse.parse_qs(post_body)
            for k, v in pqs.items():
                if k not in qs:
                    qs[k] = v

        def qget(name, default=""):
            vals = qs.get(name)
            return vals[0] if vals else default

        parts = [p for p in path.split("/") if p]

        if path == "/crossdomain.xml":
            self._send(CROSSDOMAIN_XML)
            return

        if path.startswith("/xml/controlpanel"):
            self._send(render_download_cp())
            return

        if path.startswith("/xapis/auth/create"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<oauth_session valid_for="100000">local-chumby8-session-token</oauth_session>\n')
            return

        if path.startswith("/xapis/device/authorize"):
            guid = parts[3] if len(parts) >= 4 else qget("id", CHUMBY_GUID)
            self._send(render_xapi_authorize(guid))
            return

        if path.startswith("/xapis/device/component"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<component build="1.0.8"><name>chumbrowser</name><url></url><md5></md5></component>\n')
            return

        if path.startswith("/xapis/device/set_default_profile"):
            pid = qget("profile", "") or qget("profile_id", "") or qget("id", "")
            if not pid and len(parts) >= 4:
                pid = parts[3]
            if pid in CHANNELS_BY_ID:
                active_channel_id = pid
            self._send(render_xapi_device(CHUMBY_GUID))
            return

        if path.startswith("/xapis/device/index"):
            guid = parts[3] if len(parts) >= 4 else qget("id", CHUMBY_GUID)
            self._send(render_xapi_device(guid))
            return

        if path.startswith("/xapis/profile/list"):
            self._send(render_xapi_profile_list())
            return

        if path.startswith("/xapis/profile/show"):
            pid = parts[3] if len(parts) >= 4 else qget("id", active_channel_id)
            if pid not in CHANNELS_BY_ID:
                pid = active_channel_id
            self._send(render_xapi_profile_show(pid))
            return

        if path.startswith("/xapis/message/inbox"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<inbox />\n')
            return

        if path.startswith("/xapis/notify/list"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<notifications count="0" timestamp="%d"/>\n' % int(time.time()))
            return

        if path.startswith("/xapis/"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<ok/>\n')
            return

        if path.startswith("/xml/authorize"):
            self._send(render_xapi_authorize(qget("id", CHUMBY_GUID)))
            return

        if path.startswith("/xml/chumbies"):
            guid = parts[2] if len(parts) >= 3 else qget("id", CHUMBY_GUID)
            self._send(render_xapi_device(guid))
            return

        if path.startswith("/xml/setprofile"):
            pid = qget("profile_id", "") or qget("profile", "")
            if pid in CHANNELS_BY_ID:
                active_channel_id = pid
            self._send(render_xapi_profile_show(active_channel_id))
            return

        if path.startswith("/xml/profiles") or path.startswith("/xml/profileinfo"):
            pid = parts[2] if len(parts) >= 3 else qget("id", active_channel_id)
            self._send(render_xapi_profile_show(pid))
            return

        if path.startswith("/manifest") or path.startswith("/duas") or path.startswith("/xml/"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<ok/>\n')
            return

        self._send('<html><body>Chumby 8 Local XAPI Server OK</body></html>\n', content_type="text/html")

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0") or "0")
        body = self.rfile.read(length) if length > 0 else ""
        self._handle(body)

    def do_GET(self):
        self._handle("")


def main():
    srv = ThreadedHTTPServer(("0.0.0.0", PORT), ChumbyXMLHandler)
    sys.stdout.write("[xml] Listening on 0.0.0.0:%d (active channel: %s)\n" % (PORT, active_channel_id))
    sys.stdout.flush()
    srv.serve_forever()


if __name__ == "__main__":
    main()
