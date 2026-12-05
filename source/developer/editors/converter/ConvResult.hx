package developer.editors.converter;

/** What a conversion attempt produced, for the status line. */
typedef ConvResult =
{
	var ok:Bool;
	var message:String;
	/** Absolute-ish paths that were written, relative to the game folder. */
	var files:Array<String>;
}
