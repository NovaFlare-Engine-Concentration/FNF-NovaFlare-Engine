package substates;

import openfl.utils.Assets;

import flixel.util.FlxStringUtil;

import developer.editors.ChartingState;

import states.freeplayState.FreeplayState;
import states.storyMenuState.StoryMenuState;

import options.OptionsState;

import games.backend.WeekData;
import games.backend.Highscore;
import games.backend.Replay;
import games.backend.Song;

/*
	PauseSubState made by TieGuo, code optimized by Beihu.
	it used at NF Engine
	有一说一我感觉就是在屎山上加屎山，很无语 --beihu
	别骂了 -- TieGuo
 */
class PauseSubState extends MusicBeatSubstate
{
	var filePath:String = 'menuExtend/PauseState/';
	var font:String;

	var back:FlxSprite;
	var backShadow:FlxSprite;
	var front:FlxSprite;
	var backButton:FlxSprite;
	var blackback:FlxSprite;

	var blackbackTween:FlxTween;
	var backTween:FlxTween;
	var backShadowTween:FlxTween;
	var frontTween:FlxTween;

	var missingText:FlxText;
	var missingTextTimer:FlxTimer;
	var missingTextTween:FlxTween;
	var boolText:FlxText;

	var cheatingText:FlxText;
	var songText:FlxText;
	var dataText:FlxText;
	var practiceText:FlxText;
	var botText:FlxText;
	var ballText:FlxText;
	var menuText:Array<FlxText> = [];
	var menuTextStart:FlxTimer;
	var menuTextTween:Array<FlxTween> = [];
	var nextClockUpdate:Float;
	var displayedSong:String;
	var displayedDifficulty:String;
	var displayedDeathCount:Int;

	public static var pauseMusic:FlxSound;
	public static var songName:String = null;

	var holdTime:Float = 0;
	var skipTimeText:FlxText;
	var curTime:Float = Math.max(0, Conductor.songPosition);

	var staymainmenu:String = 'isChanging'; // base, difficulty, debug, isChanging or options

	// isChanging = in transition animation
	var options:Array<String> = ['Continues', 'Restart', 'Difficulty', 'Debug', 'Editor', 'Options', 'Exit'];
	var optionsAlphabet:Array<FlxText> = [];
	var optionsBars:Array<FlxSprite> = [];
	var curSelected:Int = 0;

	var difficultyChoices = [];
	var difficultyCurSelected:Int = 0;
	var difficultyAlphabet:Array<FlxText> = [];
	var difficultyBars:Array<FlxSprite> = [];

	var debugType:Array<String> = ['Leave', 'Practice', 'Botplay', 'Back'];
	var debugCurSelected:Int = 0;
	var debugAlphabet:Array<FlxText> = [];
	var debugBars:Array<FlxSprite> = [];

	var menuColor:Array<Int> = [
		0xFFFF26C0,
		0xFFAA0044,
		0xFFFF2E00,
		0xFFFF7200,
		0xFFE9FF00,
		0xFF00FF8C,
		0xFF00B2FF,
		0xFF3C00C9
	];

	var menuShadowColor:Array<Int> = [
		0xFFCA0083,
		0xFF77002F,
		0xFFBF2300,
		0xFFBF5600,
		0xFFE0ED55,
		0xFF00BF69,
		0xFF0085BF,
		0xFF25007C
	];

	// 紫→酒红→红→橙→黄→青→蓝→深蓝→紫
	// 渐变暂停界面
	public static var curColor:Int = 0;
	public static var curColorAgain:Int = 0;

	var colorTween:FlxTween;
	var colorTweenShadow:FlxTween;

	override function create()
	{
		font = Paths.font(Language.get('fontName', 'main') + '.ttf');
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		pauseMusic = new FlxSound();
		try
		{
			if (songName == null || songName.toLowerCase() != 'none')
			{
				if (songName == null)
				{
					var formattedPauseMusic:String = Paths.formatToSongPath(ClientPrefs.data.pauseMusic);
					var directMusicOptions:Array<String> = ['none', 'breakfast', 'tea-time', 'tea-time-legacy'];

					var path:String = directMusicOptions.contains(formattedPauseMusic)
						? formattedPauseMusic
						: Paths.formatToSongPath('Pause Screen/' + ClientPrefs.data.pauseMusic);

					if (path.toLowerCase() != 'none')
					{
						pauseMusic.loadEmbedded(Paths.music(path), true, true);
					}
				}
				else
				{
					pauseMusic.loadEmbedded(Paths.music(songName), true, true);
				}
			}
		}
		catch (e:Dynamic)
		{
		}
		pauseMusic.play(false, FlxG.random.int(0, Std.int(pauseMusic.length / 2)));
		pauseMusic.volume = 0;
		pauseMusic.time = FlxG.random.int(0, Std.int(pauseMusic.length / 2));

		FlxG.sound.list.add(pauseMusic);

		blackback = new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		add(blackback);
		blackback.antialiasing = ClientPrefs.data.antialiasing;
		blackback.alpha = 0;
		blackbackTween = FlxTween.tween(blackback, {alpha: 0.5}, 0.75, {ease: FlxEase.quartOut});

		backShadow = new FlxSprite(-800).loadGraphic(Paths.image(filePath + 'backShadow'));
		add(backShadow);
		backShadow.antialiasing = ClientPrefs.data.antialiasing;
		backShadow.updateHitbox();
		backShadowTween = FlxTween.tween(backShadow, {x: 0}, 1, {ease: FlxEase.quartOut});

		back = new FlxSprite(-800).loadGraphic(Paths.image(filePath + 'back'));
		add(back);
		back.antialiasing = ClientPrefs.data.antialiasing;
		back.updateHitbox();
		backTween = FlxTween.tween(back, {x: 0}, 1, {ease: FlxEase.quartOut});

		front = new FlxSprite(-800).loadGraphic(Paths.image(filePath + 'front'));
		add(front);
		front.antialiasing = ClientPrefs.data.antialiasing;
		front.updateHitbox();
		frontTween = FlxTween.tween(front, {x: 0}, 1.3, {ease: FlxEase.quartOut});

		backButton = new FlxSprite(1080, 600).loadGraphic(Paths.image(filePath + 'backButton'));
		// add(backButton);
		backButton.scale.set(0.45, 0.45);
		backButton.updateHitbox();
		backButton.visible = false;
		#if mobile backButton.y -= 127; #end

		// Always show Difficulty (contains Coast Ver regardless of diff count)

		for (i in 0...Difficulty.list.length)
		{
			var diff:String = Difficulty.getString(i);
			difficultyChoices.push(diff);
		}
		difficultyChoices.push('Change Ver');
		difficultyChoices.push('Back');

		for (i in 0...difficultyChoices.length)
		{
			var optionText:FlxText = new FlxText(0, 0, 0, difficultyChoices[i], 50);

			optionText.x = -1000;
			optionText.y = (i - difficultyCurSelected) * 180 + 325;
			optionText.setFormat(font, 50, FlxColor.BLACK);
			if (difficultyChoices[i] == 'Change Ver')
				optionText.color = FlxColor.RED;
			if (optionText.width > 300)
				optionText.scale.set(300 / optionText.width, 300 / optionText.width);
			optionText.updateHitbox();
			optionText.antialiasing = ClientPrefs.data.antialiasing;
			difficultyAlphabet.push(optionText);

			var barShadow:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'barShadow'));
			add(barShadow);
			barShadow.scale.set(0.5, 0.5);
			barShadow.x = -1000;
			barShadow.y = optionText.y - 30;
			barShadow.antialiasing = ClientPrefs.data.antialiasing;
			barShadow.updateHitbox();
			difficultyBars.push(barShadow);

			var bar:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'bar'));
			add(bar);
			bar.scale.set(0.5, 0.5);
			bar.x = -1000;
			bar.y = optionText.y - 30;
			bar.updateHitbox();
			bar.antialiasing = ClientPrefs.data.antialiasing;
			difficultyBars.push(bar);

			add(optionText);
		}

		if (!PlayState.instance.startingSong)
			debugType.insert(1, 'Skip Time');
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		debugType.insert(debugType.length - 1, 'hideLuaDebugText');
		#end

		for (i in 0...debugType.length)
		{
			var option = debugType[i];
			var label = option == 'hideLuaDebugText' ? Language.get(option, 'pause') : option;
			var optionText:FlxText = new FlxText(0, 0, 0, label, 50);

			optionText.x = -1000;
			optionText.y = (i - debugCurSelected) * 180 + 325;
			optionText.setFormat(font, 50, FlxColor.BLACK);
			optionText.antialiasing = ClientPrefs.data.antialiasing;
			debugAlphabet.push(optionText);

			var barShadow:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'barShadow'));
			add(barShadow);
			barShadow.scale.set(0.5, 0.5);
			barShadow.x = -1000;
			barShadow.y = optionText.y - 30;
			barShadow.updateHitbox();
			barShadow.antialiasing = ClientPrefs.data.antialiasing;
			debugBars.push(barShadow);

			var bar:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'bar'));
			add(bar);
			bar.scale.set(0.5, 0.5);
			bar.x = -1000;
			bar.y = optionText.y - 30;
			bar.updateHitbox();
			bar.antialiasing = ClientPrefs.data.antialiasing;
			debugBars.push(bar);

			add(optionText);
		}

		if (!PlayState.chartingMode)
			options.remove('Debug');

		for (i in 0...options.length)
		{
			var optionText:FlxText = new FlxText(0, 0, 0, Language.get(options[i].toLowerCase(), 'pause'), 50);

			optionText.x = -1000;
			optionText.y = (i - curSelected) * 180 + 325;
			optionText.setFormat(font, 50, FlxColor.BLACK);
			optionText.antialiasing = ClientPrefs.data.antialiasing;
			optionsAlphabet.push(optionText);

			var barShadow:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'barShadow'));
			add(barShadow);
			barShadow.scale.set(0.5, 0.5);
			barShadow.x = -1000;
			barShadow.y = optionText.y - 30;
			barShadow.updateHitbox();
			barShadow.antialiasing = ClientPrefs.data.antialiasing;
			optionsBars.push(barShadow);

			var bar:FlxSprite = new FlxSprite().loadGraphic(Paths.image(filePath + 'bar'));
			add(bar);
			bar.scale.set(0.5, 0.5);
			bar.x = -1000;
			bar.y = optionText.y - 30;
			bar.updateHitbox();
			bar.antialiasing = ClientPrefs.data.antialiasing;
			optionsBars.push(bar);

			add(optionText);
		}

		missingText = new FlxText(0, 720, 0, '', 35);
		missingText.setFormat(font, 24, FlxColor.WHITE, CENTER, null, FlxColor.BLACK);
		missingText.antialiasing = ClientPrefs.data.antialiasing;
		add(missingText);

		boolText = new FlxText(0, 720, 0, 'OFF', 24);
		boolText.setFormat(font, 24, FlxColor.BLACK);
		boolText.antialiasing = ClientPrefs.data.antialiasing;
		add(boolText);

		skipTimeText = new FlxText(0, 720, 0, '', 24);
		skipTimeText.setFormat(font, 40, FlxColor.WHITE);
		skipTimeText.antialiasing = ClientPrefs.data.antialiasing;
		add(skipTimeText);
		updateSkipTimeText();

		/*var textString:String = Date.now().toString() + '\n' +
			'Song: ' + PlayState.SONG.song + ' - ' + Difficulty.getString().toUpperCase() + '\n' +
			'Blueballed' + PlayState.deathCounter + '\n' + 
			(PlayState.instance.practiceMode ? 'Practice: ON\n' : '') +
			(PlayState.instance.cpuControlled ? 'Botplay: ON\n' : '') +
			(PlayState.chartingMode ? 'Cheating: ON'); */

		dataText = new FlxText(0, 15, 0, Date.now().toString(), 32);
		dataText.setFormat(font, 25);
		dataText.antialiasing = ClientPrefs.data.antialiasing;
		dataText.updateHitbox();
		add(dataText);

		displayedSong = PlayState.SONG.song;
		displayedDifficulty = Difficulty.getString();
		songText = new FlxText(0, 15, 0, displayedSong + ' - ' + displayedDifficulty.toUpperCase(), 32);
		songText.setFormat(font, 25);
		songText.antialiasing = ClientPrefs.data.antialiasing;
		songText.updateHitbox();
		add(songText);

		displayedDeathCount = PlayState.deathCounter;
		ballText = new FlxText(0, 15, 0, 'Blueballed: ' + displayedDeathCount, 32);
		ballText.setFormat(font, 25);
		ballText.updateHitbox();
		ballText.antialiasing = ClientPrefs.data.antialiasing;
		add(ballText);

		practiceText = new FlxText(0, 15, 0, 'Practice Mode: ' + (PlayState.instance.practiceMode ? 'ON' : 'OFF'), 32);
		practiceText.setFormat(font, 25);
		practiceText.updateHitbox();
		practiceText.antialiasing = ClientPrefs.data.antialiasing;
		add(practiceText);

		botText = new FlxText(0, 15, 0, 'Botplay: ' + (PlayState.instance.cpuControlled ? 'ON' : 'OFF'), 32);
		botText.setFormat(font, 25);
		botText.updateHitbox();
		botText.antialiasing = ClientPrefs.data.antialiasing;
		add(botText);

		cheatingText = new FlxText(0, 15, 0, PlayState.chartingMode ? 'Chart editor debug: ON' : 'Chart editor debug: OFF', 32);
		cheatingText.setFormat(font, 25);
		cheatingText.updateHitbox();
		cheatingText.antialiasing = ClientPrefs.data.antialiasing;
		add(cheatingText);

		var engineText = new FlxText(0, 15, 0, 'Chart Engine: ' + Song.chartEngineVersion, 32);
		engineText.setFormat(font, 25);
		engineText.updateHitbox();
		engineText.antialiasing = ClientPrefs.data.antialiasing;
		add(engineText);

		var formatText = new FlxText(0, 15, 0, 'Format: ' + Song.detectedFormat, 32);
		formatText.setFormat(font, 25);
		formatText.updateHitbox();
		formatText.antialiasing = ClientPrefs.data.antialiasing;
		add(formatText);

		// 附属文件（events / picospeaker）不写 chartEngineVersion，但会写 detectedFormat，
		// 所以这两个值分别代表「主谱面的引擎版本」和「最近一次解析到的文件格式」，
		// 不一致就说明该歌曲的谱面与事件文件版本混搭了（note 会按主谱面的规则解释）。
		// 注意：两者取值域不同（detectedFormat 是 'Pe-1.0.x'，chartEngineVersion 是 'Pe-1.0.4'），
		// 不能直接字符串相等比较 —— 必须归一成布尔再比，否则告警永不触发。
		var fmtIs104:Bool = (Song.detectedFormat == 'Pe-1.0.x');
		var verIs104:Bool = (Song.chartEngineVersion == 'Pe-1.0.4');
		var engineMismatch:Bool = (Song.detectedFormat != 'unknown') && (fmtIs104 != verIs104);

		var mismatchText = new FlxText(0, 15, 0, 'Event Format: ' + (engineMismatch ? 'MISMATCH' : 'Match'), 32);
		mismatchText.setFormat(font, 25, engineMismatch ? FlxColor.RED : FlxColor.WHITE);
		mismatchText.updateHitbox();
		mismatchText.antialiasing = ClientPrefs.data.antialiasing;
		add(mismatchText);

		menuText = [dataText, songText, ballText, practiceText, botText, cheatingText, engineText, formatText, mismatchText];
		nextClockUpdate = haxe.Timer.stamp() + 1;

		var curText = 0;
		for (label in menuText)
		{
			label.alpha = 0;
			label.x = 1280 - 15 - label.width;
		}

		menuTextStart = new FlxTimer().start(0.1, function(tmr:FlxTimer)
		{ // 改
			// menuTextTween[curText * 2] = FlxTween.tween(menuText[curText], {x: 1280 - 15 - menuText[curText].width}, 0.2, {ease: FlxEase.quartIn});
			menuText[curText].alpha = 0;
			menuTextTween[curText] = FlxTween.tween(menuText[curText], {alpha: 1}, 0.2, {ease: FlxEase.quartIn});
			menuText[curText].y = 7.5 + (menuText[curText].height) * curText;
			curText++;
		}, menuText.length);

		new FlxTimer().start(0.4, function(tmr:FlxTimer)
		{
			staymainmenu = 'base';
			changeOptions(0);
		});

		changeMenuColor();

		new FlxTimer().start(2, function(tmr:FlxTimer)
		{
			changeMenuColor();
		}, 0);

		if (PlayState.chartingMode)
		{
			addVirtualPad(PauseSubstateC, A);
		}
		else
		{
			addVirtualPad(UP_DOWN, A);
		}
		addVirtualPadCamera(false);

		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		super.create();
	}

	override function update(elapsed:Float)
	{
		if (pauseMusic.volume < 0.5)
			pauseMusic.volume += 0.01 * elapsed;
		super.update(elapsed);

		updateMenuInfo();

		var upP = controls.UI_UP_P;
		var downP = controls.UI_DOWN_P;
		var leftP = controls.UI_LEFT_P;
		var rightP = controls.UI_RIGHT_P;
		var accept = controls.ACCEPT;

		// Match the original easing at 60 updates per second across other update rates.
		final scrollDecay = Math.exp(-elapsed * 9.17);
		switch (staymainmenu)
		{
			case 'base':
				moveOptionRows(optionsAlphabet, optionsBars, curSelected, scrollDecay);
			case 'debug':
				moveOptionRows(debugAlphabet, debugBars, debugCurSelected, scrollDecay);

				var text = debugAlphabet[debugCurSelected];
				if (debugOptionValue() != null)
				{
					boolText.x = text.x + text.width + 5;
					boolText.y = text.y;
				}
				else
					boolText.y = 1000;

				if (debugType[debugCurSelected] == 'Skip Time')
				{
					skipTimeText.x = text.x + text.width + 125;
					skipTimeText.y = text.y + 7.5;
					if (leftP)
					{
						FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
						curTime -= 1000;
						holdTime = 0;
					}
					if (rightP)
					{
						FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
						curTime += 1000;
						holdTime = 0;
					}

					if (controls.UI_LEFT || controls.UI_RIGHT)
					{
						holdTime += elapsed;
						if (holdTime > 0.5)
						{
							curTime += 45000 * elapsed * (controls.UI_LEFT ? -1 : 1);
						}

						if (curTime >= FlxG.sound.music.length)
							curTime -= FlxG.sound.music.length;
						else if (curTime < 0)
							curTime += FlxG.sound.music.length;
						updateSkipTimeText();
					}
				}
				else
					skipTimeText.y = 1000;
			case 'difficulty':
				moveOptionRows(difficultyAlphabet, difficultyBars, difficultyCurSelected, scrollDecay);
		}

		if (upP)
			changeOptions(-1);
		else if (downP)
			changeOptions(1);

		if (accept)
			doEvent();
	}

	function updateMenuInfo():Void
	{
		final now = haxe.Timer.stamp();
		if (now >= nextClockUpdate)
		{
			nextClockUpdate = now + 1;
			setInfoText(dataText, Date.now().toString());
		}

		final difficulty = Difficulty.getString();
		if (displayedSong != PlayState.SONG.song || displayedDifficulty != difficulty)
		{
			displayedSong = PlayState.SONG.song;
			displayedDifficulty = difficulty;
			setInfoText(songText, displayedSong + ' - ' + displayedDifficulty.toUpperCase());
		}
		if (displayedDeathCount != PlayState.deathCounter)
		{
			displayedDeathCount = PlayState.deathCounter;
			setInfoText(ballText, 'Blueballed: ' + displayedDeathCount);
		}

		setInfoText(practiceText, PlayState.instance.practiceMode ? 'Practice Mode: ON' : 'Practice Mode: OFF');
		setInfoText(botText, PlayState.instance.cpuControlled ? 'Botplay: ON' : 'Botplay: OFF');
		setInfoText(cheatingText, PlayState.chartingMode ? 'Chart editor debug: ON' : 'Chart editor debug: OFF');
	}

	function setInfoText(label:FlxText, value:String):Void
	{
		if (label.text == value)
			return;
		label.text = value;
		label.x = 1280 - 15 - label.width;
	}

	function moveOptionRows(labels:Array<FlxText>, bars:Array<FlxSprite>, selected:Int, decay:Float):Void
	{
		for (index in 0...labels.length)
		{
			final label = labels[index];
			final targetX = (selected - index) * 45.5 + 100 + (index == selected ? 75 : 0);
			final targetY = (index - selected) * 180 + 325;
			label.x = Math.abs(targetX - label.x) < 0.05 ? targetX : FlxMath.lerp(targetX, label.x, decay);
			label.y = Math.abs(targetY - label.y) < 0.05 ? targetY : FlxMath.lerp(targetY, label.y, decay);
			bars[index * 2].setPosition(label.x - 300, label.y - 30);
			bars[index * 2 + 1].setPosition(label.x - 300, label.y - 30);
		}
	}

	function changeOptions(num:Int)
	{
		switch (staymainmenu)
		{
			case 'base':
				curSelected += num;
				if (curSelected > options.length - 1)
					curSelected = 0;
				if (curSelected < 0)
					curSelected = options.length - 1;

				for (i in optionsAlphabet)
					i.alpha = 0.5;

				optionsAlphabet[curSelected].alpha = 1;
			case 'debug':
				debugCurSelected += num;
				if (debugCurSelected > debugType.length - 1)
					debugCurSelected = 0;
				if (debugCurSelected < 0)
					debugCurSelected = debugType.length - 1;

				for (i in debugAlphabet)
					i.alpha = 0.5;

				debugAlphabet[debugCurSelected].alpha = 1;

				var value = debugOptionValue();
				if (value != null) boolText.text = value ? 'ON' : 'OFF';
			case 'difficulty':
				difficultyCurSelected += num;
				if (difficultyCurSelected > difficultyChoices.length - 1)
					difficultyCurSelected = 0;
				if (difficultyCurSelected < 0)
					difficultyCurSelected = difficultyChoices.length - 1;

				for (i in difficultyAlphabet)
					i.alpha = 0.5;

				difficultyAlphabet[difficultyCurSelected].alpha = 1;
		}

		if (num != 0)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	function debugOptionValue():Null<Bool>
	{
		return switch (debugType[debugCurSelected])
		{
			case 'Botplay': PlayState.instance.cpuControlled;
			case 'Practice': PlayState.instance.practiceMode;
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			case 'hideLuaDebugText': ClientPrefs.data.hideLuaDebugText;
			#end
			default: null;
		};
	}

	function doEvent()
	{
		if (staymainmenu == 'base')
		{
			var daChoice:String = options[curSelected];
			switch (daChoice)
			{
				case 'Difficulty':
					for (i in optionsBars)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					for (i in optionsAlphabet)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					staymainmenu = 'isChanging';
					setBackButton(false);
					new FlxTimer().start(0.5, function(tmr:FlxTimer)
					{
						staymainmenu = 'difficulty';
						changeOptions(0);
					});
				case 'Debug':
					for (i in optionsBars)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					for (i in optionsAlphabet)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					staymainmenu = 'isChanging';
					setBackButton(false);
					new FlxTimer().start(0.5, function(tmr:FlxTimer)
					{
						staymainmenu = 'debug';
						changeOptions(0);
						changeOptions(0);
					});

					PlayState.chartingMode = true;
				case 'Options':
					PlayState.instance.paused = true; // For lua
					PlayState.instance.vocals.volume = 0;
					OptionsState.stateType = 2;
					MusicBeatState.switchState(new OptionsState());
					if (ClientPrefs.data.pauseMusic != 'None')
					{
						FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)), pauseMusic.volume);
						FlxTween.tween(FlxG.sound.music, {volume: 1}, 0.8);
						FlxG.sound.music.time = pauseMusic.time;
					}
				case 'Continues':
					closeMenu(function(tmr:FlxTimer) close());
				case 'Restart':
					restartSong();
				case 'Exit':
					PlayState.deathCounter = 0;
					PlayState.seenCutscene = false;

					Mods.loadTopMod();
					if (PlayState.isStoryMode)
					{
						MusicBeatState.switchState(new StoryMenuState());
					}
					else
					{
						PlayState.replayMode = false; Replay.restoreSettings();
						MusicBeatState.switchState(new FreeplayState());
					}
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
					PlayState.changedDifficulty = false;
					PlayState.chartingMode = false;
					FlxG.camera.followLerp = 0;
				case 'Editor':
					PlayState.replayMode = false; Replay.restoreSettings();
					MusicBeatState.switchState(new developer.editors.psych104.Psych104ChartingState());
					PlayState.chartingMode = true;
			}
		}
		else if (staymainmenu == 'debug')
		{
			var daChoice:String = debugType[debugCurSelected];
			switch (daChoice)
			{
				case 'Botplay':
					PlayState.instance.cpuControlled = !PlayState.instance.cpuControlled;
					PlayState.changedDifficulty = true;
					PlayState.instance.botplayTxt.visible = PlayState.instance.cpuControlled;
					PlayState.instance.botplayTxt.alpha = 1;
					PlayState.instance.txtSine = 0;
					boolText.text = (PlayState.instance.cpuControlled ? 'ON' : 'OFF');
				case 'Practice':
					PlayState.instance.practiceMode = !PlayState.instance.practiceMode;
					PlayState.changedDifficulty = true;
					boolText.text = (PlayState.instance.practiceMode ? 'ON' : 'OFF');
				#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
				case 'hideLuaDebugText':
					ClientPrefs.data.hideLuaDebugText = !ClientPrefs.data.hideLuaDebugText;
					PlayState.instance.refreshLuaDebugDisplay();
					ClientPrefs.savePreferences();
					changeOptions(0);
				#end
				case 'Skip Time':
					if (curTime < Conductor.songPosition)
					{
						PlayState.startOnTime = curTime;
						restartSong(true);
					}
					else
					{
						if (curTime != Conductor.songPosition)
						{
							PlayState.instance.clearNotesBefore(curTime);
							PlayState.instance.setSongTime(curTime);
						}
						close();
					}
				case 'Leave':
					closeMenu(function(trm:FlxTimer) restartSong());
					PlayState.chartingMode = false;
				case 'Back':
					for (i in debugBars)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					for (i in debugAlphabet)
						FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

					staymainmenu = 'isChanging';
					setBackButton(true);
					new FlxTimer().start(0.5, function(tmr:FlxTimer)
					{
						staymainmenu = 'base';
						for (i in debugAlphabet)
							i.y += (debugAlphabet.length - 1) * 180;
						debugCurSelected = 0;
						changeOptions(0);
					});
					FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
			}
		}
		else if (staymainmenu == 'difficulty')
		{
			if (difficultyChoices[difficultyCurSelected] == 'Change Ver')
			{
				// Toggle engine between Pe-0.7.3 and Pe-1.0.4
				var nextEngine:String = (Song.chartEngineVersion == 'Pe-1.0.4') ? 'Pe-0.7.3' : 'Pe-1.0.4';
				closeMenu(function(trm:FlxTimer)
				{
					try
					{
						var name:String = PlayState.SONG.song;
						var poop = Highscore.formatSong(name, PlayState.storyDifficulty);
						Song.forceEngineVersion = nextEngine;
						PlayState.SONG = Song.loadFromJson(poop, name);
						MusicBeatState.resetState();
						FlxG.sound.music.volume = 0;
						PlayState.changedDifficulty = false;
						PlayState.chartingMode = false;
					}
					catch (e:Dynamic)
					{
						missingText.text = 'ERROR WHILE LOADING CHART: ' + PlayState.SONG.song + '-Engine';
						missingText.screenCenter(X);
						FlxG.sound.play(Paths.sound('cancelMenu'));
						if (missingTextTimer == null && missingTextTween != null)
						{
							missingTextTween = FlxTween.tween(missingText, {y: 680}, 0.5, {ease: FlxEase.quartOut});
							missingTextTimer = new FlxTimer().start(2, function(tmr:FlxTimer)
							{
								missingTextTween = FlxTween.tween(missingText, {y: 720}, 0.5, {ease: FlxEase.quartIn});
								missingTextTimer = null;
								missingTextTween = null;
							}, 1);
						}
					}
				});
				return;
			}

			if (difficultyChoices[difficultyCurSelected] == 'Back')
			{
				for (i in difficultyBars)
					FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

				for (i in difficultyAlphabet)
					FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

				staymainmenu = 'isChanging';
				setBackButton(true);
				new FlxTimer().start(0.5, function(tmr:FlxTimer)
				{
					staymainmenu = 'base';
					for (i in difficultyAlphabet)
						i.y += (difficultyAlphabet.length - 1) * 180;
					difficultyCurSelected = 0;
					changeOptions(0);
				});
				FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
				return;
			}

			closeMenu(function(trm:FlxTimer)
			{
				try
				{
					var name:String = PlayState.SONG.song;
					var poop = Highscore.formatSong(name, difficultyCurSelected);
					PlayState.SONG = Song.loadFromJson(poop, name);
					PlayState.storyDifficulty = difficultyCurSelected;
					MusicBeatState.resetState();
					FlxG.sound.music.volume = 0;
					PlayState.changedDifficulty = true;
					PlayState.chartingMode = false;
				}
				catch (e:Dynamic)
				{
					missingText.text = 'ERROR WHILE LOADING CHART: ' + PlayState.SONG.song + '-' + difficultyChoices[difficultyCurSelected];
					missingText.screenCenter(X);
					FlxG.sound.play(Paths.sound('cancelMenu'));

					if (missingTextTimer == null && missingTextTween != null)
					{
						missingTextTween = FlxTween.tween(missingText, {y: 680}, 0.5, {ease: FlxEase.quartOut});
						missingTextTimer = new FlxTimer().start(2, function(tmr:FlxTimer)
						{
							missingTextTween = FlxTween.tween(missingText, {y: 720}, 0.5, {ease: FlxEase.quartIn});
							missingTextTimer = null;
							missingTextTween = null;
						}, 1);
					}
				}
			});
		}
	}

	function closeMenu(endEvent, back_Tween:Bool = true)
	{
		for (i in optionsBars)
			FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

		for (i in optionsAlphabet)
			FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

		for (i in difficultyBars)
			FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

		for (i in difficultyAlphabet)
			FlxTween.tween(i, {x: -1000}, 0.5, {ease: FlxEase.quartIn});

		var curText = 0;

		if (menuTextStart != null)
			menuTextStart.cancel();
		new FlxTimer().start(0.1, function(tmr:FlxTimer)
		{
			if (menuTextTween[curText] != null)
				menuTextTween[curText].cancel();
			// if (menuTextTween[curText * 2 + 1] != null) menuTextTween[curText * 2 + 1].cancel();

			// menuTextTween[curText * 2] = FlxTween.tween(menuText[menuText.length-curText-1], {x: 1280 + menuText[curText].width}, 0.2, {ease: FlxEase.quartIn});
			menuTextTween[curText] = FlxTween.tween(menuText[menuText.length - curText - 1], {alpha: 0}, 0.2, {ease: FlxEase.quartIn});
			curText++;
		}, menuText.length);

		staymainmenu = 'isChanging';

		FlxG.sound.play(Paths.sound('confirmMenu'), 0.4);

		if (blackbackTween != null && backShadowTween != null && backTween != null && frontTween != null)
		{
			blackbackTween.cancel();
			backShadowTween.cancel();
			backTween.cancel();
			frontTween.cancel();
		}

		if (back_Tween)
			blackbackTween = FlxTween.tween(blackback, {alpha: 0}, 0.75, {ease: FlxEase.quartOut});
		backShadowTween = FlxTween.tween(backShadow, {x: -800}, 0.85, {ease: FlxEase.quartIn});
		backTween = FlxTween.tween(back, {x: -800}, 0.85, {ease: FlxEase.quartIn});
		frontTween = FlxTween.tween(front, {x: -800}, 0.75, {ease: FlxEase.quartIn});

		new FlxTimer().start(1, endEvent);
	}

	function setBackButton(hide:Bool)
	{
		if (hide)
		{
			FlxTween.tween(backButton, {alpha: 0}, 0.5, {ease: FlxEase.quartIn});
			FlxTween.tween(backButton, {x: 1100}, 0.5, {ease: FlxEase.quartIn});
		}
		else
		{
			FlxTween.tween(backButton, {alpha: 1}, 0.5, {ease: FlxEase.quartIn});
			FlxTween.tween(backButton, {x: 1080}, 0.5, {ease: FlxEase.quartIn});
		}
	}

	override function destroy()
	{
		pauseMusic.destroy();
		if (colorTween != null && colorTweenShadow != null)
		{
			colorTween.cancel();
			colorTweenShadow.cancel();
		}

		for (i in menuText)
		{
			i.alpha = 0;
			i.x = 1280 + 200;
		}

		super.destroy();
	}

	function changeMenuColor()
	{
		if (colorTween != null && colorTweenShadow != null)
		{
			colorTween.cancel();
			colorTweenShadow.cancel();
		}

		for (i in 0...Std.int(optionsBars.length / 2))
			colorTweenShadow = FlxTween.color(optionsBars[i * 2], 2, optionsBars[i * 2].color, menuShadowColor[curColor]);
		for (i in 0...Std.int(debugBars.length / 2))
			colorTweenShadow = FlxTween.color(debugBars[i * 2], 2, debugBars[i * 2].color, menuShadowColor[curColor]);
		for (i in 0...Std.int(difficultyBars.length / 2))
			colorTweenShadow = FlxTween.color(difficultyBars[i * 2], 2, difficultyBars[i * 2].color, menuShadowColor[curColor]);

		colorTween = FlxTween.color(back, 2, menuColor[curColorAgain], menuColor[curColor]);
		colorTweenShadow = FlxTween.color(backShadow, 2, menuShadowColor[curColorAgain], menuShadowColor[curColor]);

		curColor++;
		curColorAgain = curColor - 1;
		if (curColor > menuShadowColor.length - 1)
			curColor = 0;
		if (curColorAgain < 0)
			curColorAgain = menuShadowColor.length - 1;
	}

	public static function restartSong(noTrans:Bool = false)
	{
		PlayState.instance.paused = true; // For lua
		FlxG.sound.music.volume = 0;
		PlayState.instance.vocals.volume = 0;
		if (noTrans)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
		}
		MusicBeatState.resetState();
	}

	function updateSkipTimeText()
	{
		skipTimeText.text = FlxStringUtil.formatTime(Math.max(0, Math.floor(curTime / 1000)), false)
			+ ' / '
			+ FlxStringUtil.formatTime(Math.max(0, Math.floor(FlxG.sound.music.length / 1000)), false);
	}
}

