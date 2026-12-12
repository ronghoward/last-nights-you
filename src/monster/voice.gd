class_name Voice
extends RefCounted
## The Tall One speaking: the system's text-to-speech, deep and slow, under a
## growl, always with a subtitle (monster rules L6, N5). No voice installed:
## the subtitle and the growl still come.

const PITCH := 0.35
const RATE := 0.75
const GENTLE_RATE := 0.65


## Seconds a subtitle stays up for a line.
static func hold(text: String) -> float:
	return 1.5 + 0.06 * text.length()


## Says a line. `nearness` is 0 far to 1 close; the voice never goes silent.
static func say(text: String, nearness: float, gentle: bool, at: Vector3) -> void:
	var volume := int(lerpf(35.0, 100.0, clampf(nearness, 0.0, 1.0)) * (0.7 if gentle else 1.0) * float(Store.settings.volume))
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language("en")
		if not voices.is_empty():
			DisplayServer.tts_stop()
			DisplayServer.tts_speak(text, voices[0], volume, PITCH, GENTLE_RATE if gentle else RATE)
	Sound.play_at(&"rasp", at, -10.0 if gentle else -4.0)
