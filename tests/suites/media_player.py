import logging
import subprocess
import time
from array import array
from math import sqrt
from operator import mul
from pathlib import Path

from systest import wait_until
from systest_moblin.ffmpeg import FFMPEG_COMMAND
from systest_moblin.ffmpeg import ffmpeg_run

from ..utils.generate_device_settings import RECORD_STREAM_SETTINGS
from ..utils.generate_device_settings import CameraPosition
from ..utils.generate_device_settings import mic_id
from ..utils.generate_device_settings import uuid
from ..utils.moblin import Moblin
from ..utils.moblin import Recorder
from ..utils.test_case import TestCase
from ..utils.utils import FILES_DIR

LOGGER = logging.getLogger(__name__)
MEDIA_FILE = FILES_DIR / "media-player-audio.mp4"
SAMPLE_RATE = 4000
RECORD_SECONDS = 18
CHECK_START_SECONDS = 2
CHECK_SECONDS = 12
MINIMUM_SIMILARITY = 0.85
MINIMUM_MATCHING_SECONDS = 10


def create_test_clip():
    left_beeps = "if(lt(mod(t,1),0.85),0.32*sin(2*PI*(180+44*mod(7*floor(t),6)+6*floor(t/6))*mod(t,1)),0)"
    right_beeps = "if(lt(mod(t,1),0.85),0.32*sin(2*PI*(230+29*mod(5*floor(t),7)+5*floor(t/7))*mod(t,1)),0)"
    ffmpeg_run(
        "-f",
        "lavfi",
        "-i",
        "testsrc=size=240x136:rate=12",
        "-f",
        "lavfi",
        "-i",
        f"aevalsrc=exprs='{left_beeps}|{right_beeps}':s=44100:c=stereo",
        "-vf",
        "drawtext=fontsize=16:fontcolor=white:box=1:boxcolor=black:text='Audio test %{pts\\:hms}':x=6:y=6",
        "-t",
        "24",
        "-c:v",
        "libx264",
        "-profile:v",
        "baseline",
        "-pix_fmt",
        "yuv420p",
        "-crf",
        "34",
        "-c:a",
        "aac",
        "-b:a",
        "32k",
        "-movflags",
        "+faststart",
        str(MEDIA_FILE),
    )


def read_audio(path: Path, channel: int | None = None) -> array:
    command = [*FFMPEG_COMMAND, "-v", "error", "-i", str(path), "-map", "0:a:0"]
    if channel is not None:
        command += ["-af", f"pan=mono|c0=c{channel}"]
    command += ["-ac", "1", "-ar", str(SAMPLE_RATE), "-f", "s16le", "-"]
    return array("h", subprocess.check_output(command))


def similarity(first: array, second: array) -> float:
    energy = sum(map(mul, first, first)) * sum(map(mul, second, second))
    return sum(map(mul, first, second)) / sqrt(energy) if energy else 0.0


def matching_seconds(recorded: array, reference: array) -> int:
    check_start = CHECK_START_SECONDS * SAMPLE_RATE
    samples = recorded[check_start : check_start + CHECK_SECONDS * SAMPLE_RATE]
    stride = 163
    sparse = samples[::stride]
    _, offset = max(
        (similarity(sparse, reference[index : index + len(samples) : stride]), index)
        for index in range(len(reference) - len(samples) + 1)
    )
    matches = 0
    for start in range(0, len(samples), SAMPLE_RATE):
        block = samples[start : start + SAMPLE_RATE]
        if any(
            similarity(block, reference[index : index + SAMPLE_RATE]) >= MINIMUM_SIMILARITY
            for index in range(max(offset + start - 1, 0), offset + start + 2)
        ):
            matches += 1
    return matches


class MediaPlayerAudio(TestCase):
    """Record Media Player audio and verify that it matches the source clip."""

    def __init__(self, moblin: Moblin):
        super().__init__(moblin)
        self._playing = False

    def setup(self):
        create_test_clip()
        scene_id = uuid()
        player_id = uuid()
        file_id = uuid()
        self.moblin.import_settings(
            overrides={
                "streams": [RECORD_STREAM_SETTINGS],
                "scenes": [
                    {"name": "Idle", "enabled": True, "cameraPosition": CameraPosition.NONE},
                    {
                        "id": scene_id,
                        "name": "Media Player Audio",
                        "enabled": True,
                        "cameraPosition": CameraPosition.MEDIA_PLAYER,
                        "mediaPlayerCameraId": player_id,
                        "overrideMic": True,
                        "micId": mic_id(player_id),
                    },
                ],
                "mediaPlayers": {
                    "players": [
                        {
                            "id": player_id,
                            "name": "Test player",
                            "autoSelectMic": False,
                            "playlist": [{"id": file_id, "name": "Audio test clip"}],
                        }
                    ]
                },
            },
            files={f"Medias/{file_id}.mp4": MEDIA_FILE},
        )
        self.moblin.set_scene_id(scene_id)
        self.moblin.wait_for_scene(scene_id)
        wait_until(
            lambda: self.moblin.get_state().get("mic") == mic_id(player_id),
            "the Media Player mic to be selected",
        )

    def teardown(self):
        try:
            if self._playing:
                self.moblin.set_media_player_playing(False)
        finally:
            super().teardown()

    def run(self):
        self._playing = True
        self.assert_in("ok", self.moblin.set_media_player_playing(True))
        self.moblin.wait_for_audio_level(lambda level: -30 < level <= 0, "Media Player audio to be audible")
        with Recorder(self.moblin, f"{self.name}.mp4") as recorder:
            time.sleep(RECORD_SECONDS)
        self.assert_in("ok", self.moblin.set_media_player_playing(False))
        self._playing = False
        recorded = read_audio(recorder.recording, channel=0)
        self.assert_greater_equal(
            len(recorded), (CHECK_START_SECONDS + CHECK_SECONDS) * SAMPLE_RATE, "The recording is too short."
        )
        matches = max(matching_seconds(recorded, read_audio(MEDIA_FILE, channel)) for channel in (0, 1, None))
        LOGGER.info("Media Player recording matches the source in %s/%s seconds.", matches, CHECK_SECONDS)
        self.assert_greater_equal(
            matches, MINIMUM_MATCHING_SECONDS, f"Matching seconds out of {CHECK_SECONDS}."
        )


def tests(moblin: Moblin):
    return [MediaPlayerAudio(moblin)]
