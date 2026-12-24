# FDC2 screen and menu rules

For every menu, setup page and Studio panel. A theme's own look is its maker's: these rules never change a theme.
From: Anthropic Frontend Design, Impeccable (native Android, first run, audit), Taste, Vercel Web Interface Guidelines,
Android's own design rules. The road-safety and ISO rules in the project spec come first where they differ.

## Both apps
1. Colours, sizes and spacing come from the shared place: `Theme.*` in the car, `UiStyle.js` in the Studio. Never a typed-in colour.
2. Use the shared control before making one: car `ActionButton`, `MenuRow`, `Toaster`, `ShapeCard`; Studio `Ui*.qml`.
3. Words: sentence case, plain, and what happens ("Import theme", not "OK"). The same thing keeps the same name everywhere;
   two buttons never share a name. "…" for something still going on. A list of facts is joined with commas, not dots.
4. An error says what happened and what to do. An empty page says how to fill it.
5. Removing something asks first, in place, or can be undone.
6. Every clickable thing has a name for a screen reader (`Accessible.*`; in the Studio `UiKey`).
7. Text contrast at least 4.5:1, large or bold titles 3:1. Text on the accent colour uses `Theme.onAccent` / `S.bg`, never white by habit.
8. Colour is never the only sign: add a tick, a word or a shape.
9. Movement only answers a press or shows a change, under 0.3 s, and Reduce motion turns it off.
10. Nothing is cut off or covered at the smallest size below. Lines wrap, pages scroll.
11. No decoration that says nothing: no small capitals above headings, no numbers unless it is a sequence.

## Car and Android app
12. Finger targets in menus and setup at least 48 dp, keyboard keys at least 44 high. Controls used while driving follow the
    larger sizes in the project spec.
13. Text at least 12 dp, main lines 15.
14. The theme stays landscape and still. Menus and setup pages turn to face you on an upright phone.
15. One tap does it. A tap that picks a theme shows it and closes the menu.
16. Back closes or steps back in what is on top, and never leaves FDC2.
17. A permission is asked with its reason. Every setup page can be skipped and run again.
18. Say plainly when something isn't available yet.
19. Test at 1280x720, 1024x600, 800x360, and 360x800 with `FDC2_FAKE_TURN=90` and 270.

## Studio
20. Everything works from the keyboard: Tab with a visible ring, Space or Enter, arrows on sliders. Put a `UiKey` in every new control.
21. Controls 32 high. A toolbar that runs out of room wraps or drops what is also elsewhere, never slides off the edge.
22. Every tool has its hover tip and its Help entry, and every Help group has a name.
23. Test at 1920x1040, 1440x900 and 1100x700.
