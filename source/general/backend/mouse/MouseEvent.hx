package general.backend.mouse;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.math.FlxPoint;
import general.backend.CoolUtil;
import openfl.display.BitmapData;

class MouseEvent extends FlxBasic
{
    public var justPressed:Bool = false;
    public var pressed:Bool = false;
    public var justReleased:Bool = false;

    public var targetCamera:FlxCamera = null;

    public static inline final DRAG_THRESHOLD = 10.0;

    var screenPosition = new FlxPoint();
    var spritePosition = new FlxPoint();
    var pressX:Float = 0;
    var pressY:Float = 0;
    var trackingPress = false;
    var dragged = false;

    public function new() {
        super();
    }

    override function update(elapsed:Float) {
        var mouse = FlxG.mouse;
        justPressed = mouse.justPressed;
        pressed = mouse.pressed;
        justReleased = false;
        if (justPressed) {
            trackingPress = true;
            dragged = false;
            pressX = mouse.x;
            pressY = mouse.y;
        }
        if (trackingPress) {
            if (!dragged) {
                final deltaX = mouse.x - pressX;
                final deltaY = mouse.y - pressY;
                dragged = mouse.wheel != 0 || deltaX * deltaX + deltaY * deltaY >= DRAG_THRESHOLD * DRAG_THRESHOLD;
            }
            justReleased = mouse.justReleased && !dragged;
            trackingPress = pressed;
        }
        super.update(elapsed);
    }

    var reportedNullOverlap:Bool = false;

    public function overlaps(tar:FlxBasic):Bool {
        // Options widgets can remain active for one transition frame while
        // their top/bottom exclusion rectangles are being replaced.  Flixel's
        // FlxPointer.overlaps() blindly casts a null target to FlxObject and
        // throws, which then repeats once per widget per frame and destroys
        // the measured frame rate.  overlapsPixel() already has this guard.
        if (tar == null) {
            if (!reportedNullOverlap) {
                reportedNullOverlap = true;
                trace('novagc:ui-null-overlap target=null');
            }
            return false;
        }
        return FlxG.mouse.overlaps(tar);
    }

    public function overlapsPixel(tar:FlxBasic, camera:FlxCamera = null):Bool {
        if (tar == null) return false;

        camera = camera ?? targetCamera;
        FlxG.mouse.getScreenPosition(camera, screenPosition);

        if (Std.isOfType(tar, FlxSprite)) {
            return spritePixelOverlap(cast tar, screenPosition, camera);
        }

        return CoolUtil.mouseOverlaps(tar, camera);
    }

    inline function spritePixelOverlap(sprite:FlxSprite, screenPoint:FlxPoint, camera:FlxCamera):Bool {
        if (!sprite.exists || !sprite.visible) return false;
        if (!sprite.overlapsPoint(screenPoint, true, camera)) return false;

        var framePixels:BitmapData = null;
        if (Reflect.hasField(sprite, "framePixels")) {
            framePixels = cast Reflect.field(sprite, "framePixels");
        }
        if (framePixels == null) framePixels = sprite.pixels;
        if (framePixels == null) return true;

        var spriteScreenPos = sprite.getScreenPosition(spritePosition, camera);
        var scaleX = sprite.scale.x;
        var scaleY = sprite.scale.y;
        if (scaleX == 0 || scaleY == 0) return false;

        var localX = (screenPoint.x - spriteScreenPos.x) / scaleX;
        var localY = (screenPoint.y - spriteScreenPos.y) / scaleY;
        var px = Std.int(localX);
        var py = Std.int(localY);

        if (px < 0 || py < 0 || px >= framePixels.width || py >= framePixels.height) return false;

        var argb = framePixels.getPixel32(px, py);
        return ((argb >>> 24) & 0xFF) > 0;
    }
}
