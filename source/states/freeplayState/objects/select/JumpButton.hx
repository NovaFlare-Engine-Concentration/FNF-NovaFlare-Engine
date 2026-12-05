package states.freeplayState.objects.select;

class JumpButton extends FlxSpriteGroup
{
	public static inline var HEIGHT:Int = 48;
	public static inline var SKEW:Int = -10;
	static inline var WIDTH:Int = 72;
	static inline var CORNER:Int = 14;
	static inline var REST_ALPHA:Float = 0.4;
	static inline var HOVER_ALPHA:Float = 0.55;
	static inline var PRESSED_ALPHA:Float = 0.65;

	final background:SkewRoundRect;
	final up:Bool;
	final freeplay:FreeplayState;
	var armed:Bool = false;

	public function new(x:Float, y:Float, up:Bool, freeplay:FreeplayState)
	{
		super(x, y);
		this.up = up;
		this.freeplay = freeplay;

		background = new SkewRoundRect(0, 0, WIDTH, HEIGHT, CORNER, CORNER, SKEW, 0, FlxColor.BLACK, REST_ALPHA);
		add(background);

		final arrow = new Triangle(0, 0, 19, 0);
		arrow.color = FlxColor.WHITE;
		arrow.angle = up ? 0 : 180;
		arrow.x = (background.width - arrow.width) / 2;
		arrow.y = (HEIGHT - arrow.height) / 2;
		add(arrow);
	}

	override function update(elapsed:Float):Void
	{
		final mouse = freeplay.mouseEvent;
		final enabled = freeplay.canJumpSongs();
		final hovered = enabled && mouse.overlapsPixel(background, background.camera);
		if (mouse.justPressed)
			armed = hovered;
		if (armed && hovered && mouse.justReleased)
			freeplay.jumpSongs(up);
		if (!enabled || !mouse.pressed)
			armed = false;

		background.alpha = hovered ? (armed ? PRESSED_ALPHA : HOVER_ALPHA) : REST_ALPHA;
		alpha = enabled ? 1 : 0.45;
		super.update(elapsed);
	}
}
