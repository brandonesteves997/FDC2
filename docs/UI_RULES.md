# FDC2 screen and menu rules

For every menu, setup page and Studio panel. A theme's own look is its maker's: these rules never change a theme.
From: Anthropic Frontend Design, Impeccable (native Android, first run, audit), Taste, Vercel Web Interface Guidelines,
Android's own design rules, Radix and shadcn/ui (how controls answer the keyboard, empty pages, key caps in tips), Emil
Kowalski's interface rules (press feedback, tips). Magic UI is left out: its effects are for web pages (rule 11). The road-safety and ISO rules in the project spec come first where they differ.

## Both apps
1. Colours, sizes and spacing come from the shared place: `Theme.*` in the car, `UiStyle.js` in the Studio. Never a typed-in colour.
2. Use the shared control before making one: car `ActionButton`, `MenuRow`, `StepBar`, `Toaster`, `ShapeCard`; Studio `Ui*.qml`.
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
24. One slider everywhere (`UiSlider`): name, value with its unit, - and + (hold for more), click the value to type it, and an
    arrow back to standard. Right and + always mean the higher number. Off is at the end where the limit can't be reached.
25. One action is one Undo step: a drag, a held button or a typed number, however slowly it is done. What shows in the box is
    what is stored, saved and undone.
26. Keys as Radix: Tab stops once at a row of tabs or tiles and the arrows move along it; a drop-down opens with Space or Enter,
    the arrows, Home, End and first letters move, Enter picks, Esc closes only the list.
27. One place per setting, every colour in the Colours tab. A tab's main group starts open, the rest closed.
    An effect's settings show once it is on. A group with a single switch is just the switch.
28. An empty page has the button that fills it.
29. A tip waits half a second, the next one comes at once, and a click sends it away. Its key shows as a key cap.
30. Try the longest real name in every tile, tab and title.
31. One drop-down everywhere: `UiFoldRow` (name left, what is chosen and the arrow right) opens a group, a list or a set of
    tiles. Sections, folds, lists and Parts groups all use it. Never a heading that only looks like one.
32. Pages and panels keep 12 px at the sides; rows and cards share one line colour, corner and pressed look.
33. The Style tab goes in the order a gauge is built: Gauge type, its own style (Bar style, Graph style...), scale, needle, pattern, own pictures, layout,
    finish, effects, layers.
34. Every gauge type has its own style list, straight under Gauge type, always as tiles that show the real gauge. A new
    style follows how race dashes and control rooms draw it, and nothing scrolls by itself while driving. No ready-made artwork.
35. Icons are drawn, in five styles (`MenuIcon.qml`), and are chosen under Buttons > Icon style. No icon packs.
36. A thumbnail shows the real part as it will be placed. Where a file or folder is asked for, there is a button that browses.
37. A theme opens at its own screen size. On a screen of another shape its gauges stay where they are on its picture, and
    whatever would fall off the edge is pulled back on.
38. Things people make go in the Widgets group: saved from the Studio, or written as code. A code widget says so and runs
    only after the "Theme widgets" permission, once on each device.
39. The App window is one card with no frame of its own: shape and edge in Card, colours in Colours, the rest in Style.
40. A data badge (OBD, CAN BUS, OBD/CAN) shows only on items that need the car.
41. A tool that works on the canvas has one button that turns into Done, short steps under it, and shows its result each time
    you let go. Esc finishes, the arrows nudge, and everything it sets can also be set by hand.
42. Car speeds are only ever called Fast, Medium and Slow, shown as three bars and the word. The real figures are only behind the (i) beside OBD speed, and in its Help page.
43. A theme built for OBD or the CAN bus warns when it is over the limit, and never stops anyone. One built for All only shows
    the bar. The bar and its % are in the Studio only; the app says it in words.
44. Nothing is read from the car that the theme on screen does not show, not even rpm and speed.
45. A filter is one button at the top right of its list. It says how many are on, and nothing on shows everything.
46. A note that does not fit gets its own line. Names wrap, they are not cut short.
47. A figure that is not confirmed says so ("about 6500 rpm"). What the app measures on the real car beats what a list says.
48. Every drop-down jumps to a name when its first letters are typed, however it was opened.
49. Words on a picture are always readable: a pale picture is brought down behind them, and dark text turns white there.
50. A part with pieces inside can be taken apart: move the pieces on the canvas, put them back, or split them into items. Each is one Undo.
51. Every part's Style tab goes in the same order: its styles as pictures, What it shows, how it looks, Background, Extras. Extras start off.
52. A style is a starting point: it never locks a setting, and a theme made before a part had styles keeps looking the same ("Original").
53. Figures side by side in one part come out the same size: the one that fits least sets it.
54. A button that can change nothing on the chosen style is not shown. One that only matters in the car says so, or is acted out for two seconds.
55. A shape is changed on the canvas, where it is seen: points to drag, the line to click, Delete, the arrow keys, Esc. A hint beside it
    says what to do next, and every drag is one Undo.
56. What depends on a limit is tied to the car's own red line, never to a fixed number, builds up gently and never flashes faster than
    three times a second.
57. Scale numbers never sit on each other, on their line or on the big number. The ones that do not fit are left out.
58. Three kinds of row, never mixed up: a solid bar opens a settings group (open: blue, with its settings in a blue-edged panel), a plain
    row with a line under it opens a smaller group inside (open: behind a guide line), a dark field with an arrow button is a pick list.
59. An option is shown as a picture of the item itself wherever a picture can show the difference, Off included. Pointing at one shows it
    big in the preview; only a click uses it. Words are for what a still picture cannot show.
60. Long tabs are split by headings. An effect that is on has a green dot on its row; what is off or standard is grey.
61. A button that does nothing at the moment stays in its place, greyed. Only a setting the chosen style never uses is left out. Nothing jumps about.
62. Opening a group brings its settings into view, and the row that was clicked stays under the pointer whenever a good part of them can be seen (UiFoldRow, UiScrollBar natural). A new part goes to a free spot, on the usual resolution for that screen size.
63. Permission questions live in one place, Setup and permissions, with a switch in Settings. Never a question or a warning on the gauges themselves.
64. A gauge with nothing to read shows "--", never a 0 that looks real. A rev counter ends on a whole thousand.
65. A name is not said twice: "RPM", not "RPM rpm". A glow lies exactly behind its own letters.
66. Realistic looks (materials, rims, screws, scenes, cogs) are drawn live by the shaders from settings and colours. No picture or code ships for them, and nothing needs a permission.
67. A material takes the place of the flat Card effect and Gradient, and picking one of those takes the material off: never two settings where one does nothing.
68. New parts start in a look that already works, and a moving scene goes behind everything that is there.
69. On a screen that cannot keep up, a scene draws itself smaller; it never slows the gauges down.
70. A needle or bar is never left behind its reading: when the screen is too slow to ease it along, it jumps to the value.
71. A number typed into a slider sets exactly that number. After Duplicate the copy is the one selected. An item that is made wider or taller stays on the screen.
72. The pieces inside every item can be made of the same materials, with the same rims and screws, as a card (Made.js). A new item type names its pieces there, so no part is left plain.
73. Every item can move with the car (Moves.js), set in one place: Move and size > Movement. It holds still with Reduce motion on.
74. Anything a person can make has a folder of its own with a README on making it, and shows beside the built-in ones where it is used. A theme carries what it uses.
75. A code widget that only came with a theme stays with that theme; it is not offered as a part.
76. A model that is a character, not a car, can hold still: Model widget, Style > Whole scene > Keep the view still. Off by default.
77. A long page is usable straight away: pictures of parts and choices load one by one, and a search waits until the typing stops.
78. A model can be painted, wet, polished or neon, and its soft parts (hair, tongues, scarves) really bend and flap; all of it is set in the model's own files (README in the model folder), so a theme carries it.
79. A page, a tip or a menu is only made when it is first opened. There is one tip bubble for the whole Studio. Parts drawn on the screen carry
    nothing they do not use: a shimmer, a picture or an icon is only made for the part that has one switched on.
80. A click outside a box that is being typed in keeps what was typed, and still does what it was clicked for (StudioBackend::eventFilter).
81. Downloads are used as they come: a texture or model zip is never something to extract. What was found in it is said in plain words.
82. A job big enough for a page of its own (the Model editor) takes over the whole window, opens from the File tab, and has one way back, top left.
    It says what a part does as a sentence: it, with, which way, how far. Ready-made ones come first.
83. Whatever the Model editor changes can be put back as it was. It never throws a model away: a removed one is moved to a folder.
84. Help lists every setting by the name on the screen, made from the Studio's own pages (python3 tools/help/list_settings.py after changing a page;
    --check must pass before a build). An entry says the tab and the section a thing is in now.
85. A material can go on anything that is drawn: cards, rims, solid parts, and drawings such as rings, bars and numbers (Made.js > ink). On a drawing its lit,
    unlit and warning colours always still show, and a dark picture never makes it unreadable. A new item type names its drawings there too.
86. Whatever has layers has the same Layers section: every layer that is on, front first, with arrows, and Bring forward / Send back in each effect's own section.
87. A thing is chosen once. Everything about one part (its material, rim and screws) is under one part picker, never a picker per setting, and no
    setting is offered twice under two names: a ring has one material, whether it is a plain band or has a rim shape.
88. None, or Off, always takes the thing off again. Every list that has one is tested by picking something, then None.
89. Nothing that FDC2 gives out names or copies a brand, game, film or car maker: colour sets are named after their colours, and the only model that
    comes with it is an invented one. Car names appear only to say which car a theme is for.
90. The installer holds the Studio and its parts. Themes and models are the person's own, or added afterwards.
91. Everything FDC2 is built with is listed, with its licence, in About and licences in both apps (licences/list.json). FDC2 is GPL 3, so nothing closed may be built in.
92. The app asks Android for the least it can. A file is picked on Android's own file screen, never by reading the whole storage.
93. The right panel has three tabs, always in this order: Theme (the whole theme), Design (what is selected), Layers (what is in front). Clicking
    an item opens Design, clicking empty canvas goes back to Theme, and picking from Layers stays in Layers.
94. The top bar holds only the theme and what is done with it: its name on the left, Edit / Test Drive and Preview in the middle, Undo, Redo, Save and
    Help on the right. What only changes how the canvas looks (Day / Night, Fit, Snap, Zones) sits under the canvas. What belongs to the theme
    (screen, car, head unit or cluster) is in the Theme tab. Nothing in the top bar shrinks, hides or loses its name on a small window.
95. A long list that can be put in order is a column of rows, never a sideways strip: arrows for one step, a drag for any place, one Undo for the drag.
96. A part only one kind of engine has says so in the filter (Petrol, Diesel) and, when the theme's car has the other kind, on its card.
97. Whatever can be switched on has its colour in the Colours tab, under the name of what it is, for as long as it is on. Its own section has a Colour
    button that goes straight to it. A new effect adds its colour in ItemModel.js (colourRoles) at the same time.
98. Two ways of doing the same job (a material or a pattern) share one section with a button to swap between them, in the same order everywhere.
99. Numbers and words are readable first: a material on the drawing beside them never goes over them unless that is switched on.
100. Where a preview and a list of settings share a panel, the edge between them can be dragged, and a double-click puts it back. Settings always keep some room.
101. A tool that suits every item is on every item, in the same place. Where it would change nothing it is greyed out and its tip says why; it does not vanish.
102. The menu button is never covered. Anything the app draws on top of the theme leaves its place free, for the eye and for the finger.
103. The device's own Home, Back and Recents buttons do the same as the theme's buttons. An app that belongs in the app window comes back to it.
104. Nothing shows through a running app: icons and hints of the app window are only there while no app is.
105. What moves by itself moves on the one shared beat (OnBeat.qml), and a drawing is only made again when what it shows has changed.
106. Nothing is drawn that nobody can see, and nothing is drawn again that has not changed. Standing still costs no drawing at all.
107. A glide is for a real jump. Something that takes small steps by itself (a song playing, a needle that glides already) just takes them.
108. A tap is answered first: a page makes only the parts it shows, Android is asked on the side, and what moves behind a menu waits.
109. Home shows the theme as it is with no app open. With an apps tray in the theme that is an empty window, never a second list of apps. Where the window is empty and there is no tray, a second press shows the list.
110. An item only takes taps where it shows. Where its shape is cut away the tap belongs to what is seen there.
111. The menu button and the menu are parts of the theme like any other: same tabs, tiles, sliders and colour rows. A theme without one keeps the standard corner tab.
112. What the person sets in the app (which corner, which side) goes before what the theme says.
113. Something is on the screen as early as can be. What the person does not see at the start (setup pages, reverse camera, second screen) is made after the theme, and the theme's items come up one by one.
114. No other app is trusted to answer. When one gives nothing back, FDC2 says so and offers a way that does not need it.
115. An app that belongs in the app window is put back there for as long as it runs. If it will not have it, it is left alone, and the menu says what happened.
116. A colour set changes colours. Pictures, lettering and icons stay as they were.
117. Choices in one strip share one text size, small enough for the longest. Nothing is cut off with dots.
118. The app in the app window stays inside the rim of its card.
119. A theme is never shown with parts missing. What this device's graphics chip can't draw is drawn plainly instead, and Settings says so.
120. Changing the theme is answered at once: the menu closes, the old theme goes, and the new one comes up item by item.
121. An app opened by the app in the window belongs in the window too. The reversing camera and Android's own questions never do.
122. What differs from head unit to head unit goes in one report, saved on the device when the person asks. FDC2 sends it nowhere.
123. What moves is moved, never drawn anew: a needle or a cog is one picture that turns. Its shadow is a picture of its own and stays below it.
124. A needle takes about as long to a reading as the readings are apart, and keeps its speed from one to the next. An even slower pace looks better than a fast one with gaps.
125. Whatever opens or does something is a button like the others: picked in the same list, for a set, a single button or a sub menu. No part of its own for it.
126. An app in the window lies as the item lies: turned, tilted or on four corners, and a tap lands on what is seen.
127. What was put on the whole screen on purpose stays there until the person comes back to FDC2.
128. A press is followed: when nothing came of it another way is tried, and the way that worked is remembered for that app.
129. A 3D scene is drawn once on the canvas and once in the preview. Lists of choices show a photo of it, never the scene again.
130. The logo goes with the first picture, or after nine seconds at the latest. Nothing Android refuses may stop the set-up: every such step has another way, named on its page.
131. A message that something failed says what to do next in plain words, with the button for it. No program text in it, and nothing already done is asked for again.
