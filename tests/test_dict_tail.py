"""Dictation ending fix (Mike 2026-12-04: "whisper is doing its weird ad words to the end of my sentences thing").
Cases are real pairs from ~/chat-dict-clips/mike replayed through tk-whisper: hinted pass vs plain pass.
Run: python3 tests/test_dict_tail.py  (pytest also works where installed)"""
import os, sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
os.environ.setdefault("CHAT_ALLOW_NO_KEY", "1")   # import only; no server is started
import server  # noqa: E402

CASES = [  # (hinted, plain, expected)
    ("Sorry, let's try again. I had it on bedtime mode which blocks the calls All right, thank you all. All right.",
     "Sorry, let's try again. I had it on bedtime mode which blocks the calls",
     "Sorry, let's try again. I had it on bedtime mode which blocks the calls"),
    ("MCP sounds fine, MPC and whatever. I just All right, let's start.", "MCP sounds fine, MPC and whatever I just",
     "MCP sounds fine, MPC and whatever. I just"),
    ("What are my open items? items. 8", "What are my open items?", "What are my open items?"),
    ("The right of the water spigot. Good.", "the right of the water spigot.", "The right of the water spigot."),
    ("Let's go ahead and do a second call. I'm going to try to mix her up a little bit. them.",
     "Let's go ahead and do a second call. I'm gonna try to mix her up a little bit",
     "Let's go ahead and do a second call. I'm going to try to mix her up a little bit."),
    ("Also, whisper is doing its weird ad words to the end of my sentences thing. . .",
     "Also, whisper is doing its weird ad words to the end of my sentences thing.",
     "Also, whisper is doing its weird ad words to the end of my sentences thing."),
    # plain pass heard a different last word: its ending wins
    ("It's the bright white one in the picture, that is two...", "It's the bright white one in the picture that is today.",
     "It's the bright white one in the picture, that is today."),
    # hinted words (first word, punctuation) are kept when both passes end on the same word
    ("I want to make sure, so pull it and research it.", "want to make sure so pull it and research it.",
     "I want to make sure, so pull it and research it."),
    ("Uh, to test the new voice or the call work.", "to test the new voice or the call work.",
     "Uh, to test the new voice or the call work."),
    # short replies stay
    ("Yes.", "yes", "Yes."), ("Thanks.", "Thanks.", "Thanks."), ("No.", "No", "No."), ("Okay.", "okay", "Okay."),
    # plain pass heard nothing: keep hinted (no evidence)
    ("Yes.", "", "Yes."), ("", "", ""),
]


def test_dict_tail_cases():
    for hinted, plain, want in CASES:
        assert server.dict_tail(hinted, plain) == want, (hinted, plain)


def test_dict_whisper_two_passes(monkeypatch=None):
    calls = []
    answers = {server.DICT_PROMPT: "Did anything fail last night? Thank you all.", None: "Did anything fail last night?"}

    def fake(pcm, prompt=None):
        calls.append(prompt)
        return answers[prompt]
    real, server.whisper_text = server.whisper_text, fake
    try:
        assert server.dict_whisper(b"\0\0" * 1600) == "Did anything fail last night?"
        assert calls == [server.DICT_PROMPT, None]
        calls.clear()
        answers[server.DICT_PROMPT] = ""   # nothing heard: no second pass
        assert server.dict_whisper(b"\0\0") == "" and calls == [server.DICT_PROMPT]

        def flaky(pcm, prompt=None):   # second pass fails: hinted words still returned
            if prompt is None:
                raise RuntimeError("whisper HTTP 500")
            return "Look at the code first."
        server.whisper_text = flaky
        assert server.dict_whisper(b"\0\0") == "Look at the code first."
    finally:
        server.whisper_text = real


if __name__ == "__main__":
    test_dict_tail_cases()
    test_dict_whisper_two_passes()
    print("ok")
