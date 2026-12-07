from zipfile import ZipFile

from tools import build_release


def test_release_keeps_owner_local_files_out(tmp_path, monkeypatch):
    package = tmp_path / "pa-backend"
    monkeypatch.setattr(build_release, "PACKAGE", package)
    monkeypatch.setattr(build_release, "WORKSPACE", tmp_path)

    for path in build_release.files():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("public fixture\n", encoding="utf-8")

    for path in (
        package / "k3s/owner/local/approved-config.json",
        package / "k3s/owner/local/real-secret.yaml",
        package / "k3s/owner/runtime.secret.env",
        package / "k3s/fixture/local/kubeconfig.yaml",
    ):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("fixture-only secret sentinel\n", encoding="utf-8")

    build_release.main()

    with ZipFile(package / "dist" / f"pa-backend-{build_release.VERSION}.zip") as archive:
        packaged = {name for name in archive.namelist() if name.startswith("pa-backend/k3s/")}
        assert packaged == {f"pa-backend/k3s/{name}" for name in build_release.K3S_FILES}
        dockerfile = archive.getinfo("pa-backend/Dockerfile")
        assert dockerfile.create_system == 3
        assert (dockerfile.external_attr >> 16) & 0o777 == 0o644
