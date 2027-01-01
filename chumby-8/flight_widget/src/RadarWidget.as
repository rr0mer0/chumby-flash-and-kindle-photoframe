class RadarWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var RADAR_CX:Number = 310;
    private static var RADAR_CY:Number = 300;
    private static var RADAR_R:Number = 280;
    private static var HOME_LAT:Number = 39.7392;
    private static var HOME_LON:Number = -104.9903;
    private static var RADIUS_NM:Number = 20.0;
    private static var COS_HOME_LAT:Number = 0.76896;
    private static var MAX_SHOWN:Number = 10;
    private static var POLL_MS:Number = 4000;
    private static var ANIM_MS:Number = 400;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private static var DAYS:Array = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    private static var MONTHS:Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var mapMc:MovieClip;
    private var ringsMc:MovieClip;
    private var markersMc:MovieClip;
    private var trailsMc:MovieClip;
    private var alertRingsMc:MovieClip;
    private var planesMc:MovieClip;
    private var hitMc:MovieClip;

    private var tfClock:TextField;
    private var tfDate:TextField;
    private var tfTemp:TextField;
    private var tfHiLo:TextField;
    private var tfCond:TextField;
    private var tfStatus:TextField;
    private var tfHint:TextField;
    private var tagFields:Array;
    private var topRows:Array;

    private var dataUrl:String;
    private var flights:Array;
    private var trailMap:Object; // callsign -> Array of {lat, lon}
    private var dispMap:Object;  // callsign -> {x, y}
    private var weatherTemp:String;
    private var weatherCond:String;
    private var weatherHilo:String;
    private var detailMode:Number; // 0=callsign+FL+trails, 1=callsign+trails, 2=icons only
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var animId:Number;
    private var animTick:Number;
    private var planeClips:Array;
    private var xmlLoader:XML;
    private var destroyed:Boolean;

    public static function main(mc:MovieClip):Void {
        var app:RadarWidget = new RadarWidget(mc);
        mc._radarWidgetApp = app;
    }

    public function RadarWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.trailMap = new Object();
        this.dispMap = new Object();
        this.tagFields = [];
        this.planeClips = [];
        this.topRows = [];
        this.destroyed = false;
        this.weatherTemp = "--";
        this.weatherCond = "Loading...";
        this.weatherHilo = "H:-- L:--";
        this.detailMode = 0;
        this.hasConnected = false;
        this.lastOkMs = 0;
        this.isLoading = false;
        this.loadStartMs = 0;
        this.animTick = 0;

        if (_root.dataUrl != undefined && String(_root.dataUrl).length > 0) {
            this.dataUrl = String(_root.dataUrl);
        } else {
            this.dataUrl = "http://127.0.0.1:8080/flight.xml";
        }

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        buildLayers();
        renderClock();
        renderSidebar();
        renderAnimatedPlanes();

        var self:RadarWidget = this;
        this.xmlLoader = new XML();
        this.xmlLoader.ignoreWhite = true;
        this.xmlLoader.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, self.xmlLoader);
        };
        this.rootMc.onUnload = function():Void {
            self.destroy();
        };

        pollFlights();
        this.pollId = setInterval(this, "pollFlights", POLL_MS);
        this.animId = setInterval(this, "onAnimTick", ANIM_MS);
    }

    public function destroy():Void {
        if (destroyed) return;
        destroyed = true;
        if (pollId != undefined) { clearInterval(pollId); pollId = 0; }
        if (animId != undefined) { clearInterval(animId); animId = 0; }
        if (xmlLoader != null) { xmlLoader.onLoad = null; delete xmlLoader.onLoad; xmlLoader = null; }
        if (hitMc != null) { hitMc.onRelease = null; }
        rootMc.onUnload = null;
        delete rootMc._radarWidgetApp;
    }

    private function latLonToXY(lat:Number, lon:Number):Object {
        var dyNm:Number = (lat - HOME_LAT) * 60.0;
        var dxNm:Number = (lon - HOME_LON) * 60.0 * COS_HOME_LAT;
        var px:Number = RADAR_CX + (dxNm / RADIUS_NM) * RADAR_R;
        var py:Number = RADAR_CY - (dyNm / RADIUS_NM) * RADAR_R;
        return {x:px, y:py};
    }

    private function altColor(altFt:Number):Number {
        if (altFt < 8000) return 0x50FF78;
        if (altFt < 20000) return 0x00DCFF;
        if (altFt < 32000) return 0xFFC83C;
        return 0xD282FF;
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x0A0E14, 100);

        // Attach embedded 560x560 dark OSM basemap centered at (310, 300)
        mapMc = rootMc.attachMovie("basemap", "mapMc", 2);
        if (mapMc != undefined) {
            mapMc._x = RADAR_CX - RADAR_R;
            mapMc._y = RADAR_CY - RADAR_R;
        }

        ringsMc = rootMc.createEmptyMovieClip("ringsMc", 3);
        markersMc = rootMc.createEmptyMovieClip("markersMc", 4);
        trailsMc = rootMc.createEmptyMovieClip("trailsMc", 22);
        alertRingsMc = rootMc.createEmptyMovieClip("alertRingsMc", 23);
        planesMc = rootMc.createEmptyMovieClip("planesMc", 24);
        var pi:Number;
        for (pi = 0; pi < MAX_SHOWN; pi++) {
            var pmc:MovieClip = planesMc.createEmptyMovieClip("p_" + pi, pi + 1);
            pmc._visible = false;
            planeClips.push(pmc);
        }

        drawStaticOverlay();

        // Right sidebar text fields (x=612..792) matching Chumby 8 radar.py
        tfClock = makeText("tfClock", 30, 612, 10, 184, 42, "ArialBold", 30, 0xFFFFFF, "left");
        tfDate = makeText("tfDate", 31, 612, 48, 184, 28, "ArialBold", 19, 0xA0C3E6, "left");

        tfTemp = makeText("tfTemp", 32, 612, 82, 86, 40, "ArialBold", 30, 0xFFD755, "left");
        tfHiLo = makeText("tfHiLo", 33, 694, 92, 100, 26, "ArialReg", 13, 0xA5C3E1, "left");
        tfCond = makeText("tfCond", 34, 612, 120, 184, 26, "ArialBold", 17, 0xD7EBFF, "left");
        makeText("tfLoc", 35, 612, 144, 184, 22, "ArialBold", 14, 0x8CAFD7, "left").text = "DENVER, CO";

        tfStatus = makeText("tfStatus", 36, 612, 174, 184, 24, "ArialBold", 16, 0x50FF8C, "left");
        makeText("tfTopHdr", 37, 612, 198, 184, 22, "ArialBold", 14, 0x82AFDC, "left").text = "CLOSEST FLIGHTS";

        var i:Number;
        for (i = 0; i < 3; i++) {
            var yOff:Number = 224 + i * 108;
            var dBase:Number = 40 + i * 4;
            topRows.push({
                cs:   makeText("tCs" + i,   dBase,     612, yOff,      184, 28, "ArialBold", 20, 0xFFFFFF, "left"),
                rt:   makeText("tRt" + i,   dBase + 1, 612, yOff + 26, 184, 22, "ArialBold", 15, 0xFFD755, "left"),
                meta: makeText("tMeta" + i, dBase + 2, 612, yOff + 48, 184, 22, "ArialReg",  15, 0xD7E6F5, "left"),
                spd:  makeText("tSpd" + i,  dBase + 3, 612, yOff + 70, 184, 22, "ArialReg",  15, 0x96AFC8, "left")
            });
            drawRect(bgMc, 612, yOff + 96, 180, 1, 0x1C2A3A, 100);
        }

        tfHint = makeText("tfHint", 55, 612, 572, 184, 20, "ArialReg", 12, 0x6E8CAA, "left");
        tfHint.text = "TAP: DETAIL (FULL)";

        for (i = 0; i < MAX_SHOWN; i++) {
            var tf:TextField = makeText("tfTag" + i, 60 + i, 0, 0, 126, 34, "ArialBold", 12, 0xE6F0FA, "left");
            tf.multiline = true;
            tf._visible = false;
            tagFields.push(tf);
        }

        hitMc = rootMc.createEmptyMovieClip("hitMc", 80);
        hitMc._x = 0;
        hitMc._y = 44;
        drawRect(hitMc, 0, 0, STAGE_W, STAGE_H - 44, 0x000000, 0);
        hitMc.useHandCursor = false;
        var self:RadarWidget = this;
        hitMc.onRelease = function():Void {
            self.cycleDetail();
        };
    }

    public function cycleDetail():Void {
        detailMode = (detailMode + 1) % 3;
        var lbls:Array = ["TAP: DETAIL (FULL)", "TAP: DETAIL (CALLSIGN)", "TAP: DETAIL (CLEAN)"];
        tfHint.text = lbls[detailMode];
        renderAnimatedPlanes();
    }

    private function drawStaticOverlay():Void {
        // Range rings (5nm, 10nm, 18nm, 20nm outer) + crosshairs (strictly lines-only MovieClip!)
        drawCirclePolyStroke(ringsMc, RADAR_CX, RADAR_CY, RADAR_R, 84, 2, 0x2D4B69);
        ringsMc.lineStyle(1, 0x233A52, 100);
        ringsMc.moveTo(RADAR_CX - RADAR_R, RADAR_CY);
        ringsMc.lineTo(RADAR_CX + RADAR_R, RADAR_CY);
        ringsMc.moveTo(RADAR_CX, RADAR_CY - RADAR_R);
        ringsMc.lineTo(RADAR_CX, RADAR_CY + RADAR_R);

        var ringNms:Array = [5, 10, 18];
        var i:Number;
        for (i = 0; i < ringNms.length; i++) {
            var rPx:Number = Math.round((ringNms[i] / RADIUS_NM) * RADAR_R);
            drawCirclePolyStroke(ringsMc, RADAR_CX, RADAR_CY, rPx, 64, 1, 0x2D4E6C);
            makeText("rLbl" + i, 5 + i, RADAR_CX + 5, RADAR_CY - rPx + 2, 48, 18, "ArialReg", 11, 0x5A8CB9, "left").text = ringNms[i] + "nm";
        }

        // Sidebar vertical separator & horizontal rules (fills in bgMc)
        drawRect(bgMc, 604, 14, 1, STAGE_H - 28, 0x23374B, 100);
        drawRect(bgMc, 612, 76, 180, 1, 0x2D465F, 100);
        drawRect(bgMc, 612, 168, 180, 1, 0x2D465F, 100);

        // Highlighted I-25 shield badge (like Chumby 1 POI highlight over the OSM highway)
        var i25:Object = latLonToXY(39.585, -104.885);
        var ix:Number = Math.round(i25.x);
        var iy:Number = Math.round(i25.y);
        drawRect(markersMc, ix - 20, iy - 10, 40, 20, 0x102438, 92);
        ringsMc.lineStyle(1, 0x5A92C0, 100);
        ringsMc.moveTo(ix - 20, iy - 10);
        ringsMc.lineTo(ix + 20, iy - 10);
        ringsMc.lineTo(ix + 20, iy + 10);
        ringsMc.lineTo(ix - 20, iy + 10);
        ringsMc.lineTo(ix - 20, iy - 10);
        makeText("tfI25", 9, ix - 20, iy - 9, 40, 18, "ArialBold", 12, 0xA8D4F8, "center").text = "I-25";

        // Highlighted Denver metro city POIs (layered cleanly on dark OSM map)
        var cities:Array = [
            {name:"BROOMFIELD", lat:39.9205, lon:-105.0867, dx:-96, dy:-12, align:"right"},
            {name:"THORNTON",   lat:39.8680, lon:-104.9719, dx:8,   dy:-9,  align:"left"},
            {name:"GOLDEN",     lat:39.7555, lon:-105.2211, dx:-92, dy:-9,  align:"right"},
            {name:"AURORA",     lat:39.7294, lon:-104.8319, dx:8,   dy:-9,  align:"left"},
            {name:"LITTLETON",  lat:39.6133, lon:-105.0166, dx:-92, dy:-9,  align:"right"}
        ];
        for (i = 0; i < cities.length; i++) {
            var c:Object = cities[i];
            var cpt:Object = latLonToXY(c.lat, c.lon);
            var cx:Number = Math.round(cpt.x);
            var cy:Number = Math.round(cpt.y);
            var cdx:Number = cx - RADAR_CX;
            var cdy:Number = cy - RADAR_CY;
            if (Math.sqrt(cdx * cdx + cdy * cdy) <= RADAR_R - 8) {
                drawRect(markersMc, cx - 3, cy - 3, 6, 6, 0x76B2DC, 100);
                // Subtle dark pill behind city label so it pops cleanly over OSM streets
                var lblW:Number = c.name.length * 7 + 8;
                var pxBox:Number = (c.align == "right") ? (cx + c.dx + 86 - lblW) : (cx + c.dx - 2);
                drawRect(markersMc, pxBox, cy + c.dy, lblW, 16, 0x081018, 72);
                makeText("poi" + i, 10 + i, cx + c.dx, cy + c.dy - 1, 88, 18, "ArialBold", 11, 0x8EC4EC, c.align).text = c.name;
            }
        }

        // Local airports (square icon + bright amber/cyan tag)
        var airports:Array = [
            {code:"DEN", lat:39.8561, lon:-104.6737},
            {code:"BJC", lat:39.9088, lon:-105.1172},
            {code:"APA", lat:39.5701, lon:-104.8493},
            {code:"BKF", lat:39.7017, lon:-104.7517}
        ];
        for (i = 0; i < airports.length; i++) {
            var ap:Object = airports[i];
            var apt:Object = latLonToXY(ap.lat, ap.lon);
            var ax:Number = Math.round(apt.x);
            var ay:Number = Math.round(apt.y);
            var adx:Number = ax - RADAR_CX;
            var ady:Number = ay - RADAR_CY;
            if (Math.sqrt(adx * adx + ady * ady) <= RADAR_R) {
                ringsMc.lineStyle(1, 0xFFD76A, 100);
                ringsMc.moveTo(ax - 3, ay - 3);
                ringsMc.lineTo(ax + 3, ay - 3);
                ringsMc.lineTo(ax + 3, ay + 3);
                ringsMc.lineTo(ax - 3, ay + 3);
                ringsMc.lineTo(ax - 3, ay - 3);
                drawRect(markersMc, ax + 5, ay - 8, 30, 15, 0x081018, 75);
                makeText("ap" + i, 16 + i, ax + 6, ay - 9, 34, 17, "ArialBold", 11, 0xFFD76A, "left").text = ap.code;
            }
        }

        // Red Downtown Denver home dot + subtle label (fills-only MovieClip)
        drawCirclePolyFill(markersMc, RADAR_CX, RADAR_CY, 4, 14, 0xFF5A5A, 100);
        drawRect(markersMc, RADAR_CX + 6, RADAR_CY + 3, 56, 15, 0x081018, 75);
        makeText("tfHome", 21, RADAR_CX + 7, RADAR_CY + 2, 60, 17, "ArialBold", 10, 0xFF9494, "left").text = "DENVER";
    }

    private function makeText(name:String, depth:Number, x:Number, y:Number, w:Number, h:Number,
                              fontName:String, size:Number, color:Number, align:String):TextField {
        var tf:TextField = rootMc.createTextField(name, depth, x, y, w, h);
        tf.embedFonts = true;
        tf.selectable = false;
        tf.multiline = false;
        tf.wordWrap = false;
        var fmt:TextFormat = new TextFormat();
        fmt.font = fontName;
        fmt.size = size;
        fmt.color = color;
        fmt.align = align;
        fmt.bold = (fontName == "ArialBold");
        tf.setNewTextFormat(fmt);
        tf.text = "";
        return tf;
    }

    private function drawRect(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number, alpha:Number):Void {
        mc.beginFill(color, alpha);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
        mc.endFill();
    }

    private function drawCirclePolyFill(mc:MovieClip, cx:Number, cy:Number, r:Number, segs:Number, color:Number, alpha:Number):Void {
        mc.beginFill(color, alpha);
        mc.moveTo(cx + r, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var ang:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r);
        }
        mc.endFill();
    }

    private function drawCirclePolyStroke(mc:MovieClip, cx:Number, cy:Number, r:Number, segs:Number, thickness:Number, color:Number):Void {
        mc.lineStyle(thickness, color, 100);
        mc.moveTo(cx + r, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var ang:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(ang) * r, cy + Math.sin(ang) * r);
        }
    }

    private function drawRotatedPlane(idx:Number, px:Number, py:Number, hdgDeg:Number, col:Number, isHeli:Boolean):Void {
        var mc:MovieClip = planeClips[idx];
        if (mc == undefined) return;
        mc.clear();
        mc._x = px;
        mc._y = py;
        mc._rotation = hdgDeg;
        mc._visible = true;
        if (isHeli) {
            drawCirclePolyFill(mc, 0, -2, 4, 10, col, 100);
            drawRect(mc, -1.5, 2, 3, 9, col, 100);
            drawRect(mc, -4, 9, 8, 2, col, 100);
            drawRect(mc, -9, -3, 18, 2, 0xF5FAFF, 90);
            drawRect(mc, -1, -11, 2, 18, 0xF5FAFF, 90);
        } else {
            mc.beginFill(col, 100);
            mc.moveTo(0, -11);
            mc.lineTo(2, -4);
            mc.lineTo(11, 2);
            mc.lineTo(11, 4);
            mc.lineTo(2, 2);
            mc.lineTo(2, 8);
            mc.lineTo(5, 10);
            mc.lineTo(5, 12);
            mc.lineTo(0, 10);
            mc.lineTo(-5, 12);
            mc.lineTo(-5, 10);
            mc.lineTo(-2, 8);
            mc.lineTo(-2, 2);
            mc.lineTo(-11, 4);
            mc.lineTo(-11, 2);
            mc.lineTo(-2, -4);
            mc.lineTo(0, -11);
            mc.endFill();
        }
    }

    public function onAnimTick():Void {
        if (destroyed) return;
        animTick++;
        if (animTick % 3 == 0) {
            renderClock();
        }
        if (flights.length > 0) {
            renderAnimatedPlanes();
        }
    }

    private function renderClock():Void {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var ampm:String = (h >= 12) ? "PM" : "AM";
        var h12:Number = h % 12;
        if (h12 == 0) h12 = 12;
        var mStr:String = (m < 10) ? ("0" + m) : String(m);
        tfClock.text = h12 + ":" + mStr + " " + ampm;
        tfDate.text = DAYS[d.getDay()] + ", " + MONTHS[d.getMonth()] + " " + d.getDate();
    }

    public function pollFlights():Void {
        if (destroyed || xmlLoader == null) return;
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) return;
        isLoading = true;
        loadStartMs = now;

        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xmlLoader.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
        if (destroyed) return;
        isLoading = false;
        if (success && xml.firstChild != null && xml.firstChild.nodeName == "flights") {
            var rootNode:XMLNode = xml.firstChild;
            var now:Number = (new Date()).getTime();
            hasConnected = true;
            lastOkMs = now;

            if (rootNode.attributes.temp != undefined) weatherTemp = String(rootNode.attributes.temp);
            if (rootNode.attributes.cond != undefined) weatherCond = String(rootNode.attributes.cond);
            if (rootNode.attributes.hilo != undefined) weatherHilo = String(rootNode.attributes.hilo);

            var parsed:Array = [];
            var seen:Object = new Object();
            var nodes:Array = rootNode.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "flight") continue;
                var a:Object = n.attributes;
                if (a.lat == undefined || a.lon == undefined) continue;
                var cs:String = (a.cs != undefined) ? String(a.cs) : "";
                var lat:Number = Number(a.lat);
                var lon:Number = Number(a.lon);
                seen[cs] = true;

                // Maintain up to 16 breadcrumb points per aircraft for flight trails
                var tr:Array = trailMap[cs];
                if (tr == undefined) {
                    tr = [];
                    trailMap[cs] = tr;
                }
                if (tr.length == 0 || Math.abs(tr[tr.length - 1].lat - lat) > 0.0004 || Math.abs(tr[tr.length - 1].lon - lon) > 0.0004) {
                    tr.push({lat:lat, lon:lon});
                    if (tr.length > 16) tr.shift();
                }

                parsed.push({
                    cs: cs,
                    type: (a.type != undefined) ? String(a.type) : "",
                    orig: (a.orig != undefined) ? String(a.orig) : "",
                    dest: (a.dest != undefined) ? String(a.dest) : "",
                    alt: (a.alt != undefined) ? String(a.alt) : "",
                    altft: (a.altft != undefined) ? Number(a.altft) : 0,
                    kt: (a.kt != undefined) ? Number(a.kt) : 0,
                    distnm: (a.distnm != undefined) ? String(a.distnm) : "",
                    dist: (a.dist != undefined) ? String(a.dist) : "",
                    lat: lat,
                    lon: lon,
                    hdg: (a.hdg != undefined) ? Number(a.hdg) : 0,
                    heli: (a.heli != undefined) ? (String(a.heli) == "1") : false,
                    med: (a.med != undefined) ? (String(a.med) == "1") : false,
                    sqk: (a.sqk != undefined) ? String(a.sqk) : "",
                    fixMs: now
                });
            }
            flights = parsed;

            // Prune stale trails/positions
            var k:String;
            for (k in trailMap) {
                if (!seen[k]) {
                    delete trailMap[k];
                    delete dispMap[k];
                }
            }
        }
        renderSidebar();
        renderAnimatedPlanes();
    }

    private function renderSidebar():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);

        tfTemp.text = (weatherTemp != "--" && weatherTemp.length > 0) ? (weatherTemp + "F") : "--F";
        tfHiLo.text = weatherHilo;
        tfCond.text = weatherCond.substr(0, 17);
        tfStatus.textColor = isLive ? 0x50FF8C : 0xFFB84C;
        tfStatus.text = isLive ? ("LIVE (" + flights.length + " AC)") : "CONNECTING...";

        var i:Number;
        for (i = 0; i < topRows.length; i++) {
            topRows[i].cs._visible = false;
            topRows[i].rt._visible = false;
            topRows[i].meta._visible = false;
            topRows[i].spd._visible = false;
        }

        if (flights.length == 0) {
            topRows[0].cs.textColor = 0x8CAFD7;
            topRows[0].cs.text = hasConnected ? "CLEAR SKIES" : "WAITING...";
            topRows[0].meta.text = hasConnected ? "0 aircraft in 20nm" : "127.0.0.1:8080";
            topRows[0].cs._visible = true;
            topRows[0].meta._visible = true;
            return;
        }

        var topN:Number = (flights.length < 3) ? flights.length : 3;
        for (i = 0; i < topN; i++) {
            var f:Object = flights[i];
            var r:Object = topRows[i];
            var badge:String = (f.sqk.length > 0) ? (" SQK " + f.sqk) : (f.med ? " MED" : (f.heli ? " HELI" : ""));
            r.cs.textColor = (f.sqk.length > 0 || f.med) ? 0xFF5F5F : altColor(f.altft);
            r.cs.text = (f.cs + badge).substr(0, 14);
            var routeStr:String = (f.orig.length > 0 && f.dest.length > 0 && f.orig != "..." && f.dest != "...") ? (f.orig + " -> " + f.dest) : (f.heli ? "HELICOPTER" : "LOCAL / EN ROUTE");
            r.rt.text = routeStr;
            r.meta.text = ((f.type.length > 0) ? f.type : "?") + " | " + f.alt;
            r.spd.text = f.kt + "kt | " + ((f.distnm.length > 0) ? (f.distnm + "nm") : f.dist);
            r.cs._visible = true;
            r.rt._visible = true;
            r.meta._visible = true;
            r.spd._visible = true;
        }
    }

    private function renderAnimatedPlanes():Void {
        if (destroyed) return;
        var now:Number = (new Date()).getTime();
        trailsMc.clear();
        alertRingsMc.clear();

        var i:Number;
        for (i = 0; i < tagFields.length; i++) {
            tagFields[i]._visible = false;
        }
        for (i = 0; i < planeClips.length; i++) {
            planeClips[i]._visible = false;
        }
        if (flights.length == 0) return;

        var showCount:Number = (flights.length < MAX_SHOWN) ? flights.length : MAX_SHOWN;
        var placed:Array = [];
        for (i = 0; i < showCount; i++) {
            var ac:Object = flights[i];
            // Smooth dead-reckoning along aircraft heading between XML polls (matching radar.py!)
            var dtSec:Number = (now - ac.fixMs) / 1000.0;
            if (dtSec < 0) dtSec = 0;
            if (dtSec > 15) dtSec = 15;
            var distMovedNm:Number = (ac.kt / 3600.0) * dtSec;
            var rad:Number = ac.hdg * Math.PI / 180.0;
            var predLat:Number = ac.lat + (distMovedNm * Math.cos(rad)) / 60.0;
            var predLon:Number = ac.lon + (distMovedNm * Math.sin(rad)) / (60.0 * COS_HOME_LAT);
            var target:Object = latLonToXY(predLat, predLon);

            var dx:Number = target.x - RADAR_CX;
            var dy:Number = target.y - RADAR_CY;
            if (Math.sqrt(dx * dx + dy * dy) > RADAR_R + 8) continue;

            // Gentle lerp so updates glide smoothly without jumping
            var disp:Object = dispMap[ac.cs];
            if (disp == undefined) {
                disp = {x:target.x, y:target.y};
                dispMap[ac.cs] = disp;
            } else {
                var ddx:Number = target.x - disp.x;
                var ddy:Number = target.y - disp.y;
                if (Math.sqrt(ddx * ddx + ddy * ddy) > 25) {
                    disp.x = target.x;
                    disp.y = target.y;
                } else {
                    disp.x += ddx * 0.40;
                    disp.y += ddy * 0.40;
                }
            }
            var px:Number = disp.x;
            var py:Number = disp.y;
            var col:Number = altColor(ac.altft);

            // Draw breadcrumb flight trail (stroke-only MovieClip!)
            if (detailMode < 2) {
                var tr:Array = trailMap[ac.cs];
                if (tr != undefined && tr.length > 0) {
                    trailsMc.lineStyle(2, col, 55);
                    var ti:Number;
                    var started:Boolean = false;
                    for (ti = 0; ti < tr.length; ti++) {
                        var tpt:Object = latLonToXY(tr[ti].lat, tr[ti].lon);
                        var tdx:Number = tpt.x - RADAR_CX;
                        var tdy:Number = tpt.y - RADAR_CY;
                        if (Math.sqrt(tdx * tdx + tdy * tdy) <= RADAR_R) {
                            if (!started) {
                                trailsMc.moveTo(tpt.x, tpt.y);
                                started = true;
                            } else {
                                trailsMc.lineTo(tpt.x, tpt.y);
                            }
                        }
                    }
                    if (started) trailsMc.lineTo(px, py);
                }
            }

            // Pulsing squawk / medevac alert ring
            if (ac.sqk.length > 0) {
                var rSq:Number = 16 + Math.round(5 * Math.sin(animTick * 1.4));
                var cSq:Number = ((animTick % 2) == 0) ? 0xFF2D2D : 0xFFC828;
                drawCirclePolyStroke(alertRingsMc, px, py, rSq, 24, 3, cSq);
            } else if (ac.med) {
                var rMed:Number = 14 + Math.round(3 * Math.sin(animTick * 0.9));
                drawCirclePolyStroke(alertRingsMc, px, py, rMed, 20, 2, 0xFF4141);
            }

            drawRotatedPlane(i, px, py, ac.hdg, col, ac.heli);

            if (detailMode < 2) {
                var flVal:Number = Math.floor(ac.altft / 100);
                var flStr:String = (flVal < 10) ? ("00" + flVal) : ((flVal < 100) ? ("0" + flVal) : String(flVal));
                var tag:String = ac.cs.substr(0, 8);
                if (ac.sqk.length > 0) tag += " [" + ac.sqk + "]";
                else if (ac.med) tag += " [MED]";
                if (detailMode == 0) tag += "\nFL" + flStr;

                var lx:Number = (px < 495) ? Math.round(px + 13) : Math.round(px - 74);
                var ly:Number = Math.round(py - 10);
                if (ly < 18) ly = 18;
                if (ly > STAGE_H - 36) ly = STAGE_H - 36;
                var j:Number;
                for (j = 0; j < placed.length; j++) {
                    if (Math.abs(lx - placed[j].x) < 88 && Math.abs(ly - placed[j].y) < 26) {
                        ly = (ly + 28 < STAGE_H - 36) ? (placed[j].y + 28) : (placed[j].y - 28);
                    }
                }
                placed.push({x:lx, y:ly});

                var tf:TextField = tagFields[i];
                tf._x = lx;
                tf._y = ly;
                tf.textColor = (ac.sqk.length > 0 || ac.med) ? 0xFF6E6E : 0xE6F0FA;
                tf.text = tag;
                tf._visible = true;
            }
        }
    }
}
