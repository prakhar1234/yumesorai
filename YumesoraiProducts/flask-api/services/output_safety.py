"""Remove secrets from generated projects before they leave the server.

The AI often writes real-looking credentials into configuration files
(``spring.datasource.password=emppass``) or hides them as placeholder defaults
(``${DB_PASSWORD:payroll_pass}``). This rule-based pass, applied to every result
(new and cached), replaces them with environment-variable placeholders such as
``${DB_PASSWORD}``. It only touches configuration files of the generated project,
never Java code, and needs no AI call.
"""
from __future__ import annotations

import re

# File separators used in generated output: "// === FILE: path ===" (current) and "// FILE: path" (older)
_SEPARATOR = re.compile(r"^// (?:=== )?FILE: (.+?)(?: ===)?[ \t]*$", re.MULTILINE)
_CONFIG_FILE = re.compile(r"\.(?:properties|ya?ml|env)$", re.IGNORECASE)

# "key = value" / "key: value" lines; the key's last segment decides whether it is a secret
_SETTING = re.compile(r"^(?P<indent>[ \t]*)(?P<key>[\w.\-]+)(?P<sep>[ \t]*[:=][ \t]*)(?P<value>\S.*?)[ \t]*$")
_SECRET_NAME = re.compile(
    r"^(?:password|passwd|pwd|username|user-name|user|"
    r"[\w-]*secret[\w-]*|[\w-]*api[-_]?key|[\w-]*access[-_]?key|[\w-]*private[-_]?key|[\w-]*token)$",
    re.IGNORECASE,
)
_PLACEHOLDER = re.compile(r"^\$\{(?P<name>[^}:]+)(?::(?P<default>[^}]*))?\}$")
# Credentials inside a JDBC URL: ...?user=x&password=y
_URL_CREDENTIAL = re.compile(r"(?i)([?&;])(?:user|username|password)=[^&;\s]*")


def _env_name(last_segment: str) -> str:
    name = last_segment.lower()
    if name in ("username", "user-name", "user"):
        return "DB_USERNAME"
    if name in ("password", "passwd", "pwd"):
        return "DB_PASSWORD"
    return re.sub(r"[^A-Za-z0-9]+", "_", last_segment).strip("_").upper()


def sanitize_config_text(text: str) -> tuple[str, int]:
    """Replace secret values in one configuration file. Returns (text, replacements)."""
    count = 0
    out = []
    for line in text.split("\n"):
        stripped = line.lstrip()
        if stripped.startswith(("#", "!")):
            out.append(line)
            continue
        m = _SETTING.match(line.rstrip("\r"))
        if m:
            key, value = m.group("key"), m.group("value")
            last = key.split(".")[-1]
            if _SECRET_NAME.match(last) and value not in ('""', "''"):
                ph = _PLACEHOLDER.match(value)
                if ph and not ph.group("default"):
                    pass  # already a plain placeholder
                else:
                    name = ph.group("name") if ph else _env_name(last)
                    cr = "\r" if line.endswith("\r") else ""
                    line = f"{m.group('indent')}{key}{m.group('sep')}${{{name}}}{cr}"
                    count += 1
        if "jdbc:" in line:
            line, n = _URL_CREDENTIAL.subn(lambda mm: mm.group(1) if mm.group(1) == "?" else "", line)
            line = line.replace("?&", "?")
            count += n
        out.append(line)
    return "\n".join(out), count


def sanitize_generated_source(source: str) -> tuple[str, int]:
    """Sanitize the configuration files inside a generated multi-file project."""
    if not source:
        return source, 0
    matches = list(_SEPARATOR.finditer(source))
    if not matches:
        return source, 0
    parts = [source[:matches[0].start()]]
    total = 0
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(source)
        header, body = source[m.start():m.end()], source[m.end():end]
        if _CONFIG_FILE.search(m.group(1).strip()):
            body, n = sanitize_config_text(body)
            total += n
        parts.append(header + body)
    return "".join(parts), total
