#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Lightweight local xml.chumby.com server (port 80) for Chumby One.
Runs inside Debian Wheezy chroot (/mnt/storage/deb, Python 2.7).
Serves 3 native Chumby channels (All Widgets, Flight Tracker, Clocks & Weather)
with unique widget UUIDs so WidgetCache and auto-rotation work cleanly,
bypassing Chumby.com's Unsubscribed Clock with zero writes to /psp.
"""
import BaseHTTPServer
import SocketServer
import os
import sys
import urlparse

PORT = int(os.environ.get("CHUMBY_XML_PORT", "80"))
SWF_BASE = "http://127.0.0.1:8080"
CHUMBY_GUID = "00000000-0000-0000-0000-000000000001"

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
    "flight": {
        "wid": "20000000-0000-0000-0000-000000000001",
        "name": "AvioMini Flight Card",
        "desc": "Live nearby aircraft card with airline livery and route",
        "swf": "flight.swf",
        "thumb": "thumb_flight.jpg",
        "time": 30,
        "data": True,
    },
    "radar": {
        "wid": "20000000-0000-0000-0000-000000000002",
        "name": "Denver Live Radar",
        "desc": "Live 25-mile ADS-B radar scope with Denver metro highways",
        "swf": "radar.swf",
        "thumb": "thumb_radar.jpg",
        "time": 30,
        "data": True,
    },
    "ledboard": {
        "wid": "20000000-0000-0000-0000-000000000003",
        "name": "LED Departure Board",
        "desc": "High-contrast airport LED board with airline logos",
        "swf": "ledboard.swf",
        "thumb": "thumb_ledboard.jpg",
        "time": 30,
        "data": True,
    },
    "overhead": {
        "wid": "20000000-0000-0000-0000-000000000004",
        "name": "Overhead Flight Table",
        "desc": "Compact 6-row nearby aircraft arrival and departure table",
        "swf": "overhead.swf",
        "thumb": "thumb_overhead.jpg",
        "time": 30,
        "data": True,
    },
    "weather": {
        "wid": "20000000-0000-0000-0000-000000000005",
        "name": "Denver Weather Clock",
        "desc": "Live clock, date, and Denver weather card",
        "swf": "weather.swf",
        "thumb": "thumb_weather.jpg",
        "time": 30,
        "data": True,
    },
    "gehry": {
        "wid": "20000000-0000-0000-0000-000000000006",
        "name": "Frank Gehry Watch Clock",
        "desc": "Fossil x Frank Gehry LCD watch face",
        "swf": "gehry.swf",
        "thumb": "thumb_gehry.jpg",
        "time": 30,
        "data": False,
    },
    "ringclock": {
        "wid": "20000000-0000-0000-0000-000000000007",
        "name": "Ring Clock",
        "desc": "Native 320x240 concentric rainbow ring clock",
        "swf": "ringclock.swf",
        "thumb": "thumb_ringclock.jpg",
        "time": 30,
        "data": False,
    },
    # Optional third-party SWF widgets (drop your own .swf + thumb_*.jpg into /tmp/www/ and uncomment):
    # "clockblock": {
    #     "wid": "20000000-0000-0000-0000-000000000008",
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
        "id": "11111111-1111-1111-1111-111111111101",
        "name": "All Widgets",
        "widgets": ["flight", "radar", "ledboard", "overhead", "weather", "gehry", "ringclock"],
    },
    {
        "id": "11111111-1111-1111-1111-111111111102",
        "name": "Flight Tracker",
        "widgets": ["flight", "radar", "ledboard", "overhead"],
    },
    {
        "id": "11111111-1111-1111-1111-111111111103",
        "name": "Clocks & Weather",
        "widgets": ["weather", "gehry", "ringclock"],
    },
]

CHANNELS_BY_ID = dict((c["id"], c) for c in CHANNELS)
active_channel_id = CHANNELS[0]["id"]


def xml_esc(s):
    return (str(s)
            .replace("&", "&amp;")
            .replace("<", "&lt;")
            .replace(">", "&gt;")
            .replace('"', "&quot;"))


def render_chumby_xml(guid):
    ch = CHANNELS_BY_ID.get(active_channel_id, CHANNELS[0])
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<chumby id="{guid}">\n'
        '  <name>Chumby One</name>\n'
        '  <profile href="/xml/profiles/{cid}" name="{cname}" id="{cid}"/>\n'
        '  <user username="chumby"/>\n'
        '</chumby>\n'
    ).format(guid=xml_esc(guid or CHUMBY_GUID), cid=ch["id"], cname=xml_esc(ch["name"]))


def render_authorize_xml(guid):
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<chumby id="{guid}" subscribed="true">\n'
        '  <name>Chumby One</name>\n'
        '</chumby>\n'
    ).format(guid=xml_esc(guid or CHUMBY_GUID))


def render_profile_xml(channel_id):
    ch = CHANNELS_BY_ID.get(channel_id)
    if ch is None:
        ch = CHANNELS_BY_ID.get(active_channel_id, CHANNELS[0])

    profiles_xml = []
    for c in CHANNELS:
        profiles_xml.append(
            '      <profile unaccepted="0" name="{name}" id="{cid}"/>'.format(
                name=xml_esc(c["name"]), cid=c["id"]
            )
        )

    instances_xml = []
    ch_suffix = ch["id"][-2:]
    for idx, key in enumerate(ch["widgets"]):
        w = WIDGETS[key]
        inst_id = "30000000-0000-0000-00{}-0000000000{:02d}".format(ch_suffix, idx + 1)
        params = [
            '        <widget_parameter><name>PREVENT_CACHING</name><value>true</value></widget_parameter>'
        ]
        if w["data"]:
            params.append(
                '        <widget_parameter><name>dataUrl</name><value>{}/flight.xml</value></widget_parameter>'.format(SWF_BASE)
            )
        instances_xml.append(
            '    <widget_instance href="/xml/widgetinstances/{inst_id}" id="{inst_id}">\n'
            '      <name>{name}</name>\n'
            '      <widget id="{wid}">\n'
            '        <name>{name}</name>\n'
            '        <description>{desc}</description>\n'
            '        <version>1.7</version>\n'
            '        <mode mode="timeout" time="{time}"/>\n'
            '        <access sendable="false" access="publicplus" virtualable="true" deleteable="false"/>\n'
            '        <user username="chumby"/>\n'
            '        <category href="/xml/categories/00000000-0000-0000-0000-000000000001" name="Local" id="00000000-0000-0000-0000-000000000001"/>\n'
            '        <thumbnail href="{base}/{thumb}" contenttype="image/jpeg"/>\n'
            '        <template href="" contenttype=""/>\n'
            '        <movie href="{base}/{swf}" contenttype="application/x-shockwave-flash"/>\n'
            '        <rating count="10" rating="5"/>\n'
            '      </widget>\n'
            '      <access access="private"/>\n'
            '      <mode mode="timeout" time="{time}"/>\n'
            '      <widget_parameters>\n'
            '{params}\n'
            '      </widget_parameters>\n'
            '      <rating rating="5"/>\n'
            '    </widget_instance>'.format(
                inst_id=inst_id,
                wid=w["wid"],
                name=xml_esc(w["name"]),
                desc=xml_esc(w["desc"]),
                time=w["time"],
                base=SWF_BASE,
                swf=w["swf"],
                thumb=w["thumb"],
                params="\n".join(params),
            )
        )

    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<profile token="00000001" id="{cid}" interval="3600">\n'
        '  <name>{cname}</name>\n'
        '  <description>Local Chumby USB Channel</description>\n'
        '  <user username="chumby">\n'
        '    <profiles>\n'
        '{profiles}\n'
        '    </profiles>\n'
        '  </user>\n'
        '  <skin href="/xml/skins/00000000-0000-0000-0000-000000000000" name="Standard" id="00000000-0000-0000-0000-000000000000"/>\n'
        '  <access access="private" id="{cid}"/>\n'
        '  <widget_instances>\n'
        '{instances}\n'
        '  </widget_instances>\n'
        '  <buddies_of/>\n'
        '</profile>\n'
    ).format(
        cid=ch["id"],
        cname=xml_esc(ch["name"]),
        profiles="\n".join(profiles_xml),
        instances="\n".join(instances_xml),
    )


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

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0") or "0")
        if length > 0:
            self.rfile.read(length)
        self.do_GET()

    def do_GET(self):
        global active_channel_id
        parsed = urlparse.urlparse(self.path)
        path = parsed.path or "/"
        qs = urlparse.parse_qs(parsed.query)

        def qget(name, default=""):
            vals = qs.get(name)
            return vals[0] if vals else default

        if path == "/crossdomain.xml":
            self._send(CROSSDOMAIN_XML)
            return

        if path.startswith("/xml/authorize"):
            self._send(render_authorize_xml(qget("id", CHUMBY_GUID)))
            return

        if path.startswith("/xml/chumbies"):
            guid = qget("id", CHUMBY_GUID)
            parts = [p for p in path.split("/") if p]
            if len(parts) >= 3 and not qget("id"):
                guid = parts[2]
            self._send(render_chumby_xml(guid))
            return

        if path.startswith("/xml/setprofile"):
            pid = qget("profile_id", "")
            if pid in CHANNELS_BY_ID:
                active_channel_id = pid
            self._send(render_profile_xml(active_channel_id))
            return

        if path.startswith("/xml/profiles") or path.startswith("/xml/profileinfo"):
            pid = qget("id", "")
            parts = [p for p in path.split("/") if p]
            if len(parts) >= 3:
                pid = parts[2]
            if pid not in CHANNELS_BY_ID:
                pid = active_channel_id
            self._send(render_profile_xml(pid))
            return

        if path.startswith("/manifest"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<manifest/>\n')
            return

        if path.startswith("/duas") or path.startswith("/xml/"):
            self._send('<?xml version="1.0" encoding="UTF-8"?>\n<ok/>\n')
            return

        self._send('<html><body>Chumby Local XML Server OK</body></html>\n', content_type="text/html")


def main():
    srv = ThreadedHTTPServer(("0.0.0.0", PORT), ChumbyXMLHandler)
    sys.stdout.write("[xml] Listening on 0.0.0.0:%d (active channel: %s)\n" % (PORT, active_channel_id))
    sys.stdout.flush()
    srv.serve_forever()


if __name__ == "__main__":
    main()
