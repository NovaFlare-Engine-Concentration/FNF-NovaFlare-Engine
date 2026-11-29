package developer.editors.psych104;

import flixel.util.FlxSave;

enum abstract EditorAudioTheme(String)
{
	var PSYCH = 'psych';
	var FUNKIN = 'funkin';
}

/**
 * 谱面编辑器音效主题（精简自 fork PE 编辑器的同名六通道类，只保留主题部分）。
 * PSYCH 主题沿用引擎现有的 'hitsound' / 'Metronome_Tick'；
 * FUNKIN 主题使用 V-Slice 音色：hitsound-player / hitsound-opponent、metronome-1（重拍）/ metronome-2。
 */
class EditorAudioState
{
	public static var theme:EditorAudioTheme = PSYCH;

	public static function load(save:FlxSave):Void
	{
		if(save == null || save.data == null) return;
		theme = save.data.audioTheme == FUNKIN ? FUNKIN : PSYCH;
	}

	public static function save(save:FlxSave):Void
	{
		if(save == null || save.data == null) return;
		save.data.audioTheme = theme;
	}

	public static function setTheme(t:EditorAudioTheme):Void
	{
		theme = t;
	}

	public static function isFunkin():Bool
	{
		return theme == FUNKIN;
	}

	/** 返回当前主题下的节拍器音色 key；accent=重拍 */
	public static function metronomeSound(accent:Bool):String
	{
		return theme == FUNKIN ? (accent ? 'metronome-1' : 'metronome-2') : 'Metronome_Tick';
	}

	/** 返回当前主题下的打击声 key；player=玩家轨 */
	public static function hitSound(player:Bool):String
	{
		return theme == FUNKIN ? (player ? 'hitsound-player' : 'hitsound-opponent') : 'hitsound';
	}
}
