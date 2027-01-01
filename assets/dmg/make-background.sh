#!/bin/bash
# Draws the DMG window's background at 1x and 2x, flat: the last day of one month beside the first of the next.
# The kalends was the Romans' 1st of the month, so Kalends gets moved from the 31st to the 1st, where Applications is.
# People can have Finder's path and status bars on, which cover the bottom 56 points, so nothing to read goes there.
# The icon spots in settings.py sit in the middle of each half. Needs Google Chrome.
set -euo pipefail
cd "$(dirname "$0")"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
SITE="$(cd ../../site && pwd)"
cat > "$TMP/dmg.html" <<HTML
<!doctype html><meta charset="utf-8"><base href="file://$SITE/"><style>
@font-face{font-family:Host;src:url(host-grotesk.woff2);font-weight:300 800}
*{box-sizing:border-box;margin:0}
body{width:809px;height:520px;overflow:hidden;position:relative;background:#f4f4f5;font-family:Host;letter-spacing:-.03em}
.half{position:absolute;top:0;bottom:0;overflow:hidden}
.was{left:0;width:404px}.now{left:404px;right:0;background:#dc2f26}
.n{position:absolute;font-weight:800;font-size:352px;line-height:1;letter-spacing:-.07em;white-space:nowrap}
.was .n{color:#e6e6e9;left:18px;top:76px}.now .n{color:#ea4d43;left:106px;top:76px}
p{position:absolute;left:32px;top:26px;font-weight:700;font-size:30px;line-height:1.1;color:#1b1b1f}
.now p{color:#fff}
small{position:absolute;left:32px;right:24px;top:418px;font-weight:500;font-size:16px;letter-spacing:-.01em;color:#6b6b73}
.now small{color:#fff}
</style>
<div class="half was"><b class="n">31</b><p>Move Kalends</p></div>
<div class="half now"><b class="n">1</b><p>to the 1st</p><small>In Rome, the kalends was always the 1st.</small></div>
HTML
for s in 1 2; do
  [ $s = 1 ] && out=background.png || out=background@2x.png
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir="$TMP/chrome" --allow-file-access-from-files \
    --hide-scrollbars --window-size=809,520 --force-device-scale-factor=$s --screenshot="$PWD/$out" "file://$TMP/dmg.html" 2>/dev/null
done
