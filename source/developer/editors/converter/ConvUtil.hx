package developer.editors.converter;

import sys.io.File;
import sys.FileSystem;

import general.backend.Paths;

using StringTools;

// Path plumbing shared by the three *Convert classes and the SubState.
//
// Everything the old per-state converters had duplicated lives here: comma
// splitting, Android content:// recovery, the storage walker and the
// "which scanned file belongs in slot N" heuristic.
class ConvUtil
{
	/** Splits what the user pasted into separate paths. Comma and newline both
	 *  work, empty chunks are dropped. */
	public static function splitPaths(raw:String):Array<String>
	{
		var out:Array<String> = [];
		if (raw == null)
			return out;
		for (chunk in raw.split(','))
		{
			for (line in chunk.split('\n'))
			{
				var p = line.trim();
				if (p.length > 0 && out.indexOf(p) == -1)
					out.push(p);
			}
		}
		return out;
	}

	/** Android's SAF hands back content:// URIs which FileSystem cannot open.
	 *  Rewrites the two shapes that map cleanly onto real paths. */
	public static function normalizePath(p:String):String
	{
		if (p == null)
			return '';
		p = p.trim();
		if (!p.startsWith('content://'))
			return p;

		var marker = '/document/';
		var idx = p.indexOf(marker);
		if (idx == -1)
			return p;

		var docId = p.substr(idx + marker.length);
		try
			docId = StringTools.urlDecode(docId)
		catch (e:Dynamic) {}

		if (docId.startsWith('primary:'))
			return '/storage/emulated/0/' + docId.substr('primary:'.length);
		if (docId.startsWith('raw:'))
			return docId.substr('raw:'.length);
		return p;
	}

	/** File name without extension, normalized the way the engine expects for
	 *  song folders. Used as the prefix of every output file. */
	public static function baseName(path:String):String
	{
		var base = path;
		var slash = base.lastIndexOf('/');
		if (slash != -1)
			base = base.substr(slash + 1);
		var backslash = base.lastIndexOf('\\');
		if (backslash != -1)
			base = base.substr(backslash + 1);
		var dot = base.lastIndexOf('.');
		if (dot > 0)
			base = base.substr(0, dot);
		return Paths.formatToSongPath(base);
	}

	/** Every converter writes into saves/. It normally exists (the game keeps
	 *  its save data there) but a fresh install without any progress does not
	 *  always have it. */
	public static function ensureSavesDir():Void
	{
		try
		{
			if (!FileSystem.exists('saves/'))
				FileSystem.createDirectory('saves/');
		}
		catch (e:Dynamic) {}
	}

	public static function readable(p:String):Bool
	{
		try
		{
			return p != null && p.length > 0 && FileSystem.exists(p) && !FileSystem.isDirectory(p);
		}
		catch (e:Dynamic)
			return false;
	}

	// ------------------------------------------------------------------
	// Storage scan
	// ------------------------------------------------------------------

	/** Walks the usual Android drop folders plus the working directory on
	 *  desktop, returning matching files newest first.
	 *
	 *  @param exts      lower-case extensions to accept, e.g. ['.json']
	 *  @param chartOnly only keep json that looks like a chart */
	public static function scan(exts:Array<String>, chartOnly:Bool):Array<String>
	{
		var results:Array<String> = [];

		#if android
		for (root in ['/storage/emulated/0/Download', '/storage/emulated/0/Documents', '/storage/emulated/0'])
			scanDir(root, exts, chartOnly, results, 0);
		#end

		#if sys
		try
			scanDir(Sys.getCwd(), exts, chartOnly, results, 0)
		catch (e:Dynamic) {}
		#end

		results.sort(function(a, b)
		{
			try
			{
				return Std.int(FileSystem.stat(b).mtime.getTime() - FileSystem.stat(a).mtime.getTime());
			}
			catch (e:Dynamic) return 0;
		});
		return results;
	}

	static final SKIP_DIRS:Array<String> = [
		'android', 'dcim', 'pictures', 'movies', 'music', 'ringtones', 'alarms', 'notifications', 'audiobooks', 'podcasts', 'recordings'
	];

	/** Marker strings that mean "this json carries a chart". */
	static final CHART_KEYS:Array<String> = ['"notes"', '"strumLines"', '"scrollSpeed"'];

	static function scanDir(dir:String, exts:Array<String>, chartOnly:Bool, out:Array<String>, depth:Int):Void
	{
		if (depth > 2 || out.length > 200)
			return;

		var entries:Array<String> = null;
		try
			entries = FileSystem.readDirectory(dir)
		catch (e:Dynamic)
			return;
		if (entries == null)
			return;

		for (name in entries)
		{
			var p = (dir == '/' ? '' : dir) + '/' + name;
			var isDir:Bool = false;
			try
				isDir = FileSystem.isDirectory(p)
			catch (e:Dynamic)
				continue;

			if (isDir)
			{
				if (SKIP_DIRS.contains(name.toLowerCase()))
					continue;
				scanDir(p, exts, chartOnly, out, depth + 1);
				continue;
			}

			if (name.startsWith('.'))
				continue;
			var lower = name.toLowerCase();
			var matches = false;
			for (ext in exts)
			{
				if (lower.endsWith(ext))
				{
					matches = true;
					break;
				}
			}
			if (!matches)
				continue;

			try
			{
				if (FileSystem.stat(p).size > 4194304)
					continue;

				if (chartOnly)
				{
					// A VSlice/CNE pair puts the notes in chart.json and the
					// song metadata in a file that has no note keys at all, so
					// the name has to count as a match too.
					var looksLikeChart = lower.indexOf('chart') != -1 || lower.indexOf('meta') != -1 || lower.indexOf('other') != -1;
					if (!looksLikeChart)
					{
						var head = File.getContent(p);
						for (key in CHART_KEYS)
						{
							if (head.indexOf(key) != -1)
							{
								looksLikeChart = true;
								break;
							}
						}
					}
					if (!looksLikeChart)
						continue;
				}

				if (out.indexOf(p) == -1)
					out.push(p);
			}
			catch (e:Dynamic) {}
		}
	}

	/** Guesses which scanned file belongs in a slot. Slot 0 avoids the secondary
	 *  file keywords, slot 1 requires one of them. */
	public static function pickForSlot(files:Array<String>, slot:Int):String
	{
		final secondary = ['metadata', '-meta', 'meta.json', 'other'];
		for (f in files)
		{
			var lower = f.toLowerCase();
			var isSecondary = false;
			for (key in secondary)
			{
				if (lower.indexOf(key) != -1)
				{
					isSecondary = true;
					break;
				}
			}
			if (slot == 0 ? !isSecondary : isSecondary)
				return f;
		}
		return slot == 0 && files.length > 0 ? files[0] : null;
	}

	// ------------------------------------------------------------------
	// Result helpers
	// ------------------------------------------------------------------

	public static function ok(message:String, files:Array<String>):ConvResult
	{
		return {ok: true, message: message, files: files};
	}

	public static function fail(message:String):ConvResult
	{
		return {ok: false, message: message, files: []};
	}
}
