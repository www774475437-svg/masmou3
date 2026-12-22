"""Brings the track list of every identifier in tool/sources.txt from the Internet Archive.

    python3 tool/fetch_items.py ITEMS_DIR
"""
import json, os, sys, time, urllib.request

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
for line in open('tool/sources.txt', encoding='utf-8'):
    ident = line.strip()
    if not ident or ident.startswith('#'):
        continue
    p = os.path.join(out, ident + '.json')
    if os.path.exists(p) and os.path.getsize(p) > 200:
        continue
    for attempt in range(3):
        try:
            r = urllib.request.urlopen('https://archive.org/metadata/' + ident, timeout=60).read()
            json.loads(r)
            open(p, 'wb').write(r)
            print('got', ident)
            break
        except Exception as e:
            print('retry', ident, e)
            time.sleep(3)
    time.sleep(0.4)
