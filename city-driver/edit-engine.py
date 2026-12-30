#!/usr/bin/env python3
"""Usage: edit-engine.py <copy of the engine's android folder> [<table of texts>]

Connects the engine's screens to java/. Every edit names a short anchor that must occur exactly once,
so a different engine version stops the build instead of giving a half-edited app.
"""
import sys
from pathlib import Path

folder = Path(sys.argv[1])
APP = "fun.boardtable.citydriver"


def once(text, anchor):
    if text.count(anchor) != 1:
        sys.exit(f"Expected one {anchor!r} in the engine, found {text.count(anchor)}")


def edit(name, *changes):
    path = folder / name
    text = path.read_text()
    for anchor, new in changes:
        once(text, anchor)
        text = text.replace(anchor, new)
    path.write_text(text)


def after(anchor, new):
    return anchor, anchor + new


def before(anchor, new):
    return anchor, new + anchor


edit(
    "LauncherActivity.java",
    ("rail.addView(brand);", ""),
    ("body.addView(tag);", ""),
    after(
        "setContentView(shell);",
        f"((LinearLayout.LayoutParams)scroll.getLayoutParams()).rightMargin={APP}.BoardApp.BUTTON_WIDTH;"
        f"{APP}.BundledGame.unpack(this,data,(working,news)->{{busy=working;message=news;if(!destroyed)showPage(\"Home\");}});",
    ),
    after(
        "nav.addView(b);}",
        f'Button exit=button("Exit",true);exit.setOnClickListener(v->{APP}.BoardApp.quit(this));nav.addView(exit);',
    ),
    before(
        "private void open(",
        "@Override public void startActivityForResult(Intent intent,int code){"
        "try{super.startActivityForResult(intent,code);}"
        "catch(android.content.ActivityNotFoundException e){"
        f"if(code<0)throw e;message={APP}.BoardApp.noFilePicker(this);}}}}\n    ",
    ),
)

edit(
    "MainActivity.java",
    after("super.onCreate(state);", f"{APP}.BoardApp.beforeQuit(this,()->{{pauseNative(false);stopNative();}});"),
    after('"Return to launcher"', ',"Exit game"'),
    after("settingsOpen=false;stopNative();}", f"else if(n==6){APP}.BoardApp.quit(this);"),
    before("if(destroyed)return;if(error", f"if({APP}.BoardApp.quitting(this))return;"),
    after("super.onDestroy();", f"{APP}.BoardApp.endProcess(game);"),
    ("dp(1f),dp(1f)", "h/46f,h/46f"),
    ("setTextSize(dp(10))", "setTextSize(h*.22f)"),
    ("setTextSize(dp(18))", "setTextSize(h*.36f)"),
)

layout = folder / "TouchLayout.java"
text = layout.read_text()
once(text, "private void place(")
start = text.index("private void place(")
end = text.index("\n", start)
place = text[start:end].replace("dp(", f"{APP}.BoardApp.unit(rh,")
once(place, "FrameLayout.LayoutParams p=")
place = place.replace("FrameLayout.LayoutParams p=", f"y={APP}.BoardApp.clearTop(x+w,y,rw);FrameLayout.LayoutParams p=")
layout.write_text(text[:start] + place + text[end:])

# A tap can start and end between two ticks: the game still sees it held for one.
edit(
    "backend.c",
    after("sizeof *presses);npending=0;", "for(int i=0;i<npresses;i++)snapshot[presses[i]]=1;"),
)

if len(sys.argv) > 2:
    sources = {path: path.read_text() for path in [*folder.glob("*.java"), folder / "backend.c"]}
    for line in Path(sys.argv[2]).read_text().splitlines():
        old, new = line.split("\t")
        if not any(f'"{old}"' in source for source in sources.values()):
            sys.exit(f"Not in the engine: {old!r}")
        sources = {path: source.replace(f'"{old}"', f'"{new}"') for path, source in sources.items()}
    for path, source in sources.items():
        path.write_text(source)
