package developer.editors.converter;

// Capability table for the unified converter.
//
// Every conversion the engine can do is one row here. The UI is built entirely
// from this table: the Source list is the distinct `src` of a kind, the Target
// list is the `dst` of the selected `src`, and an `ok = false` row still shows
// up in the Target list so the user can see where the engine stops.
//
// Adding a conversion = adding a row + a branch in the matching *Convert class.

class ConverterDefs
{
	static function route(kind:ConvKind, src:ConvFormat, dst:ConvFormat, dstLabel:String, slots:Int, hints:Array<String>, outputs:String,
			?ok:Bool = true, ?reason:String = ''):ConvRoute
	{
		return {
			kind: kind,
			src: src,
			dst: dst,
			dstLabel: dstLabel,
			ok: ok,
			reason: reason,
			slots: slots,
			hints: hints,
			outputs: outputs
		};
	}

	public static final ROUTES:Array<ConvRoute> = [
		// ---------------------------------------------------------------- Chart
		route(KChart, FVSlice, FPE, 'Psych 1.0', 2, ['VSlice chart json', 'its metadata json'], '<song>-converted.json, one per difficulty'),
		route(KChart, FCNE, FPE, 'Psych 1.0', 2, ['CNE chart json', 'its meta json'], '<song>-converted.json'),
		route(KChart, FCNE, FVSlice, 'VSlice', 2, ['CNE chart json', 'its meta json'], '<song>-vslice-chart.json + -vslice-metadata.json'),
		route(KChart, FPE, FPE, 'Psych 1.0 (normalize)', 1, ['Psych chart json'], '<song>-converted.json, fields only'),
		route(KChart, FPE, FVSlice, 'VSlice', 1, ['Psych chart json'], '<song>-vslice-chart.json + -vslice-metadata.json'),
		route(KChart, FImpostor, FPE, 'Psych 1.0', 2, ['main chart json', '*other* extra chart json'], '<song>-converted.json, extra notes on lanes 8+'),
		route(KChart, FImpostor, FVSlice, 'VSlice', 2, ['main chart json', '*other* extra chart json'], 'nothing is written', false, 'Merging two charts can only produce one Psych chart'),

		// ------------------------------------------------------------ Character
		route(KCharacter, FCNE, FPE, 'Psych 1.0', 1, ['CNE character xml'], '<name>-character.json'),
		route(KCharacter, FCNE, FVSlice, 'VSlice', 1, ['CNE character xml'], '<name>-vslice.json'),
		route(KCharacter, FVSlice, FPE, 'Psych 1.0', 1, ['VSlice character json'], '<name>-character.json'),

		// ---------------------------------------------------------------- Stage
		route(KStage, FCNE, FPE, 'Psych 1.0', 1, ['CNE stage xml'], '<name>-stage.json + -stage-props.lua.txt'),
		route(KStage, FCNE, FVSlice, 'VSlice', 1, ['CNE stage xml'], '<name>-vslice.json'),
		route(KStage, FVSlice, FPE, 'Psych 1.0', 1, ['VSlice stage json'], '<name>-stage.json + -stage-props.lua.txt'),
		route(KStage, FPE, FVSlice, 'VSlice', 1, ['Psych stage json'], '<name>-vslice.json, props are not carried over')
	];

	public static function kindName(k:ConvKind):String
	{
		return switch (k)
		{
			case KChart: 'Chart';
			case KCharacter: 'Character';
			case KStage: 'Stage';
		}
	}

	public static function formatName(f:ConvFormat):String
	{
		return switch (f)
		{
			case FVSlice: 'VSlice';
			case FCNE: 'CNE';
			case FPE: 'Psych 1.0';
			case FImpostor: 'Impostor merge';
		}
	}

	/** Distinct source formats of a kind, in table order. */
	public static function sourcesOf(kind:ConvKind):Array<ConvFormat>
	{
		var out:Array<ConvFormat> = [];
		for (r in ROUTES)
		{
			if (!isKind(r.kind, kind))
				continue;
			if (out.indexOf(r.src) == -1)
				out.push(r.src);
		}
		return out;
	}

	/** All target rows for one kind + source, supported or not. */
	public static function targetsOf(kind:ConvKind, src:ConvFormat):Array<ConvRoute>
	{
		var out:Array<ConvRoute> = [];
		for (r in ROUTES)
		{
			if (isKind(r.kind, kind) && r.src == src)
				out.push(r);
		}
		return out;
	}

	public static function find(kind:ConvKind, src:ConvFormat, dst:ConvFormat):ConvRoute
	{
		for (r in ROUTES)
		{
			if (isKind(r.kind, kind) && r.src == src && r.dst == dst)
				return r;
		}
		return null;
	}

	inline static function isKind(a:ConvKind, b:ConvKind):Bool
	{
		return Type.enumEq(a, b);
	}
}
