#!/bin/bash
# Exercise the real helpers with isolated config, cache, and process stubs.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
python3 - "$ROOT" <<'PY'
import configparser
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

root = Path(sys.argv[1])
with tempfile.TemporaryDirectory() as tmp:
    base = Path(tmp)
    config, cache, bins, images = (base / name for name in ('config', 'cache', 'bin', 'images'))
    for folder in (config / 'waypaper', config / 'options', config / 'scripts/hyprland', config / 'scripts/theming', cache, bins, images):
        folder.mkdir(parents=True, exist_ok=True)
    (config / 'scripts/theming/palette.sh').symlink_to(root / 'scripts/theming/palette.sh')
    special = images / '雪 100 "quote" \'single\' $(touch INJECTED) `id` #1.jpg'
    special.touch()
    second = images / 'second.png'
    second.touch()
    (images / '.hidden.jpg').touch()
    unreadable = images / 'unreadable.jpg'
    unreadable.touch()
    unreadable.chmod(0)
    (images / 'broken.jpg').symlink_to(images / 'absent.jpg')
    (images / 'nested').mkdir()
    (images / 'nested/child.jpg').touch()
    (config / 'options/mainmonitor').write_text('')
    ini = configparser.ConfigParser(interpolation=None)
    ini['Settings'] = dict(folder=str(images), wallpaper=str(special), backend='awww',
                           subfolders='False', show_hidden='False')
    def save():
        with (config / 'waypaper/config.ini').open('w') as stream:
            ini.write(stream)
    save()
    (base / 'selected').write_text(str(special))
    def executable(path, body, language='bash'):
        path.write_text(f'#!/usr/bin/env {language}\n' + body)
        path.chmod(0o755)
    executable(bins / 'awww', '''
if [[ $1 == img ]]; then
    jq -cn '$ARGS.positional' --args -- "$@" >> "$FIXTURE/arguments"
    [[ ${APPLY_FAIL:-0} == 1 ]] && exit 1
    [[ ${BACKEND_FAIL:-0} == 1 ]] || printf '%s' "$2" > "$FIXTURE/selected"
    [ -z "${HOLD:-}" ] || until [ -e "$HOLD" ]; do sleep .02; done
    exit 0
fi
if [[ ${QUERY_FAIL:-0} == 1 ]]; then exit 1; fi
printf ': FIXTURE-A: image: %s\n' "$(cat "$FIXTURE/selected")"
printf ': FIXTURE-B: image: %s\n' "$(cat "$FIXTURE/selected")"
''')
    executable(bins / 'hyprctl', 'echo \'{"bool":false,"set":true}\'\n')
    executable(bins / 'notify-send', 'printf "%s\\n" "$*" >> "$FIXTURE/notices"\n')
    executable(config / 'scripts/hyprland/wall.sh', '''
echo theme >> "$FIXTURE/events"
exit "${THEME_FAIL:-0}"
''')
    env = dict(os.environ, FIXTURE=str(base), XDG_CONFIG_HOME=str(config),
               XDG_CACHE_HOME=str(cache), PATH=str(bins) + ':' + os.environ['PATH'])
    def run(helper, *args, **extra):
        return subprocess.run(['bash', str(root / 'scripts/hyprland' / helper), *map(str, args)],
                              env=dict(env, **extra), capture_output=True, text=True, timeout=60)
    def state():
        result = run('carousel-state.sh')
        assert result.returncode == 0, result.stderr
        return json.loads(result.stdout)
    data = state()
    assert len(data['entries']) == 2, data
    assert str(unreadable) not in [e['path'] for e in data['entries']]
    assert data['current'] == str(special)
    assert data['reducedMotion'] is True  # 'set' means configured, not enabled.
    entry = next(e for e in data['entries'] if e['path'] == str(special))
    assert '%23' in entry['url'] and '%24' in entry['url']
    assert not (base / 'arguments').exists() and not (base / 'events').exists()
    print('ok: browse/cancel reads only; filenames and URLs survive; disabled animations respected')
    ini['Settings']['subfolders'] = 'True'
    ini['Settings']['show_hidden'] = 'True'
    save()
    assert len(state()['entries']) == 4
    ini['Settings']['folder'] = str(base / 'missing')
    save()
    assert state()['entries'] == [] and state()['error']
    empty = base / 'empty'
    empty.mkdir()
    ini['Settings']['folder'] = str(empty)
    save()
    assert state()['entries'] == [] and not state()['error']
    ini['Settings']['folder'] = str(images)
    save()
    print('ok: runtime folders, recursion, hidden/unreadable files, empty and missing folders')
    result = run('carousel-apply.sh', special)
    assert result.returncode == 0, result.stderr
    args = json.loads((base / 'arguments').read_text().splitlines()[-1])
    assert args[:2] == ['img', str(special)], args
    assert dict(zip(args[2::2], args[3::2])) == {
        '--resize': 'crop', '--fill-color': 'ffffff', '--filter': 'Lanczos3', '--transition-type': 'any',
        '--transition-step': '90', '--transition-angle': '0', '--transition-duration': '1', '--transition-fps': '60'}, args
    def saved():
        read = configparser.ConfigParser(interpolation=None)
        read.read(config / 'waypaper/config.ini')
        return dict(read['Settings'])
    assert saved()['wallpaper'] == str(special) and saved()['folder'] == str(images) and saved()['monitors'] == 'All'
    assert (base / 'events').read_text() == 'theme\n'
    assert not (root / 'INJECTED').exists()
    print('ok: argument boundaries preserved, the choice saved, theme invoked exactly once')
    ini['Settings'].update(fill='Fit', color='#102030', swww_transition_type='wipe', swww_transition_duration='2.5', swww_transition_step='$(x)')
    save()
    assert run('carousel-apply.sh', special).returncode == 0
    args = json.loads((base / 'arguments').read_text().splitlines()[-1])
    given = dict(zip(args[2::2], args[3::2]))
    assert (given['--resize'], given['--fill-color'], given['--transition-type'], given['--transition-duration'], given['--transition-step']) == ('fit', '102030', 'wipe', '2.5', '90'), args
    ini['Settings'].update(fill='Stretch')
    save()
    assert run('carousel-apply.sh', special).returncode == 0
    args = json.loads((base / 'arguments').read_text().splitlines()[-1])
    assert args[args.index('--resize') + 1] == 'stretch', args
    print('ok: the settings reach awww, and a value it cannot take does not')
    (base / 'events').write_text('')
    for extra in ({'APPLY_FAIL':'1'}, {'BACKEND_FAIL':'1'}, {'QUERY_FAIL':'1'}):
        save()
        (base / 'selected').write_text(str(special))
        result = run('carousel-apply.sh', second, **extra)
        assert result.returncode != 0
        assert (base / 'events').read_text() == ''
        assert saved()['wallpaper'] == str(special)
    result = run('carousel-apply.sh', special, THEME_FAIL='1')
    assert result.returncode == 1 and (base / 'events').read_text() == 'theme\n'
    print('ok: command, swallowed backend, query and theme failures propagate truthfully')
    before = (base / 'arguments').read_text()
    second.unlink()
    assert run('carousel-apply.sh', second).returncode == 1
    newline = images / 'line\nbreak.jpg'
    newline.touch()
    assert run('carousel-apply.sh', newline).returncode == 1
    assert (base / 'arguments').read_text() == before
    newline.unlink()
    percent = images / '100%.jpg'
    percent.touch()
    assert run('carousel-apply.sh', percent).returncode == 0
    assert saved()['wallpaper'] == str(percent) and state()['current'] == str(percent)
    print('ok: removed images and unsupported line breaks rejected before backend submission')
    for expected in (special, percent, special):  # two pictures: never the one showing
        ini['Settings']['subfolders'] = 'False'
        ini['Settings']['show_hidden'] = 'False'
        save()
        result = run('carousel-apply.sh', '--random')
        assert result.returncode == 0, result.stderr
        assert saved()['wallpaper'] == str(expected), saved()
    percent.unlink()
    assert run('carousel-apply.sh', '--random').returncode == 0 and saved()['wallpaper'] == str(special)
    ini['Settings']['folder'] = str(empty)
    save()
    result = run('carousel-apply.sh', '--random')
    assert result.returncode == 1 and 'no pictures' in result.stderr
    ini['Settings']['folder'] = str(images)
    save()
    print('ok: random takes another picture, the only one when there is one, and says when there is none')
    before = (base / 'arguments').read_text()
    first = subprocess.Popen(['bash', str(root / 'scripts/hyprland/carousel-apply.sh'), str(special)],
                             env=dict(env, HOLD=str(base / 'let-go')), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    deadline = time.monotonic() + 60
    while (base / 'arguments').read_text() == before:
        assert time.monotonic() < deadline
        time.sleep(0.01)
    duplicate = run('carousel-apply.sh', special)
    assert duplicate.returncode == 1 and 'still being applied' in duplicate.stderr
    (base / 'let-go').touch()
    first.communicate(timeout=60)
    assert first.returncode == 0
    print('ok: overlapping confirmations rejected while the original submission completes')
    # The settings writer: a symlinked file, other lines, an old per-monitor list.
    real = base / 'real.ini'
    real.write_text('[Settings]\nfolder = /old\n\t/older\nmonitors = A\n\tB\nwallpaper = /a\n\t/b\nfill = fill\n\n[Other]\nfolder = mine\n')
    target = config / 'waypaper/config.ini'
    target.unlink()
    target.symlink_to(real)
    def setting(*args):
        return subprocess.run(['python3', str(root / 'scripts/lib/wallpaper-ini.py'), *map(str, args)], env=env, capture_output=True, text=True)
    assert setting('folder', str(images) + '/').returncode == 0
    assert setting('wallpaper', '/x y%.png').returncode == 0
    assert real.read_text() == f'[Settings]\nfolder = {images}\nmonitors = All\nwallpaper = /x y%.png\nfill = fill\n\n[Other]\nfolder = mine\n', real.read_text()
    assert target.is_symlink() and [p.name for p in base.glob('.wallpaper-ini.*')] == []
    for bad in ('relative', '/nowhere', '/a\nb', ''):
        assert setting('folder', bad).returncode == 1, bad
    assert setting('other', '/x').returncode == 2
    real.unlink()
    assert setting('folder', str(images)).returncode == 0 and saved()['folder'] == str(images)
    print('ok: the settings writer keeps the link and every other line, and refuses a folder it cannot read')
    # Real launcher against a stub IPC server: each close tears down the instance,
    # which lives until then as the real one does.
    executable(bins / 'qs', '''
if [[ $* == *--no-duplicate* ]]; then
    echo launch >> "$FIXTURE/launches"
    sleep 0.1
    touch "$FIXTURE/ready"
    while [[ -f $FIXTURE/ready ]]; do sleep 0.02; done
elif [[ $* == *'ipc call carousel ping'* ]]; then
    test -f "$FIXTURE/ready"
elif [[ $* == *'ipc call carousel toggle'* ]]; then
    test -f "$FIXTURE/ready" || exit 1
    echo toggle >> "$FIXTURE/toggles"
    rm -f "$FIXTURE/ready"
else
    exit 1
fi
''')
    processes = [subprocess.Popen(['bash', str(root / 'scripts/hyprland/wallpaper-carousel.sh')],
                 env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE) for _ in range(8)]
    for process in processes:
        process.communicate(timeout=60)
        assert process.returncode == 0
    assert len((base / 'launches').read_text().splitlines()) == 4
    assert len((base / 'toggles').read_text().splitlines()) == 4
    assert not (base / 'ready').exists()
    assert run('wallpaper-carousel.sh', 'start').returncode == 2
    print('ok: simultaneous toggles serialize into four launches and four process exits')
PY
