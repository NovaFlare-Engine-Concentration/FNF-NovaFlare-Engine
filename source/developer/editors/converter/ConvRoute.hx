package developer.editors.converter;

/** One row of the capability table: a single source -> target conversion. */
typedef ConvRoute =
{
	var kind:ConvKind;
	var src:ConvFormat;
	var dst:ConvFormat;
	/** Label for the target radio. Usually the format name, overridden when the
	 *  conversion is not a plain format swap (PE -> PE is a normalize pass). */
	var dstLabel:String;
	var ok:Bool;
	/** Shown instead of the target being selectable when ok = false. */
	var reason:String;
	/** How many file slots this route reads. Slots above this are greyed out. */
	var slots:Int;
	/** Per-slot caption above the input box. */
	var hints:Array<String>;
	/** What lands in saves/, when the file names are static. */
	var outputs:String;
}
