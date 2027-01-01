# Pretty Fast: Auto FPS & Graphics

For World of Warcraft: Forever (1.60.1). Max graphics when you can. Max FPS when you can't. Zippy the hummingbird runs the game at maximum detail, eases it down only while your FPS is below target, and brings it all back when there is room. Automatically.

## Use
- `/pf` (or `/prettyfast`) opens the window. So does the minimap button.
- `/pf turbo` is for older computers: as low as it takes, and everything back that fits. Zippy turns it on by himself when the speed test is very slow.
- `/pf help` lists all commands in chat. They are also under Esc > Options > AddOns > Pretty Fast.
- `/pf 90` sets the FPS target. `/pf test` finds the best look that holds your target. `/pf auto` also picks the target for you.
- `/pf photo` turns everything to maximum for 30 seconds. `/pf addons` shows the addons that slowed you down. `/pf report` shows your last fights. `/pf overlay` measures what your overlays cost.
- `/pf stream` turns streaming mode on or off, same as the Streaming checkmark.
- `/pf tidy` clears unused addon memory, a little at a time.
- `/pf light` lights up the dark place you are in, or stops doing so. `/pf light 1` to `5` sets how bright.
- `/pf path` learns a dark path: type it, walk the path, type it again. Only the path is lit, not the whole area. `/pf path forget` forgets them.
- `/pf on`, `off`, `max`, `status`. `/pf log` shows the latest graphics changes.

The first time you log in, Zippy introduces himself. If another graphics addon is on, he asks about that first. Nothing changes until you press "Let's fly!". Then he runs a short speed test, so stand still for about a minute. A bar shows how far it is. When it is done, a short page shows how to use him. `/pf welcome` shows both again.

## Important: your settings
**Pretty Fast changes most of your graphics settings when you log in.** It backs them up first, including hidden settings you may have tweaked through the console.

- **To remove it,** press "Uninstall and restore my settings" in the `/pf` window (or type `/pf uninstall`). Everything goes back, then the addon switches itself off. After that you can delete it.
- Turning it off or logging out normally puts your settings back too.
- If the game crashes, the backup is kept and used next time. Do not delete the addon right after a crash: log in and uninstall first.

## Other graphics addons
Pretty Fast changes nothing while another graphics addon is on, because the two would fight over the same settings. A warning offers to turn the other one off. It appears once, and again only if your graphics addons change. "Other addons" in the `/pf` window brings it back. If it names an addon that has nothing to do with graphics, type `/pf allow`.

## Good to know
- Maximum means every slider at the top, plus thicker grass, longer distances and small objects beyond the game's own sliders.
- He lowers what costs the most FPS for the least visible loss, all in one change, and leaves settings that cost nothing on your computer at maximum.
- In dungeons, raids and PvP nothing changes while you fight. If a pull was slow, he makes up for it once, right after. "Hold still in group fights" in Options turns that off.
- If you change a managed setting yourself, your value becomes its highest level.
- Addons can see your graphics card's name but not your processor, so the target comes from measuring, not from a hardware list.
- Addons cannot see other programs. The overlay check compares your FPS with overlays on and off, on the same spot.
- What an addon costs is an estimate: "up to 10 FPS more" is the most you could gain by turning it off.
- No addon can fix FPS lost to the processor, other addons or the server. The window tells you when that is the limit.
- Texture resolution, ground effect markers and outlines are never touched.
