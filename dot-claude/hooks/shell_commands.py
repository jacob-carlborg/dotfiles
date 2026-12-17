"""Splits a Bash command line into its simple commands, each a list of words.

Quoted text is one word. The words of a comment are kept, so a `#` never hides
the lines after it.
"""

import re
import shlex

SEPARATORS = ";&|()\n"
HERE_DOCUMENT = re.compile(r"(?<!<)<<(-?)[ \t]*(['\"]?)([A-Za-z_]\w*)\2")


def words(command):
    lexer = shlex.shlex(command, posix=True, punctuation_chars=SEPARATORS)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    try:
        return list(lexer)
    except ValueError:
        return words_despite_unbalanced_quotes(command)


def words_despite_unbalanced_quotes(command):
    return [w.strip("'\"") for w in re.findall(r"[^\s;&|()]+|[;&|()\n]+", command)]


def simple_commands(tokens):
    current = []
    for token in tokens:
        if set(token) <= set(SEPARATORS):
            yield current
            current = []
        else:
            current.append(token)
    yield current


def without_here_documents(command):
    lines = iter(command.split("\n"))
    kept = []
    for line in lines:
        kept.append(line)
        for dash, _quote, delimiter in HERE_DOCUMENT.findall(line):
            skip_here_document(lines, delimiter, indented=bool(dash))
    return "\n".join(kept)


def skip_here_document(lines, delimiter, indented):
    for line in lines:
        if (line.lstrip("\t") if indented else line) == delimiter:
            return
