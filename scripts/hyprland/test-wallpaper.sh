#!/bin/bash
# Exercise the real pipeline with isolated caches and command stubs.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
python3 - "$ROOT" <<'PY'
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

root = Path(sys.argv[1])
with tempfile.TemporaryDirectory() as tmp:
    base = Path(tmp)
    config, cache, bins = (base / n for n in ('config', 'cache', 'bin'))
    for path in (config / 'options', config / 'scripts/theming', cache, bins):
        path.mkdir(parents=True, exist_ok=True)
    (config / 'options/mainmonitor').write_text('')
    selected, events = base / 'selected', base / 'events'
    first, second = base / 'first.jpg', base / 'second.jpg'
    first.touch(); second.touch()
    selected.write_text(str(first))
    events.write_text('')
    def executable(path, text):
        path.write_text('#!/bin/bash\nset -eu\n' + text)
        path.chmod(0o755)
    executable(bins / 'awww', 'printf ": DP-1: image: %s\\n" "$(cat "$FIXTURE/selected")"\n')
    # The generator stages both palette files; the driver logs publication.
    executable(config / 'scripts/theming/generate-palette.sh', '''
img=$1
stage=$2
mkdir "$FIXTURE/busy" || { echo overlap >> "$FIXTURE/events"; exit 1; }
trap 'rmdir "$FIXTURE/busy"' EXIT
echo "start $img" >> "$FIXTURE/events"
/usr/bin/sleep 0.2
[ "${FAIL_WAL:-0}" = 0 ] || { echo 'generate-palette: matugen failed' >&2; exit 1; }
mkdir -p "$stage"
printf '%s\\n' "$img" > "$stage/colors"
printf '%s\\n' "$img" > "$stage/roles"
echo "end $img" >> "$FIXTURE/events"
''')
    executable(bins / 'notify-send', 'printf "%s\\n" "$*" >> "$FIXTURE/notices"\n')
    driver = config / 'scripts/theming/apply-wal.sh'
    apply_stub = '''
echo "apply $(cat "$XDG_CACHE_HOME/wal/colors")" >> "$FIXTURE/events"
cmp -s "$XDG_CACHE_HOME/wal/colors" "$XDG_CACHE_HOME/wal/roles"
exit "${FAIL_APPLY:-0}"
'''
    executable(driver, apply_stub)
    env = dict(os.environ, HOME=str(base), XDG_CONFIG_HOME=str(config), XDG_CACHE_HOME=str(cache),
               PATH=str(bins) + ':' + os.environ['PATH'], FIXTURE=str(base))
    command = ['bash', str(root / 'scripts/hyprland/wall.sh')]
    def run(**extra):
        return subprocess.run(command, env=dict(env, **extra), capture_output=True, timeout=60)
    def until(ready):
        deadline = time.monotonic() + 60
        while not ready():
            assert time.monotonic() < deadline
            time.sleep(.01)
    result = run(FAIL_WAL='1')
    assert result.returncode == 1
    assert 'generate-palette: matugen failed' in result.stderr.decode(), result.stderr
    assert not (cache / 'current_wallpaper').exists()
    assert not (cache / 'wal/colors').exists()
    assert not (cache / 'wal/roles').exists()
    assert 'apply' not in events.read_text()
    assert 'Could not generate colors from first.jpg' in (base / 'notices').read_text()
    assert len((base / 'notices').read_text().splitlines()) == 1, 'a failure posts its one notification'
    print('ok: generation failure does not publish state, reload, or announce success')
    (base / 'notices').write_text('')
    assert run(FAIL_APPLY='1').returncode == 1
    assert 'some components failed' in (base / 'notices').read_text()
    assert len((base / 'notices').read_text().splitlines()) == 1, 'a partial failure posts its one notification'
    print('ok: partial component failure reaches the caller and notification')
    # A failed replacement preserves the published pair and wallpaper state.
    before = {name: (cache / 'wal' / name).read_bytes()
              for name in ('colors', 'roles', 'rofi-wallpaper.rasi')}
    events.write_text('')
    selected.write_text(str(second))
    assert run(FAIL_WAL='1').returncode == 1
    assert all((cache / 'wal' / name).read_bytes() == data for name, data in before.items())
    assert (cache / 'current_wallpaper').resolve() == first
    assert events.read_text().splitlines() == [f'start {second}']
    selected.write_text(str(first))
    print('ok: failed generation preserves existing colors, roles, and wallpaper state')
    # Force the second rename to fail after the new roles have been published.
    colors = cache / 'wal/colors'
    colors.unlink()
    colors.mkdir()
    (colors / 'sentinel').write_text('keep this directory')
    selected.write_text(str(second))
    events.write_text(''); (base / 'notices').write_text('')
    result = run()
    assert result.returncode == 1
    assert 'Wallpaper theme failed' in (base / 'notices').read_text()
    assert 'Could not apply the colors from second.jpg' in (base / 'notices').read_text()
    assert (cache / 'wal/roles').read_bytes() == before['roles']
    assert (colors / 'sentinel').read_text() == 'keep this directory'
    assert (cache / 'current_wallpaper').resolve() == first
    assert (cache / 'wal/rofi-wallpaper.rasi').read_bytes() == before['rofi-wallpaper.rasi']
    assert 'apply' not in events.read_text()
    assert not (cache / 'wal/next/roles.before').exists()
    (colors / 'sentinel').unlink()
    colors.rmdir()
    colors.write_bytes(before['colors'])
    selected.write_text(str(first))
    print('ok: failed colors rename restores roles, preserves wallpaper state, and removes publication staging')
    executable(driver, '''
echo "apply $(cat "$XDG_CACHE_HOME/wal/colors")" >> "$FIXTURE/events"
[ ! -e /proc/$$/fd/9 ] || { echo 'driver inherited fd 9' >&2; exit 1; }
printf '%s\\n' 'component diagnostic' 'apply-wal: spicetify/apply_wal_colors.sh failed' \\
    'another diagnostic' 'apply-wal: swaync/apply_wal_colors.sh failed' \\
    'apply-wal: 2 component(s) failed' >&2
exit 1
''')
    (base / 'notices').write_text('')
    result = run()
    assert result.returncode == 1
    message = 'Colors were generated, but these components failed to update: spicetify, swaync.'
    assert message in (base / 'notices').read_text()
    expected = ('component diagnostic\napply-wal: spicetify/apply_wal_colors.sh failed\n'
                'another diagnostic\napply-wal: swaync/apply_wal_colors.sh failed\n'
                'apply-wal: 2 component(s) failed\n')
    assert result.stderr.decode() == expected + f'wallpaper: {message}\n', result.stderr
    assert not list((cache / 'wal').glob('apply-errors.*'))
    print('ok: failure toast names components, preserves ordered stderr, closes fd 9, and removes capture')
    executable(driver, apply_stub)
    events.write_text('')
    one = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    until(lambda: 'start' in events.read_text())
    selected.write_text(str(second))
    two = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    for process in (one, two):
        process.communicate(timeout=60)
        assert process.returncode == 0
    lines = events.read_text().splitlines()
    assert lines == [f'start {first}', f'end {first}', f'apply {first}',
                     f'start {second}', f'end {second}', f'apply {second}'], lines
    assert (cache / 'current_wallpaper').resolve() == second
    assert (cache / 'wal/colors').read_text() == (cache / 'wal/roles').read_text() == f'{second}\n'
    assert not (cache / 'wal/next/roles.before').exists()
    print('ok: overlapping changes serialize and the latest wallpaper wins')
    # Waypaper drives a 10 s awww transition: the palette is staged at once and
    # published 60% of the way through it. The wait itself is a stub that logs
    # when it began and for how long, and ends when the test says so: nothing
    # here depends on how fast this machine is.
    executable(bins / 'sleep', '''
echo "$(date +%s%N) $1" >> "$FIXTURE/waits"
for ((i = 0; i < 1200; i++)); do [ -e "$FIXTURE/go" ] && exit 0; /usr/bin/sleep .05; done
exit 1
''')
    go, waits = base / 'go', base / 'waits'
    (config / 'waypaper').mkdir()
    ini = config / 'waypaper/config.ini'
    def waypaper(kind, duration):
        ini.write_text(f'[Settings]\nbackend = awww\nswww_transition_type = {kind}\n'
                       f'swww_transition_duration = {duration}\n')
    def waited():
        """(start, end) of every wait so far, in nanoseconds; an end may lose 1 ms to rounding."""
        lines = waits.read_text().splitlines() if waits.exists() else []
        return [(int(at), int(at) + round(float(s) * 1e9) + 1_000_000) for at, s in map(str.split, lines)]
    delay = 6_000_000_000
    waypaper('wipe', 10)
    events.write_text('')
    began = time.time_ns()
    one = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    until(waited)
    assert events.read_text().splitlines() == [f'start {second}', f'end {second}'], events.read_text()
    go.touch()
    one.communicate(timeout=60)
    assert one.returncode == 0
    (start, end), = waited()
    assert began + delay <= end <= start + delay + 1_000_000, (began, start, end)
    assert events.read_text().splitlines()[-1:] == [f'apply {second}']
    print('ok: the palette is staged at once and published part-way through the transition')
    # A change during the wait is staged in turn, and its own transition is
    # waited out (Waypaper saves its config as each transition starts).
    events.write_text(''); waits.unlink(); go.unlink()
    selected.write_text(str(first))
    one = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    until(waited)
    selected.write_text(str(second))
    # File times come from a clock that ticks every few milliseconds.
    changed = time.time_ns() - 20_000_000
    waypaper('wipe', 10)
    go.touch()
    one.communicate(timeout=60)
    assert one.returncode == 0
    lines = events.read_text().splitlines()
    assert lines == [f'start {first}', f'end {first}', f'start {second}', f'end {second}',
                     f'apply {second}'], lines
    assert len(waited()) == 2 and waited()[1][1] >= changed + delay, (changed, waited())
    print('ok: a wallpaper replaced during the wait is not published; the new one is, on its own schedule')
    for kind in ('none', 'simple'):
        waypaper(kind, 10)
        waits.unlink(missing_ok=True)
        assert run().returncode == 0
        assert not waited(), kind
    (bins / 'sleep').unlink()
    print('ok: an instant or step-driven transition is not waited for')
    # A run queued behind one that already published the same wallpaper stages
    # it, finds it published, and repeats no reload or notification.
    events.write_text(''); (base / 'notices').write_text('')
    one = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    until(lambda: 'start' in events.read_text())
    two = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    for process in (one, two):
        process.communicate(timeout=60)
        assert process.returncode == 0
    lines = events.read_text().splitlines()
    assert lines == [f'start {second}', f'end {second}', f'apply {second}',
                     f'start {second}', f'end {second}'], lines
    assert (base / 'notices').read_text() == ''
    print('ok: a queued run does not republish what the run before it published')
    print('ok: a successful change posts no notification')
    # Selecting the same wallpaper again, unqueued, still re-applies it.
    events.write_text('')
    assert run().returncode == 0
    assert events.read_text().splitlines()[-1:] == [f'apply {second}']
    print('ok: an unqueued run re-applies the current wallpaper')
    # The real driver attempts later components even if an earlier one fails.
    for name, code in [('a', 1), ('b', 0)]:
        directory = config / name
        directory.mkdir()
        # Each waits for the other, so a driver running them in turn fails; the
        # first reports last and leaves a child holding its output open.
        other = 'b' if name == 'a' else 'a'
        executable(directory / 'apply_wal_colors.sh', f'''touch "$FIXTURE/up-{name}"
for ((i = 0; i < 600; i++)); do [ -e "$FIXTURE/up-{other}" ] && break; sleep .05; done
[ -e "$FIXTURE/up-{other}" ] || exit 1
[ {name} = b ] || {{ sleep .2; sleep 60 & echo $! > "$FIXTURE/child"; }}
echo "{name} out"; echo "{name} err" >&2
exit {code}
''')
    result = subprocess.run(['bash', str(root / 'scripts/theming/apply-wal.sh')], env=env, capture_output=True)
    assert result.returncode == 1
    # Still there, so the driver did not wait for it.
    os.kill(int((base / 'child').read_text()), signal.SIGTERM)
    assert result.stdout == b'a out\nb out\n', result.stdout
    assert result.stderr == (b'a err\napply-wal: a/apply_wal_colors.sh failed\nb err\n'
                             b'apply-wal: 1 component(s) failed\n'), result.stderr
    print('ok: driver runs all components at once, reports them in order and preserves failure status')
PY
