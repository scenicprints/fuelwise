"""Install the Upkeep ContentProvider into the generated Android project.

`android/` is regenerated from scratch on every CI build, so anything native
has to be copied in afterwards. Kept as a committed script rather than inline
YAML so it's readable, reviewable, and can be run by hand.

    python3 native/install_provider.py android

Idempotent: running it twice changes nothing.
"""

import os
import shutil
import sys

PACKAGE_DIR = os.path.join("app", "src", "main", "kotlin", "com", "fuelwise", "fuelwise")
MANIFEST = os.path.join("app", "src", "main", "AndroidManifest.xml")

PROVIDER = """        <provider
            android:name="com.fuelwise.fuelwise.UpkeepProvider"
            android:authorities="com.fuelwise.fuelwise.upkeep"
            android:exported="true"
            android:grantUriPermissions="false" />
"""


def main() -> int:
    android = sys.argv[1] if len(sys.argv) > 1 else "android"
    here = os.path.dirname(os.path.abspath(__file__))

    dest_dir = os.path.join(android, PACKAGE_DIR)
    os.makedirs(dest_dir, exist_ok=True)
    shutil.copyfile(
        os.path.join(here, "UpkeepProvider.kt"),
        os.path.join(dest_dir, "UpkeepProvider.kt"),
    )
    print("copied UpkeepProvider.kt ->", dest_dir)

    manifest = os.path.join(android, MANIFEST)
    with open(manifest, encoding="utf-8") as fh:
        src = fh.read()

    if "UpkeepProvider" in src:
        print("provider already declared")
        return 0

    if "</application>" not in src:
        print("ERROR: no </application> in", manifest)
        return 1

    src = src.replace("</application>", PROVIDER + "    </application>", 1)
    with open(manifest, "w", encoding="utf-8") as fh:
        fh.write(src)
    print("declared the provider in", manifest)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
