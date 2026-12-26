from ..utils.generate_device_settings import EMPTY_SCENE_SETTINGS
from ..utils.generate_device_settings import FRONT_SCENE_SETTINGS
from ..utils.generate_device_settings import RECORD_STREAM_SETTINGS
from ..utils.generate_device_settings import macro_delay_action
from ..utils.generate_device_settings import macro_settings
from ..utils.generate_device_settings import uuid
from ..utils.moblin import Moblin
from ..utils.test_case import TestCase

FRONT_SCENE_ID = uuid()
DISABLED_SCENE_ID = uuid()
BITRATE_PRESET_ID = uuid()
MACRO_ID = uuid()
STREAM_ID = uuid()
OTHER_STREAM_ID = uuid()


class RemoteControlTestCase(TestCase):
    def assert_ok(self, request: str, item_id: str):
        self.assert_in("ok", self.moblin.request_result({request: {"id": item_id}}))

    def assert_error(self, request: str, item_id: str):
        self.assert_in("error", self.moblin.request_result({request: {"id": item_id}}))


class RemoteControlUnknownIds(RemoteControlTestCase):
    """Set a scene, mic and bitrate preset, and start and stop a macro. Validate that known
    ids are answered ok and that unknown ids and a disabled scene are answered error.

    """

    def setup(self):
        self.moblin.import_settings(
            overrides={
                "scenes": [
                    {**FRONT_SCENE_SETTINGS, "id": FRONT_SCENE_ID},
                    {**EMPTY_SCENE_SETTINGS, "id": DISABLED_SCENE_ID, "enabled": False},
                ],
                "bitratePresets": [{"id": BITRATE_PRESET_ID, "bitrate": 5_000_000}],
                "macros": {"macros": [macro_settings(MACRO_ID, "Delay", [macro_delay_action(1)])]},
            }
        )

    def run(self):
        self.assert_ok("setScene", FRONT_SCENE_ID)
        self.moblin.wait_for_scene(FRONT_SCENE_ID)
        self.assert_error("setScene", DISABLED_SCENE_ID)
        self.assert_error("setScene", uuid())
        self.assert_equal(self.moblin.get_scene(), FRONT_SCENE_ID)
        self.assert_ok("setMic", self.moblin.get_mics()[0]["id"])
        self.assert_error("setMic", "unknown")
        self.assert_ok("setBitratePreset", BITRATE_PRESET_ID)
        self.assert_error("setBitratePreset", uuid())
        self.assert_ok("startMacro", MACRO_ID)
        self.assert_ok("stopMacro", MACRO_ID)
        self.assert_error("startMacro", uuid())
        self.assert_error("stopMacro", uuid())


class RemoteControlSetStream(RemoteControlTestCase):
    """Set the stream when idle and when recording. Validate that an unknown stream, and
    another stream when recording, are answered error and leave the current stream unchanged.

    """

    def setup(self):
        self.moblin.import_settings(
            overrides={
                "streams": [
                    {**RECORD_STREAM_SETTINGS, "id": STREAM_ID, "name": "Main"},
                    {**RECORD_STREAM_SETTINGS, "id": OTHER_STREAM_ID, "name": "Other", "enabled": False},
                ],
            }
        )

    def run(self):
        self.assert_error("setStream", uuid())
        self.assert_equal(self.moblin.get_current_stream_id(), STREAM_ID)
        self.moblin.start_recording()
        self.assert_ok("setStream", STREAM_ID)
        self.assert_error("setStream", OTHER_STREAM_ID)
        self.assert_equal(self.moblin.get_current_stream_id(), STREAM_ID)
        self.moblin.stop_recording()
        self.assert_ok("setStream", OTHER_STREAM_ID)
        self.assert_equal(self.moblin.get_current_stream_id(), OTHER_STREAM_ID)


def tests(moblin: Moblin):
    return [
        RemoteControlUnknownIds(moblin),
        RemoteControlSetStream(moblin),
    ]
