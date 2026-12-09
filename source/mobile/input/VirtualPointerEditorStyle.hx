package mobile.input;

#if (mobile && FLX_MOUSE)
import general.backend.Paths;
import general.backend.language.Language;
import openfl.display.Graphics;
import openfl.display.Sprite;
import openfl.geom.Rectangle;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import openfl.utils.Assets;

class VirtualPointerEditorStyle
{
    public static inline final PANEL = 0xEFEDF6;
    public static inline final CARD = 0xFAF9FD;
    public static inline final INK = 0x272336;
    public static inline final MUTED = 0x645C72;
    public static inline final LINE = 0xD9D2E5;
    public static inline final PRIMARY = 0x544095;
    public static inline final TINT = 0xE5DDF8;
    public static inline final WHITE = 0xFFFFFF;

    final font:Null<Font>;

    public function new()
    {
        final path = Paths.font(Language.getPhrase('fontName', 'chillax') + '.ttf');
        final loaded = Assets.exists(path, FONT) ? Assets.getFont(path) : null;
        // 字体读不到时 Assets.getFont 仍会返回对象，只是 native 句柄为空；
        // 拿它调 getGlyphs 会在 lime 原生层解引用空指针。
        font = (loaded != null && loaded.src != null) ? loaded : null;
    }

    public static function roundRect(ink:Graphics, area:Rectangle, paint:PointerEditorPaint):Void
    {
        ink.lineStyle(paint.stroke == null ? null : 1.5, paint.stroke ?? 0);
        ink.beginFill(paint.color, paint.alpha ?? 1);
        final diameter = Math.min(Math.min(area.width, area.height), paint.diameter ?? 24);
        ink.drawRoundRect(area.x, area.y, area.width, area.height, diameter);
        ink.endFill();
        ink.lineStyle();
    }

    public function label(parent:Sprite, value:String, area:Rectangle, style:PointerEditorLabel):Void
    {
        final field = new TextField();
        field.mouseEnabled = false;
        field.selectable = false;
        final glyphs = font?.getGlyphs(value);
        field.embedFonts = glyphs != null && glyphs.indexOf(0) == -1;
        final format = new TextFormat(field.embedFonts ? font.fontName : '_sans', style.size, style.color ?? INK, false,
            null, null, null, null, style.align ?? TextFormatAlign.CENTER);
        field.defaultTextFormat = format;
        field.width = Math.max(1, area.width);
        field.height = Math.max(1, area.height);
        field.text = value;
        if (field.textWidth > field.width - 5)
        {
            format.size = Std.int(Math.max(5, style.size * (field.width - 5) / field.textWidth));
            field.setTextFormat(format);
        }
        field.x = area.x;
        field.y = area.y + (area.height - field.textHeight) * 0.5 - 2;
        parent.addChild(field);
    }
}

typedef PointerEditorPaint = {
    final color:Int;
    @:optional final diameter:Float;
    @:optional final stroke:Int;
    @:optional final alpha:Float;
}

typedef PointerEditorLabel = {
    final size:Int;
    @:optional final color:Int;
    @:optional final align:TextFormatAlign;
}
#end
