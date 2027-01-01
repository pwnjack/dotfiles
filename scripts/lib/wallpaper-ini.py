#!/usr/bin/env python3
"""Change one wallpaper setting: wallpaper-ini.py folder|wallpaper VALUE

The only writer of ~/.config/waypaper/config.ini, which is named for the
program that used to own it. The name and the format stayed, so the picture
folder and the saved wallpaper survive an update, and a return to a version
that still runs Waypaper. Every other line is kept. The file is replaced in one
step behind its symlink, so a reader never sees half of it.
"""
import os
from pathlib import Path
import re
import sys
import tempfile


def fail(message):
    print(message, file=sys.stderr)
    sys.exit(1)


if len(sys.argv) != 3 or sys.argv[1] not in ('folder', 'wallpaper'):
    print('Usage: wallpaper-ini.py folder|wallpaper VALUE', file=sys.stderr)
    sys.exit(2)
key, value = sys.argv[1:]
if re.search(r'[\r\n]', value):
    fail('A path with a line break is not supported.')
if key == 'folder':
    value = value.rstrip('/') or value[:1]
    path = Path(value).expanduser()
    if not path.is_absolute():
        fail('Enter the whole path, starting with / or ~/')
    if not path.is_dir() or not os.access(path, os.R_OK | os.X_OK):
        fail(f'There is no readable folder {value}')

home = Path.home()
config = Path(os.environ.get('XDG_CONFIG_HOME') or home / '.config')
# A link whose target is gone is written through too.
target = Path(os.path.realpath(config / 'waypaper/config.ini'))
try:
    lines = target.read_text(errors='surrogateescape').splitlines()
except FileNotFoundError:
    template = config / 'waypaper/config.ini.template'
    lines = template.read_text().splitlines() if template.is_file() else ['[Settings]']


def put(lines, key, value):
    """Replace KEY in [Settings], with any indented lines that continue it."""
    out, section, skipping, done = [], '', False, False
    for line in lines:
        if skipping and line[:1] in (' ', '\t') and line.strip():
            continue
        skipping = False
        header = re.match(r'\[(.+)\]', line)
        if header:
            if section == 'Settings' and not done:
                out.append(f'{key} = {value}')
                done = True
            section = header[1]
        elif section == 'Settings' and re.match(re.escape(key) + r'\s*[=:]', line, re.I):
            skipping = True
            if not done:
                out.append(f'{key} = {value}')
                done = True
            continue
        out.append(line)
    if not done:
        if section != 'Settings':
            out.append('[Settings]')
        out.append(f'{key} = {value}')
    return out


lines = put(lines, key, value)
if key == 'wallpaper':
    # One picture on every monitor; an older per-monitor list would outlive it.
    lines = put(lines, 'monitors', 'All')
try:
    target.parent.mkdir(parents=True, exist_ok=True)
    handle, temporary = tempfile.mkstemp(dir=target.parent, prefix='.wallpaper-ini.')
    try:
        with os.fdopen(handle, 'w', errors='surrogateescape') as stream:
            stream.write('\n'.join(lines) + '\n')
        os.chmod(temporary, 0o644)
        os.replace(temporary, target)
    except BaseException:
        os.unlink(temporary)
        raise
except OSError as error:
    fail(f'Cannot save {target}: {error.strerror}')
