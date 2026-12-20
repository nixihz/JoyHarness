import os
import plistlib
import re
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class InstallationTests(unittest.TestCase):
    def test_install_rejects_unknown_arguments(self) -> None:
        with tempfile.TemporaryDirectory() as temporary_directory:
            environment = os.environ.copy()
            environment["HOME"] = temporary_directory
            result = subprocess.run(
                [str(ROOT / "scripts" / "install.sh"), "--launch"],
                env=environment, capture_output=True, text=True,
            )

        self.assertEqual(result.returncode, 2)
        self.assertIn("usage:", result.stderr)

    def test_install_accepts_the_no_launch_option(self) -> None:
        with tempfile.TemporaryDirectory() as temporary_directory:
            stub_directory = Path(temporary_directory) / "bin"
            stub_directory.mkdir()
            stub = stub_directory / "swift"
            stub.write_text('#!/bin/sh\n[ "$1" = build ] && exit 83\nexit 1\n', encoding="utf-8")
            stub.chmod(0o755)
            environment = os.environ.copy()
            environment["HOME"] = temporary_directory
            environment["PATH"] = f"{stub_directory}{os.pathsep}{environment['PATH']}"
            result = subprocess.run(
                [str(ROOT / "scripts" / "install.sh"), "--no-launch"],
                env=environment, capture_output=True, text=True,
            )

        # Only the build stub returns 83.
        self.assertEqual(result.returncode, 83, result.stderr)

    def test_joycon_pointer_verifier_has_passing_self_test(self) -> None:
        subprocess.run([str(ROOT / "scripts/verify_joycon_pointer.sh"), "--self-test"], check=True)

    def test_shared_stop_step_terminates_bundle_process_by_full_path(self) -> None:
        with tempfile.TemporaryDirectory() as temporary_directory:
            executable = (
                Path(temporary_directory)
                / "Joy Harness.app"
                / "Contents"
                / "MacOS"
                / "JoyHarness"
            )
            executable.parent.mkdir(parents=True)
            executable.symlink_to("/usr/bin/yes")
            process = subprocess.Popen(
                [str(executable)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            self.addCleanup(process.wait)
            self.addCleanup(process.kill)

            environment = os.environ.copy()
            environment["JOY_HARNESS_PROCESS_PATTERN"] = (
                f"^{re.escape(str(executable))}$"
            )
            subprocess.run(
                [str(ROOT / "scripts" / "stop_joy_harness_instances.sh")],
                check=True,
                env=environment,
                capture_output=True,
                text=True,
            )

            self.assertLess(process.wait(timeout=2), 0)

    def test_signing_step_produces_a_valid_app_bundle(self) -> None:
        with tempfile.TemporaryDirectory() as temporary_directory:
            app = Path(temporary_directory) / "Fixture.app"
            executable = app / "Contents" / "MacOS" / "Fixture"
            executable.parent.mkdir(parents=True)
            executable.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            executable.chmod(0o755)
            with (app / "Contents" / "Info.plist").open("wb") as plist_file:
                plistlib.dump(
                    {
                        "CFBundleExecutable": "Fixture",
                        "CFBundleIdentifier": "tech.joyharness.fixture",
                        "CFBundleName": "Fixture",
                        "CFBundlePackageType": "APPL",
                    },
                    plist_file,
                )

            environment = os.environ.copy()
            environment["JOY_HARNESS_SIGNING_IDENTITY"] = "-"
            plugins = app / "Contents" / "PlugIns"
            subprocess.run(
                [str(ROOT / "scripts/build_microphone_driver.sh"), str(plugins), "distribution"],
                check=True, env=environment, capture_output=True, text=True,
            )
            driver = plugins / "JoyHarnessMicrophone.driver"
            driver_signature = subprocess.run(
                ["codesign", "-dvv", str(driver)], check=True, capture_output=True, text=True,
            ).stderr
            subprocess.run(
                [
                    str(ROOT / "scripts" / "sign_macos_app.sh"),
                    str(app),
                    "tech.joyharness.fixture",
                ],
                check=True,
                env=environment,
                capture_output=True,
                text=True,
            )
            # Signing the outer app must preserve the nested driver's identity and hash.
            signed_driver = subprocess.run(
                ["codesign", "-dvv", str(driver)], check=True, capture_output=True, text=True,
            ).stderr
            self.assertEqual(signed_driver, driver_signature)
            self.assertIn("Identifier=tech.keli.joyharness.microphone", signed_driver)
            subprocess.run(
                ["codesign", "--verify", "--deep", "--strict", str(app)],
                check=True,
                capture_output=True,
                text=True,
            )

    def test_local_signing_does_not_fall_back_to_ad_hoc(self) -> None:
        with tempfile.TemporaryDirectory() as temporary_directory:
            app = Path(temporary_directory) / "Untouched.app"
            app.mkdir()
            marker = app / "marker"
            marker.write_text("previous build", encoding="utf-8")
            environment = dict(os.environ, HOME=temporary_directory, JOY_HARNESS_SIGNING_IDENTITY="-")
            result = subprocess.run(
                [str(ROOT / "scripts/sign_macos_app.sh"), str(app),
                 "tech.joyharness.fixture", "local"],
                env=environment,
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 2)
            self.assertIn("trust", result.stderr)
            self.assertEqual(list(app.iterdir()), [marker])
            self.assertEqual(marker.read_text(encoding="utf-8"), "previous build")


if __name__ == "__main__":
    unittest.main()
