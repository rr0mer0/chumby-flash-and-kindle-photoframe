class WeatherWidget {
    private static var STAGE_W:Number = 320;
    private static var STAGE_H:Number = 240;
    private static var POLL_MS:Number = 3000;
    private static var CLOCK_MS:Number = 1000;
    private static var REQ_TIMEOUT_MS:Number = 6000;

    private static var DAYS:Array = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    private static var MONTHS:Array = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var cardFillMc:MovieClip;
    private var cardLineMc:MovieClip;
    private var iconFillMc:MovieClip;
    private var iconLineMc:MovieClip;
    private var statusDotMc:MovieClip;
    private var hitMc:MovieClip;

    private var tfLoc:TextField;
    private var tfRadar:TextField;
    private var tfClock:TextField;
    private var tfAmPm:TextField;
    private var tfDate:TextField;
    private var tfTemp:TextField;
    private var tfCond:TextField;
    private var tfHiLo:TextField;
    private var tfWindLbl:TextField;
    private var tfWindVal:TextField;
    private var tfHumLbl:TextField;
    private var tfHumVal:TextField;
    private var tfFooter:TextField;
    private var fcFields:Array;

    private var dataUrl:String;
    private var use24h:Boolean;
    private var wTemp:String;
    private var wCond:String;
    private var wHiLo:String;
    private var wWind:String;
    private var wHum:String;
    private var wIsDay:Boolean;
    private var forecast:Array;
    private var acCount:Number;
    private var hasConnected:Boolean;
    private var lastOkMs:Number;
    private var isLoading:Boolean;
    private var loadStartMs:Number;
    private var pollId:Number;
    private var clockId:Number;

    public static function main(mc:MovieClip):Void {
        var app:WeatherWidget = new WeatherWidget(mc);
        mc._weatherWidgetApp = app;
    }

    public function WeatherWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.use24h = false;
        this.wTemp = "--";
        this.wCond = "Fetching...";
        this.wHiLo = "H:--  L:--";
        this.wWind = "-- mph";
        this.wHum = "--%";
        this.wIsDay = true;
        this.forecast = [];
        this.fcFields = [];
        this.acCount = 0;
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
        renderClock();
        renderWeather();

        pollData();
        this.pollId = setInterval(this, "pollData", POLL_MS);
        this.clockId = setInterval(this, "renderClock", CLOCK_MS);
    }

    private function buildLayers():Void {
        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        cardFillMc = rootMc.createEmptyMovieClip("cardFillMc", 2);
        cardLineMc = rootMc.createEmptyMovieClip("cardLineMc", 3);
        iconFillMc = rootMc.createEmptyMovieClip("iconFillMc", 4);
        iconLineMc = rootMc.createEmptyMovieClip("iconLineMc", 5);
        statusDotMc = rootMc.createEmptyMovieClip("statusDotMc", 6);

        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, 0x0C1018, 100);

        // Current conditions card (12, 86, 296x62)
        drawRect(cardFillMc, 12, 86, 296, 62, 0x141C2A, 100);
        drawBoxOutline(cardLineMc, 12, 86, 296, 62, 0x2A3E58);
        cardLineMc.lineStyle(1, 0x263850, 100);
        cardLineMc.moveTo(196, 93);
        cardLineMc.lineTo(196, 141);

        // 3-Day Forecast cards (3 x 94px wide, 7px gap, y=154..216)
        var i:Number;
        for (i = 0; i < 3; i++) {
            var fx:Number = 12 + i * 101;
            drawRect(cardFillMc, fx, 154, 94, 62, 0x141C2A, 100);
            drawBoxOutline(cardLineMc, fx, 154, 94, 62, 0x24364E);
            fcFields.push({
                day: makeText("fcDay" + i, 30 + i * 3,     fx,      156, 94, 15, "ArialBold", 10, 0x91B4DC, "center"),
                hi:  makeText("fcHi" + i,  30 + i * 3 + 1, fx + 4,  198, 42, 16, "ArialBold", 11, 0xFFD75F, "right"),
                lo:  makeText("fcLo" + i,  30 + i * 3 + 2, fx + 48, 198, 42, 16, "ArialReg",  11, 0x8BA5C4, "left")
            });
        }

        tfLoc = makeText("tfLoc", 10, 12, 5, 140, 17, "ArialBold", 10, 0x78A5D7, "left");
        tfLoc.text = "DENVER, CO";
        tfRadar = makeText("tfRadar", 11, 178, 5, 118, 17, "ArialBold", 10, 0x5F91C3, "right");
        tfRadar.text = "RADAR 25 MI";

        tfClock = makeText("tfClock", 12, 10, 17, 218, 54, "ArialBold", 44, 0xF2F7FF, "right");
        tfAmPm = makeText("tfAmPm", 13, 232, 41, 66, 26, "ArialBold", 17, 0x91B4DC, "left");
        tfDate = makeText("tfDate", 14, 10, 66, 300, 18, "ArialBold", 12, 0x96AFCD, "center");

        tfTemp = makeText("tfTemp", 15, 68, 88, 124, 34, "ArialBold", 26, 0xFFD75F, "left");
        tfCond = makeText("tfCond", 16, 68, 117, 124, 17, "ArialBold", 11, 0xD2E1F2, "left");
        tfHiLo = makeText("tfHiLo", 17, 68, 131, 124, 15, "ArialReg", 10, 0x87A0BE, "left");

        tfWindLbl = makeText("tfWindLbl", 18, 206, 90, 96, 13, "ArialBold", 8, 0x7896B9, "left");
        tfWindLbl.text = "WIND";
        tfWindVal = makeText("tfWindVal", 19, 206, 100, 96, 17, "ArialBold", 12, 0xE1EEFC, "left");

        tfHumLbl = makeText("tfHumLbl", 20, 206, 119, 96, 13, "ArialBold", 8, 0x7896B9, "left");
        tfHumLbl.text = "HUMIDITY";
        tfHumVal = makeText("tfHumVal", 21, 206, 129, 96, 17, "ArialBold", 12, 0xE1EEFC, "left");

        tfFooter = makeText("tfFooter", 22, 10, 221, 300, 16, "ArialBold", 9, 0x5F7DA0, "center");

        // Tap anywhere (y > 22) toggles 12h / 24h clock display
        hitMc = rootMc.createEmptyMovieClip("hitMc", 60);
        hitMc._x = 0;
        hitMc._y = 22;
        drawRect(hitMc, 0, 0, STAGE_W, STAGE_H - 22, 0x000000, 0);
        hitMc.useHandCursor = false;
        var self:WeatherWidget = this;
        hitMc.onRelease = function():Void {
            self.toggleClockMode();
        };
    }

    public function toggleClockMode():Void {
        use24h = !use24h;
        renderClock();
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

    private function drawBoxOutline(mc:MovieClip, x:Number, y:Number, w:Number, h:Number, color:Number):Void {
        mc.lineStyle(1, color, 100);
        mc.moveTo(x, y);
        mc.lineTo(x + w, y);
        mc.lineTo(x + w, y + h);
        mc.lineTo(x, y + h);
        mc.lineTo(x, y);
    }

    private function drawCirclePoly(mc:MovieClip, cx:Number, cy:Number, rx:Number, ry:Number, segs:Number, color:Number):Void {
        mc.beginFill(color, 100);
        mc.moveTo(cx + rx, cy);
        var i:Number;
        for (i = 1; i <= segs; i++) {
            var ang:Number = (i / segs) * Math.PI * 2;
            mc.lineTo(cx + Math.cos(ang) * rx, cy + Math.sin(ang) * ry);
        }
        mc.endFill();
    }

    private function drawWeatherIconAt(cx:Number, cy:Number, cond:String, isDay:Boolean, s:Number):Void {
        var c:String = cond.toLowerCase();
        var dx:Number;
        var aIdx:Number;
        if (c.indexOf("thunder") >= 0 || c.indexOf("storm") >= 0) {
            drawCirclePoly(iconFillMc, cx, cy - 3 * s, 15 * s, 7 * s, 20, 0x7A90AC);
            drawCirclePoly(iconFillMc, cx - 4 * s, cy - 7 * s, 8 * s, 6 * s, 18, 0x98AFC8);
            iconFillMc.beginFill(0xFFD638, 100);
            iconFillMc.moveTo(cx + 1 * s, cy + 2 * s);
            iconFillMc.lineTo(cx - 4 * s, cy + 9 * s);
            iconFillMc.lineTo(cx, cy + 9 * s);
            iconFillMc.lineTo(cx - 3 * s, cy + 16 * s);
            iconFillMc.lineTo(cx + 5 * s, cy + 7 * s);
            iconFillMc.lineTo(cx + 1 * s, cy + 7 * s);
            iconFillMc.lineTo(cx + 4 * s, cy + 2 * s);
            iconFillMc.endFill();
            iconLineMc.lineStyle(Math.max(1, Math.round(1.6 * s)), 0x5AB4FF, 100);
            iconLineMc.moveTo(cx - 8 * s, cy + 7 * s); iconLineMc.lineTo(cx - 10 * s, cy + 13 * s);
            iconLineMc.moveTo(cx + 8 * s, cy + 7 * s); iconLineMc.lineTo(cx + 6 * s, cy + 13 * s);
        } else if (c.indexOf("snow") >= 0 || c.indexOf("sleet") >= 0 || c.indexOf("flurr") >= 0 || c.indexOf("freez") >= 0 || c.indexOf("blizzard") >= 0) {
            drawCirclePoly(iconFillMc, cx, cy - 2 * s, 15 * s, 7 * s, 20, 0xC3D7EB);
            drawCirclePoly(iconFillMc, cx - 4 * s, cy - 6 * s, 8 * s, 6 * s, 18, 0xDCEAF6);
            drawCirclePoly(iconFillMc, cx - 7 * s, cy + 10 * s, 2.2 * s, 2.2 * s, 10, 0xEBF5FF);
            drawCirclePoly(iconFillMc, cx, cy + 11 * s, 2.2 * s, 2.2 * s, 10, 0xEBF5FF);
            drawCirclePoly(iconFillMc, cx + 7 * s, cy + 10 * s, 2.2 * s, 2.2 * s, 10, 0xEBF5FF);
        } else if (c.indexOf("rain") >= 0 || c.indexOf("drizzle") >= 0 || c.indexOf("shower") >= 0) {
            drawCirclePoly(iconFillMc, cx, cy - 2 * s, 15 * s, 7 * s, 20, 0x96AFCD);
            drawCirclePoly(iconFillMc, cx - 4 * s, cy - 6 * s, 8 * s, 6 * s, 18, 0xB4CAE4);
            iconLineMc.lineStyle(Math.max(1, Math.round(2 * s)), 0x5AB4FF, 100);
            for (dx = -7; dx <= 7; dx += 7) {
                iconLineMc.moveTo(cx + dx * s, cy + 7 * s);
                iconLineMc.lineTo(cx + (dx - 3) * s, cy + 14 * s);
            }
        } else if (c.indexOf("partly") >= 0 || c.indexOf("mostly sunny") >= 0 || c.indexOf("mostly clear") >= 0) {
            if (isDay) {
                drawCirclePoly(iconFillMc, cx + 6 * s, cy - 6 * s, 8.2 * s, 8.2 * s, 18, 0xFFCD41);
                iconLineMc.lineStyle(Math.max(1, Math.round(1.4 * s)), 0xFFCD41, 100);
                for (aIdx = 0; aIdx < 5; aIdx++) {
                    var pa:Number = (-140 + aIdx * 45) * Math.PI / 180.0;
                    iconLineMc.moveTo(cx + (6 + Math.cos(pa) * 9.5) * s, cy + (-6 + Math.sin(pa) * 9.5) * s);
                    iconLineMc.lineTo(cx + (6 + Math.cos(pa) * 12.2) * s, cy + (-6 + Math.sin(pa) * 12.2) * s);
                }
            } else {
                drawCirclePoly(iconFillMc, cx + 6 * s, cy - 6 * s, 7.5 * s, 7.5 * s, 18, 0xE1EBFF);
                drawCirclePoly(iconFillMc, cx + 9 * s, cy - 9 * s, 6 * s, 6 * s, 16, 0x141C2A);
            }
            drawCirclePoly(iconFillMc, cx - 2 * s, cy + 3 * s, 14 * s, 7 * s, 20, 0xB8CDE4);
            drawCirclePoly(iconFillMc, cx - 4 * s, cy - 2 * s, 8 * s, 6 * s, 18, 0xDAE8F6);
        } else if (c.indexOf("cloud") >= 0 || c.indexOf("overcast") >= 0 || c.indexOf("fog") >= 0 || c.indexOf("haze") >= 0) {
            drawCirclePoly(iconFillMc, cx, cy + 2 * s, 16 * s, 8 * s, 20, 0xAFC3DC);
            drawCirclePoly(iconFillMc, cx - 2 * s, cy - 4 * s, 10 * s, 7 * s, 18, 0xCDDCEE);
        } else if (isDay) {
            drawCirclePoly(iconFillMc, cx, cy, 9.2 * s, 9.2 * s, 22, 0xFFCD41);
            iconLineMc.lineStyle(Math.max(1, Math.round(1.6 * s)), 0xFFCD41, 100);
            for (aIdx = 0; aIdx < 8; aIdx++) {
                var sa:Number = (aIdx * 45) * Math.PI / 180.0;
                iconLineMc.moveTo(cx + Math.cos(sa) * 11.2 * s, cy + Math.sin(sa) * 11.2 * s);
                iconLineMc.lineTo(cx + Math.cos(sa) * 14.4 * s, cy + Math.sin(sa) * 14.4 * s);
            }
        } else {
            drawCirclePoly(iconFillMc, cx, cy, 10 * s, 10 * s, 22, 0xE1EBFF);
            drawCirclePoly(iconFillMc, cx + 4 * s, cy - 4 * s, 8 * s, 8 * s, 20, 0x141C2A);
        }
    }

    public function pollData():Void {
        var now:Number = (new Date()).getTime();
        if (isLoading && (now - loadStartMs < REQ_TIMEOUT_MS)) return;
        isLoading = true;
        loadStartMs = now;

        var xml:XML = new XML();
        xml.ignoreWhite = true;
        var self:WeatherWidget = this;
        xml.onLoad = function(success:Boolean):Void {
            self.onXmlLoaded(success, xml);
        };
        var sep:String = (dataUrl.indexOf("?") >= 0) ? "&" : "?";
        xml.load(dataUrl + sep + "t=" + now);
    }

    private function onXmlLoaded(success:Boolean, xml:XML):Void {
        isLoading = false;
        if (success && xml.firstChild != null && xml.firstChild.nodeName == "flights") {
            var rootNode:XMLNode = xml.firstChild;
            var a:Object = rootNode.attributes;
            hasConnected = true;
            lastOkMs = (new Date()).getTime();

            if (a.temp != undefined) wTemp = String(a.temp);
            if (a.cond != undefined) wCond = String(a.cond);
            if (a.hilo != undefined) wHiLo = String(a.hilo);
            if (a.wind != undefined) wWind = String(a.wind);
            if (a.hum != undefined) wHum = String(a.hum);
            if (a.isday != undefined) wIsDay = (String(a.isday) != "0");
            if (a.count != undefined) acCount = Number(a.count);

            var daysArr:Array = [];
            var nodes:Array = rootNode.childNodes;
            var i:Number;
            for (i = 0; i < nodes.length; i++) {
                var n:XMLNode = nodes[i];
                if (n.nodeName != "day") continue;
                var da:Object = n.attributes;
                daysArr.push({
                    d: (da.d != undefined) ? String(da.d) : "---",
                    hi: (da.hi != undefined) ? String(da.hi) : "--",
                    lo: (da.lo != undefined) ? String(da.lo) : "--",
                    cond: (da.cond != undefined) ? String(da.cond) : "Clear"
                });
            }
            if (daysArr.length > 0) {
                forecast = daysArr;
            }
        }
        renderWeather();
    }

    public function renderClock():Void {
        var d:Date = new Date();
        var h:Number = d.getHours();
        var m:Number = d.getMinutes();
        var mStr:String = (m < 10) ? ("0" + m) : String(m);

        if (use24h) {
            var h24Str:String = (h < 10) ? ("0" + h) : String(h);
            var fmt24:TextFormat = tfClock.getNewTextFormat();
            fmt24.align = "center";
            tfClock.setNewTextFormat(fmt24);
            tfClock._x = 10;
            tfClock._width = 300;
            tfClock.text = h24Str + ":" + mStr;
            tfAmPm.text = "";
        } else {
            var ampm:String = (h >= 12) ? "PM" : "AM";
            var h12:Number = h % 12;
            if (h12 == 0) h12 = 12;
            var tStr:String = h12 + ":" + mStr;
            var fmt12:TextFormat = tfClock.getNewTextFormat();
            fmt12.align = "left";
            tfClock.setNewTextFormat(fmt12);
            tfClock._width = 220;
            tfClock.text = tStr;
            tfAmPm.text = ampm;
            var cw:Number = tfClock.textWidth + 4;
            var aw:Number = tfAmPm.textWidth + 4;
            var gap:Number = 3;
            var startX:Number = Math.round((STAGE_W - (cw + gap + aw)) / 2);
            tfClock._x = startX;
            tfAmPm._x = startX + cw + gap;
        }

        tfDate.text = DAYS[d.getDay()] + ", " + MONTHS[d.getMonth()] + " " + d.getDate();
    }

    private function renderWeather():Void {
        var now:Number = (new Date()).getTime();
        var isLive:Boolean = hasConnected && ((now - lastOkMs) < 15000);
        statusDotMc.clear();
        drawCirclePoly(statusDotMc, 305, 12, 3.5, 3.5, 14, isLive ? 0x2DB86A : 0xD98A2B);

        iconFillMc.clear();
        iconLineMc.clear();

        // Main current weather icon
        drawWeatherIconAt(40, 117, wCond, wIsDay, 0.95);

        tfTemp.text = (wTemp != "--" && wTemp.length > 0) ? (wTemp + " F") : "--";
        tfCond.text = wCond.substr(0, 16);
        tfHiLo.text = wHiLo;
        tfWindVal.text = wWind;
        tfHumVal.text = wHum;

        // 3-Day Forecast cards
        var i:Number;
        for (i = 0; i < 3; i++) {
            var f:Object = fcFields[i];
            if (i < forecast.length) {
                var fd:Object = forecast[i];
                f.day.text = fd.d;
                f.hi.text = fd.hi + "F";
                f.lo.text = fd.lo + "F";
                drawWeatherIconAt(12 + i * 101 + 47, 183, fd.cond, true, 0.65);
            } else {
                f.day.text = "---";
                f.hi.text = "--";
                f.lo.text = "--";
            }
        }

        if (!hasConnected) {
            tfFooter.text = "CONNECTING TO 127.0.0.1:8080...";
        } else if (acCount == 0) {
            tfFooter.text = "SKY CLEAR  -  TAP FOR 12H/24H";
        } else {
            tfFooter.text = acCount + " FLIGHT" + ((acCount > 1) ? "S" : "") + " IN RANGE  -  TAP FOR 12H/24H";
        }
    }
}
