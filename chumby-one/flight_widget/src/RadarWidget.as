class RadarWidget {
    private static var STAGE_W:Number = 320;
    private static var STAGE_H:Number = 240;
    private static var RADAR_CX:Number = 160;
    private static var RADAR_CY:Number = 124;
    private static var RADAR_R:Number = 96;
    private static var HOME_LAT:Number = 39.7392;
    private static var HOME_LON:Number = -104.9903;
    private static var RADIUS_NM:Number = 21.724;
    private static var COS_HOME_LAT:Number = 0.76896;
    private static var POLL_MS:Number = 2500;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var scopeMc:MovieClip;
    private var roadsMc:MovieClip;
    private var ringsMc:MovieClip;
    private var markersMc:MovieClip;
    private var vectorsMc:MovieClip;
    private var blipsMc:MovieClip;
    private var statusDotMc:MovieClip;
    private var hitLeftMc:MovieClip;
    private var hitRightMc:MovieClip;

    private var tfTitle:TextField;
    private var tfCount:TextField;
    private var tfFooter:TextField;
    private var tagFields:Array;

    private var dataUrl:String;
    private var flights:Array;
    private var selectedIdx:Number;
    private var selectedCs:String;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;

    public static function main(mc:MovieClip):Void {
        var app:RadarWidget = new RadarWidget(mc);
        mc._radarWidgetApp = app;
    }

    public function RadarWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.flights = [];
        this.tagFields = [];
        this.selectedIdx = 0;
        this.selectedCs = "";
        this.hasConnected = false;
        this.lastOkMs = 0;
        this.isLoading = false;
        this.loadStartMs = 0;

        if (_root.dataUrl != undefined && String(_root.dataUrl).length > 0) {
            this.dataUrl = String(_root.dataUrl);
        } else {
            this.dataUrl = "http://127.0.0.1:8080/flight.xml";
        }

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        buildLayers();
        render();

        pollFlights();
        this.pollId = setInterval(this, "pollFlights", POLL_MS);
    }

    private function latLonToXY(lat:Number, lon:Number):Object {
        var dyNm:Number = (lat - HOME_LAT) * 60.0;
        var dxNm:Number = (lon - HOME_LON) * 60.0 * COS_HOME_LAT;
        var px:Number = Math.round(RADAR_CX + (dxNm / RADIUS_NM) * RADAR_R);
        var py:Number = Math.round(RADAR_CY - (dyNm / RADIUS_NM) * RADAR_R);
        return {x:px, y:py};
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        scopeMc = rootMc.createEmptyMovieClip("scopeMc", 2);
        roadsMc = rootMc.createEmptyMovieClip("roadsMc", 3);
        ringsMc = rootMc.createEmptyMovieClip("ringsMc", 4);
        markersMc = rootMc.createEmptyMovieClip("markersMc", 5);
        vectorsMc = rootMc.createEmptyMovieClip("vectorsMc", 12);
        blipsMc = rootMc.createEmptyMovieClip("blipsMc", 13);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 14);

        drawStaticRadar();

        tfTitle = makeText("tfTitle", 20, 8, 4, 185, 18, "ArialBold", 11, 0x6EC3F5, "left");
        tfTitle.text = "DENVER RADAR";
        tfCount = makeText("tfCount", 21, 210, 4, 88, 18, "ArialBold", 11, 0xA0CDEB, "right");
        tfFooter = makeText("tfFooter", 22, 6, 223, 308, 16, "ArialReg", 10, 0x9BC4DE, "center");

        var i:Number;
        for (i = 0; i < 6; i++) {
            var tf:TextField = makeText("tfTag" + i, 30 + i, 0, 0, 108, 15, "ArialBold", 10, 0xB4E1F8, "left");
            tf._visible = false;
            tagFields.push(tf);
        }

        hitLeftMc = makeHitZone("hitLeftMc", 50, 0, 22, 160, STAGE_H - 22);
        hitRightMc = makeHitZone("hitRightMc", 51, 160, 22, 160, STAGE_H - 22);
        var self:RadarWidget = this;
        hitLeftMc.onRelease = function():Void { self.stepFlight(-1); };
        hitRightMc.onRelease = function():Void { self.stepFlight(1); };
    }

    private function drawStaticRadar():Void {
        // Outer dark radar background
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x08101A, 100);
        // Scope fill in its own MovieClip (avoids FL 3.1 same-clip fill winding cutout)
        drawCirclePolyFill(scopeMc, RADAR_CX, RADAR_CY, RADAR_R, 48, 0x0A1420, 100);

        // I-25 corridor (mathematically clipped to radar circle - avoids FL 3.1 setMask quirks)
        drawPolyline(roadsMc, [
            [39.38, -104.86], [39.50, -104.87], [39.59, -104.88],
            [39.66, -104.94], [39.70, -104.99], [39.75, -105.01],
            [39.82, -104.99], [39.92, -104.99], [40.06, -104.98]
        ], 2, 0x4A6A88);

        // I-70 corridor
        drawPolyline(roadsMc, [
            [39.70, -105.35], [39.74, -105.20], [39.77, -105.08],
            [39.78, -104.99], [39.78, -104.86], [39.76, -104.72],
            [39.75, -104.55]
        ], 2, 0x35536E);

        // US-36 (Denver -> Boulder)
        drawPolyline(roadsMc, [
            [39.81, -104.99], [39.86, -105.05], [39.92, -105.11],
            [39.98, -105.20], [40.015, -105.27]
        ], 1, 0x284056);

        // Range rings and crosshairs (strictly lines-only MovieClip!)
        drawCirclePolyStroke(ringsMc, RADAR_CX, RADAR_CY, Math.round(RADAR_R * 0.33), 36, 1, 0x1C4460);
        drawCirclePolyStroke(ringsMc, RADAR_CX, RADAR_CY, Math.round(RADAR_R * 0.66), 48, 1, 0x1C4460);
        drawCirclePolyStroke(ringsMc, RADAR_CX, RADAR_CY, RADAR_R, 60, 1, 0x225272);

        ringsMc.lineStyle(1, 0x16344C, 100);
        ringsMc.moveTo(RADAR_CX - RADAR_R, RADAR_CY);
        ringsMc.lineTo(RADAR_CX + RADAR_R, RADAR_CY);
        ringsMc.moveTo(RADAR_CX, RADAR_CY - RADAR_R);
        ringsMc.lineTo(RADAR_CX, RADAR_CY + RADAR_R);

        // I-25 badge (fill in markersMc, outline in ringsMc)
        var i25:Object = latLonToXY(39.585, -104.885);
        drawRect(markersMc, i25.x - 12, i25.y - 6, 24, 12, 0x142638, 100);
        ringsMc.lineStyle(1, 0x4A7092, 100);
        ringsMc.moveTo(i25.x - 12, i25.y - 6);
        ringsMc.lineTo(i25.x + 12, i25.y - 6);
        ringsMc.lineTo(i25.x + 12, i25.y + 6);
        ringsMc.lineTo(i25.x - 12, i25.y + 6);
        ringsMc.lineTo(i25.x - 12, i25.y - 6);
        var tfI25:TextField = makeText("tfI25", 6, i25.x - 14, i25.y - 6, 28, 13, "ArialBold", 8, 0x91BEE0, "center");
        tfI25.text = "I-25";

        // Reference cities (strictly fills-only in markersMc)
        var cities:Array = [
            {name:"BROOMFIELD", lat:39.9205, lon:-105.0867, dx:-72, dy:-8, align:"right"},
            {name:"THORNTON",   lat:39.8680, lon:-104.9719, dx:5,   dy:-8, align:"left"},
            {name:"GOLDEN",     lat:39.7555, lon:-105.2211, dx:-72, dy:-6, align:"right"},
            {name:"AURORA",     lat:39.7294, lon:-104.8319, dx:5,   dy:-6, align:"left"},
            {name:"LITTLETON",  lat:39.6133, lon:-105.0166, dx:-72, dy:-6, align:"right"}
        ];
        var i:Number;
        for (i = 0; i < cities.length; i++) {
            var c:Object = cities[i];
            var pt:Object = latLonToXY(c.lat, c.lon);
            drawRect(markersMc, pt.x - 2, pt.y - 2, 4, 4, 0x608AA8, 100);
            var ctf:TextField = makeText("tfCity" + i, 7 + i, pt.x + c.dx, pt.y + c.dy, 68, 13, "ArialReg", 8, 0x6892B0, c.align);
            ctf.text = c.name;
        }

        // Home dot (Downtown Denver)
        drawCirclePolyFill(markersMc, RADAR_CX, RADAR_CY, 3, 12, 0x50DC8C, 100);
    }

    private function drawPolyline(mc:MovieClip, pts:Array, thickness:Number, color:Number):Void {
        mc.lineStyle(thickness, color, 100);
        var i:Number;
        var maxR:Number = RADAR_R - 1;
        var maxR2:Number = maxR * maxR;
        for (i = 0; i < pts.length - 1; i++) {
            var p1:Object = latLonToXY(pts[i][0], pts[i][1]);
            var p2:Object = latLonToXY(pts[i + 1][0], pts[i + 1][1]);
            // Clip segment p1->p2 against circle centered at (RADAR_CX, RADAR_CY) radius maxR
            var x1:Number = p1.x - RADAR_CX;
            var y1:Number = p1.y - RADAR_CY;
            var x2:Number = p2.x - RADAR_CX;
            var y2:Number = p2.y - RADAR_CY;
            var dx:Number = x2 - x1;
            var dy:Number = y2 - y1;
            var a:Number = dx * dx + dy * dy;
            if (a < 0.001) continue;
            var b:Number = 2 * (x1 * dx + y1 * dy);
            var c:Number = x1 * x1 + y1 * y1 - maxR2;
            var disc:Number = b * b - 4 * a * c;
            if (disc < 0) continue;
            var sq:Number = Math.sqrt(disc);
            var t0:Number = (-b - sq) / (2 * a);
            var t1:Number = (-b + sq) / (2 * a);
            if (t1 < 0 || t0 > 1) continue;
            if (t0 < 0) t0 = 0;
            if (t1 > 1) t1 = 1;
            mc.moveTo(RADAR_CX + x1 + t0 * dx, RADAR_CY + y1 + t0 * dy);
            mc.lineTo(RADAR_CX + x1 + t1 * dx, RADAR_CY + y1 + t1 * dy);
        }
        mc.lineStyle();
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

    private function makeHitZone(name:String, depth:Number, x:Number, y:Number, w:Number, h:Number):MovieClip {
        var mc:MovieClip = rootMc.createEmptyMovieClip(name, depth);
        mc._x = x;
        mc._y = y;
        drawRect(mc, 0, 0, w, h, 0x000000, 0);
        mc.useHandCursor = false;
        return mc;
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

    private function drawEllipseFill(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, color:Number, alpha:Number):Void {
        var c:Number = 0.4142135624;
        var s:Number = 0.7071067812;
        mc.beginFill(color, alpha);
        mc.moveTo(cx + rx, cy);
        mc.curveTo(cx + rx, cy + c * ry, cx + s * rx, cy + s * ry);
        mc.curveTo(cx + c * rx, cy + ry, cx, cy + ry);
        mc.curveTo(cx - c * rx, cy + ry, cx - s * rx, cy + s * ry);
        mc.curveTo(cx - rx, cy + c * ry, cx - rx, cy);
        mc.curveTo(cx - rx, cy - c * ry, cx - s * rx, cy - s * ry);
        mc.curveTo(cx - c * rx, cy - ry, cx, cy - ry);
        mc.curveTo(cx + c * rx, cy - ry, cx + s * rx, cy - s * ry);
        mc.curveTo(cx + rx, cy - c * ry, cx + rx, cy);
        mc.endFill();
    }

    private function drawEllipseStroke(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, thickness:Number, color:Number):Void {
        var c:Number = 0.4142135624;
        var s:Number = 0.7071067812;
        mc.lineStyle(thickness, color, 100);
        mc.moveTo(cx + rx, cy);
        mc.curveTo(cx + rx, cy + c * ry, cx + s * rx, cy + s * ry);
        mc.curveTo(cx + c * rx, cy + ry, cx, cy + ry);
        mc.curveTo(cx - c * rx, cy + ry, cx - s * rx, cy + s * ry);
        mc.curveTo(cx - rx, cy + c * ry, cx - rx, cy);
        mc.curveTo(cx - rx, cy - c * ry, cx - s * rx, cy - s * ry);
        mc.curveTo(cx - c * rx, cy - ry, cx, cy - ry);
        mc.curveTo(cx + c * rx, cy - ry, cx + s * rx, cy - s * ry);
        mc.curveTo(cx + rx, cy - c * ry, cx + rx, cy);
        mc.lineStyle();
    }

    public function pollFlights():Void {
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) {
            return;
        }
        isLoading = true;
        loadStartMs = now;

        var xml:XML = new XML();
        xml.ignoreWhite = true;
        var self:RadarWidget = this;
        xml.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, xml);
        };
        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xml.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
        isLoading = false;
        if (success && xml.firstChild != null && xml.firstChild.nodeName == "flights") {
            hasConnected = true;
            lastOkMs = (new Date()).getTime();

            var parsed:Array = [];
            var nodes:Array = xml.firstChild.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "flight") {
                    continue;
                }
                var a:Object = n.attributes;
                if (a.lat == undefined || a.lon == undefined) {
                    continue;
                }
                parsed.push({
                    cs: (a.cs != undefined) ? String(a.cs) : "",
                    orig: (a.orig != undefined) ? String(a.orig) : "",
                    dest: (a.dest != undefined) ? String(a.dest) : "",
                    alt: (a.alt != undefined) ? String(a.alt) : "",
                    spd: (a.spd != undefined) ? String(a.spd) : "",
                    dist: (a.dist != undefined) ? String(a.dist) : "",
                    lat: Number(a.lat),
                    lon: Number(a.lon),
                    hdg: (a.hdg != undefined) ? Number(a.hdg) : 0
                });
            }
            flights = parsed;

            if (selectedCs.length > 0) {
                var matched:Number = -1;
                var limit:Number = (flights.length < 6) ? flights.length : 6;
                for (i = 0; i < limit; i++) {
                    if (flights[i].cs == selectedCs) {
                        matched = i;
                        break;
                    }
                }
                if (matched >= 0) {
                    selectedIdx = matched;
                } else {
                    selectedIdx = 0;
                    selectedCs = "";
                }
            } else {
                selectedIdx = 0;
            }
        }
        render();
    }

    public function stepFlight(delta:Number):Void {
        var maxCount:Number = (flights.length < 6) ? flights.length : 6;
        if (maxCount <= 1) {
            return;
        }
        selectedIdx = (selectedIdx + delta) % maxCount;
        if (selectedIdx < 0) {
            selectedIdx += maxCount;
        }
        selectedCs = (selectedIdx == 0) ? "" : flights[selectedIdx].cs;
        render();
    }

    private function render():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 12000);

        statusDotMc.clear();
        drawEllipseFill(statusDotMc, 308, 12, 4, 4, isLive ? 0x2DB86A : 0xD98A2B, 100);

        tfCount.text = "25 MI (" + flights.length + ")";
        vectorsMc.clear();
        blipsMc.clear();

        var i:Number;
        for (i = 0; i < tagFields.length; i++) {
            tagFields[i]._visible = false;
        }

        if (flights.length == 0) {
            tfFooter.text = hasConnected ? "NO AIRCRAFT WITHIN 25 MI" : "CONNECTING TO 127.0.0.1:8080...";
            return;
        }

        var showCount:Number = (flights.length < 6) ? flights.length : 6;
        if (selectedIdx >= showCount) {
            selectedIdx = 0;
        }

        var placed:Array = [];
        for (i = 0; i < showCount; i++) {
            var ac:Object = flights[i];
            var pt:Object = latLonToXY(ac.lat, ac.lon);
            var px:Number = pt.x;
            var py:Number = pt.y;
            if (px < 14) px = 14;
            if (px > STAGE_W - 14) px = STAGE_W - 14;
            if (py < 28) py = 28;
            if (py > STAGE_H - 24) py = STAGE_H - 24;

            var isSel:Boolean = (i == selectedIdx);
            var col:Number = isSel ? 0xFFD74B : 0x4BE1FF;
            var rad:Number = ac.hdg * Math.PI / 180.0;
            var vx:Number = Math.round(px + Math.sin(rad) * 14);
            var vy:Number = Math.round(py - Math.cos(rad) * 14);

            vectorsMc.lineStyle(2, col, 100);
            vectorsMc.moveTo(px, py);
            vectorsMc.lineTo(vx, vy);
            drawCirclePolyFill(blipsMc, px, py, isSel ? 4 : 3, 12, col, 100);

            var tag:String = ac.cs.substr(0, 7);
            if (ac.orig.length > 0 && ac.dest.length > 0 && ac.orig != "..." && ac.orig != "AIR" && ac.dest != "..." && ac.dest != "AIR" && ac.dest != "LCL") {
                tag += " " + ac.orig.substr(0, 3) + ">" + ac.dest.substr(0, 3);
            }
            var tagW:Number = Math.min(100, tag.length * 6 + 8);
            var lx:Number = (px < STAGE_W - tagW - 10) ? (px + 7) : (px - tagW - 6);
            var ly:Number = (py > 34) ? (py - 8) : (py + 6);
            if (ly > STAGE_H - 34) ly = STAGE_H - 34;

            // Simple vertical nudge if overlapping a previously placed label
            var j:Number;
            for (j = 0; j < placed.length; j++) {
                var o:Object = placed[j];
                if (Math.abs(lx - o.x) < 72 && Math.abs(ly - o.y) < 13) {
                    ly = (ly + 14 <= STAGE_H - 34) ? (o.y + 14) : (o.y - 14);
                }
            }
            placed.push({x:lx, y:ly});

            drawRect(blipsMc, lx - 2, ly, tagW, 13, 0x060C14, 90);
            var tf:TextField = tagFields[i];
            tf._x = lx;
            tf._y = ly - 1;
            tf.textColor = isSel ? 0xFFF2B2 : 0xB4E1F8;
            tf.text = tag;
            tf._visible = true;
        }

        var sel:Object = flights[selectedIdx];
        var routePart:String = (sel.orig.length > 0 && sel.dest.length > 0) ? (sel.orig + ">" + sel.dest + "  ") : "";
        tfFooter.text = "#" + (selectedIdx + 1) + "/" + showCount + "  " + sel.cs + "  " + routePart + sel.alt + "  " + sel.spd + "  " + sel.dist;
    }
}
