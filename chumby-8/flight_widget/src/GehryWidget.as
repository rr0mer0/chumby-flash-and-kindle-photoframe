class GehryWidget {
    private static var STAGE_W:Number = 800;
    private static var STAGE_H:Number = 600;
    private static var SCALE:Number = 1.0;

    private var rootMc:MovieClip;
    private var bgMc:MovieClip;
    private var bezelMc:MovieClip;
    private var faceMc:MovieClip;
    private var hitMc:MovieClip;
    private var tfBadge:TextField;

    private var polarityMode:Number; // 0=Auto Day/Night, 1=Dark Negative, 2=Light Positive
    private var lastKey:String;
    private var tickId:Number;
    private var badgeHideId:Number;

    public static function main(mc:MovieClip):Void {
        var app:GehryWidget = new GehryWidget(mc);
        mc._gehryWidgetApp = app;
    }

    public function GehryWidget(mc:MovieClip) {
        this.rootMc = mc;
        this.polarityMode = 0;
        this.lastKey = "";
        this.badgeHideId = 0;

        Stage.scaleMode = "noScale";
        Stage.align = "TL";

        bgMc = rootMc.createEmptyMovieClip("bgMc", 1);
        bezelMc = rootMc.createEmptyMovieClip("bezelMc", 2);
        faceMc = rootMc.createEmptyMovieClip("faceMc", 10);

        tfBadge = rootMc.createTextField("tfBadge", 30, 594, 534, 168, 36);
        tfBadge.embedFonts = true;
        tfBadge.selectable = false;
        var fmt:TextFormat = new TextFormat();
        fmt.font = "ArialBold";
        fmt.size = 22;
        fmt.align = "right";
        fmt.bold = true;
        tfBadge.setNewTextFormat(fmt);
        tfBadge._visible = false;

        hitMc = rootMc.createEmptyMovieClip("hitMc", 40);
        hitMc._x = 0;
        hitMc._y = 44;
        drawRect(hitMc, 0, 0, STAGE_W, STAGE_H - 44, 0x000000, 0);
        hitMc.useHandCursor = false;
        var self:GehryWidget = this;
        hitMc.onRelease = function():Void {
            self.cyclePolarity();
        };

        this.rootMc.onUnload = function():Void {
            self.destroy();
        };

        render(true);
        tickId = setInterval(this, "onTick", 1000);
    }

    public function destroy():Void {
        if (tickId != undefined && tickId != 0) { clearInterval(tickId); tickId = 0; }
        if (badgeHideId != undefined && badgeHideId != 0) { clearInterval(badgeHideId); badgeHideId = 0; }
        if (hitMc != null) { hitMc.onRelease = null; }
        rootMc.onUnload = null;
        delete rootMc._gehryApp;
    }

    public function cyclePolarity():Void {
        polarityMode = (polarityMode + 1) % 3;
        render(true);

        var labels:Array = ["AUTO", "DARK", "LIGHT"];
        tfBadge.text = labels[polarityMode];
        tfBadge._visible = true;
        if (badgeHideId != 0) clearInterval(badgeHideId);
        badgeHideId = setInterval(this, "hideBadge", 2000);
    }

    public function hideBadge():Void {
        if (badgeHideId != 0) {
            clearInterval(badgeHideId);
            badgeHideId = 0;
        }
        tfBadge._visible = false;
    }

    public function onTick():Void {
        render(false);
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

    private function drawRoundedBezel(mc:MovieClip, x0:Number, y0:Number, x1:Number, y1:Number, r:Number, color:Number):Void {
        mc.clear();
        mc.lineStyle(2, color, 100);
        mc.moveTo(x0 + r, y0);
        mc.lineTo(x1 - r, y0);
        mc.curveTo(x1, y0, x1, y0 + r);
        mc.lineTo(x1, y1 - r);
        mc.curveTo(x1, y1, x1 - r, y1);
        mc.lineTo(x0 + r, y1);
        mc.curveTo(x0, y1, x0, y1 - r);
        mc.lineTo(x0, y0 + r);
        mc.curveTo(x0, y0, x0 + r, y0);
    }

    private function fmtHour(h24:Number):String {
        var h:Number = h24 % 24;
        if (h == 0) return "midnight";
        if (h == 12) return "noon";
        return String(h % 12);
    }

    private function getTimeLines(hour24:Number, minute:Number):Array {
        if (minute == 0) {
            var hStr:String = fmtHour(hour24);
            if (hStr == "noon" || hStr == "midnight") return [hStr];
            return [hStr, "oclock"];
        }
        if (minute == 30) return ["half", "past", fmtHour(hour24)];
        if (minute < 30) return [String(minute), "past", fmtHour(hour24)];
        return [String(60 - minute), "til", fmtHour(hour24 + 1)];
    }

    private function tintClip(mc:MovieClip, r:Number, g:Number, b:Number):Void {
        var col:Color = new Color(mc);
        col.setTransform({ra:0, ga:0, ba:0, aa:100, rb:r, gb:g, bb:b, ab:0});
    }

    private function placeWordSprite(idSuffix:String, cxRef:Number, cyRef:Number, targetHRef:Number, maxWRef:Number,
                                     depth:Number, r:Number, g:Number, b:Number):Void {
        var sym:String = "word_" + idSuffix;
        var clip:MovieClip = faceMc.attachMovie(sym, "w_" + depth, depth);
        if (clip == undefined) return;

        var nw:Number = clip._width;
        var nh:Number = clip._height;
        if (nw <= 0 || nh <= 0) return;

        var th:Number = targetHRef * SCALE;
        var tw:Number = nw * (th / nh);
        if (maxWRef > 0 && tw > maxWRef * SCALE) {
            tw = maxWRef * SCALE;
            th = nh * (tw / nw);
        }
        clip._width = tw;
        clip._height = th;
        clip._x = Math.round(cxRef * SCALE - tw / 2);
        clip._y = Math.round(cyRef * SCALE - th / 2);
        tintClip(clip, r, g, b);
    }

    private function placeDigits(numStr:String, cxRef:Number, cyRef:Number, scaleRef:Number,
                                 depthBase:Number, r:Number, g:Number, b:Number):Void {
        // Each full-res Chumby 8 digit PNG has scale=280, height=360 (zero upscaling at 800x600!)
        var ratio:Number = (scaleRef * SCALE) / 280.0;
        var gap:Number = 10.0 * ratio;
        var clips:Array = [];
        var totalW:Number = 0;
        var i:Number;

        for (i = 0; i < numStr.length; i++) {
            var ch:String = numStr.charAt(i);
            var clip:MovieClip = faceMc.attachMovie("dig_" + ch, "d_" + depthBase + "_" + i, depthBase + i);
            if (clip == undefined) continue;
            var tw:Number = clip._width * ratio;
            var th:Number = clip._height * ratio;
            clip._width = tw;
            clip._height = th;
            tintClip(clip, r, g, b);
            clips.push({mc:clip, w:tw, h:th, ch:ch});
            totalW += tw;
            if (i < numStr.length - 1) totalW += gap;
        }

        var curX:Number = cxRef * SCALE - totalW / 2;
        var baseY:Number = cyRef * SCALE;
        for (i = 0; i < clips.length; i++) {
            var item:Object = clips[i];
            var nudge:Number = (((i * 37 + item.ch.charCodeAt(0)) % 5) - 2) * 0.010 * (scaleRef * SCALE);
            item.mc._x = Math.round(curX);
            item.mc._y = Math.round(baseY - item.h / 2 + nudge);
            curX += item.w + gap;
        }
    }

    private function render(force:Boolean):Void {
        var now:Date = new Date();
        var hour24:Number = now.getHours();
        var minute:Number = now.getMinutes();

        var isNeg:Boolean;
        if (polarityMode == 1) isNeg = true;
        else if (polarityMode == 2) isNeg = false;
        else isNeg = !(hour24 >= 7 && hour24 < 19);

        var lines:Array = getTimeLines(hour24, minute);
        var key:String = lines.join("|") + "|" + (isNeg ? "N" : "P");
        if (!force && key == lastKey) return;
        lastKey = key;

        var bgCol:Number = isNeg ? 0x0E1010 : 0xD6DCD3;
        var bezelCol:Number = isNeg ? 0x262A2A : 0xB0B8AE;
        var inkR:Number = isNeg ? 224 : 22;
        var inkG:Number = isNeg ? 230 : 25;
        var inkB:Number = isNeg ? 222 : 24;

        bgMc.clear();
        drawRect(bgMc, 0, 0, STAGE_W, STAGE_H, bgCol, 100);
        drawRoundedBezel(bezelMc, 28, 25, STAGE_W - 28, STAGE_H - 25, 28, bezelCol);
        tfBadge.textColor = isNeg ? 0x6A726C : 0x7A827A;

        faceMc.removeMovieClip();
        faceMc = rootMc.createEmptyMovieClip("faceMc", 10);

        if (lines.length == 1) {
            var w:String = lines[0];
            if (w == "midnight") placeWordSprite("midnight", 400, 305, 225, 620, 1, inkR, inkG, inkB);
            else placeWordSprite("noon", 400, 300, 155, 500, 1, inkR, inkG, inkB);
        } else if (lines.length == 2 && lines[1] == "oclock") {
            var hrW:String = lines[0];
            var hx:Number = (hrW.length == 2) ? 265 : 255;
            placeDigits(hrW, hx, 278, 285, 1, inkR, inkG, inkB);
            placeWordSprite("oclock", 520, 442, 148, 410, 5, inkR, inkG, inkB);
        } else {
            var topW:String = lines[0];
            var midW:String = lines[1];
            var botW:String = lines[2];

            if (topW == "half") {
                placeWordSprite("half", 275, 145, 148, 240, 1, inkR, inkG, inkB);
                placeWordSprite("past", 325, 272, 142, 320, 2, inkR, inkG, inkB);
                if (botW == "midnight") placeWordSprite("midnight", 420, 448, 175, 540, 3, inkR, inkG, inkB);
                else if (botW == "noon") placeWordSprite("noon", 435, 442, 128, 420, 3, inkR, inkG, inkB);
                else {
                    var bxH:Number = (botW.length == 2) ? 340 : 320;
                    placeDigits(botW, bxH, 448, 238, 10, inkR, inkG, inkB);
                }
            } else if (midW == "til") {
                var txT:Number = (topW.length == 2) ? 510 : 525;
                placeDigits(topW, txT, 160, 215, 1, inkR, inkG, inkB);
                placeWordSprite("til", 540, 294, 122, 200, 5, inkR, inkG, inkB);
                if (botW == "midnight") placeWordSprite("midnight", 385, 452, 172, 530, 6, inkR, inkG, inkB);
                else if (botW == "noon") placeWordSprite("noon", 365, 452, 125, 400, 6, inkR, inkG, inkB);
                else {
                    var bxT:Number = (botW.length == 2) ? 285 : 270;
                    placeDigits(botW, bxT, 448, 232, 10, inkR, inkG, inkB);
                }
            } else {
                var txP:Number = (topW.length == 2) ? 510 : 525;
                placeDigits(topW, txP, 160, 215, 1, inkR, inkG, inkB);
                placeWordSprite("past", 305, 290, 140, 310, 5, inkR, inkG, inkB);
                if (botW == "midnight") placeWordSprite("midnight", 415, 452, 172, 530, 6, inkR, inkG, inkB);
                else if (botW == "noon") placeWordSprite("noon", 410, 452, 125, 400, 6, inkR, inkG, inkB);
                else {
                    var bxP:Number = (botW.length == 2) ? 285 : 270;
                    placeDigits(botW, bxP, 448, 232, 10, inkR, inkG, inkB);
                }
            }
        }
    }
}
