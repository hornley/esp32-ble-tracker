import ast
import difflib
import json
import subprocess
import sys
from pathlib import Path

from pygments import lex
from pygments.lexers import CppLexer, JsonLexer, PythonLexer, SwiftLexer, XmlLexer, YamlLexer
from pygments.token import Comment, Error


LEXERS = {
    '.cpp': CppLexer, '.h': CppLexer, '.ino': CppLexer, '.pbxproj': CppLexer,
    '.swift': SwiftLexer, '.py': PythonLexer, '.yml': YamlLexer, '.yaml': YamlLexer,
    '.xml': XmlLexer, '.plist': XmlLexer, '.svg': XmlLexer, '.json': JsonLexer,
}


def comments(path, source):
    if path == '.gitignore':
        return [(number, number) for number, line in enumerate(source.splitlines(), 1) if line.startswith('#')]
    suffix = Path(path).suffix.lower()
    if suffix not in LEXERS:
        raise ValueError(f'unsupported file type: {path}')
    if suffix == '.json':
        json.loads(source)
    found = []
    in_comment = False
    line = 1
    for kind, value in lex(source, LEXERS[suffix](stripnl=False, ensurenl=False)):
        if kind in Error and not (suffix == '.swift' and value in {'$', '\\'}):
            raise ValueError(f'cannot tokenize {path}: {value!r}')
        is_comment = kind in Comment and kind not in Comment.Preproc and kind not in Comment.PreprocFile
        if is_comment:
            end = line + value.count('\n') - value.endswith('\n')
            if in_comment:
                found[-1] = (found[-1][0], max(found[-1][1], end))
            else:
                found.append((line, end))
        in_comment = is_comment
        line += value.count('\n')
    if suffix == '.py':
        tree = ast.parse(source, filename=path)
        for node in ast.walk(tree):
            if isinstance(node, (ast.Module, ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
                if node.body and isinstance(node.body[0], ast.Expr):
                    value = node.body[0].value
                    if isinstance(value, ast.Constant) and isinstance(value.value, str):
                        found.append((value.lineno, value.end_lineno))
    return found


def ignored(path):
    return path.endswith('.md') or Path(path).suffix.lower() in {'.png', '.jpg', '.jpeg', '.gif', '.ico'}


def git(*args):
    return subprocess.check_output(['git', *args])


def check(base):
    git('rev-parse', '--verify', f'{base}^{{commit}}')
    entries = git('diff', '--name-status', '-z', '--find-renames', base, '--').decode().split('\0')
    changes = {}
    i = 0
    while i < len(entries) - 1:
        status = entries[i]
        old = entries[i + 1]
        i += 2
        if status.startswith(('R', 'C')):
            path = entries[i]
            i += 1
            changes[path] = old
        elif not status.startswith('D'):
            changes[old] = None if status.startswith('A') else old
    for path in git('ls-files', '--others', '--exclude-standard', '-z').decode().split('\0'):
        if path:
            changes[path] = None
    failures = []
    for path, old in changes.items():
        if ignored(path):
            continue
        try:
            current = Path(path).read_text(encoding='utf-8')
            previous = git('show', f'{base}:{old}').decode('utf-8') if old else ''
            added_lines = set()
            matcher = difflib.SequenceMatcher(None, previous.splitlines(keepends=True), current.splitlines(keepends=True), autojunk=False)
            for tag, _, _, start, end in matcher.get_opcodes():
                if tag in {'insert', 'replace'}:
                    added_lines.update(range(start + 1, end + 1))
            added = [span for span in comments(path, current) if any(line in added_lines for line in range(span[0], span[1] + 1))]
            if added:
                failures.append(f'{path}: {len(added)} new comment or docstring(s)')
        except (ValueError, SyntaxError, UnicodeError, OSError, subprocess.CalledProcessError) as error:
            failures.append(f'{path}: {error}')
    return failures


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('usage: python scripts/comment_gate.py BASE')
    try:
        failures = check(sys.argv[1])
    except subprocess.CalledProcessError:
        sys.exit('Cannot read base commit or Git changes')
    if failures:
        sys.exit('\n'.join(failures))
    print('No new code comments or docstrings')
