"""Routes for the code transformation endpoint."""

import json
import logging
import re

from flask import Blueprint, jsonify, request

from config import Config
from services.transform_cache import (
    content_key,
    find_legacy_transform,
    get_cached_transform,
    save_transform_cache,
)
from services.cobol_source_kind import source_kind
from services.github_files import _parse_github_url
from services.output_safety import sanitize_generated_source
from services.transform_errors import answer_error
from services.user_errors import user_error
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

transform_bp = Blueprint("transform", __name__)

SYSTEM_PROMPT = (
    "You are a senior mainframe modernization architect. Given the full source code "
    "of a COBOL program, a target language, and a target database, produce a complete "
    "modernized version of the program.\n\n"
    "Rules:\n"
    "1. Preserve ALL business logic exactly. Every conditional, calculation, and "
    "data transformation must be faithfully reproduced.\n"
    "2. Replace EXEC SQL blocks with idiomatic ORM / repository patterns for the "
    "target database.\n"
    "3. Replace CALL statements with service method invocations.\n"
    "4. Use idiomatic patterns for the target language (e.g., Spring Boot for Java, "
    ".NET 8 for C#, FastAPI for Python).\n"
    "5. Produce clean, production-ready code with proper error handling.\n"
    "6. Never put passwords, usernames, keys or tokens in code or configuration; "
    "read them from environment variables (e.g. ${DB_USERNAME}, ${DB_PASSWORD}).\n\n"
    "Return ONLY a JSON object with exactly these keys:\n"
    "{\n"
    '  "modern_source": "The complete modernized source code as a single string",\n'
    '  "file_tree": ["list", "of", "generated/file/paths"],\n'
    '  "plan": {\n'
    '    "approach": "Brief description of the transformation approach",\n'
    '    "patterns_used": ["list of design patterns applied"],\n'
    '    "sql_strategy": "How SQL was converted",\n'
    '    "call_strategy": "How CALL statements were converted"\n'
    "  }\n"
    "}\n\n"
    "Return ONLY the JSON object, no markdown fences, no commentary."
)

SPRING_BOOT_SYSTEM_PROMPT = (
    "You are a senior mainframe modernization architect specialising in COBOL-to-Java "
    "Spring Boot migrations. Given the full source code of a COBOL program, a target "
    "database, and the original file name, produce a COMPLETE, production-ready Spring "
    "Boot 3 / Java 17+ application.\n\n"
    "## Project Layout\n"
    "Generate a standard Maven project with this structure:\n"
    "  pom.xml\n"
    "  src/main/java/com/example/<programname>/\n"
    "    Application.java              (@SpringBootApplication entry point)\n"
    "    controller/                   (@RestController classes)\n"
    "    service/                      (@Service classes with @Transactional)\n"
    "    repository/                   (Spring Data JPA @Repository interfaces)\n"
    "    model/                        (@Entity JPA classes)\n"
    "    dto/                          (Request/Response DTOs)\n"
    "    config/                       (@Configuration classes)\n"
    "  src/main/resources/\n"
    "    application.properties\n\n"
    "## Architecture Rules\n"
    "1. **Layered architecture**: Controller → Service → Repository → Entity.\n"
    "2. Controllers use @RestController, @RequestMapping, @GetMapping/@PostMapping, "
    "and return ResponseEntity<T> with proper HTTP status codes.\n"
    "3. Services use @Service, @Transactional where needed.\n"
    "4. Repositories extend JpaRepository<Entity, ID>. Use @Query for complex SQL.\n"
    "5. Entities use @Entity, @Table, @Id, @GeneratedValue, @Column.\n"
    "6. Use constructor injection (no @Autowired on fields).\n"
    "7. Add a global @RestControllerAdvice exception handler.\n"
    "8. Never put passwords, usernames, keys or tokens in application.properties or code; "
    "read them from environment variables: spring.datasource.username=${DB_USERNAME}, "
    "spring.datasource.password=${DB_PASSWORD}.\n\n"
    "## COBOL → Java Mapping\n"
    "- PIC 9 / PIC 9(n)       → int or long\n"
    "- PIC 9(n)V9(m) / COMP-3 → BigDecimal\n"
    "- PIC X / PIC X(n)       → String\n"
    "- OCCURS n TIMES          → List<T> or array\n"
    "- EXEC SQL                → JPA repository methods or @Query\n"
    "- CALL 'subprogram'       → service method invocation\n"
    "- COPY / COPYBOOK         → shared DTO or entity class\n"
    "- 88-level conditions     → enum or boolean helper\n\n"
    "## Java Conventions\n"
    "- PascalCase class names, camelCase methods and variables.\n"
    "- 4-space indentation.\n"
    "- Package: com.example.<programname> (lower-case, derived from COBOL program ID).\n"
    "- Use Java 17+ features: records for DTOs, text blocks, switch expressions, "
    "sealed interfaces where appropriate.\n"
    "- Proper Javadoc on public classes and methods.\n\n"
    "## Business Logic\n"
    "- Preserve ALL business logic exactly. Every conditional, calculation, and "
    "data transformation must be faithfully reproduced.\n"
    "- Map COBOL paragraphs/sections to well-named service methods.\n"
    "- Replace PERFORM loops with Java loops or Stream operations.\n\n"
    "## Multi-File Output Format\n"
    "Concatenate every generated file into a single string inside `modern_source`, "
    "separated by a comment line:\n"
    "  // === FILE: <relative-path> ===\n"
    "For example:\n"
    "  // === FILE: pom.xml ===\n"
    "  <pom contents>\n"
    "  // === FILE: src/main/java/com/example/acctprog/Application.java ===\n"
    "  <java contents>\n\n"
    "List every relative path in `file_tree` in the same order.\n\n"
    "## pom.xml Requirements\n"
    "Include at minimum:\n"
    "- spring-boot-starter-web\n"
    "- spring-boot-starter-data-jpa\n"
    "- spring-boot-starter-validation\n"
    "- The appropriate database driver (postgresql, ojdbc, mssql-jdbc, or DynamoDB SDK)\n"
    "- lombok (optional, prefer records)\n"
    "- spring-boot-maven-plugin\n\n"
    "Return ONLY a JSON object with exactly these keys:\n"
    "{\n"
    '  "modern_source": "All files concatenated with // === FILE: <path> === separators",\n'
    '  "file_tree": ["pom.xml", "src/main/java/com/example/.../Application.java", ...],\n'
    '  "plan": {\n'
    '    "approach": "Brief description of the transformation approach",\n'
    '    "patterns_used": ["list of design patterns applied"],\n'
    '    "sql_strategy": "How SQL was converted to JPA",\n'
    '    "call_strategy": "How CALL statements were converted to service methods"\n'
    "  }\n"
    "}\n\n"
    "Return ONLY the JSON object, no markdown fences, no commentary."
)


def _get_system_prompt(target_lang: str) -> str:
    """Return the appropriate system prompt based on target language."""
    if target_lang == "java":
        return SPRING_BOOT_SYSTEM_PROMPT
    return SYSTEM_PROMPT


def _extract_program_id(file_path: str) -> tuple[str, str]:
    """Extract program_name and program_id from a file path."""
    program_name = file_path.split("/")[-1] if "/" in file_path else file_path
    program_id = program_name.replace(".cbl", "").replace(".CBL", "")
    return program_name, program_id


def _lang_label(target_lang: str) -> str:
    """Convert a target_lang id to a human-readable label."""
    labels = {
        "java": "Java / Spring Boot",
        "csharp": "C# / .NET 8",
        "python": "Python / FastAPI",
        "microservices": "Cloud microservices",
    }
    return labels.get(target_lang, target_lang)


def _model_id(model_override: str | None) -> str:
    """The provider and model a request will use (part of the cache key)."""
    provider = getattr(Config, "LLM_PROVIDER", "anthropic").lower()
    default = (getattr(Config, "OPENAI_MODEL", "") if provider == "openai"
               else getattr(Config, "ANTHROPIC_MODEL", ""))
    return f"{provider}:{model_override or default}"


def _db_label(target_db: str) -> str:
    """Convert a target_db id to a human-readable label."""
    labels = {
        "postgresql": "PostgreSQL",
        "oracle": "Oracle",
        "mssql": "MS SQL Server",
        "dynamodb": "DynamoDB",
    }
    return labels.get(target_db, target_db)


@transform_bp.route("/api/transform", methods=["POST"])
def transform():
    """Transform a COBOL program to a modern language.

    Expects JSON body:
        program_content (str): The full COBOL source code.
        file_path (str, optional): The source file name for context.
        repo_url (str, optional): The repository URL for context.
        commit_sha (str, optional): Commit SHA, recorded with the result.
        branch (str, optional): Branch name, recorded with the result.
        target_lang (str): Target language id (java, csharp, python, microservices).
        target_db (str): Target database id (postgresql, oracle, mssql, dynamodb).

    Returns:
        JSON with modern_source, file_tree, plan, cached flag, generated_at.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    program_content = data.get("program_content", "").strip()
    if not program_content:
        return jsonify({"error": "program_content is required"}), 400

    # Never spend an AI call on a file that is not a COBOL program
    kind, reason = source_kind(program_content)
    if kind != "program":
        return jsonify({"error": reason, "code": "not_a_program", "kind": kind}), 422

    target_lang = data.get("target_lang", "java")
    target_db = data.get("target_db", "postgresql")
    file_path = data.get("file_path", "unknown")
    repo_url = data.get("repo_url", "")
    commit_sha = data.get("commit_sha", "")
    branch = data.get("branch", "")

    program_name, program_id = _extract_program_id(file_path)
    model_override = get_model_from_request()

    # --- Cache lookup: keyed on the code itself, so unchanged programs are
    # reused across commits and changed ones are always regenerated ---
    owner, repo, key = None, None, None
    if repo_url:
        try:
            owner, repo, _ = _parse_github_url(repo_url)
        except ValueError:
            logger.warning("Could not parse repo_url for cache: %s", repo_url)

    if owner and repo:
        key = content_key(owner, repo, file_path, program_content, target_lang,
                          target_db, _model_id(model_override))
        cached = get_cached_transform(key)
        if cached is None and model_override is None:
            legacy = find_legacy_transform(owner, repo, branch, program_id, target_lang,
                                           target_db, program_content)
            if legacy:
                cached = save_transform_cache(key, {**legacy, "file_path": file_path,
                                                    "model": _model_id(None)})
        if cached:
            logger.info("Serving cached transform %s… for %s/%s %s lang=%s db=%s",
                        key[:12], owner, repo, file_path, target_lang, target_db)
            # Results saved before the secrets rule are cleaned on the way out
            safe_source, replaced = sanitize_generated_source(cached["modern_source"])
            return jsonify({
                "modern_source": safe_source,
                "secrets_replaced": replaced,
                "file_tree": cached.get("file_tree", []),
                "plan": cached.get("plan", {}),
                "cobol_source": cached.get("cobol_source", program_content),
                "cached": True,
                "generated_at": cached.get("generated_at", ""),
            })

    # --- Generate via LLM ---
    lang_lbl = _lang_label(target_lang)
    db_lbl = _db_label(target_db)

    user_prompt = (
        f"Target Language: {lang_lbl}\n"
        f"Target Database: {db_lbl}\n"
        f"File: {file_path}\n\n"
        f"```cobol\n{program_content}\n```"
    )
    if repo_url:
        user_prompt = f"Repository: {repo_url}\n{user_prompt}"

    stop_reason = None
    try:
        provider = get_provider(Config, model_override=model_override)

        if hasattr(provider, "client") and hasattr(provider, "model"):
            # Anthropic provider
            collected = []
            with provider.client.messages.stream(
                model=provider.model,
                max_tokens=16384,
                system=_get_system_prompt(target_lang),
                messages=[{"role": "user", "content": user_prompt}],
            ) as stream:
                for text in stream.text_stream:
                    collected.append(text)
                get_final = getattr(stream, "get_final_message", None)
                stop_reason = getattr(get_final(), "stop_reason", None) if get_final else None
            raw = "".join(collected).strip()
        else:
            # Fallback: use analyze and extract text
            result = provider.analyze(_get_system_prompt(target_lang), user_prompt)
            raw = str(result)

        # Strip markdown fences if the LLM wrapped the JSON
        cleaned = re.sub(r"^```(?:json)?\s*", "", raw)
        cleaned = re.sub(r"\s*```$", "", cleaned)

        sections = json.loads(cleaned)

        # Credentials the model wrote into configuration become environment placeholders
        modern_source, replaced = sanitize_generated_source(sections.get("modern_source", ""))
        file_tree = sections.get("file_tree", [])
        plan = sections.get("plan", {})

        # --- Save to cache ---
        generated_at = ""
        if key:
            saved = save_transform_cache(key, {
                "commit_sha": commit_sha,
                "branch": branch,
                "target_lang": target_lang,
                "target_db": target_db,
                "model": _model_id(model_override),
                "file_path": file_path,
                "cobol_source": program_content,
                "modern_source": modern_source,
                "file_tree": file_tree,
                "plan": plan,
            })
            generated_at = saved.get("generated_at", "")

        return jsonify({
            "modern_source": modern_source,
            "file_tree": file_tree,
            "plan": plan,
            "cobol_source": program_content,
            "cached": False,
            "generated_at": generated_at,
            "secrets_replaced": replaced,
        })

    except json.JSONDecodeError as e:
        logger.error("Transform answer not usable (stop=%s): %s\nRaw: %s", stop_reason, e,
                     raw[:500] if 'raw' in dir() else 'N/A')
        payload, status = answer_error(stop_reason, f"transform answer not valid JSON: {e}", "Transform")
        return jsonify(payload), status

    except Exception as e:
        payload, status = user_error(e, "Transform")
        return jsonify(payload), status


@transform_bp.route("/api/transform/save-code", methods=["POST"])
def transform_save_code():
    """Kept for older web pages: edits now stay in the user's browser session.

    Nothing is stored and the shared transform cache is never deleted, so one
    user's edits can neither reach other users nor force a paid regeneration.
    """
    return jsonify({"saved": False, "session_only": True})


@transform_bp.route("/api/transform/get-edits", methods=["POST"])
def transform_get_edits():
    """Kept for older web pages: edits are no longer stored on the server."""
    return jsonify({"edits": None})
