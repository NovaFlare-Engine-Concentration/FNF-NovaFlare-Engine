package developer.editors.converter;

import haxe.Json;
import sys.io.File;

using StringTools;

// Character side of the converter. CNE characters are XML, everything else is
// hand-built json - no moonchart involved.
//
// Ported from the old CharacterConverterState (which itself came from V-Stuff).
class CharacterConvert
{
	public static function run(src:ConvFormat, dst:ConvFormat, paths:Array<String>):ConvResult
	{
		var path = paths[0];
		if (!ConvUtil.readable(path))
			return ConvUtil.fail('File not found: $path');

		switch (src)
		{
			case FCNE:
				if (!path.toLowerCase().endsWith('.xml'))
					return ConvUtil.fail('CNE characters must be xml.');
				return dst == FPE ? cneToPsych(path) : cneToVSlice(path);
			case FVSlice:
				return dst == FPE ? vsliceToPsych(path) : unsupported(src, dst);
			case _:
				return unsupported(src, dst);
		}
	}

	static function unsupported(src:ConvFormat, dst:ConvFormat):ConvResult
	{
		return ConvUtil.fail('No route: ${ConverterDefs.formatName(src)} -> ${ConverterDefs.formatName(dst)}');
	}

	// ------------------------------------------------------------------
	// CNE -> Psych
	// ------------------------------------------------------------------

	static function cneToPsych(path:String):ConvResult
	{
		try
		{
			var root = readCharacterXml(path);

			var anims:Array<Dynamic> = [];
			for (el in root.elements())
			{
				if (el.nodeName != 'anim')
					continue;
				anims.push({
					loop: el.get('loop') == 'true',
					offsets: [floatAttr(el, 'x'), floatAttr(el, 'y')],
					anim: attr(el, 'name', attr(el, 'anim', '')),
					fps: Std.int(floatAttr(el, 'fps', 24)),
					name: attr(el, 'anim', attr(el, 'name', '')),
					indices: []
				});
			}

			var out = {
				animations: anims,
				vocals_file: '',
				no_antialiasing: false,
				image: 'characters/' + attr(root, 'sprite', ''),
				position: [floatAttr(root, 'x'), floatAttr(root, 'y')],
				healthicon: attr(root, 'icon', ''),
				flip_x: root.get('flipX') == 'true',
				healthbar_colors: hexToRgb(attr(root, 'color', '')),
				sing_duration: 4,
				scale: 1,
				_editor_isPlayer: root.get('isPlayer') == 'true'
			};

			var saved = writeJson('${ConvUtil.baseName(path)}-character.json', out);
			return ConvUtil.ok('Character CNE -> Psych done', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Character conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// CNE -> VSlice
	// ------------------------------------------------------------------

	static function cneToVSlice(path:String):ConvResult
	{
		try
		{
			var root = readCharacterXml(path);
			var sprite = attr(root, 'sprite', '');

			var anims:Array<Dynamic> = [];
			var startingAnimation:String = null;
			for (el in root.elements())
			{
				if (el.nodeName != 'anim')
					continue;
				var animName = attr(el, 'name', '');
				if (startingAnimation == null)
					startingAnimation = animName;
				anims.push({
					name: animName,
					prefix: attr(el, 'anim', animName),
					offsets: [floatAttr(el, 'x'), floatAttr(el, 'y')],
					frameRate: Std.int(floatAttr(el, 'fps', 24)),
					looped: el.get('loop') == 'true',
					animType: 'framelabel',
					flipX: false,
					flipY: false
				});
			}

			var out:Dynamic = {
				version: '1.0.0',
				name: guessDisplayName(sprite),
				renderType: 'multianimateatlas',
				assetPath: 'shared:characters/' + sprite.toLowerCase(),
				scale: 1,
				singTime: 4,
				startingAnimation: startingAnimation,
				flipX: root.get('flipX') == 'true',
				offsets: [floatAttr(root, 'x'), floatAttr(root, 'y')],
				cameraOffsets: [0, 0],
				animations: anims
			};

			var icon = attr(root, 'icon', '');
			if (icon != '')
				out.healthIcon = {id: icon};

			var saved = writeJson('${ConvUtil.baseName(path)}-vslice.json', out);
			return ConvUtil.ok('Character CNE -> VSlice done', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Character conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// VSlice -> Psych
	// ------------------------------------------------------------------

	static function vsliceToPsych(path:String):ConvResult
	{
		try
		{
			var vJson:Dynamic = Json.parse(File.getContent(path));
			if (vJson == null)
				return ConvUtil.fail('Could not parse the json.');

			var outAnims:Array<Dynamic> = [];
			var anims:Array<Dynamic> = Reflect.hasField(vJson, 'animations') ? vJson.animations : null;
			if (anims != null)
			{
				for (a in anims)
				{
					var offs:Array<Dynamic> = Reflect.hasField(a, 'offsets') ? a.offsets : [0, 0];
					var prefix:String = Reflect.hasField(a, 'prefix') ? Std.string(a.prefix) : Std.string(Reflect.field(a, 'name'));
					var fps:Dynamic = Reflect.hasField(a, 'frameRate') ? a.frameRate : 24;
					outAnims.push({
						loop: Reflect.hasField(a, 'looped') && a.looped,
						offsets: [offs[0], offs[1]],
						anim: Reflect.field(a, 'name'),
						fps: Std.int(fps),
						name: prefix,
						indices: []
					});
				}
			}

			var image:String = Reflect.hasField(vJson, 'assetPath') ? Std.string(vJson.assetPath) : '';
			if (image.startsWith('shared:'))
				image = image.substr('shared:'.length);

			var healthicon:String = '';
			if (Reflect.hasField(vJson, 'healthIcon'))
				healthicon = Std.string(Reflect.field(Reflect.field(vJson, 'healthIcon'), 'id'));

			var out = {
				animations: outAnims,
				vocals_file: '',
				no_antialiasing: false,
				image: image,
				// VSlice characters carry no stage position - that lives in the
				// stage file. Psych's position field has nothing to map from.
				position: [0, 0],
				healthicon: healthicon,
				flip_x: Reflect.hasField(vJson, 'flipX') && vJson.flipX,
				healthbar_colors: [0, 0, 0],
				sing_duration: Reflect.hasField(vJson, 'singTime') ? vJson.singTime : 4,
				scale: Reflect.hasField(vJson, 'scale') ? vJson.scale : 1,
				_editor_isPlayer: false
			};

			var saved = writeJson('${ConvUtil.baseName(path)}-character.json', out);
			return ConvUtil.ok('Character VSlice -> Psych done', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Character conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

	static function readCharacterXml(path:String):Xml
	{
		var root = Xml.parse(File.getContent(path)).firstElement();
		if (root == null || root.nodeName != 'character')
			throw 'Not a CNE character xml (root is not <character>).';
		return root;
	}

	inline static function attr(el:Xml, name:String, fallback:String):String
	{
		var v = el.get(name);
		return (v == null) ? fallback : v;
	}

	inline static function floatAttr(el:Xml, name:String, ?fallback:Float = 0):Float
	{
		var v = Std.parseFloat(el.get(name));
		return Math.isNaN(v) ? fallback : v;
	}

	static function writeJson(fileName:String, data:Dynamic):String
	{
		ConvUtil.ensureSavesDir();
		var target = 'saves/$fileName';
		File.saveContent(target, Json.stringify(data, null, '\t'));
		return target;
	}

	static function guessDisplayName(spriteName:String):String
	{
		if (spriteName == null || spriteName == '')
			return 'Character';
		var base = spriteName;
		var slash = Std.int(Math.max(base.lastIndexOf('/'), base.lastIndexOf('\\')));
		if (slash != -1)
			base = base.substr(slash + 1);
		return base.charAt(0).toUpperCase() + base.substr(1);
	}

	static function hexToRgb(hex:String):Array<Int>
	{
		if (hex == null || hex == '')
			return [0, 0, 0];
		var h = hex;
		if (h.charAt(0) == '#')
			h = h.substr(1);
		if (h.length != 6)
			return [0, 0, 0];

		var r = Std.parseInt('0x' + h.substr(0, 2));
		var g = Std.parseInt('0x' + h.substr(2, 2));
		var b = Std.parseInt('0x' + h.substr(4, 2));
		if (r == null || g == null || b == null)
			return [0, 0, 0];
		return [r, g, b];
	}
}
