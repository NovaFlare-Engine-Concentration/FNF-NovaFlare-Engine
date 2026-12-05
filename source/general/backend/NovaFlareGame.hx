package general.backend;

import flixel.FlxGame;
import openfl.events.Event;

class NovaFlareGame extends FlxGame
{
	override function onFocus(event:Event):Void
	{
		super.onFocus(event);
		RenderResolution.applyDrawRate(stage);
	}
}
