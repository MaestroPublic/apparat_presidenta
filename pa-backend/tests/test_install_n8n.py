import copy
import unittest
from unittest.mock import patch

from tools.install_n8n import DISPATCH, TICKS, N8n, check_existing, render, verify_import, workflow_id


class N8nInstallationTests(unittest.TestCase):
    def setUp(self):
        self.bound = render(
            "fixture", "http://pa-backend.pa-fixture.svc.cluster.local:8000/",
            {"id": "credential-1", "name": "PA fixture API"},
        )

    def test_links_are_bound_and_inactive(self):
        verify_import(list(self.bound.values()), self.bound)
        self.assertEqual(set(self.bound), {DISPATCH, *TICKS})
        self.assertEqual(len({flow["id"] for flow in self.bound.values()}), 7)
        for kind in TICKS:
            node = self.bound[kind]["nodes"][-1]
            self.assertEqual(node["parameters"]["workflowInputs"]["value"]["kind"], kind)
            self.assertEqual(
                node["parameters"]["workflowId"]["value"], self.bound[DISPATCH]["id"]
            )
        request = self.bound[DISPATCH]["nodes"][-1]
        self.assertEqual(request["credentials"]["httpHeaderAuth"]["id"], "credential-1")
        self.assertNotEqual(workflow_id("owner", DISPATCH), self.bound[DISPATCH]["id"])

    def test_missing_or_changed_binding_fails(self):
        rows = copy.deepcopy(list(self.bound.values()))
        rows[0]["nodes"][-1]["credentials"]["httpHeaderAuth"]["id"] = "wrong"
        with self.assertRaisesRegex(ValueError, "Credential"):
            verify_import(rows, self.bound)
        with self.assertRaisesRegex(ValueError, "did not retain"):
            verify_import(list(self.bound.values())[1:], self.bound)

    def test_collisions_and_published_workflows_fail(self):
        active = dict(self.bound[DISPATCH], activeVersionId="first")
        with self.assertRaisesRegex(ValueError, "Unpublish"):
            check_existing([active], self.bound)
        collision = dict(self.bound[DISPATCH], name="unrelated workflow")
        with self.assertRaisesRegex(ValueError, "collision"):
            check_existing([collision], self.bound)

    def test_bad_origin_fails_before_binding(self):
        for origin in ("file:///secret", "http://app.invalid/v1", "https://x@y.invalid"):
            with self.subTest(origin=origin), self.assertRaises(ValueError):
                render("fixture", origin, {"id": "a", "name": "test"})

    def test_explicit_kube_context_applies_to_remote_command(self):
        installer = N8n("pa-fixture", "deployment/n8n-main", "n8n-main", context="fixture-k3s")
        with patch("tools.install_n8n.subprocess.run") as run:
            run.return_value.stdout = "2.49.7\n"
            self.assertEqual(installer.run(["n8n", "--version"]), "2.49.7")
            self.assertEqual(run.call_args.args[0], [
                "kubectl", "--context", "fixture-k3s", "-n", "pa-fixture", "exec",
                "deployment/n8n-main", "-c", "n8n-main", "--", "n8n", "--version",
            ])
