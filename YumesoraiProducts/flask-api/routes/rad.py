"""Routes for RAD (Rapid App Development) — multi-framework project generation."""

import base64
import io
import json
import logging
import re
import urllib.error
import urllib.request
import zipfile

from flask import Blueprint, jsonify, request

from config import Config
from services.llm_provider import get_provider, get_model_from_request

logger = logging.getLogger(__name__)

rad_bp = Blueprint("rad", __name__)

# ── Shared output format instructions ────────────────────────────────────────

_OUTPUT_FORMAT = (
    "## Output Format\n"
    "Return ONLY a JSON object with exactly these keys:\n"
    "{\n"
    '  "files": "All files concatenated, each preceded by // === FILE: <path> ===",\n'
    '  "file_list": ["package.json", "src/App.tsx", ...]\n'
    "}\n\n"
    "Use `// === FILE: <relative-path> ===` as the separator between files.\n"
    "Return ONLY the JSON object, no markdown fences, no commentary."
)

_STYLE_GUIDE = (
    "## Style Guide\n"
    "- Use the provided theme color tokens in the theme/constants file.\n"
    "- The user provides accent, background, surface, text, and semantic colors — "
    "use them directly rather than inventing new values.\n"
    "- Support dark/light theme via the provided isDark flag.\n"
)

# ── Framework-specific system prompts ────────────────────────────────────────

SYSTEM_PROMPT_IONIC = (
    "You are an expert Ionic React developer. Given a list of app screens "
    "(each with a label and a list of UI elements), generate a COMPLETE, "
    "runnable Ionic React project with Vite and TypeScript.\n\n"
    "## Project Structure\n"
    "Generate these files:\n"
    "  package.json                     (dependencies: @ionic/react, @ionic/react-router, "
    "react-router-dom, ionicons, react, react-dom; devDependencies: vite, "
    "@vitejs/plugin-react, typescript)\n"
    "  vite.config.ts                   (Vite config with @vitejs/plugin-react)\n"
    "  tsconfig.json                    (strict mode, jsx: react-jsx)\n"
    "  index.html                       (minimal HTML with <div id='root'>)\n"
    "  src/main.tsx                     (ReactDOM.createRoot entry point, imports Ionic CSS)\n"
    "  src/App.tsx                      (IonApp + IonReactRouter with route setup)\n"
    "  src/pages/<PageName>.tsx         (one per screen)\n"
    "  src/theme/variables.css          (Ionic CSS custom properties for theming)\n"
    "  src/theme/theme.ts              (color constants exported for use in components)\n\n"
    "## Ionic CSS Imports (in src/main.tsx)\n"
    "Import these in order:\n"
    "  @ionic/react/css/core.css\n"
    "  @ionic/react/css/normalize.css\n"
    "  @ionic/react/css/structure.css\n"
    "  @ionic/react/css/typography.css\n"
    "  @ionic/react/css/padding.css\n"
    "  @ionic/react/css/float-elements.css\n"
    "  @ionic/react/css/text-alignment.css\n"
    "  @ionic/react/css/text-transformation.css\n"
    "  @ionic/react/css/flex-utils.css\n"
    "  @ionic/react/css/display.css\n"
    "  ./theme/variables.css\n\n"
    "Also call setupIonicReact() from @ionic/react before rendering.\n\n"
    "If ANY screen has a `bottom-nav` element, use IonTabs with IonTabBar + IonTabButton.\n\n"
    "## Element Type Mapping\n"
    "Map each element type to Ionic React components:\n"
    "  status-bar     → omit (Ionic handles via Capacitor)\n"
    "  header         → <IonHeader><IonToolbar><IonTitle> with optional IonBackButton\n"
    "  search         → <IonSearchbar> in the header or content\n"
    "  card           → <IonCard><IonCardHeader><IonCardContent>\n"
    "  list-item      → <IonItem> inside <IonList>, with <IonLabel>, <IonNote>, <IonBadge>\n"
    "  button         → <IonButton> with fill='solid' (primary) or fill='outline' (secondary)\n"
    "  text           → <IonText> or <IonLabel> with appropriate heading/p tags\n"
    "  input          → <IonInput> or <IonTextarea> inside <IonItem>\n"
    "  image-placeholder → <div> with grey background styled as placeholder\n"
    "  divider        → <IonItemDivider> or a styled <div>\n"
    "  bottom-nav     → IonTabs + IonTabBar with IonTabButton + IonIcon\n\n"
    "## Icons\n"
    "Use ionicons for all icons via IonIcon:\n"
    "  import { IonIcon } from '@ionic/react';\n"
    "  import { homeOutline, home, searchOutline, heartOutline, ... } from 'ionicons/icons';\n"
    "Use outline variants for inactive states and filled variants for active states.\n"
    "For tab bar icons, use the icon/ios/md props on IonTabButton.\n\n"
    "## Ionic Theme Variables (src/theme/variables.css)\n"
    "Set Ionic CSS custom properties to match the provided theme colors:\n"
    "  --ion-color-primary: accent color\n"
    "  --ion-color-primary-contrast: accent text color\n"
    "  --ion-background-color: background color\n"
    "  --ion-text-color: text primary color\n"
    "  --ion-item-background: surface color\n"
    "  --ion-toolbar-background: nav background color\n"
    "  --ion-tab-bar-background: nav background color\n\n"
    + _STYLE_GUIDE
    + "\n"
    + _OUTPUT_FORMAT
)

SYSTEM_PROMPT_ANTD = (
    "You are an expert React developer specializing in Ant Design. Given a list of "
    "app screens (each with a label and a list of UI elements), generate a COMPLETE, "
    "runnable React + Ant Design project with Vite and TypeScript.\n\n"
    "## Project Structure\n"
    "Generate these files:\n"
    "  package.json                     (dependencies: antd, @ant-design/icons, "
    "react, react-dom, react-router-dom; devDependencies: vite, "
    "@vitejs/plugin-react, typescript)\n"
    "  vite.config.ts                   (Vite config with @vitejs/plugin-react)\n"
    "  tsconfig.json                    (strict mode, jsx: react-jsx)\n"
    "  index.html                       (minimal HTML with <div id='root'>)\n"
    "  src/main.tsx                     (ReactDOM.createRoot entry point)\n"
    "  src/App.tsx                      (ConfigProvider with theme + BrowserRouter)\n"
    "  src/pages/<PageName>.tsx         (one per screen)\n"
    "  src/theme/theme.ts              (Ant Design theme token config + color constants)\n\n"
    "## Ant Design Theme Setup (in src/App.tsx)\n"
    "Wrap the app in <ConfigProvider theme={...}> using Ant Design's theme system:\n"
    "  token.colorPrimary = accent color\n"
    "  token.colorBgContainer = surface color\n"
    "  token.colorBgLayout = background color\n"
    "  token.colorText = text primary\n"
    "  token.colorTextSecondary = text secondary\n"
    "  algorithm = isDark ? theme.darkAlgorithm : theme.defaultAlgorithm\n\n"
    "If ANY screen has a `bottom-nav` element, use Ant Design's Tabs component "
    "at the bottom (tabPosition='bottom') or a custom bottom navigation bar.\n\n"
    "## Element Type Mapping\n"
    "Map each element type to Ant Design components:\n"
    "  status-bar     → omit (web apps don't have status bars)\n"
    "  header         → <PageHeader> or custom header with <Typography.Title> + back arrow\n"
    "  search         → <Input.Search> from antd\n"
    "  card           → <Card> with title, extra badge, children for subtext\n"
    "  list-item      → <List.Item> inside <List>, with <List.Item.Meta> for icon/title/description\n"
    "  button         → <Button type='primary'> or <Button> (secondary)\n"
    "  text           → <Typography.Title> (title), <Typography.Text> (body), "
    "<Typography.Text type='secondary'> (label)\n"
    "  input          → <Input> or <Input.TextArea>\n"
    "  image-placeholder → <div> with grey background styled as placeholder\n"
    "  divider        → <Divider> from antd\n"
    "  bottom-nav     → <Tabs tabPosition='bottom'> or custom flex nav bar\n\n"
    "## Icons\n"
    "Use @ant-design/icons for all icons:\n"
    "  import { HomeOutlined, HomeFilled, SearchOutlined, HeartOutlined, ... } from '@ant-design/icons';\n"
    "Use Outlined variants for inactive/default states and Filled variants for active states.\n"
    "Common icons: HomeOutlined, ShoppingCartOutlined, UserOutlined, SettingOutlined, "
    "BellOutlined, HeartOutlined, BarChartOutlined, EditOutlined, etc.\n\n"
    + _STYLE_GUIDE
    + "- Use Ant Design's ConfigProvider for global theming, not raw CSS variables.\n"
    "- Use Ant Design's Space, Flex, and Grid components for layout.\n\n"
    + _OUTPUT_FORMAT
)

SYSTEM_PROMPT_EXPO = (
    "You are an expert React Native / Expo developer. Given a list of mobile app "
    "screens (each with a label and a list of UI elements), generate a COMPLETE, "
    "runnable Expo SDK 51+ project in TypeScript.\n\n"
    "## Project Structure\n"
    "Generate these files:\n"
    "  app.json                         (Expo config with name, slug, version, sdkVersion)\n"
    "  package.json                     (dependencies: expo, react-native, "
    "@react-navigation/native, @react-navigation/native-stack, "
    "react-native-screens, react-native-safe-area-context, expo-status-bar, "
    "@expo/vector-icons)\n"
    "  tsconfig.json                    (strict mode, jsx: react-jsx)\n"
    "  babel.config.js                  (babel-preset-expo)\n"
    "  App.tsx                          (NavigationContainer entry point)\n"
    "  navigation/AppNavigator.tsx      (Stack navigator with all screens)\n"
    "  screens/<ScreenName>Screen.tsx   (one per screen)\n"
    "  constants/theme.ts               (colors, typography, spacing)\n\n"
    "If ANY screen has a `bottom-nav` element, ALSO add:\n"
    "  @react-navigation/bottom-tabs to package.json\n"
    "  Use a BottomTabNavigator wrapping the screens that share the tab bar.\n\n"
    "## Element Type Mapping\n"
    "Map each element type to React Native equivalents:\n"
    "  status-bar     → <StatusBar /> from expo-status-bar\n"
    "  header         → custom Header component with back button / title\n"
    "  search         → <TextInput> styled as a search bar\n"
    "  card           → <TouchableOpacity> or <View> with rounded corners, shadow\n"
    "  list-item      → <TouchableOpacity> row with icon, text, subtitle, badge\n"
    "  button         → <TouchableOpacity> with primary/secondary styles\n"
    "  text           → <Text> with variant-based styles (title/body/label)\n"
    "  input          → <TextInput> (single or multiline based on variant)\n"
    "  image-placeholder → <View> with grey background and label\n"
    "  divider        → thin <View> with border\n"
    "  bottom-nav     → handled by @react-navigation/bottom-tabs\n\n"
    "## Icons\n"
    "Use @expo/vector-icons (which wraps react-native-vector-icons) for all icons.\n"
    "Import from the appropriate icon family based on the icon name:\n"
    "  import { Ionicons } from '@expo/vector-icons';  // iOS-style icons\n"
    "  import { MaterialIcons } from '@expo/vector-icons';  // Material Design icons\n"
    "  import { Feather } from '@expo/vector-icons';  // Clean stroke-based icons\n"
    "  import { MaterialCommunityIcons } from '@expo/vector-icons';  // Extended Material icons\n"
    "Prefer Ionicons for navigation and common UI icons. "
    "Use Feather for clean, minimal icons. "
    "Use MaterialIcons or MaterialCommunityIcons for specialized icons.\n"
    "For the bottom tab navigator, pass tabBarIcon using these icon components.\n\n"
    + _STYLE_GUIDE
    + "- Use StyleSheet.create for all styles (no inline style objects).\n"
    "- Use SafeAreaView as root in each screen.\n\n"
    + _OUTPUT_FORMAT
)

# Map framework ID → system prompt
_FRAMEWORK_PROMPTS: dict[str, str] = {
    "ionic": SYSTEM_PROMPT_IONIC,
    "antd": SYSTEM_PROMPT_ANTD,
    "expo": SYSTEM_PROMPT_EXPO,
}


def _build_user_prompt(config: dict, screens: list) -> str:
    """Build the user prompt from app config and screen definitions."""
    theme = config.get("theme", {})
    accent = theme.get("accent", config.get("primaryColor", "#45c4b0"))
    is_dark = theme.get("isDark", True)
    phone_bg = theme.get("phoneBg", "#111823")
    surface_bg = theme.get("surfaceBg", "rgba(255,255,255,0.04)")
    text_primary = theme.get("textPrimary", "#ffffff")
    text_secondary = theme.get("textSecondary", "rgba(255,255,255,0.6)")
    accent_text = theme.get("accentText", "#0a0e14")
    success_badge = theme.get("successBadge", "#34d399")
    warning_badge = theme.get("warningBadge", "#fbbf24")
    divider = theme.get("divider", "rgba(255,255,255,0.06)")
    nav_bg = theme.get("navBg", "rgba(0,0,0,0.2)")

    framework = config.get("framework", "ionic")

    lines = [
        f"App Name: {config.get('appName', 'My App')}",
        f"App Slug: {config.get('appSlug', 'my-app')}",
        f"Framework: {framework}",
        f"Primary/Accent Color: {accent}",
        f"Dark Mode: {is_dark}",
        f"Background Color: {phone_bg}",
        f"Surface Color: {surface_bg}",
        f"Text Primary: {text_primary}",
        f"Text Secondary: {text_secondary}",
        f"Accent Text (on solid buttons): {accent_text}",
        f"Success Badge: {success_badge}",
        f"Warning Badge: {warning_badge}",
        f"Divider: {divider}",
        f"Nav Background: {nav_bg}",
        "",
        "Screens:",
    ]
    for screen in screens:
        lines.append(f"\n### {screen['label']} (id: {screen['id']})")
        lines.append("Elements:")
        for el in screen.get("elements", []):
            parts = [f"  - type: {el['type']}"]
            if el.get("text"):
                parts.append(f"    text: {el['text']}")
            if el.get("subtext"):
                parts.append(f"    subtext: {el['subtext']}")
            if el.get("icon"):
                parts.append(f"    icon: {el['icon']}")
            if el.get("variant"):
                parts.append(f"    variant: {el['variant']}")
            if el.get("badge"):
                parts.append(f"    badge: {el['badge']}")
            if el.get("items"):
                items_str = ", ".join(
                    f"{it.get('label', '')}({'active' if it.get('active') else ''})"
                    for it in el["items"]
                )
                parts.append(f"    items: [{items_str}]")
            lines.append("\n".join(parts))

    return "\n".join(lines)


def _parse_files(raw_files: str) -> list[tuple[str, str]]:
    """Split concatenated files by // === FILE: <path> === markers."""
    parts = re.split(r"// === FILE:\s*(.+?)\s*===\n?", raw_files)
    result = []
    # parts[0] is text before first marker (usually empty), then alternating path/content
    i = 1
    while i < len(parts) - 1:
        path = parts[i].strip()
        content = parts[i + 1]
        result.append((path, content))
        i += 2
    return result


@rad_bp.route("/api/rad/generate", methods=["POST"])
def rad_generate():
    """Generate an Expo project zip from screen definitions.

    Expects JSON body:
        config (dict): App configuration with appName, appSlug, primaryColor, darkMode.
        screens (list): List of screen objects with id, label, elements.

    Returns:
        A zip file containing the complete Expo project.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    config = data.get("config", {})
    screens = data.get("screens", [])

    if not screens:
        return jsonify({"error": "At least one screen is required"}), 400

    # Validate screens have elements
    valid_screens = [s for s in screens if s.get("elements")]
    if not valid_screens:
        return jsonify({"error": "At least one screen must have elements"}), 400

    app_slug = config.get("appSlug", "my-app") or "my-app"
    framework = config.get("framework", "ionic")
    system_prompt = _FRAMEWORK_PROMPTS.get(framework, SYSTEM_PROMPT_IONIC)
    user_prompt = _build_user_prompt(config, valid_screens)

    try:
        provider = get_provider(Config, model_override=get_model_from_request())

        if hasattr(provider, "client") and hasattr(provider, "model"):
            # Anthropic provider — use streaming for large output
            collected = []
            with provider.client.messages.stream(
                model=provider.model,
                max_tokens=32768,
                system=system_prompt,
                messages=[{"role": "user", "content": user_prompt}],
            ) as stream:
                for text in stream.text_stream:
                    collected.append(text)
            raw = "".join(collected).strip()
        else:
            result = provider.analyze(system_prompt, user_prompt)
            raw = str(result)

        # Strip markdown fences if present
        cleaned = re.sub(r"^```(?:json)?\s*", "", raw)
        cleaned = re.sub(r"\s*```$", "", cleaned)

        parsed = json.loads(cleaned)
        files_str = parsed.get("files", "")

        if not files_str:
            return jsonify({"error": "LLM returned empty files content"}), 502

        file_pairs = _parse_files(files_str)
        if not file_pairs:
            return jsonify({"error": "Could not parse generated files"}), 502

        # Build zip
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
            for path, content in file_pairs:
                zf.writestr(f"{app_slug}/{path}", content)
        buf.seek(0)

        return jsonify({
            "files": [{"path": p, "content": c} for p, c in file_pairs],
            "fileList": [p for p, _ in file_pairs],
            "zipBase64": base64.b64encode(buf.getvalue()).decode("ascii"),
        })

    except json.JSONDecodeError as e:
        logger.error("RAD JSON parse error: %s", e)
        return jsonify({"error": f"Failed to parse LLM response as JSON: {str(e)}"}), 502

    except Exception as e:
        logger.error("RAD generation error: %s", e, exc_info=True)
        return jsonify({"error": f"Project generation failed: {str(e)}"}), 500


# ── Snack-provided dependencies (don't send these) ──────────────────────────
_SNACK_IMPLICIT_DEPS = {
    "react", "react-native", "expo", "react-dom",
    "expo-asset", "expo-constants", "expo-file-system",
}

EXPO_SDK_VERSION = "51.0.0"

# Known-good dependency versions for Expo SDK 51 in the Snack environment.
# LLMs often hallucinate exact patch versions that don't exist on Snack's CDN,
# so we override to versions that are confirmed compatible.
_SNACK_VERSION_OVERRIDES: dict[str, str] = {
    "@react-navigation/native": "^6.1.9",
    "@react-navigation/native-stack": "^6.9.17",
    "@react-navigation/bottom-tabs": "^6.5.11",
    "@react-navigation/stack": "^6.3.20",
    "@react-navigation/drawer": "^6.6.6",
    "react-native-screens": "~3.31.1",
    "react-native-safe-area-context": "4.10.1",
    "react-native-gesture-handler": "~2.16.1",
    "react-native-reanimated": "~3.10.1",
    "@react-native-async-storage/async-storage": "1.23.1",
    "@expo/vector-icons": "^14.0.0",
    "expo-status-bar": "~1.12.1",
    "expo-font": "~12.0.0",
    "expo-linking": "~6.3.0",
    "expo-splash-screen": "~0.27.0",
    "expo-router": "~3.5.0",
}


@rad_bp.route("/api/rad/snack", methods=["POST"])
def rad_snack():
    """Push generated files to Expo Snack and return the Snack URL.

    Expects JSON body:
        files (list): [{path, content}] — generated project files.
        config (dict): {appName, appSlug} — app metadata.

    Returns:
        JSON with snackId, snackUrl, webUrl.
    """
    data = request.get_json(silent=True)
    if data is None:
        return jsonify({"error": "Request body must be valid JSON"}), 400

    files = data.get("files", [])
    config = data.get("config", {})

    if not files:
        return jsonify({"error": "No files provided"}), 400

    app_name = config.get("appName", "My App")

    # Build Snack file map — flatten paths into Snack's expected format
    snack_files: dict = {}
    pkg_json_content = None

    for f in files:
        path = f["path"]
        content = f["content"]
        snack_files[path] = {"type": "CODE", "contents": content}
        if path == "package.json":
            pkg_json_content = content

    # Extract dependencies from generated package.json
    manifest_deps: dict = {}
    snack_deps: dict = {}
    if pkg_json_content:
        try:
            pkg = json.loads(pkg_json_content)
            raw_deps = pkg.get("dependencies", {})
            for k, v in raw_deps.items():
                if k in _SNACK_IMPLICIT_DEPS:
                    continue
                # Use known-good version if available, otherwise fall back
                # to "*" so Snack resolves to whatever it supports.
                version = _SNACK_VERSION_OVERRIDES.get(k, "*")
                manifest_deps[k] = version
                snack_deps[k] = {"version": version}
        except json.JSONDecodeError:
            logger.warning("Could not parse generated package.json for deps")

    # Build Snack save payload
    # API expects: manifest (object w/ sdkVersion, name, dependencies),
    #              code (file map), dependencies (versioned map)
    payload = json.dumps({
        "manifest": {
            "sdkVersion": EXPO_SDK_VERSION,
            "name": app_name,
            "description": "Generated by Yumesorai RAD",
            "dependencies": manifest_deps,
        },
        "code": snack_files,
        "dependencies": snack_deps,
    }).encode("utf-8")

    try:
        req = urllib.request.Request(
            "https://api.expo.dev/v2/snack/save",
            data=payload,
            headers={
                "Content-Type": "application/json",
                "User-Agent": "Yumesorai-RAD/1.0",
            },
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=30) as resp:
            result = json.loads(resp.read().decode("utf-8"))

        snack_id = result.get("id", "")
        if not snack_id:
            return jsonify({"error": "Snack API returned no ID"}), 502

        return jsonify({
            "snackId": snack_id,
            "snackUrl": f"https://snack.expo.dev/{snack_id}",
            "webUrl": f"https://snack.expo.dev/{snack_id}",
        })

    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        logger.error("Snack API HTTP error %s: %s", e.code, body)
        return jsonify({"error": f"Snack API error: {e.code}"}), 502

    except Exception as e:
        logger.error("Snack push error: %s", e, exc_info=True)
        return jsonify({"error": f"Failed to push to Expo Snack: {str(e)}"}), 500
