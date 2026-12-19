# Emotes (DaylightUI Plugin)

A radial emote wheel for World of Warcraft: Forever, in Daylight UI's style. It needs
[Daylight UI](https://daylightui.com/).

- **Press your key** and the wheel opens around the mouse (or at a fixed spot you place).
- **Click an emote** to perform it. Pointing anywhere in its slice of the ring is enough.
- **Hold Shift** (or Space, Ctrl or Alt, your choice) to show your Secondary Emotes: the ring round the
  middle, the pointer and the emote you aim at take their color. Let go to get your Emotes back.
- **Hold Alt** (Option on a Mac) while you pick to leave your target out: you wave at everyone, and
  keep your target. The middle reads "No target". If Alt shows your Secondary Emotes, use Shift.
- **Click the centre** (it reads "Cancel"), **right-click the wheel or press Esc** to close it.
  **Drag the centre** to move the wheel.
- Clicks off the wheel go to the game, so you can still target someone while it's open.
- It closes by itself once the mouse rests for a few seconds (**Close by itself**, on by default after 5 seconds).
- A small **speaker** marks emotes you can hear: spoken lines (/cheer, /hello) and sounds (/laugh, /chicken).
- It wears Daylight UI's look: its sockets, your accent, and a hover trace like its buttons': two
  accent lines run round the emote you aim at.
- **Play with a controller?** Pick a button under **Controller** in the settings (it shows once the game's
  controller support is on). Hold it, aim with the right stick, let go. The left trigger shows your Secondary
  Emotes, the right trigger leaves your target out, and B cancels.
- Prefer flicking? Set **Trigger** to *Hold & release*: hold the key, aim, let go.

Each set holds 2 to 12 emotes, and every character has its own sets. You can use any game emote, or write your own custom ones, such as
"waves goodbye to %t", where `%t` becomes your target's name ("everyone" without one).

## Settings

Open them with `/dui emotes`, or from Daylight UI's options window under **Plugins > Emotes**:

- **Settings:** your key, trigger, Secondary Emotes key, where it opens, size, icons or names, look, and your
  controller's button.
- **Emote sets:** your Emotes and Secondary Emotes (click a slot, pick from the list, drag to reorder), plus your
  custom emotes. **Load** fills a set with 8 emotes in one go (Default, Social, Party or Fun); its Previous puts back what was there before. Pick from the Common, Party (callouts like Help me and Incoming) and Fun lists, All, or your Custom ones; typing searches every emote, your own too.

## Notes

- An emote without a picture shows its name on the wheel.
- Bugs and ideas: [GitHub issues](https://github.com/tcconway/Emotes_DaylightUI/issues)

## License

MIT, see `LICENSE`. Portions of the emote pictures are by [Font Awesome](https://fontawesome.com), under
CC BY 4.0, see `CREDITS.md`. Daylight UI is a separate addon with its own license. None of its code or art is
included here.
