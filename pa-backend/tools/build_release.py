"""Build the portable PA source package and its SHA-256 manifest."""

import hashlib
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


PACKAGE = Path(__file__).resolve().parents[1]
WORKSPACE = PACKAGE.parent
VERSION = "0.1.1"
PROMPTS = (
    "FedMeta_aiprompt.md", "PublicMeta_aiprompt.md", "TimelyMeta_aiprompt.md",
    "InsiderMeta_aiprompt.md", "MetaConsensus.md",
)
PACKAGE_DIRS = ("docs", "fixtures", "migrations", "n8n", "pa", "specs", "tests", "tools")
K3S_FILES = (
    "base/deployment.yaml", "base/kustomization.yaml", "base/migration.yaml",
    "fixture/kustomization.yaml", "fixture/n8n.yaml", "fixture/namespace.yaml",
    "fixture/network.yaml", "fixture/postgres.yaml", "fixture/redis.yaml", "fixture/storage.yaml",
    "owner/config-mount.yaml", "owner/ingress-policy.yaml", "owner/kustomization.yaml",
    "owner/migration-release.yaml", "owner/migration.env.example", "owner/namespace.yaml",
    "owner/omv-pv.example.yaml", "owner/runtime.env.example", "owner/runtime.example.json",
)
PACKAGE_ROOT_FILES = ("README.md", "Dockerfile", "Dockerfile.dockerignore", "requirements.txt", ".gitignore")
CHECKOUT_ROOT_FILES = ("README.md", ".gitignore", ".gitattributes")
TEXT_SUFFIXES = {".dockerignore", ".example", ".json", ".md", ".py", ".sh", ".sql", ".txt", ".yaml", ".yml"}


def files():
    selected = [PACKAGE / name for name in PACKAGE_ROOT_FILES]
    selected.extend(PACKAGE / "k3s" / name for name in K3S_FILES)
    selected.extend(WORKSPACE / name for name in CHECKOUT_ROOT_FILES)
    selected.extend(WORKSPACE / "02_AI_PROMPTS" / name for name in PROMPTS)
    selected.extend((WORKSPACE / "03_DATABASE").rglob("*.sql"))
    for directory in PACKAGE_DIRS:
        for path in (PACKAGE / directory).rglob("*"):
            parts = path.relative_to(PACKAGE).parts
            if (path.is_file() and path.suffix not in {".pyc", ".pyo"}
                    and "__pycache__" not in parts and not any(part.startswith(".") for part in parts)):
                selected.append(path)
    return sorted(selected)


def main():
    destination = PACKAGE / "dist"
    destination.mkdir(exist_ok=True)
    archive_path = destination / f"pa-backend-{VERSION}.zip"
    archive_temp = archive_path.with_suffix(".pending")
    try:
        with ZipFile(archive_temp, "w", compression=ZIP_DEFLATED) as archive:
            for path in files():
                if path.is_symlink() or not path.resolve().is_relative_to(WORKSPACE):
                    raise ValueError(f"Release input must be a regular workspace file: {path.name}")
                relative = path.relative_to(WORKSPACE)
                entry = ZipInfo(relative.as_posix(), date_time=(1980, 1, 1, 0, 0, 0))
                entry.create_system = 3
                entry.external_attr = 0o100644 << 16
                data = path.read_bytes()
                if relative.parts[0] != "03_DATABASE" and (path.suffix in TEXT_SUFFIXES or path.name in (".gitignore", ".gitattributes", "Dockerfile")):
                    data = data.replace(b"\r\n", b"\n")
                archive.writestr(entry, data, compress_type=ZIP_DEFLATED)
        with ZipFile(archive_temp) as archive:
            invalid = archive.testzip()
            if invalid:
                raise ValueError(f"Release archive checksum error: {invalid}")
        archive_temp.replace(archive_path)
    finally:
        archive_temp.unlink(missing_ok=True)
    sha256 = hashlib.sha256(archive_path.read_bytes()).hexdigest()
    archive_path.with_suffix(".zip.sha256").write_text(f"{sha256}  {archive_path.name}\n", encoding="ascii")
    print(f"{archive_path} ({sha256})")


if __name__ == "__main__":
    main()
