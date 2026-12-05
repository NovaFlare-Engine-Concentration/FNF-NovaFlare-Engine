package developer.editors.converter;

import moonchart.formats.BasicFormat.DynamicFormat;
import moonchart.formats.fnf.FNFVSlice;
import moonchart.formats.fnf.FNFCodename;
import moonchart.formats.fnf.legacy.FNFPsych;
import moonchart.backend.Util.OneOfArray;

using StringTools;

// Chart side of the converter. Everything funnels through moonchart, so these
// are mostly "pick the right format pair, then write one or more files".
//
// Ported from the old ChartConverterState; the only real change is that every
// branch now returns a ConvResult instead of writing into a description label.
class ChartConvert
{
	public static function run(src:ConvFormat, dst:ConvFormat, paths:Array<String>):ConvResult
	{
		switch (src)
		{
			case FVSlice:
				switch (dst)
				{
					case FPE: return fromVSlice(paths);
					case _: return unsupported(src, dst);
				}
			case FCNE:
				switch (dst)
				{
					case FPE: return fromCNE(paths);
					case FVSlice: return cneToVSlice(paths);
					case _: return unsupported(src, dst);
				}
			case FPE:
				switch (dst)
				{
					case FPE: return normalize(paths);
					case FVSlice: return psychToVSlice(paths);
					case _: return unsupported(src, dst);
				}
			case FImpostor:
				switch (dst)
				{
					case FPE: return mergeImpostor(paths);
					case _: return unsupported(src, dst);
				}
		}
	}

	static function unsupported(src:ConvFormat, dst:ConvFormat):ConvResult
	{
		return ConvUtil.fail('No route: ${ConverterDefs.formatName(src)} -> ${ConverterDefs.formatName(dst)}');
	}

	// ------------------------------------------------------------------
	// VSlice -> Psych
	// ------------------------------------------------------------------

	static function fromVSlice(paths:Array<String>):ConvResult
	{
		var chartPath:String = null;
		var metaPath:String = null;
		for (p in paths)
		{
			var lower = p.toLowerCase();
			if (chartPath == null && lower.indexOf('chart') != -1)
				chartPath = p;
			else if (metaPath == null && lower.indexOf('metadata') != -1)
				metaPath = p;
		}

		if (chartPath == null || metaPath == null)
			return ConvUtil.fail('VSlice needs both a chart json and a metadata json.');

		try
		{
			var vs = new FNFVSlice();
			vs.fromFile(chartPath, metaPath);

			var base = outputBase(chartPath);
			var files:Array<String> = [];
			for (diff in vs.diffs)
			{
				var suffix = (diff == 'normal') ? '' : '-$diff';
				var saved = savePsychChart(vs, diff, base + suffix);
				if (saved == null)
					return ConvUtil.fail('Write failed: saves/$base$suffix-converted.json');
				files.push(saved);
			}
			if (files.length == 0)
				return ConvUtil.fail('No convertible difficulty found.');
			return ConvUtil.ok('VSlice -> Psych done', files);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('VSlice conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// CNE -> Psych / VSlice
	// ------------------------------------------------------------------

	static function fromCNE(paths:Array<String>):ConvResult
	{
		var pair = pairCNE(paths);
		if (pair == null)
			return ConvUtil.fail('CNE needs both a chart json and a meta json.');

		try
		{
			var cne = new FNFCodename();
			cne.fromFile(pair.chart, pair.meta);

			var saved = savePsychChart(cne, null, ConvUtil.baseName(pair.chart));
			if (saved == null)
				return ConvUtil.fail('Write failed: saves/${ConvUtil.baseName(pair.chart)}-converted.json');
			return ConvUtil.ok('CNE -> Psych done', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('CNE conversion failed: ${Std.string(e)}');
		}
	}

	static function cneToVSlice(paths:Array<String>):ConvResult
	{
		var pair = pairCNE(paths);
		if (pair == null)
			return ConvUtil.fail('CNE needs both a chart json and a meta json.');

		try
		{
			var cne = new FNFCodename();
			cne.fromFile(pair.chart, pair.meta);

			var vs = new FNFVSlice();
			vs.fromFormat(cne);
			cast(vs, FNFVSlice).beautify = true;

			var base = ConvUtil.baseName(pair.chart);
			var saveResult = vs.save('saves/$base-vslice-chart.json', 'saves/$base-vslice-metadata.json');
			if (saveResult == null)
				return ConvUtil.fail('Write failed.');

			var files = [saveResult.dataPath];
			if (saveResult.metaPath != null)
				files.push(saveResult.metaPath);
			return ConvUtil.ok('CNE -> VSlice done', files);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('CNE -> VSlice failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// Psych -> Psych (normalize) / VSlice
	// ------------------------------------------------------------------

	static function normalize(paths:Array<String>):ConvResult
	{
		var path = paths[0];
		if (!hasJson(path))
			return ConvUtil.fail('Needs a Psych chart json.');

		try
		{
			var psy = new FNFPsych();
			psy.fromFile(path);

			var saved = savePsychChart(psy, null, ConvUtil.baseName(path));
			if (saved == null)
				return ConvUtil.fail('Write failed: saves/${ConvUtil.baseName(path)}-converted.json');
			return ConvUtil.ok('Chart normalized', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Normalize failed: ${Std.string(e)}');
		}
	}

	static function psychToVSlice(paths:Array<String>):ConvResult
	{
		var path = paths[0];
		if (!hasJson(path))
			return ConvUtil.fail('Needs a Psych chart json.');

		try
		{
			var psy = new FNFPsych();
			psy.fromFile(path);

			var vs = new FNFVSlice();
			vs.fromFormat(psy);
			cast(vs, FNFVSlice).beautify = true;

			var base = ConvUtil.baseName(path);
			var saveResult = vs.save('saves/$base-vslice-chart.json', 'saves/$base-vslice-metadata.json');
			if (saveResult == null)
				return ConvUtil.fail('Write failed.');

			var files = [saveResult.dataPath];
			if (saveResult.metaPath != null)
				files.push(saveResult.metaPath);
			return ConvUtil.ok('Psych -> VSlice done', files);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Psych -> VSlice failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// Impostor merge
	// ------------------------------------------------------------------

	/** Takes a main chart and an "-other" chart made for the 8K Impostor build
	 *  and folds the extra notes into the main chart on lanes 8+. */
	static function mergeImpostor(paths:Array<String>):ConvResult
	{
		var mainPath:String = null;
		var extraPath:String = null;
		for (p in paths)
		{
			var lower = p.toLowerCase();
			if (extraPath == null && lower.indexOf('other') != -1)
				extraPath = p;
			else if (mainPath == null)
				mainPath = p;
		}

		if (mainPath == null || extraPath == null)
			return ConvUtil.fail('Impostor merge needs a main chart json and an *other* json.');

		try
		{
			var mainChart = new FNFPsych();
			mainChart.fromFile(mainPath);
			var extraChart = new FNFPsych();
			extraChart.fromFile(extraPath);

			var mainNotes:Array<Dynamic> = mainChart.data.song.notes;
			var extraNotes:Array<Dynamic> = extraChart.data.song.notes;
			if (mainNotes == null || extraNotes == null)
				return ConvUtil.fail('One of the charts has no notes array.');

			var extraMustHits:Bool = false;
			for (section in extraNotes)
			{
				if (Reflect.hasField(section, 'mustHitSection') && section.mustHitSection)
				{
					extraMustHits = true;
					break;
				}
			}

			// Kept for parity with the old Impostor port. NovaFlare reads
			// song.mania, not song.lanes, so this is inert here - it only
			// matters if the output is fed back into an Impostor build.
			Reflect.setField(mainChart.data.song, 'lanes', 4);

			for (i => section in extraNotes)
			{
				var mainSection = mainNotes[i];
				if (mainSection != null)
				{
					for (noteData in (section.sectionNotes:Array<Dynamic>))
					{
						if (extraMustHits && section.mustHitSection)
							noteData[1] = ((noteData[1] + 4) % 8);
						noteData[1] += 8;
						mainSection.sectionNotes.push(noteData);
					}
				}
				else if (section.sectionNotes.length > 0)
				{
					mainNotes[i] = section;
				}
			}

			var target = 'saves/${ConvUtil.baseName(mainPath)}-converted.json';
			var saved = writeChart(mainChart, target);
			if (saved == null)
				return ConvUtil.fail('Write failed: $target');
			return ConvUtil.ok('Merged, extra notes moved to lanes 8+', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Impostor merge failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

	static function pairCNE(paths:Array<String>):{chart:String, meta:String}
	{
		var chartPath:String = null;
		var metaPath:String = null;
		for (p in paths)
		{
			var lower = p.toLowerCase();
			if (metaPath == null && lower.indexOf('meta') != -1)
				metaPath = p;
			else if (chartPath == null)
				chartPath = p;
		}
		if (chartPath == null || metaPath == null)
			return null;
		return {chart: chartPath, meta: metaPath};
	}

	static function hasJson(path:String):Bool
	{
		return path != null && path.length > 0 && path.toLowerCase().endsWith('.json');
	}

	/** Output prefix: file name without extension, minus a trailing "-chart"
	 *  so a VSlice song does not become "song-chart-converted". */
	static function outputBase(path:String):String
	{
		var base = ConvUtil.baseName(path);
		if (base.endsWith('-chart'))
			base = base.substr(0, base.length - 6);
		return base;
	}

	/** moonchart format -> a Psych json written to saves/. Returns the path, or
	 *  null when the write failed. */
	static function savePsychChart(format:OneOfArray<DynamicFormat>, diff:String, base:String):String
	{
		try
		{
			var chart:DynamicFormat = new FNFPsych().fromFormat(format, diff);
			cast(chart, FNFPsych).beautify = true;
			return writeChart(chart, 'saves/$base-converted.json');
		}
		catch (e:Dynamic)
		{
			trace('savePsychChart failed: ' + Std.string(e));
			return null;
		}
	}

	static function writeChart(chart:DynamicFormat, target:String):String
	{
		try
		{
			ConvUtil.ensureSavesDir();
			var written = chart.save(target);
			return written == null ? null : target;
		}
		catch (e:Dynamic)
		{
			trace('writeChart failed: ' + Std.string(e));
			return null;
		}
	}
}
