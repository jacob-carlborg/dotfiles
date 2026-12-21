#!/usr/bin/env python3
"""PreToolUse hook: block `<tool> install`, and bare `<tool>`, which also
installs, and point Claude at the wrapper that handles authentication. Exit 2
sends stderr to the model.

Usage: require-install-wrapper.py <tool> <wrapper> [<tool> <wrapper>...]
  e.g. require-install-wrapper.py bundle bundle-install yarn yarn-install

This guards against accidental use: `sh -c`, command substitution inside
quotes, aliases and scripts all get around it.
"""

import json
import os
import re
import sys

from shell_commands import simple_commands, without_here_documents, words

PREFIXES = set("command env exec sudo time { ! if then else do while until".split())
ASSIGNMENT = re.compile(r"[A-Za-z_]\w*=")
OPTION = re.compile(r"-|_.*_$")
HELP = {"--help", "-h"}


def without_prefixes(command):
    for index, word in enumerate(command):
        if word not in PREFIXES and not ASSIGNMENT.match(word):
            return command[index:]
    return []


def installs(args):
    subcommands = [arg for arg in args if not OPTION.match(arg)]
    asks_for_help = not HELP.isdisjoint(args)
    return not args or (subcommands[:1] in (["install"], ["i"]) and not asks_for_help)


def installing_tools(command_line):
    commands = simple_commands(words(without_here_documents(command_line)))
    for command in filter(None, map(without_prefixes, commands)):
        if installs(command[1:]):
            yield os.path.basename(command[0])


def main(wrappers):
    command_line = json.load(sys.stdin).get("tool_input", {}).get("command", "")
    for tool in installing_tools(command_line):
        if tool in wrappers:
            print(
                f"Don't run `{tool} install`. Run `{wrappers[tool]}` instead, "
                "which handles authentication.",
                file=sys.stderr,
            )
            return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(dict(zip(sys.argv[1::2], sys.argv[2::2]))))
    except ValueError:
        sys.exit(0)
