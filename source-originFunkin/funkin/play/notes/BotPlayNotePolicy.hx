package funkin.play.notes;

import haxe.Json;

/** Remembers penalties caused by custom notes in the current chart. */
class BotPlayNotePolicy
{
  final harmfulNotes:Map<String, Bool> = [];

  public function new()
  {
  }

  public function shouldHit(note:NoteSprite, key:Null<String>):Bool
  {
    if (note.botPlayShouldHit != null) return note.botPlayShouldHit;

    // These Tricky note kinds penalize hits in the song script, outside NoteKind.
    if (note.kind == 'hellNote' || note.kind == 'trickyDeathNote') return false;

    return key == null || !harmfulNotes.exists(key);
  }

  public function keyFor(note:NoteSprite):Null<String>
  {
    if (note.kind == null || note.botPlayShouldHit != null) return null;
    var identity:Array<Dynamic> = [note.kind, note.isHoldNote, note.noteData.params];
    return Json.stringify(identity);
  }

  public function rememberPenalty(key:Null<String>):Void
  {
    if (key != null) harmfulNotes.set(key, true);
  }

  public function clear():Void
  {
    harmfulNotes.clear();
  }
}
