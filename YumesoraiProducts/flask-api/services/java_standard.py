"""Apply the Yumesorai Java standard to a generated Spring Boot project.

Every Java project Transformer returns gets, instead of whatever build setup the
AI wrote:
- ``pom.xml``: a fixed build file whose parent is the standard
  (``java_standard/parent/pom.xml``: pinned versions and quality gates), with the
  standard dependency set, the driver for the chosen database, and any extra
  library the AI asked for that is on the approved list;
- ``yumesorai-java-parent/pom.xml``: the standard itself, so the project builds
  on its own (the child points to it with ``relativePath``);
- ``yumesorai-java-parent/spotbugs-exclude.xml`` and ``pmd-ruleset.xml``: the
  standard's SpotBugs exclusions (each with its reason) and PMD rules;
- ``.mvn/jvm.config``: JVM flags Error Prone needs on Java 21;
- structured JSON logging in ``application.properties``;
- ``ArchitectureTest.java``: layering, constructor injection, BigDecimal money,
  Jakarta-only rules (ArchUnit).

Packages are named from the repository (``com.<owner>.<repo>.<program>``) instead
of ``com.example``. Everything here is rule-based: no AI calls.
"""
from __future__ import annotations

import os
import re

STANDARD_VERSION = "1.0.0"
PARENT_GROUP = "com.yumesorai.standard"
PARENT_ARTIFACT = "yumesorai-java-parent"
PARENT_PATH = "yumesorai-java-parent/pom.xml"

_DIR = os.path.join(os.path.dirname(__file__), "..", "java_standard")
_SEPARATOR = re.compile(r"^// (?:=== )?FILE: (.+?)(?: ===)?[ \t]*$", re.MULTILINE)

SPRING = "org.springframework.boot"
# Always in the project
_BASE = [(SPRING, "spring-boot-starter-webmvc", None), (SPRING, "spring-boot-starter-validation", None)]
_JPA = [(SPRING, "spring-boot-starter-data-jpa", None)]
_TESTS = [(SPRING, "spring-boot-starter-test", "test"), (SPRING, "spring-boot-starter-webmvc-test", "test"),
          ("com.tngtech.archunit", "archunit-junit5", "test")]
_JPA_TESTS = [(SPRING, "spring-boot-starter-data-jpa-test", "test"), ("com.h2database", "h2", "test")]
_DRIVERS = {
    "postgresql": ("org.postgresql", "postgresql", "runtime"),
    "oracle": ("com.oracle.database.jdbc", "ojdbc11", "runtime"),
    "mssql": ("com.microsoft.sqlserver", "mssql-jdbc", "runtime"),
    "dynamodb": ("software.amazon.awssdk", "dynamodb-enhanced", None),
}
# Extra libraries the AI may ask for (versions come from Spring Boot's or the standard's BOMs)
_ALLOWED_EXTRAS = {
    "spring-boot-starter-batch": (SPRING, None),
    "spring-boot-starter-jdbc": (SPRING, None),
    "spring-boot-starter-actuator": (SPRING, None),
    "spring-boot-starter-security": (SPRING, None),
    "spring-boot-starter-mail": (SPRING, None),
    "spring-boot-starter-cache": (SPRING, None),
    "spring-security-crypto": ("org.springframework.security", None),
    "flyway-core": ("org.flywaydb", None),
    "flyway-database-postgresql": ("org.flywaydb", None),
    "flyway-database-oracle": ("org.flywaydb", None),
    "flyway-sqlserver": ("org.flywaydb", None),
    "spring-batch-test": ("org.springframework.batch", "test"),
    "commons-lang3": ("org.apache.commons", None),
}
# Names the AI uses for things the standard already provides
_PROVIDED = {"spring-boot-starter-web", "spring-boot-starter-webmvc", "spring-boot-starter-data-jpa",
             "spring-boot-starter-validation", "spring-boot-starter-test", "spring-boot-maven-plugin",
             "postgresql", "ojdbc11", "ojdbc8", "mssql-jdbc", "h2", "dynamodb-enhanced", "dynamodb",
             "spring-boot-starter-parent", "junit-jupiter", "mockito-core", "assertj-core"}


# Spring Boot 4 / Jackson 3 moved these classes to new packages (same class names).
# Models often still write the Boot 3 names. Checked against the Boot 4.1.3 jars.
_BT = "org.springframework.boot.test.autoconfigure."
_MOVED_PACKAGES = [
    (_BT + "web.servlet.WebMvcTest", "org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest"),
    (_BT + "web.servlet.AutoConfigureMockMvc", "org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc"),
    (_BT + "orm.jpa.DataJpaTest", "org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest"),
    (_BT + "orm.jpa.TestEntityManager", "org.springframework.boot.jpa.test.autoconfigure.TestEntityManager"),
    (_BT + "jdbc.AutoConfigureTestDatabase", "org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase"),
    ("com.fasterxml.jackson.databind.", "tools.jackson.databind."),
]

# Jackson 3 moved the date-time and enum on/off features out of SerializationFeature and
# DeserializationFeature, and Spring Boot 4 configures them under spring.jackson.datatype.*
# (checked against jackson-databind 3.1.8 and spring-boot-jackson 4.1.3's configuration
# metadata). A Boot 3 key such as spring.jackson.serialization.write-dates-as-timestamps no
# longer binds and stops the application, and every web test, from starting.
_DATE_TIME_FEATURES = {
    "ADJUST_DATES_TO_CONTEXT_TIME_ZONE", "ALWAYS_ALLOW_STRINGIFIED_DATE_TIMESTAMPS",
    "NORMALIZE_DESERIALIZED_ZONE_ID", "ONE_BASED_MONTHS", "READ_DATE_TIMESTAMPS_AS_NANOSECONDS",
    "TRUNCATE_TO_MSECS_ON_READ", "TRUNCATE_TO_MSECS_ON_WRITE", "USE_TIME_ZONE_FOR_LENIENT_DATE_PARSING",
    "WRITE_DATES_AS_TIMESTAMPS", "WRITE_DATE_KEYS_AS_TIMESTAMPS", "WRITE_DATE_TIMESTAMPS_AS_NANOSECONDS",
    "WRITE_DATES_WITH_CONTEXT_TIME_ZONE", "WRITE_DATES_WITH_ZONE_ID", "WRITE_DURATIONS_AS_TIMESTAMPS",
    "WRITE_UTC_AS_OFFSET",
}
_ENUM_FEATURES = {
    "READ_ENUM_KEYS_USING_INDEX", "FAIL_ON_NUMBERS_FOR_ENUMS", "READ_ENUMS_USING_TO_STRING",
    "READ_UNKNOWN_ENUM_VALUES_AS_NULL", "READ_UNKNOWN_ENUM_VALUES_USING_DEFAULT_VALUE",
    "WRITE_ENUMS_TO_LOWERCASE", "WRITE_ENUMS_USING_TO_STRING", "WRITE_ENUMS_USING_INDEX",
    "WRITE_ENUM_KEYS_USING_INDEX",
}
# A flat key in application*.properties or application*.yml: "spring.jackson.serialization.x=..."
_JACKSON_FEATURE_KEY = re.compile(r"(?m)^([ \t]*)spring\.jackson\.(?:de)?serialization\.([A-Za-z0-9_-]+)(?=[ \t]*[=:])")


# What models get wrong about the standard's library versions (checked against the
# Spring Boot 4.1.3 / Jackson 3.1.8 jars). Used by the transform and fix prompts.
BOOT4_NOTES = (
    "JSON is Jackson 3: classes are in tools.jackson.* (annotations stay "
    "com.fasterxml.jackson.annotation). ObjectMapper is immutable: there is no "
    "setSerializationInclusion, registerModule or ObjectMapper.builder(). Configure with "
    "tools.jackson.databind.json.JsonMapper.builder() (e.g. .changeDefaultPropertyInclusion(i -> "
    "i.withValueInclusion(JsonInclude.Include.NON_NULL)), "
    ".disable(tools.jackson.databind.cfg.DateTimeFeature.WRITE_DATES_AS_TIMESTAMPS)) or use "
    "the JsonMapper bean Spring Boot provides. java.time support is built in: never use "
    "JavaTimeModule or jackson-datatype-jsr310. Dates are written as ISO-8601 text by default; "
    "date and enum features are not under spring.jackson.serialization / deserialization any "
    "more: use spring.jackson.datatype.datetime.* or spring.jackson.datatype.enum.* "
    "(e.g. spring.jackson.datatype.datetime.write-dates-as-timestamps). Spring Boot 4 test slices: "
    "org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest and "
    "org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest; mock beans with "
    "org.springframework.test.context.bean.override.mockito.MockitoBean. "
    "Tests run offline, with no database server and no network: test with mocks, "
    "@WebMvcTest or @DataJpaTest (in-memory H2), never with a real database, "
    "@SpringBootTest against the real datasource, or an external service."
)


def _update_moved_packages(body: str) -> tuple[str, int]:
    count = 0
    for old, new in _MOVED_PACKAGES:
        pattern = re.compile(r"(?<![\w.])" + re.escape(old) + (r"(?![\w])" if not old.endswith(".") else ""))
        body, n = pattern.subn(new, body)
        count += n
    return body, count


def _is_spring_config(path: str) -> bool:
    return re.search(r"(?:^|/)application[^/]*\.(?:properties|ya?ml)$", path) is not None


def _update_moved_jackson_keys(body: str) -> tuple[str, int]:
    """Boot 3 date-time / enum feature keys -> their Boot 4 names (same feature, same value)."""
    count = 0

    def rename(m: re.Match) -> str:
        nonlocal count
        feature = m.group(2).upper().replace("-", "_")
        group = "datetime" if feature in _DATE_TIME_FEATURES else "enum" if feature in _ENUM_FEATURES else None
        if group is None:
            return m.group(0)
        count += 1
        return f"{m.group(1)}spring.jackson.datatype.{group}.{m.group(2)}"

    return _JACKSON_FEATURE_KEY.sub(rename, body), count


def _read(*parts: str) -> str:
    with open(os.path.join(_DIR, *parts), "r", encoding="utf-8") as f:
        return f.read()


def _slug(text: str) -> str:
    # At most 24 characters, so a package (com.<owner>.<repo>.<program>) always fits on a
    # 100-column line (Google Java Style)
    s = re.sub(r"[^a-z0-9]", "", (text or "").lower())
    if not s:
        return "app"
    return (s if not s[0].isdigit() else "x" + s)[:24]


def naming(owner: str, repo: str, program_id: str) -> dict:
    """groupId, artifactId and base package for a program, named from the repository."""
    group_id = f"com.{_slug(owner)}.{_slug(repo)}"
    artifact_id = re.sub(r"[^a-z0-9]+", "-", (program_id or "app").lower()).strip("-") or "app"
    return {"group_id": group_id, "artifact_id": artifact_id, "package": f"{group_id}.{_slug(program_id)}"}


def split_files(source: str) -> list[tuple[str, str]]:
    """[(path, body)] for a multi-file output; [] when it is one block."""
    matches = list(_SEPARATOR.finditer(source or ""))
    files = []
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(source)
        files.append((m.group(1).strip(), source[m.end():end].strip("\n")))
    return files


def join_files(files: list[tuple[str, str]]) -> str:
    return "\n\n".join(f"// === FILE: {path} ===\n{body}" for path, body in files) + "\n"


def _dependency(group: str, artifact: str, scope: str | None) -> str:
    scope_xml = f"\n            <scope>{scope}</scope>" if scope else ""
    return (f"        <dependency>\n            <groupId>{group}</groupId>\n"
            f"            <artifactId>{artifact}</artifactId>{scope_xml}\n        </dependency>")


def child_pom(names: dict, program_id: str, target_db: str, extras: list[str]) -> str:
    deps = list(_BASE)
    if target_db != "dynamodb":
        deps += _JPA
    deps.append(_DRIVERS.get(target_db, _DRIVERS["postgresql"]))
    deps += [(_ALLOWED_EXTRAS[a][0], a, _ALLOWED_EXTRAS[a][1]) for a in extras]
    deps += _TESTS
    if target_db != "dynamodb":
        deps += _JPA_TESTS
    body = "\n".join(_dependency(*d) for d in deps)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!-- Generated by Yumesorai Transformer from COBOL program {program_id}.
     Versions and quality gates come from the Yumesorai Java standard {STANDARD_VERSION} (parent). -->
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>

    <parent>
        <groupId>{PARENT_GROUP}</groupId>
        <artifactId>{PARENT_ARTIFACT}</artifactId>
        <version>{STANDARD_VERSION}</version>
        <relativePath>{PARENT_PATH}</relativePath>
    </parent>

    <groupId>{names["group_id"]}</groupId>
    <artifactId>{names["artifact_id"]}</artifactId>
    <version>1.0.0-SNAPSHOT</version>
    <name>{program_id}</name>
    <description>Java service migrated from the COBOL program {program_id}</description>

    <dependencies>
{body}
    </dependencies>

    <build>
        <plugins>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
            </plugin>
        </plugins>
    </build>
</project>
"""


PROPERTIES_PATH = "src/main/resources/application.properties"
_STRUCTURED_LOGGING = ("# Yumesorai Java standard: structured JSON logs (CR/LF in values are escaped)\n"
                       "logging.structured.format.console=ecs\n"
                       "logging.structured.format.file=ecs")


def _with_structured_logging(files: list[tuple[str, str]]) -> list[tuple[str, str]]:
    """Make every project log as structured JSON (the AI's own logging.structured lines are replaced)."""
    for i, (p, b) in enumerate(files):
        if p == PROPERTIES_PATH:
            lines = [ln for ln in b.splitlines() if not ln.strip().startswith("logging.structured.format.")]
            files[i] = (p, "\n".join(lines).rstrip("\n") + "\n\n" + _STRUCTURED_LOGGING)
            return files
    return files + [(PROPERTIES_PATH, _STRUCTURED_LOGGING)]


def _root_constant(package: str) -> str:
    """The ROOT constant line(s), laid out the way google-java-format does (100 columns)."""
    line = f'  static final String ROOT = "{package}";'
    return line if len(line) <= 100 else f'  static final String ROOT =\n      "{package}";'


def _is_test_class(path: str) -> bool:
    name = path.rsplit("/", 1)[-1]
    return bool(re.fullmatch(r"\w+(?:Test|Tests|IT)\.java", name))


def _root_package(files: list[tuple[str, str]]) -> str | None:
    packages = [m.group(1) for p, b in files if p.endswith(".java")
                for m in [re.search(r"^\s*package\s+([\w.]+)\s*;", b, re.MULTILINE)] if m]
    if not packages:
        return None
    parts = [pkg.split(".") for pkg in packages]
    common = []
    for segs in zip(*parts):
        if len(set(segs)) != 1:
            break
        common.append(segs[0])
    return ".".join(common) or None


def apply_java_standard(source: str, *, owner: str, repo: str, program_id: str,
                        target_db: str) -> tuple[str, dict]:
    """Return (standardised source, info). One-block outputs are returned unchanged."""
    files = split_files(source)
    if not files:
        return source, {"standard": None}
    names = naming(owner, repo, program_id)

    ai_pom = next((b for p, b in files if p == "pom.xml" or p.endswith("/pom.xml")), "")
    requested = sorted(set(re.findall(r"<artifactId>([^<]+)</artifactId>", ai_pom)))
    extras = [a for a in requested if a in _ALLOWED_EXTRAS]
    dropped = [a for a in requested if a not in _ALLOWED_EXTRAS and a not in _PROVIDED
               and a != names["artifact_id"] and not a.endswith("-parent")]

    kept = [(p, b) for p, b in files
            if not (p == "pom.xml" or p.endswith("/pom.xml") or p.startswith(".mvn/")
                    or p.split("/")[-1].startswith("mvnw"))]
    # Test classes belong in src/test/java (test libraries are not on the main classpath)
    moved_tests = [p for p, _ in kept if p.startswith("src/main/java/") and _is_test_class(p)]
    kept = [(("src/test/java/" + p[len("src/main/java/"):]) if p in moved_tests else p, b) for p, b in kept]
    # Boot 3 / Jackson 2 package names -> Boot 4 / Jackson 3
    updated_imports = 0
    updated_keys = 0
    for i, (p, b) in enumerate(kept):
        if p.endswith(".java"):
            b, n = _update_moved_packages(b)
            kept[i], updated_imports = (p, b), updated_imports + n
        elif _is_spring_config(p):
            b, n = _update_moved_jackson_keys(b)
            kept[i], updated_keys = (p, b), updated_keys + n
    kept = _with_structured_logging(kept)

    # Repository-based package names instead of com.example (or whatever the AI chose)
    old_root = _root_package(kept)
    new_root = names["package"]
    if old_root and old_root != new_root:
        # A preceding "." is allowed: config files name packages after a prefix,
        # e.g. logging.level.com.example.paycalc=INFO
        token = re.compile(r"(?<![\w])" + re.escape(old_root) + r"(?![\w])")
        old_dir, new_dir = old_root.replace(".", "/"), new_root.replace(".", "/")
        kept = [(re.sub(r"(src/(?:main|test)/java/)" + re.escape(old_dir) + r"(?=/|$)",
                        lambda m: m.group(1) + new_dir, p),
                 token.sub(new_root, b)) for p, b in kept]

    arch_path = f"src/test/java/{new_root.replace('.', '/')}/ArchitectureTest.java"
    added = [
        ("pom.xml", child_pom(names, program_id, target_db, extras).strip("\n")),
        (PARENT_PATH, _read("parent", "pom.xml").strip("\n")),
        ("yumesorai-java-parent/spotbugs-exclude.xml", _read("parent", "spotbugs-exclude.xml").strip("\n")),
        ("yumesorai-java-parent/pmd-ruleset.xml", _read("parent", "pmd-ruleset.xml").strip("\n")),
        (".mvn/jvm.config", _read("project", "jvm.config").strip("\n")),
    ]
    if not any(p == arch_path for p, _ in kept):
        added.append((arch_path, _read("project", "ArchitectureTest.java.tmpl")
                      .replace("{{root_constant}}", _root_constant(new_root))
                      .replace("{{package}}", new_root).strip("\n")))
    result = added + kept
    return join_files(result), {
        "standard": STANDARD_VERSION,
        "group_id": names["group_id"],
        "artifact_id": names["artifact_id"],
        "package": new_root,
        "renamed_package_from": old_root if old_root and old_root != new_root else None,
        "extra_dependencies": extras,
        "dropped_dependencies": dropped,
        "moved_tests": len(moved_tests),
        "updated_imports": updated_imports,
        "updated_config_keys": updated_keys,
        "file_tree": [p for p, _ in result],
    }
