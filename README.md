<p align="center"><a href="https://www.curseforge.com/wow/addons/health-bar-text-forever"><img src="https://raw.githubusercontent.com/Pirson-s-Addons/.github/main/profile/assets/readme-hb-en.svg" width="100%" alt="Health Bar Text Forever"/></a></p>

<p align="center"><b>English</b> · <a href="README.es.md">Español</a></p>

<p align="center">
<a href="https://www.curseforge.com/wow/addons/health-bar-text-forever"><b>CurseForge</b></a> ·
<a href="https://github.com/Pirson-s-Addons/HealthBarTextForever/releases/latest"><b>Download</b></a>
</p>

## Screenshots

<table>
<tr>
<td align="center" width="50%"><img src="https://media.forgecdn.net/attachments/2243/991/vida-barra-png.png" alt="Health and power, always visible"><br><sub>Health and power, always visible</sub></td>
<td align="center" width="50%"><img src="https://media.forgecdn.net/attachments/2243/990/menu-vida1-png.png" alt="Pick how each number looks"><br><sub>Pick how each number looks</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="https://media.forgecdn.net/attachments/2243/989/menu-vida2-png.png" alt="Every frame, set up on its own"><br><sub>Every frame, set up on its own</sub></td>
</tr>
</table>

## What it does

By default, WoW Forever only shows your health and power numbers when you hover the bar. **Health Bar Text Forever** keeps them always visible on the **player**, **pet / minion**, **target**, **target of target**, **focus** and **target of focus** frames. For each frame and bar (health and power) you choose what is shown and where.

| Text | Example |
|---|---|
| **Value** | `1.203 / 1.500` |
| **Short value** | `13K / 14K` (`999 / 1K` below 1,000) |
| **Current value only** | `1.203` or `13K`, without the maximum |
| **Percent** | `86%` |

Value and percent each go where you want: **left**, **center** or **right** inside the bar, or **just outside it** on either side. Put them in the same spot and they share one line (`86% 1.203 / 1.500`); split them and they never overlap (`86%` on the left, `1.203 / 1.500` on the right).

## Features

- Always-visible health and power (mana, rage, energy...) on the player, pet / minion, target, target of target, focus and target of focus frames.
- Only on mouseover, per frame: hide the text until you hover the bar, keeping its format and position.
- Turn each frame on or off: an off frame goes back to Blizzard's default behavior.
- Per frame and per bar: value (full, short, current only or hidden), percent (on or off) and the position of each one: left, center, right, outside left or outside right.
- Per frame and per bar: the font of its texts. The list has the game's fonts, Goodmountain (included) and any font added by other addons through LibSharedMedia (SharedMedia, Details, ElvUI...), each one shown in its own typeface, and its size.
- **Appearance** tab, per frame and per bar: text color (default, the character's class color or your own color from the color picker), outline (default, none, thin or thick), an optional shadow, and horizontal and vertical offset with a slider in 0.1 steps (mouse wheel for fine tuning) or by typing the exact value (e.g. 1.03).
- Class-colored health bar, per frame and off by default: the health bar takes the class color of players; NPCs and pets keep Blizzard's color.
- **Apply to...**: copy the settings of one frame to the frames you tick, in one click.
- Optional text on the power bars (on by default). Turn it off and those bars go back to Blizzard's default behavior.
- The text hides with no unit or a dead one, so it never covers the game's own "Dead" label.
- Lightweight, no libraries. Settings live in the game's own **Options → AddOns** panel.

## Usage

- `/htf` opens the settings.
- **Options → AddOns → Health Bar Text Forever → General**: pick a frame, turn it on or off and set its health and power bars; plus "Show on power bars".
- **Options → AddOns → Health Bar Text Forever → Appearance**: pick a frame and set the color, outline, shadow and offset of its texts, and the class-colored health bar.

## Installation

1. Download the zip from the [latest release](https://github.com/Pirson-s-Addons/HealthBarTextForever/releases/latest).
2. Extract the `HealthBarTextForever` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Restart WoW and enable the addon.

It only loads on WoW Forever: the only TOC is `HealthBarTextForever_Camelot.toc` (`Camelot` is Forever's game type), so no other client lists it.

## Notes

In WoW Forever, health and power are **secret values** for addons during combat: they can be shown, but not used in math. This addon never computes anything with them: the percent comes from the game itself (`UnitHealthPercent` / `UnitPowerPercent`) and the numbers are only formatted for display.

<br/>

<p align="center"><a href="https://github.com/Pirson-s-Addons"><img src="https://raw.githubusercontent.com/Pirson-s-Addons/.github/main/profile/assets/readme-footer-en.svg" width="100%" alt="Part of Pirson's Addons. See all addons."/></a></p>
