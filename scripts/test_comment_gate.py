import os
import subprocess
import tempfile
import unittest
from pathlib import Path

from comment_gate import check, comments


class CommentGateTests(unittest.TestCase):
    def test_lexers(self):
        samples = {
            'a.cpp': ('const char *s = "https://x/#a";', '// comment\n'),
            'a.h': ('const char *s = "/* text */";', '/* comment */'),
            'a.ino': ('const char *s = "// text";', '// comment\n'),
            'a.pbxproj': ('{ key = "/* text */"; }', '/* comment */'),
            'a.swift': ('let s = "https://x/#a"', '// comment\n'),
            'a.py': ('s = "https://x/#a"', '# comment\n'),
            'a.yml': ('url: "https://x/#a"', '# comment\n'),
            'a.yaml': ('url: "https://x/#a"', '# comment\n'),
            'a.xml': ('<a>https://x/#a</a>', '<!-- comment -->'),
            'a.plist': ('<a>https://x/#a</a>', '<!-- comment -->'),
            'a.svg': ('<a>https://x/#a</a>', '<!-- comment -->'),
        }
        for path, (string, comment) in samples.items():
            with self.subTest(path=path):
                self.assertEqual(comments(path, string), [])
                self.assertTrue(comments(path, comment))
        self.assertEqual(comments('a.json', '{"url": "https://x/#a"}'), [])
        with self.assertRaises(ValueError):
            comments('a.json', '{"a": 1 // comment\n}')
        self.assertEqual(comments('.gitignore', 'foo#bar\n'), [])
        self.assertTrue(comments('.gitignore', '# comment\n'))
        self.assertTrue(comments('a.py', 'def f():\n    """docstring"""\n'))
        self.assertEqual(comments('a.cpp', '#include <x>\n'), [])
        with self.assertRaises(ValueError):
            comments('a.unknown', 'anything')

    def test_git_changes_and_renames(self):
        original = os.getcwd()
        with tempfile.TemporaryDirectory() as directory:
            os.chdir(directory)
            try:
                def git(*args):
                    return subprocess.check_output(['git', *args], stderr=subprocess.DEVNULL).decode().strip()
                git('init')
                git('config', 'user.email', 'test@example.com')
                git('config', 'user.name', 'Test')
                Path('old.cpp').write_text('// existing\nint x;\n')
                git('add', '.')
                git('commit', '-m', 'base')
                base = git('rev-parse', 'HEAD')
                git('mv', 'old.cpp', 'new.cpp')
                self.assertEqual(check(base), [])
                Path('new.cpp').write_text('int before;\n// existing\nint x;\n')
                self.assertEqual(check(base), [])
                with Path('new.cpp').open('a') as file:
                    file.write('// added\n')
                self.assertTrue(check(base))
                Path('new.cpp').write_text('// existing\nint x;\n')
                Path('generated.swift').write_text('// generated\n')
                self.assertTrue(check(base))
                Path('generated.swift').unlink()
                Path('unknown.xyz').write_text('unknown')
                self.assertTrue(check(base))
            finally:
                os.chdir(original)

    def test_moved_comments_and_docstrings(self):
        original = os.getcwd()
        with tempfile.TemporaryDirectory() as directory:
            os.chdir(directory)
            try:
                def git(*args):
                    return subprocess.check_output(['git', *args], stderr=subprocess.DEVNULL).decode().strip()
                git('init')
                git('config', 'user.email', 'test@example.com')
                git('config', 'user.name', 'Test')
                Path('old.py').write_text('# existing\na = 1\nb = 2\nc = 3\n')
                git('add', '.')
                git('commit', '-m', 'base')
                base = git('rev-parse', 'HEAD')
                git('mv', 'old.py', 'new.py')
                Path('new.py').write_text('a = 1\nb = 2\nc = 3\n# existing\n')
                git('add', '.')
                self.assertTrue(check(base))
                Path('new.py').write_text('a = 1\nb = 2\nc = 3\n')
                self.assertEqual(check(base), [])
                Path('extra.py').write_text('def f():\n    """new\n    documentation\n    """\n')
                self.assertTrue(check(base))
                Path('extra.py').unlink()
                Path('extra.cpp').write_text('int x;\n/* new\ncomment */\n')
                self.assertTrue(check(base))
            finally:
                os.chdir(original)


if __name__ == '__main__':
    unittest.main()
