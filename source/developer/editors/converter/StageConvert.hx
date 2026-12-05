package developer.editors.converter;

import haxe.Json;
import sys.io.File;

using StringTools;

// Stage side of the converter. CNE stages are XML with an ordered child list -
// the order doubles as the z-order, which is why parseCharZ walks the children
// instead of reading an attribute.
//
// Psych stages cannot hold props in json, so props always leave as a generated
// Lua script next to the stage file.
class StageConvert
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
					return ConvUtil.fail('CNE stages must be xml.');
				return dst == FPE ? cneToPsych(path) : cneToVSlice(path);
			case FVSlice:
				return dst == FPE ? vsliceToPsych(path) : unsupported(src, dst);
			case FPE:
				return dst == FVSlice ? psychToVSlice(path) : unsupported(src, dst);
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
			var root = readStageXml(path);
			var zoom = floatAttr(root, 'zoom', 1);
			var folder = attr(root, 'folder', '');

			var props = parseStageProps(root, folder);
			var charZ = parseCharZ(root);
			var maxCharZ = Std.int(Math.max(Math.max(charZ.bf, charZ.dad), charZ.gf));

			var stageOut = {
				directory: 'shared',
				defaultZoom: zoom,
				isPixelStage: false,
				boyfriend: [0, 0],
				girlfriend: [0, 0],
				opponent: [0, 0],
				hide_girlfriend: charZ.gf < 0,
				camera_boyfriend: [0, 0],
				camera_opponent: [0, 0],
				camera_girlfriend: [0, 0],
				camera_speed: 1
			};

			var base = ConvUtil.baseName(path);
			var jsonSaved = writeJson('$base-stage.json', stageOut);
			var luaSaved = writeText('$base-stage-props.lua.txt', buildLua(props, maxCharZ));

			return ConvUtil.ok('Stage CNE -> Psych done (${props.length} props)', [jsonSaved, luaSaved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Stage conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// CNE -> VSlice
	// ------------------------------------------------------------------

	static function cneToVSlice(path:String):ConvResult
	{
		try
		{
			var root = readStageXml(path);
			var zoom = floatAttr(root, 'zoom', 1);
			var folder = attr(root, 'folder', '');

			var props = parseStageProps(root, folder);
			var charZ = parseCharZ(root);

			var gfEntry:Dynamic = {
				position: [0, 0],
				cameraOffsets: [0, 0],
				zIndex: charZ.gf > 0 ? charZ.gf : 100
			};
			if (charZ.gf < 0)
				gfEntry.alpha = 0;

			var out = {
				version: '1.0.2',
				name: attr(root, 'name', 'stage'),
				props: props,
				characters: {
					bf: {position: [0, 0], cameraOffsets: [0, 0], zIndex: charZ.bf > 0 ? charZ.bf : 300},
					dad: {position: [0, 0], cameraOffsets: [0, 0], zIndex: charZ.dad > 0 ? charZ.dad : 200},
					gf: gfEntry
				},
				cameraZoom: zoom,
				directory: 'shared'
			};

			var saved = writeJson('${ConvUtil.baseName(path)}-vslice.json', out);
			return ConvUtil.ok('Stage CNE -> VSlice done (${props.length} props)', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Stage conversion failed: ${Std.string(e)}');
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

			var chars:Dynamic = Reflect.hasField(vJson, 'characters') ? vJson.characters : {};

			var maxCharZ:Float = 0;
			if (Reflect.hasField(chars, 'bf') && chars.bf.zIndex > maxCharZ)
				maxCharZ = chars.bf.zIndex;
			if (Reflect.hasField(chars, 'dad') && chars.dad.zIndex > maxCharZ)
				maxCharZ = chars.dad.zIndex;
			if (Reflect.hasField(chars, 'gf') && chars.gf.zIndex > maxCharZ)
				maxCharZ = chars.gf.zIndex;

			var gfHidden = !Reflect.hasField(chars, 'gf') || (Reflect.hasField(chars.gf, 'alpha') && chars.gf.alpha == 0);

			var out = {
				directory: Reflect.hasField(vJson, 'directory') ? Std.string(vJson.directory) : '',
				defaultZoom: Reflect.hasField(vJson, 'cameraZoom') ? vJson.cameraZoom : 1,
				isPixelStage: false,
				boyfriend: charPosOf(chars, 'bf'),
				girlfriend: charPosOf(chars, 'gf'),
				opponent: charPosOf(chars, 'dad'),
				hide_girlfriend: gfHidden,
				camera_boyfriend: charCamOf(chars, 'bf'),
				camera_opponent: charCamOf(chars, 'dad'),
				camera_girlfriend: charCamOf(chars, 'gf'),
				camera_speed: 1
			};

			var props:Array<Dynamic> = Reflect.hasField(vJson, 'props') ? vJson.props : [];
			var base = ConvUtil.baseName(path);
			var jsonSaved = writeJson('$base-stage.json', out);
			var luaSaved = writeText('$base-stage-props.lua.txt', buildLua(props, maxCharZ));

			return ConvUtil.ok('Stage VSlice -> Psych done (${props.length} props)', [jsonSaved, luaSaved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Stage conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// Psych -> VSlice
	// ------------------------------------------------------------------

	static function psychToVSlice(path:String):ConvResult
	{
		try
		{
			var peJson:Dynamic = Json.parse(File.getContent(path));
			if (peJson == null)
				return ConvUtil.fail('Could not parse the json.');

			var characters:Dynamic = {};
			if (Reflect.hasField(peJson, 'boyfriend'))
				Reflect.setField(characters, 'bf', {
					zIndex: 300,
					position: peJson.boyfriend,
					cameraOffsets: Reflect.hasField(peJson, 'camera_boyfriend') ? peJson.camera_boyfriend : [0, 0]
				});
			if (Reflect.hasField(peJson, 'opponent'))
				Reflect.setField(characters, 'dad', {
					zIndex: 200,
					position: peJson.opponent,
					cameraOffsets: Reflect.hasField(peJson, 'camera_opponent') ? peJson.camera_opponent : [0, 0]
				});
			if (!Reflect.hasField(peJson, 'hide_girlfriend') || !peJson.hide_girlfriend)
			{
				if (Reflect.hasField(peJson, 'girlfriend'))
					Reflect.setField(characters, 'gf', {
						zIndex: 100,
						position: peJson.girlfriend,
						cameraOffsets: Reflect.hasField(peJson, 'camera_girlfriend') ? peJson.camera_girlfriend : [0, 0]
					});
			}

			var directory:String = Reflect.hasField(peJson, 'directory') ? Std.string(peJson.directory) : '';
			var out = {
				props: [],
				cameraZoom: Reflect.hasField(peJson, 'defaultZoom') ? peJson.defaultZoom : 1,
				version: '1.0.0',
				characters: characters,
				name: directory.length > 0 ? directory : 'stage',
				directory: directory
			};

			var saved = writeJson('${ConvUtil.baseName(path)}-vslice.json', out);
			return ConvUtil.ok('Stage Psych -> VSlice done. Props live in Lua and are not carried over.', [saved]);
		}
		catch (e:Dynamic)
		{
			return ConvUtil.fail('Stage conversion failed: ${Std.string(e)}');
		}
	}

	// ------------------------------------------------------------------
	// XML parsing
	// ------------------------------------------------------------------

	static function readStageXml(path:String):Xml
	{
		var root = Xml.parse(File.getContent(path)).firstElement();
		if (root == null || root.nodeName != 'stage')
			throw 'Not a CNE stage xml (root is not <stage>).';
		return root;
	}

	/** Walks <sprite> children in document order and assigns zIndex 10, 20, 30...
	 *  CNE has no explicit z, the file order is the layering. */
	static function parseStageProps(root:Xml, folder:String):Array<Dynamic>
	{
		var props:Array<Dynamic> = [];
		var z:Int = 10;
		for (node in root.elements())
		{
			if (node.nodeName.toLowerCase() != 'sprite')
				continue;
			var name = attr(node, 'name', 'prop${props.length}');
			var spriteName = attr(node, 'sprite', name);
			var scroll = floatAttr(node, 'scroll', 1);

			props.push({
				name: name,
				assetPath: folder + spriteName,
				position: [floatAttr(node, 'x'), floatAttr(node, 'y')],
				scroll: [scroll, scroll],
				zIndex: z
			});
			z += 10;
		}
		return props;
	}

	/** Same walk, but only records where each character tag sits in the stack.
	 *  A character that never appears gets -1, which callers read as "hidden". */
	static function parseCharZ(root:Xml):{bf:Int, dad:Int, gf:Int}
	{
		var bf:Int = -1;
		var dad:Int = -1;
		var gf:Int = -1;
		var z:Int = 10;

		for (node in root.elements())
		{
			var tag = node.nodeName.toLowerCase();
			if (tag == 'sprite')
				z += 10;
			else if (tag == 'girlfriend' || tag == 'gf')
			{
				gf = z;
				z += 10;
			}
			else if (tag == 'dad' || tag == 'opponent')
			{
				dad = z;
				z += 10;
			}
			else if (tag == 'boyfriend' || tag == 'bf')
			{
				bf = z;
				z += 10;
			}
		}
		return {bf: bf, dad: dad, gf: gf};
	}

	/** Props above every character are drawn in front of them, which in Psych
	 *  means the second argument of addLuaSprite. */
	static function buildLua(props:Array<Dynamic>, maxCharZ:Float):String
	{
		var lua = new StringBuf();
		lua.add('function onCreate()\n');
		for (prop in props)
		{
			var pos:Array<Dynamic> = prop.position;
			lua.add('\tmakeLuaSprite(\'' + prop.name + '\', \'' + prop.assetPath + '\', ' + pos[0] + ', ' + pos[1] + ')\n');

			var sc:Array<Dynamic> = prop.scroll;
			if (sc[0] != 1 || sc[1] != 1)
				lua.add('\tsetScrollFactor(\'' + prop.name + '\', ' + sc[0] + ', ' + sc[1] + ')\n');

			var inFront:Bool = prop.zIndex > maxCharZ;
			lua.add('\taddLuaSprite(\'' + prop.name + '\'' + (inFront ? ', true' : '') + ')\n\n');
		}
		lua.add('end\n');
		return lua.toString();
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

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

	static function writeText(fileName:String, content:String):String
	{
		ConvUtil.ensureSavesDir();
		var target = 'saves/$fileName';
		File.saveContent(target, content);
		return target;
	}

	static function charPosOf(chars:Dynamic, key:String):Array<Dynamic>
	{
		if (Reflect.hasField(chars, key) && Reflect.hasField(Reflect.field(chars, key), 'position'))
			return Reflect.field(Reflect.field(chars, key), 'position');
		return [0, 0];
	}

	static function charCamOf(chars:Dynamic, key:String):Array<Dynamic>
	{
		if (Reflect.hasField(chars, key) && Reflect.hasField(Reflect.field(chars, key), 'cameraOffsets'))
			return Reflect.field(Reflect.field(chars, key), 'cameraOffsets');
		return [0, 0];
	}
}
