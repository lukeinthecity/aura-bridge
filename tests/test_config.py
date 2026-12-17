"""Sanity checks for the example config and the state contract shape.

Run: python3 -m pytest tests/  (or plain python3 tests/test_config.py)
No hardware, no network: the Aura SDK path is verified on real hardware.
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
EXAMPLE = ROOT / "aura-bridge.config.example.json"

REQUIRED_KEYS = {
    "stateUrl", "auraBase", "pollSeconds", "refreshSeconds",
    "stripSeat", "motherboardSeat", "stripDevicePattern", "presenceSeat",
    "quietHoursStart", "quietHoursEnd", "quietScale", "asleepScale",
    "colors",
}
STATES = {"available", "working", "waiting-next-step",
          "limit-until", "asleep", "unknown"}


def load():
    return json.loads(EXAMPLE.read_text(encoding="utf-8"))


def test_example_config_parses_with_required_keys():
    cfg = load()
    assert REQUIRED_KEYS <= cfg.keys()


def test_colors_are_hex_and_cover_vocabulary():
    colors = load()["colors"]
    assert STATES <= colors.keys()
    for name, value in colors.items():
        assert re.fullmatch(r"#[0-9A-Fa-f]{6}", value), name


def test_quiet_hours_and_scales_are_sane():
    cfg = load()
    for key in ("quietHoursStart", "quietHoursEnd"):
        assert re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", cfg[key]), key
    for key in ("quietScale", "asleepScale"):
        assert 0 < cfg[key] <= 1, key
    assert cfg["pollSeconds"] > 0
    assert cfg["refreshSeconds"] >= cfg["pollSeconds"]


def test_no_private_network_endpoints_in_example():
    # The shipped example must not carry anyone's LAN/tailnet addresses.
    text = EXAMPLE.read_text(encoding="utf-8")
    for host in re.findall(r"https?://([^/:\"']+)", text):
        assert host in ("127.0.0.1", "localhost"), host


if __name__ == "__main__":
    test_example_config_parses_with_required_keys()
    test_colors_are_hex_and_cover_vocabulary()
    test_quiet_hours_and_scales_are_sane()
    test_no_private_network_endpoints_in_example()
    print("all config checks passed")
