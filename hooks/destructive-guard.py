#!/usr/bin/env python3
"""PreToolUse guard for Bash: asks before destructive commands, denies catastrophic ones.

Reads the Claude Code hook payload on stdin. Prints a permissionDecision of
"ask" or "deny" for risky commands; prints nothing (allow normal flow) otherwise.
Fails open: any internal error lets the command through to the normal permission flow.
"""
import json
import os
import re
import shlex
import subprocess
import sys

HOME = os.path.expanduser("~")

PROTECTED_EXACT = {
    "/", "/*", "~", "~/", "~/*", "$HOME", "${HOME}", "$HOME/", "$HOME/*", HOME, HOME + "/", HOME + "/*",
    "/Users", "/System", "/Library", "/Applications", "/usr", "/etc", "/bin", "/sbin",
    "/var", "/private", "/opt", "/Volumes", ".", "./", "..", "../", "*",
}
PROTECTED_PREFIXES = [
    os.path.join(HOME, d) for d in (".ssh", ".gnupg", ".claude", ".aws", ".config")
] + ["~/.ssh", "~/.gnupg", "~/.claude", "~/.aws", "~/.config", "$HOME/.ssh", "$HOME/.claude"]

SCRATCH_PREFIXES = ("/tmp/", "/var/tmp/", "/private/tmp/", "/private/var/folders/", "/var/folders/")
SCRATCH_NAMES = {
    "node_modules", "dist", "build", ".next", ".nuxt", ".turbo", ".venv", "venv", "__pycache__",
    ".pytest_cache", ".mypy_cache", ".ruff_cache", "coverage", ".cache", ".parcel-cache", "out",
    "target", ".svelte-kit", ".expo", "tmp",
}

SQL_PATTERNS = [
    (re.compile(r"\bdrop\s+(table|database|schema)\b", re.I), "SQL DROP"),
    (re.compile(r"\btruncate\s+(table\s+)?\w", re.I), "SQL TRUNCATE"),
    (re.compile(r"\bdelete\s+from\s+[\w.\"`]+\s*(;|\"|'|$)", re.I), "SQL DELETE without WHERE"),
]

ASK_COMMAND_PATTERNS = [
    (re.compile(r"\bprisma\s+migrate\s+reset\b"), "database reset (prisma migrate reset)"),
    (re.compile(r"\bsupabase\s+db\s+reset\b"), "database reset (supabase db reset)"),
    (re.compile(r"(^|\s)dropdb\b"), "dropdb"),
    (re.compile(r"\bflushall\b|\bflushdb\b", re.I), "Redis flush"),
    (re.compile(r"\bterraform\s+(destroy|apply\s+.*-destroy)\b"), "terraform destroy"),
    (re.compile(r"\bkubectl\s+delete\b"), "kubectl delete"),
    (re.compile(r"\bdocker\s+(system|volume|image|container)\s+prune\b"), "docker prune"),
    (re.compile(r"\bdocker\s+(rm|rmi)\s+.*(-f|--force)\b"), "docker force remove"),
    (re.compile(r"\bdocker\s+volume\s+rm\b"), "docker volume rm"),
    (re.compile(r"\baws\s+\S+\s+(delete|rm|rb|terminate)[\w-]*"), "AWS delete"),
    (re.compile(r"\bgcloud\s+.*\bdelete\b"), "gcloud delete"),
    (re.compile(r"\baz\s+.*\bdelete\b"), "Azure delete"),
    (re.compile(r"\bvercel\s+(rm|remove)\b"), "vercel remove"),
]

DENY_COMMAND_PATTERNS = [
    (re.compile(r"\bdd\b.*\bof=/dev/(disk|sd|nvme|rdisk)"), "raw disk write (dd)"),
    (re.compile(r"(^|\s)mkfs(\.\w+)?\b"), "filesystem format (mkfs)"),
    (re.compile(r"\bdiskutil\s+(erase\w*|zeroDisk|randomDisk|secureErase|partitionDisk)\b"), "disk erase (diskutil)"),
]

WRAPPERS = {"sudo", "doas", "command", "builtin", "exec", "nohup", "time", "nice", "env", "xargs"}


def emit(decision, reason):
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": f"destructive-guard: {reason}",
        }
    }))
    sys.exit(0)


def split_segments(cmd):
    """Split a shell string on ; && || | and newlines, outside quotes."""
    segs, buf, quote, i = [], [], None, 0
    while i < len(cmd):
        c = cmd[i]
        if quote:
            buf.append(c)
            if c == "\\" and quote == '"' and i + 1 < len(cmd):
                buf.append(cmd[i + 1]); i += 1
            elif c == quote:
                quote = None
        elif c in ("'", '"'):
            quote = c; buf.append(c)
        elif c == "\\" and i + 1 < len(cmd):
            buf.append(c); buf.append(cmd[i + 1]); i += 1
        elif c in ";|\n&":
            if c == "&" and not (i + 1 < len(cmd) and cmd[i + 1] == "&"):
                buf.append(c)  # background & or redirection like 2>&1
            else:
                segs.append("".join(buf)); buf = []
                if i + 1 < len(cmd) and cmd[i + 1] in "|&":
                    i += 1
        else:
            buf.append(c)
        i += 1
    segs.append("".join(buf))
    return [s.strip() for s in segs if s.strip()]


def tokens_of(seg):
    try:
        toks = shlex.split(seg, comments=False)
    except ValueError:
        toks = seg.split()
    # strip leading VAR=value assignments and wrapper commands
    while toks:
        t = toks[0]
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", t):
            toks = toks[1:]
        elif os.path.basename(t) in WRAPPERS:
            toks = toks[1:]
            while toks and toks[0].startswith("-"):
                toks = toks[1:]
        else:
            break
    return toks


def default_branches(cwd):
    names = {"main", "master"}
    try:
        out = subprocess.run(
            ["git", "-C", cwd or ".", "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD"],
            capture_output=True, text=True, timeout=2,
        ).stdout.strip()
        if out:
            names.add(out.split("/", 1)[-1])
    except Exception:
        pass
    return names


def norm(path, cwd):
    p = path.replace("${HOME}", HOME).replace("$HOME", HOME)
    if p.startswith("~"):
        p = HOME + p[1:]
    if not os.path.isabs(p):
        p = os.path.join(cwd or os.getcwd(), p)
    return os.path.normpath(p)


def is_scratch(path, cwd):
    if ".." in path.split("/"):
        return False
    if "$(mktemp" in path or path.startswith("$TMPDIR") or path.startswith("${TMPDIR"):
        return True
    full = norm(path, cwd)
    if full.startswith(SCRATCH_PREFIXES) or full.rstrip("/") in ("/tmp", "/private/tmp"):
        return full.rstrip("/") not in ("/tmp", "/private/tmp", "/var/tmp")
    if full.startswith(os.path.join(HOME, ".cache") + "/") or full.startswith(os.path.join(HOME, ".npm") + "/"):
        return True
    return os.path.basename(full.rstrip("/")) in SCRATCH_NAMES


def is_protected(path, cwd):
    if path in PROTECTED_EXACT:
        return True
    full = norm(path, cwd)
    if full in ("/", HOME) or full in {norm(p, cwd) for p in PROTECTED_EXACT if p.startswith("/")}:
        return True
    return any(full == norm(p, cwd) or full.startswith(norm(p, cwd) + "/") for p in PROTECTED_PREFIXES)


def check_rm(toks, cwd):
    flags = [t for t in toks[1:] if t.startswith("-") and t != "--"]
    targets = [t for t in toks[1:] if not t.startswith("-")]
    recursive = any(re.match(r"^-[a-zA-Z]*[rR]", f) or f == "--recursive" for f in flags)
    for t in targets:
        if recursive and is_protected(t, cwd):
            emit("deny", f"recursive delete of protected path '{t}'")
    if recursive:
        unsafe = [t for t in targets if not is_scratch(t, cwd)]
        if unsafe:
            emit("ask", f"recursive delete of {', '.join(unsafe[:3])}")
    else:
        root = os.path.normpath(cwd or os.getcwd())
        outside = [t for t in targets if not is_scratch(t, cwd) and not norm(t, cwd).startswith(root + "/")]
        if outside:
            emit("ask", f"delete outside the working directory: {', '.join(outside[:3])}")


def check_git(toks, cwd):
    args = toks[1:]
    while args and args[0] in ("-C", "-c", "--git-dir", "--work-tree"):
        args = args[2:]
    if not args:
        return
    sub, rest = args[0], args[1:]
    if sub == "push":
        force = any(a in ("-f", "--force") or re.match(r"^-[a-zA-Z]*f", a) for a in rest)
        lease = any(a.startswith("--force-with-lease") or a.startswith("--force-if-includes") for a in rest)
        plus = [a for a in rest if a.startswith("+")]
        refs = [a.lstrip("+").split(":")[-1] for a in rest if not a.startswith("-")][1:]
        protected = default_branches(cwd)
        if (force and not lease) or plus:
            if any(r.replace("refs/heads/", "") in protected for r in refs) or not refs:
                emit("deny", "force-push to the default branch (or to an unnamed ref)")
            emit("ask", "force-push")
        if lease:
            emit("ask", "force-push (with lease)")
        if "--delete" in rest or "-d" in rest or any(a.startswith(":") and len(a) > 1 for a in rest):
            emit("ask", "remote branch delete")
        if "--mirror" in rest:
            emit("ask", "git push --mirror")
    elif sub == "reset" and "--hard" in rest:
        emit("ask", "git reset --hard discards uncommitted work")
    elif sub == "clean" and any(re.match(r"^-[a-zA-Z]*f", a) or a == "--force" for a in rest):
        emit("ask", "git clean -f deletes untracked files")
    elif sub == "checkout" and ("-f" in rest or "--force" in rest or "--" in rest or "." in rest):
        emit("ask", "git checkout that overwrites working-tree changes")
    elif sub == "restore" and "--staged" not in rest:
        emit("ask", "git restore discards working-tree changes")
    elif sub == "stash" and rest and rest[0] in ("drop", "clear"):
        emit("ask", f"git stash {rest[0]}")
    elif sub == "branch" and any(a in ("-D",) or (a.startswith("-") and "D" in a and not a.startswith("--")) for a in rest):
        emit("ask", "git branch -D deletes an unmerged branch")
    elif sub == "worktree" and rest[:1] == ["remove"] and ("--force" in rest or "-f" in rest):
        emit("ask", "git worktree remove --force")
    elif sub in ("filter-branch", "filter-repo"):
        emit("ask", "history rewrite")
    elif sub == "reflog" and rest[:1] == ["expire"]:
        emit("ask", "git reflog expire")
    elif sub == "update-ref" and "-d" in rest:
        emit("ask", "git update-ref -d")


def check_find(toks):
    if "-delete" in toks:
        emit("ask", "find -delete")
    for i, t in enumerate(toks):
        if t in ("-exec", "-execdir", "-ok") and i + 1 < len(toks) and os.path.basename(toks[i + 1]) in ("rm", "shred", "unlink"):
            emit("ask", "find -exec rm")


def check_segment(seg, cwd, depth=0):
    for rx, why in DENY_COMMAND_PATTERNS:
        if rx.search(seg):
            emit("deny", why)
    toks = tokens_of(seg)
    if not toks:
        return
    prog = os.path.basename(toks[0])
    if prog in ("bash", "sh", "zsh", "dash") and depth < 3:
        for i, t in enumerate(toks[1:], 1):
            if t == "-c" or (t.startswith("-") and "c" in t and not t.startswith("--")):
                if i + 1 < len(toks):
                    check_command(toks[i + 1], cwd, depth + 1)
                return
    if prog in ("rm", "unlink", "shred", "srm"):
        check_rm(toks, cwd)
    elif prog == "git":
        check_git(toks, cwd)
    elif prog == "find":
        check_find(toks)
    elif prog == "rsync" and any(t.startswith("--delete") for t in toks):
        emit("ask", "rsync --delete")
    for rx, why in SQL_PATTERNS:
        if rx.search(seg):
            emit("ask", why)
    for rx, why in ASK_COMMAND_PATTERNS:
        if rx.search(seg):
            emit("ask", why)


def check_command(cmd, cwd, depth=0):
    for seg in split_segments(cmd):
        check_segment(seg, cwd, depth)


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        sys.exit(0)
    if payload.get("tool_name") != "Bash":
        sys.exit(0)
    cmd = (payload.get("tool_input") or {}).get("command") or ""
    cwd = payload.get("cwd") or os.getcwd()
    try:
        check_command(cmd, cwd)
    except SystemExit:
        raise
    except Exception:
        sys.exit(0)
    sys.exit(0)


if __name__ == "__main__":
    main()
