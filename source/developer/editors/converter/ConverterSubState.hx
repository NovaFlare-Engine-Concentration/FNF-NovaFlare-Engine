package developer.editors.converter;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;

import general.backend.MusicBeatSubstate;
import general.backend.Paths;
import general.backend.ui.PsychUIBox;
import general.backend.ui.PsychUIButton;
import general.backend.ui.PsychUIInputText;
import general.backend.ui.PsychUIRadioGroup;

// The one converter panel. Replaces the three old *ConverterState screens.
//
// Built as three side-by-side PsychUIBoxes rather than one large window:
//   Type   - which kind of asset (Chart / Character / Stage)
//   Source - source format + file slots
//   Target - target format + what will land in saves/
//
// PsychUI boxes are meant to be small and numerous, so each column is its own
// panel with its own tab header, and the Convert button floats underneath.
//
// Everything is driven by ConverterDefs.ROUTES, so adding a conversion never
// touches this file beyond, at most, the slot caption text.

class ConverterSubState extends MusicBeatSubstate
{
	// ---- palette -----------------------------------------------------
	static final COL_TEXT = 0xFFFFFFFF;
	static final COL_MUTED = 0xFFA0A0A0;
	static final COL_ERROR = 0xFFFF6B6B;
	static final COL_OK = 0xFF7BD88F;

	// ---- geometry ----------------------------------------------------
	// Type and Target share a width so the group is symmetric around Source.
	// Everything stays even so no box lands on a half pixel.
	final typeW:Float = 214;
	final srcW:Float = 476;
	final dstW:Float = 214;
	final boxH:Float = 380;
	final gap:Float = 12;

	var panelX:Float;
	var panelY:Float;
	var panelW:Float;

	var typeBox:PsychUIBox;
	var srcBox:PsychUIBox;
	var dstBox:PsychUIBox;

	// ---- state -------------------------------------------------------
	var curKind:ConvKind = KChart;
	var curSrcs:Array<ConvFormat> = [];
	var curRoutes:Array<ConvRoute> = [];

	// ---- widgets -----------------------------------------------------
	var kindRadio:PsychUIRadioGroup;
	var srcRadio:PsychUIRadioGroup;
	var dstRadio:PsychUIRadioGroup;

	var slotHints:Array<FlxText> = [];
	var slotInputs:Array<PsychUIInputText> = [];
	var scanBtns:Array<PsychUIButton> = [];

	var pathText:FlxText;
	var outputText:FlxText;
	var reasonText:FlxText;
	var resolvedText:FlxText;
	var statusText:FlxText;
	var convertBtn:PsychUIButton;

	var escCooldown:Float = 0;
	/** Chart Editor already shows the cursor; MasterEditorMenu does not. Put it
	 *  back the way we found it instead of assuming either. */
	var prevMouseVisible:Bool = false;

	override function create()
	{
		super.create();

		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		prevMouseVisible = FlxG.mouse.visible;

		// No close button - BACK (desktop ESC / Android back gesture / the
		// virtual B pad) is the way out, so the three boxes own the whole
		// width and stay symmetric.
		panelW = typeW + gap + srcW + gap + dstW;
		panelX = Std.int((FlxG.width - panelW) / 2);
		panelY = Std.int((FlxG.height - (boxH + 68)) / 2);

		buildShade();
		buildTypeBox();
		buildSourceBox();
		buildTargetBox();
		buildFooter();

		addVirtualPad(NONE, B);

		FlxG.mouse.visible = true;
		applyKind(KChart);
	}

	// ------------------------------------------------------------------
	// Boxes
	// ------------------------------------------------------------------

	/** Dims whatever is behind the panel so the three boxes read as a layer
	 *  above the editor instead of blending into it. 0.5 is the balance point:
	 *  the boxes are 0.78 black, so a lighter veil makes them nearly
	 *  indistinguishable from the background and a heavier one kills the
	 *  editor underneath. */
	function buildShade():Void
	{
		var shade = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		shade.alpha = 0.5;
		shade.scale.set(FlxG.width, FlxG.height);
		shade.updateHitbox();
		shade.scrollFactor.set();
		shade.cameras = cameras;
		add(shade);
	}

	function newBox(label:String, x:Float, width:Float):PsychUIBox
	{
		var box = new PsychUIBox(x, panelY, Std.int(width), Std.int(boxH), [label]);
		box.canMove = false;
		box.canMinimize = false;
		box.bg.alpha = 0.78;
		box.cameras = cameras;
		add(box);

		var tab = box.getTab(label);
		if (tab != null)
			tab.text.size = 13;

		return box;
	}

	function buildTypeBox():Void
	{
		typeBox = newBox('Type', panelX, typeW);
		var menu = typeBox.getTab('Type').menu;

		var kinds:Array<ConvKind> = [KChart, KCharacter, KStage];

		kindRadio = new PsychUIRadioGroup(10, 10, [for (k in kinds) ConverterDefs.kindName(k)], 36, 0, false, 170);
		kindRadio.cameras = cameras;
		kindRadio.onClick = function() applyKind(kindAt(kindRadio.checked));
		styleRadios(kindRadio, 16);
		menu.add(kindRadio);

		makeDivider(menu, 10, 140, typeW - 20);

		makeLabel(menu, 10, 152, 'Current', 12, COL_MUTED);
		pathText = makeLabel(menu, 10, 170, '', 14, COL_TEXT);
		pathText.fieldWidth = typeW - 24;
		pathText.wordWrap = true;
	}

	function buildSourceBox():Void
	{
		srcBox = newBox('Source', panelX + typeW + gap, srcW);
		var menu = srcBox.getTab('Source').menu;

		makeLabel(menu, 10, 8, 'Format', 12, COL_MUTED);

		srcRadio = new PsychUIRadioGroup(10, 28, [], 30, 0, false, Std.int(srcW - 24));
		srcRadio.cameras = cameras;
		srcRadio.onClick = function() applySrc(srcRadio.checked);
		menu.add(srcRadio);

		makeDivider(menu, 10, 164, srcW - 20);

		makeLabel(menu, 10, 176, 'Files', 12, COL_MUTED);

		for (i in 0...2)
		{
			var baseY = 196 + i * 58;

			var hint = makeLabel(menu, 10, baseY, '', 11, COL_MUTED);
			slotHints.push(hint);

			var input = new PsychUIInputText(10, baseY + 18, Std.int(srcW - 88), '', 13);
			input.cameras = cameras;
			input.onChange = function(_, _) updateResolved();
			menu.add(input);
			slotInputs.push(input);

			// Drop the button to the input's own height so their tops and
			// bottoms line up exactly, and keep an even 10px gutter on both
			// sides instead of 6 left / 16 right.
			var inputH = Std.int(input.height);
			var scan = new PsychUIButton(Std.int(srcW - 66), baseY + 18, 'Scan', function() doScan(i), 56, inputH);
			scan.text.size = 11;
			// resize after changing the font size: the button centres its label
			// using text.height at resize time, so a bigger font needs a re-run.
			scan.resize(56, inputH);
			scan.cameras = cameras;
			menu.add(scan);
			scanBtns.push(scan);
		}

		resolvedText = makeLabel(menu, 10, 320, '', 11, COL_MUTED);
		resolvedText.fieldWidth = srcW - 24;
		resolvedText.wordWrap = true;
	}

	function buildTargetBox():Void
	{
		dstBox = newBox('Target', panelX + typeW + gap + srcW + gap, dstW);
		var menu = dstBox.getTab('Target').menu;

		makeLabel(menu, 10, 8, 'Output', 12, COL_MUTED);

		dstRadio = new PsychUIRadioGroup(10, 28, [], 30, 0, false, Std.int(dstW - 20));
		dstRadio.cameras = cameras;
		dstRadio.onClick = function() applyDst(dstRadio.checked);
		menu.add(dstRadio);

		makeDivider(menu, 10, 104, dstW - 20);

		makeLabel(menu, 10, 116, 'Will create', 12, COL_MUTED);
		outputText = makeLabel(menu, 10, 134, '', 12, COL_TEXT);
		outputText.fieldWidth = dstW - 24;
		outputText.wordWrap = true;

		reasonText = makeLabel(menu, 10, 210, '', 11, COL_ERROR);
		reasonText.fieldWidth = dstW - 24;
		reasonText.wordWrap = true;

		makeDivider(menu, 10, 300, dstW - 20);
		makeLabel(menu, 10, 312, 'Saved to', 12, COL_MUTED);
		makeLabel(menu, 10, 330, 'saves/', 14, COL_TEXT);
	}

	function buildFooter():Void
	{
		var footerY = panelY + boxH + 10;

		// Width matches the Source block so the button sits under the middle
		// column instead of stretching across the whole panel.
		convertBtn = new PsychUIButton(panelX + typeW + gap, footerY, 'Convert', doConvert, Std.int(srcW), 32);
		convertBtn.text.size = 17;
		convertBtn.resize(Std.int(srcW), 32);
		convertBtn.normalStyle.bgColor = 0xFF2E7D46;
		convertBtn.normalStyle.textColor = COL_TEXT;
		convertBtn.hoverStyle.bgColor = 0xFF3E9B5A;
		convertBtn.hoverStyle.textColor = COL_TEXT;
		convertBtn.clickStyle.bgColor = 0xFF1F5A32;
		convertBtn.clickStyle.textColor = COL_TEXT;
		convertBtn.cameras = cameras;
		add(convertBtn);

		// Status line spans Source + Target so it lines up with the button.
		statusText = new FlxText(panelX + typeW + gap, footerY + 38, srcW + gap + dstW, '', 11);
		statusText.color = COL_MUTED;
		statusText.wordWrap = true;
		statusText.scrollFactor.set();
		statusText.cameras = cameras;
		add(statusText);
	}

	// ------------------------------------------------------------------
	// Small helpers
	// ------------------------------------------------------------------

	function makeLabel(parent:FlxSpriteGroup, x:Float, y:Float, text:String, size:Int, color:FlxColor):FlxText
	{
		var t = new FlxText(x, y, 0, text, size);
		t.color = color;
		t.scrollFactor.set();
		t.cameras = cameras;
		parent.add(t);
		return t;
	}

	function makeDivider(parent:FlxSpriteGroup, x:Float, y:Float, w:Float):Void
	{
		var line = new FlxSprite(x, y).makeGraphic(1, 1, 0xFF4A4A4A);
		line.scale.set(w, 1);
		line.updateHitbox();
		line.scrollFactor.set();
		line.cameras = cameras;
		parent.add(line);
	}

	// ------------------------------------------------------------------
	// State transitions
	// ------------------------------------------------------------------

	inline function kindAt(index:Int):ConvKind
	{
		return switch (index)
		{
			case 1: KCharacter;
			case 2: KStage;
			default: KChart;
		}
	}

	inline function kindIndex(kind:ConvKind):Int
	{
		return switch (kind)
		{
			case KCharacter: 1;
			case KStage: 2;
			default: 0;
		}
	}

	function applyKind(kind:ConvKind):Void
	{
		curKind = kind;
		kindRadio.checked = kindIndex(kind);

		curSrcs = ConverterDefs.sourcesOf(kind);
		srcRadio.labels = [for (s in curSrcs) ConverterDefs.formatName(s)];
		styleRadios(srcRadio, 15);
		applySrc(0);
	}

	function applySrc(index:Int):Void
	{
		if (curSrcs.length == 0)
			return;
		index = Std.int(Math.max(0, Math.min(index, curSrcs.length - 1)));
		srcRadio.checked = index;

		curRoutes = ConverterDefs.targetsOf(curKind, curSrcs[index]);
		dstRadio.labels = [for (r in curRoutes) r.dstLabel];
		styleRadios(dstRadio, 15);

		var pick = 0;
		for (i in 0...curRoutes.length)
		{
			if (curRoutes[i].ok)
			{
				pick = i;
				break;
			}
		}
		applyDst(pick);
	}

	function applyDst(index:Int):Void
	{
		if (curRoutes.length == 0)
			return;
		index = Std.int(Math.max(0, Math.min(index, curRoutes.length - 1)));
		dstRadio.checked = index;

		for (i in 0...dstRadio.radios.length)
		{
			var radio = dstRadio.radios[i];
			if (radio == null || i >= curRoutes.length)
				continue;
			var supported = curRoutes[i].ok;
			// A greyed entry stays visible so the user can see where the
			// engine stops, but it must not be clickable.
			radio.active = supported;
			radio.box.alpha = supported ? 1 : 0.3;
			radio.text.color = supported ? COL_TEXT : 0xFF6E6E6E;
		}

		var route = currentRoute();
		if (route == null)
			return;

		applySlots(route);
		outputText.text = route.outputs;
		reasonText.text = route.ok ? '' : route.reason;

		convertBtn.active = route.ok;
		convertBtn.alpha = route.ok ? 1 : 0.4;

		updatePathText();
		updateResolved();
	}

	function currentRoute():ConvRoute
	{
		var src = currentSrc();
		var dst = currentDst();
		if (src == null || dst == null)
			return null;
		return ConverterDefs.find(curKind, src, dst);
	}

	function currentSrc():ConvFormat
	{
		var i = srcRadio.checked;
		return (i >= 0 && i < curSrcs.length) ? curSrcs[i] : null;
	}

	function currentDst():ConvFormat
	{
		var i = dstRadio.checked;
		return (i >= 0 && i < curRoutes.length) ? curRoutes[i].dst : null;
	}

	// ------------------------------------------------------------------
	// Slots
	// ------------------------------------------------------------------

	function applySlots(route:ConvRoute):Void
	{
		for (i in 0...2)
		{
			var enabled = i < route.slots;
			var input = slotInputs[i];

			if (enabled)
			{
				input.ignoreCheck = false;
				input.behindText.color = 0xFFFFFFFF;
				input.textObj.color = FlxColor.BLACK;
				slotHints[i].text = route.hints[i];
				slotHints[i].color = COL_TEXT;
				scanBtns[i].active = true;
				scanBtns[i].forceCheckNext = true;
			}
			else
			{
				input.ignoreCheck = true;
				if (input.text != null && input.text.length > 0)
					input.text = '';
				input.behindText.color = 0xFF2A2A2A;
				input.textObj.color = 0xFF7A7A7A;
				slotHints[i].text = 'not needed for this format';
				slotHints[i].color = 0xFF6E6E6E;
				scanBtns[i].active = false;
				scanBtns[i].bg.color = 0xFF3A3A3A;
				scanBtns[i].bg.alpha = 1;
				scanBtns[i].text.color = 0xFF6E6E6E;
			}
		}
	}

	function collectPaths():Array<String>
	{
		var route = currentRoute();
		var limit = (route == null) ? 2 : route.slots;

		var paths:Array<String> = [];
		for (i in 0...limit)
		{
			var raw = slotInputs[i].text;
			if (raw == null)
				continue;
			for (p in ConvUtil.splitPaths(raw))
			{
				var normalized = ConvUtil.normalizePath(p);
				if (normalized.length > 0 && paths.indexOf(normalized) == -1)
					paths.push(normalized);
			}
		}
		return paths;
	}

	function updateResolved():Void
	{
		if (resolvedText == null)
			return;

		var paths = collectPaths();
		if (paths.length == 0)
		{
			resolvedText.text = '';
			return;
		}

		var lines:Array<String> = [];
		for (i in 0...paths.length)
		{
			var name = paths[i].substr(paths[i].lastIndexOf('/') + 1);
			lines.push('${i + 1}. $name');
		}
		resolvedText.text = lines.join('\n');
	}

	function updatePathText():Void
	{
		var src = currentSrc();
		var dst = currentDst();
		if (src == null || dst == null)
		{
			pathText.text = '';
			return;
		}
		var route = currentRoute();
		var target = (route != null) ? route.dstLabel : ConverterDefs.formatName(dst);
		pathText.text = ConverterDefs.kindName(curKind) + '\n' + ConverterDefs.formatName(src) + '\n-> ' + target;
	}

	// ------------------------------------------------------------------
	// Actions
	// ------------------------------------------------------------------

	function doScan(slot:Int):Void
	{
		var route = currentRoute();
		if (route == null || !route.ok)
			return;

		var src = currentSrc();
		var exts = (src == FCNE) ? ['.xml'] : ['.json'];
		var files = ConvUtil.scan(exts, curKind == KChart);

		if (files.length == 0)
		{
			setStatus('No matching files found. Type the path manually.', COL_MUTED);
			return;
		}

		for (i in 0...route.slots)
		{
			var pick = ConvUtil.pickForSlot(files, i);
			if (pick != null)
				slotInputs[i].text = pick;
		}
		updateResolved();
		setStatus('Found ${files.length} files, filled in the closest match.', COL_MUTED);
	}

	function doConvert():Void
	{
		var route = currentRoute();
		if (route == null)
			return;
		if (!route.ok)
		{
			setStatus(route.reason, COL_ERROR);
			return;
		}

		var paths = collectPaths();
		if (paths.length == 0)
		{
			setStatus('Fill in a file path first.', COL_ERROR);
			return;
		}
		if (paths.length < route.slots)
		{
			setStatus('This conversion needs ${route.slots} file(s), got ${paths.length}.', COL_ERROR);
			return;
		}

		if (PsychUIInputText.focusOn != null)
			PsychUIInputText.focusOn = null;

		var src = currentSrc();
		var dst = currentDst();

		var result:ConvResult = switch (curKind)
		{
			case KChart: ChartConvert.run(src, dst, paths);
			case KCharacter: CharacterConvert.run(src, dst, paths);
			case KStage: StageConvert.run(src, dst, paths);
		}

		if (result.ok)
		{
			var names:Array<String> = [];
			for (f in result.files)
				names.push(f.substr(f.lastIndexOf('/') + 1));
			setStatus(result.message + ': ' + names.join(', '), COL_OK);
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);
		}
		else
		{
			setStatus(result.message, COL_ERROR);
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.7);
		}
	}

	function setStatus(msg:String, color:FlxColor):Void
	{
		statusText.text = msg;
		statusText.color = color;
	}

	// ------------------------------------------------------------------
	// Misc
	// ------------------------------------------------------------------

	/** PsychUI radios build their items lazily and reuse them, so the font size
	 *  has to be re-applied after every label swap. */
	function styleRadios(group:PsychUIRadioGroup, size:Int):Void
	{
		for (radio in group.radios)
		{
			radio.text.size = size;
			radio.text.wordWrap = false;
		}
	}

	override function update(elapsed:Float):Void
	{
		// While a slot has keyboard focus ESC only drops focus. The cooldown
		// keeps the same ESC press from also closing the panel when the input
		// clears focus during its own key handler.
		escCooldown = Math.max(0, escCooldown - elapsed);
		if (PsychUIInputText.focusOn != null)
			escCooldown = 0.12;

		if (escCooldown <= 0 && controls.BACK)
		{
			close();
			return;
		}

		super.update(elapsed);
	}

	override function close():Void
	{
		if (PsychUIInputText.focusOn != null)
			PsychUIInputText.focusOn = null;
		FlxG.mouse.visible = prevMouseVisible;
		super.close();
	}
}
