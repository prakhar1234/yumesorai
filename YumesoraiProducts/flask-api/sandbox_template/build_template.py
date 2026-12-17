"""Build the E2B sandbox template that verifies generated code.

Run by hand when the Java standard or the tools change (then bump
``services.sandbox.TEMPLATE_VERSION``):

    cd YumesoraiProducts/flask-api
    python sandbox_template/build_template.py

Needs ``E2B_API_KEY`` (read from the git-ignored .env). The build runs in E2B's
cloud; no Docker is needed here.

The template holds:
- Temurin JDK 21.0.13.1+2 and Maven 3.9.16 (downloads checked against pinned checksums);
- GnuCOBOL, gcc and Python 3 for the single-program runners;
- the Java standard's libraries and plugins, downloaded by building a seed project
  with every gate (and a POM listing every approved library and driver), so that
  sandboxes can build offline;
- a Maven mirror pointing at a closed local port: sandboxes have no internet, and
  anything not already downloaded fails at once instead of waiting.
"""
from __future__ import annotations

import os
import shutil
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from dotenv import load_dotenv  # noqa: E402

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))

from services import java_standard as js  # noqa: E402
from services.sandbox import TEMPLATE  # noqa: E402

JDK_URL = ("https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/"
           "OpenJDK21U-jdk_x64_linux_hotspot_21.0.13.1_2.tar.gz")
JDK_SHA256 = "bb8a93f9ae6e7a693b2b721e85dbeff26ae1a77447985a8d7afcdd9c7cf6222e"
MAVEN_URL = "https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/apache-maven-3.9.16-bin.tar.gz"
MAVEN_SHA512 = ("831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0caf"
                "b8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6")

# ProLeap COBOL parser (MIT), pinned to the commit the bake-off measured
PROLEAP_COMMIT = "d1bfe75bdd6d480f70c74c6345bcc02610ac30d3"
PROLEAP_URL = f"https://github.com/uwol/proleap-cobol-parser/archive/{PROLEAP_COMMIT}.tar.gz"

OFFLINE_SETTINGS = """<settings>
  <!-- Sandboxes have no internet. The id stays "central" so downloaded libraries still count. -->
  <mirrors>
    <mirror>
      <id>central</id>
      <mirrorOf>*</mirrorOf>
      <url>http://127.0.0.1:9/offline</url>
    </mirror>
  </mirrors>
</settings>
"""


def _write(root: str, path: str, body: str) -> None:
    full = os.path.join(root, *path.split("/"))
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8", newline="\n") as f:
        f.write(body + "\n")


def _deps_pom() -> str:
    """A POM on the standard that lists every library a generated project may use."""
    deps = js._BASE + js._JPA + list(js._DRIVERS.values()) + js._TESTS + js._JPA_TESTS
    deps += [(group, artifact, scope) for artifact, (group, scope) in js._ALLOWED_EXTRAS.items()]
    body = "\n".join(js._dependency(*d) for d in deps)
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0">
    <modelVersion>4.0.0</modelVersion>
    <parent>
        <groupId>{js.PARENT_GROUP}</groupId>
        <artifactId>{js.PARENT_ARTIFACT}</artifactId>
        <version>{js.STANDARD_VERSION}</version>
        <relativePath>../app/{js.PARENT_PATH}</relativePath>
    </parent>
    <groupId>com.yumesorai.seed</groupId>
    <artifactId>all-libraries</artifactId>
    <version>1.0.0</version>
    <packaging>pom</packaging>
    <dependencies>
{body}
    </dependencies>
</project>"""


def make_context(context: str) -> None:
    """seed/app (a standard project) and seed/deps (every approved library)."""
    here = os.path.dirname(__file__)
    with open(os.path.join(here, "seed_project.txt"), encoding="utf-8") as f:
        seed = f.read()
    source, _ = js.apply_java_standard(seed, owner="yumesorai", repo="seed", program_id="SEED",
                                       target_db="postgresql")
    for path, body in js.split_files(source):
        _write(context, f"seed/app/{path}", body)
    _write(context, "seed/deps/pom.xml", _deps_pom())
    _write(context, "settings-offline.xml", OFFLINE_SETTINGS)
    # The parser exporter's sources (built inside the template)
    src = os.path.join(here, "..", "cobol_parser")
    shutil.copytree(src, os.path.join(context, "cobol_parser"), ignore=shutil.ignore_patterns("target"))


def template(context: str):
    from e2b import Template

    mvn = "cd /home/user/seed/app && mvn -B -ntp"
    return (
        Template(file_context_path=context)
        .from_base_image()
        .apt_install(["ca-certificates", "curl", "gnucobol", "gcc", "libc6-dev", "python3"])
        .run_cmd([
            f"curl -fsSL -o /tmp/jdk.tgz '{JDK_URL}'",
            f"echo '{JDK_SHA256}  /tmp/jdk.tgz' | sha256sum -c -",
            "mkdir -p /opt/jdk && tar -xzf /tmp/jdk.tgz -C /opt/jdk --strip-components=1 && rm /tmp/jdk.tgz",
            f"curl -fsSL -o /tmp/maven.tgz '{MAVEN_URL}'",
            f"echo '{MAVEN_SHA512}  /tmp/maven.tgz' | sha512sum -c -",
            "mkdir -p /opt/maven && tar -xzf /tmp/maven.tgz -C /opt/maven --strip-components=1 && rm /tmp/maven.tgz",
            "ln -sf /opt/jdk/bin/* /usr/local/bin/ && ln -sf /opt/maven/bin/mvn /usr/local/bin/mvn",
        ], user="root")
        .copy("seed", "/home/user/seed", user="user")
        # Download everything the gates and approved libraries need (needs the internet: build time only)
        .run_cmd([
            f"{mvn} spotless:apply verify",
            f"{mvn} -Pstrict -Dyumesorai.gates.failOnFindings=false -Djacoco.haltOnFailure=false verify "
            "|| echo 'strict profile ran (its thresholds may fail on the seed)'",
            "cd /home/user/seed/deps && mvn -B -ntp dependency:go-offline",
            "rm -rf /home/user/seed/app/target",
        ], user="user")
        # COBOL parser: ProLeap from a pinned commit (not on Maven Central) + the Yumesorai exporter
        .copy("cobol_parser", "/home/user/cobol_parser", user="user")
        .run_cmd([
            f"curl -fsSL -o /tmp/proleap.tgz '{PROLEAP_URL}'",
            "mkdir -p /tmp/proleap && tar -xzf /tmp/proleap.tgz -C /tmp/proleap --strip-components=1",
            "cd /tmp/proleap && mvn -B -ntp -q -DskipTests install",
            # Built in /tmp: the copied folder is not writable by the build user
            "cp -r /home/user/cobol_parser /tmp/cobol_parser && cd /tmp/cobol_parser && mvn -B -ntp -q package",
            "rm -rf /tmp/proleap /tmp/proleap.tgz",
        ], user="user")
        .run_cmd(["mkdir -p /opt/yumesorai && cp /tmp/cobol_parser/target/cobol-export.jar /opt/yumesorai/ "
                  "&& chmod 644 /opt/yumesorai/cobol-export.jar && rm -rf /tmp/cobol_parser"], user="root")
        .copy("settings-offline.xml", "/home/user/.m2/settings.xml", user="user")
        .run_cmd(["java -version", "mvn -version", "cobc --version | head -1", "python3 --version",
                  "ls -la /opt/yumesorai/cobol-export.jar"], user="user")
    )


def main() -> None:
    from e2b import Template, default_build_logger

    if not os.getenv("E2B_API_KEY"):
        sys.exit("E2B_API_KEY is not set (expected in flask-api/.env)")
    context = tempfile.mkdtemp(prefix="e2b_template_")
    try:
        make_context(context)
        info = Template.build(template(context), TEMPLATE, cpu_count=4, memory_mb=4096,
                              on_build_logs=default_build_logger())
        print(f"Built template {TEMPLATE}: {info}")
    finally:
        shutil.rmtree(context, ignore_errors=True)


if __name__ == "__main__":
    main()
