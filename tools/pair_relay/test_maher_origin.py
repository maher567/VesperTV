"""Independent relay origin policy; no network access."""
import unittest
import ai_link


class IndependentOriginTests(unittest.TestCase):
    def test_normalizes_independent_origin(self):
        self.assertEqual(
            ai_link.independent_public_base("https://relay.example.test/"),
            "https://relay.example.test")

    def test_rejects_upstream_and_non_origin(self):
        for value in ("", "http://relay.example.test", "https://vespertv.app",
                      "https://pair.vespertv.app.", "https://relay.example.test/path",
                      "https://user@relay.example.test", "https://relay.example.test/?x=1"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                ai_link.independent_public_base(value)
