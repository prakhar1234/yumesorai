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
from services.java_standard import STANDARD_VERSION, apply_java_standard, naming
from services.output_safety import sanitize_generated_source
from services.transform_errors import answer_error
from services.user_errors import user_error
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

# Longest answer one transformation may write (the Java standard's rules make answers longer)
MAX_OUTPUT_TOKENS = 32000
# Part of the cache key for Java: results made under an older standard or prompt are regenerated
JAVA_RESULT_VERSION = f"java-standard-{STANDARD_VERSION}/prompt-1"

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
    "Boot 4.1 / Java 21 application (Jakarta EE 11).\n\n"
    "## Project Layout\n"
    "Generate a standard Maven project with this structure. The build files (pom.xml, "
    "mvnw, .mvn/) are provided by the platform: do NOT generate them.\n"
    "  src/main/java/<base package path>/\n"
    "    Application.java              (@SpringBootApplication entry point)\n"
    "    controller/                   (@RestController classes)\n"
    "    service/                      (@Service classes with @Transactional)\n"
    "    repository/                   (Spring Data JPA @Repository interfaces)\n"
    "    model/                        (@Entity JPA classes)\n"
    "    dto/                          (Request/Response DTOs)\n"
    "    config/                       (@Configuration classes)\n"
    "  src/main/resources/\n"
    "    application.properties\n"
    "  src/test/java/<base package path>/   (ALL test classes go here, never under src/main)\n\n"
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
    "- Google Java Style: 2-space indentation, lines of at most 100 characters.\n"
    "- Package: exactly the base package given in the request, plus the sub-packages above.\n"
    "- Use Java 21 features: records for DTOs, text blocks, switch expressions, "
    "sealed interfaces where appropriate.\n"
    "- Javadoc on every public class, constructor and method (including main): a summary "
    "sentence ending with a period; separate paragraphs with a line holding only <p>. "
    "{@link} and @see only name classes and methods that exist, with their exact parameters.\n"
    "- Money and rates: BigDecimal only (never double or float).\n"
    "- Time: never call now() without a clock; inject a java.time.Clock bean and use "
    "LocalDateTime.now(clock) / LocalDate.now(clock).\n"
    "- Every switch statement has a default branch.\n"
    "- Records and classes that hold a List, Set or Map copy it (List.copyOf etc.) "
    "when storing it.\n"
    "- Logger arguments are plain variables or constants: put method results in a local "
    "variable first.\n\n"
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
    "  // === FILE: src/main/resources/application.properties ===\n"
    "  <properties>\n"
    "  // === FILE: src/main/java/<base package path>/Application.java ===\n"
    "  <java contents>\n\n"
    "List every relative path in `file_tree` in the same order.\n\n"
    "## Libraries\n"
    "The build already provides Spring Web MVC, Spring Data JPA (Hibernate), Bean Validation, "
    "the database driver, JUnit 5, AssertJ and Mockito; Spring Batch, Spring JDBC and Flyway "
    "may also be used. Use no other library and no Lombok (use records and plain classes). "
    "Use jakarta.* imports only (never javax.persistence, javax.validation or javax.servlet). "
    "JSON is Jackson 3 (tools.jackson.databind.*; annotations stay com.fasterxml.jackson.annotation): "
    "java.time support is built in, so never register JavaTimeModule.\n\n"
    "Return ONLY a JSON object with exactly these keys:\n"
    "{\n"
    '  "modern_source": "All files concatenated with // === FILE: <path> === separators",\n'
    '  "file_tree": ["src/main/java/<base package path>/Application.java", ...],\n'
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


def _standardize(source: str, file_tree: list, *, target_lang: str, owner: str | None,
                 repo: str | None, program_id: str, target_db: str) -> tuple[str, list, dict | None]:
    """Apply the Yumesorai Java standard to a Java result (new or cached) on the way out."""
    if target_lang != "java":
        return source, file_tree, None
    standardized, info = apply_java_standard(source, owner=owner or "local", repo=repo or "project",
                                             program_id=program_id, target_db=target_db)
    if not info.get("standard"):
        return source, file_tree, None
    return standardized, info.pop("file_tree"), info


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
        java = target_lang == "java"
        key = content_key(owner, repo, file_path, program_content, target_lang,
                          target_db, _model_id(model_override),
                          result_version=JAVA_RESULT_VERSION if java else None)
        cached = get_cached_transform(key)
        # Saved results from before content keys are older than the Java standard
        if cached is None and model_override is None and not java:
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
            safe_source, tree, standard = _standardize(
                safe_source, cached.get("file_tree", []), target_lang=target_lang, owner=owner,
                repo=repo, program_id=program_id, target_db=target_db)
            return jsonify({
                "modern_source": safe_source,
                "secrets_replaced": replaced,
                "java_standard": standard,
                "file_tree": tree,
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
    if target_lang == "java":
        base_package = naming(owner or "local", repo or "project", program_id)["package"]
        user_prompt = f"Base package: {base_package}\n{user_prompt}"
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
                max_tokens=MAX_OUTPUT_TOKENS,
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

        response_source, response_tree, standard = _standardize(
            modern_source, file_tree, target_lang=target_lang, owner=owner, repo=repo,
            program_id=program_id, target_db=target_db)
        return jsonify({
            "modern_source": response_source,
            "java_standard": standard,
            "file_tree": response_tree,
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
