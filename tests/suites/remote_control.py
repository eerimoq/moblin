from ..utils.generate_device_settings import EMPTY_SCENE_SETTINGS
from ..utils.generate_device_settings import FRONT_SCENE_SETTINGS
from ..utils.generate_device_settings import RECORD_STREAM_SETTINGS
from ..utils.generate_device_settings import macro_delay_action
from ..utils.generate_device_settings import macro_settings
from ..utils.generate_device_settings import text_widget_settings
from ..utils.generate_device_settings import uuid
from ..utils.moblin import Moblin
from ..utils.test_case import TestCase

FRONT_SCENE_ID = uuid()
DISABLED_SCENE_ID = uuid()
BITRATE_PRESET_ID = uuid()
MACRO_ID = uuid()
OTHER_MACRO_ID = uuid()
CREATED_MACRO_ID = uuid()
WIDGET_ID = uuid()
STREAM_ID = uuid()
OTHER_STREAM_ID = uuid()


class RemoteControlTestCase(TestCase):
    def assert_ok(self, request: str, item_id: str):
        self.assert_request_ok(request, {"id": item_id})

    def assert_error(self, request: str, item_id: str):
        self.assert_request_error(request, {"id": item_id})

    def assert_request_ok(self, request: str, arguments: dict):
        self.assert_in("ok", self.moblin.request_result({request: arguments}))

    def assert_request_error(self, request: str, arguments: dict):
        self.assert_in("error", self.moblin.request_result({request: arguments}))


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
        self.moblin.set_stream(OTHER_STREAM_ID)
        self.assert_equal(self.moblin.get_current_stream_id(), OTHER_STREAM_ID)


class RemoteControlPatch(RemoteControlTestCase):
    """Patch a scene, a widget, a stream and the chat settings. Validate that only the patched
    members change and that an unknown id is answered error.

    """

    def setup(self):
        self.moblin.import_settings(
            overrides={
                "scenes": [{**FRONT_SCENE_SETTINGS, "id": FRONT_SCENE_ID}],
                "widgets": [text_widget_settings("Text", WIDGET_ID, {"formatString": "Text"})],
                "streams": [
                    {**RECORD_STREAM_SETTINGS, "id": STREAM_ID, "name": "Main"},
                    {**RECORD_STREAM_SETTINGS, "id": OTHER_STREAM_ID, "name": "Other", "enabled": False},
                ],
            }
        )

    def get_scene(self) -> dict:
        return next(scene for scene in self.moblin.get_scenes() if scene["id"] == FRONT_SCENE_ID)

    def get_widget(self) -> dict:
        return next(widget for widget in self.moblin.get_widgets() if widget["id"] == WIDGET_ID)

    def run(self):
        scene = self.get_scene()
        self.assert_request_ok("patchScene", {"id": FRONT_SCENE_ID, "patch": {"name": "Patched"}})
        self.assert_equal(self.get_scene(), {**scene, "name": "Patched"})
        self.assert_request_error("patchScene", {"id": uuid(), "patch": {"name": "Patched"}})
        widget = self.get_widget()
        self.assert_request_ok(
            "patchWidget",
            {"id": WIDGET_ID, "patch": {"text": {"formatString": "Patched"}}, "secrets": True},
        )
        self.assert_equal(
            self.get_widget(), {**widget, "text": {**widget["text"], "formatString": "Patched"}}
        )
        self.assert_request_error(
            "patchWidget", {"id": uuid(), "patch": {"name": "Patched"}, "secrets": True}
        )
        stream = self.moblin.get_stream(OTHER_STREAM_ID)
        self.assert_request_ok(
            "patchStream", {"id": OTHER_STREAM_ID, "patch": {"name": "Patched"}, "secrets": True}
        )
        self.assert_equal(self.moblin.get_stream(OTHER_STREAM_ID), {**stream, "name": "Patched"})
        self.assert_request_error(
            "patchStream", {"id": uuid(), "patch": {"name": "Patched"}, "secrets": True}
        )
        chat = self.moblin.get_chat()
        self.assert_request_ok("patchChat", {"patch": {"fontSize": 30}, "secrets": True})
        self.assert_equal(self.moblin.get_chat(), {**chat, "fontSize": 30})


class RemoteControlMacros(RemoteControlTestCase):
    """Create, update, patch, reorder and delete macros. Validate the macros after each change
    and that a duplicate, an unknown id and an incomplete order are answered error.

    """

    def setup(self):
        self.moblin.import_settings(
            overrides={
                "macros": {
                    "macros": [
                        macro_settings(MACRO_ID, "First", [macro_delay_action(1)]),
                        macro_settings(OTHER_MACRO_ID, "Second", [macro_delay_action(1)]),
                    ]
                },
            }
        )

    def assert_macros(self, names: list[str]):
        self.assert_equal([macro["name"] for macro in self.moblin.get_macros()], names)

    def run(self):
        created_macro = macro_settings(CREATED_MACRO_ID, "Third", [macro_delay_action(1)])
        self.assert_request_ok("createMacro", {"macro": created_macro})
        self.assert_request_error("createMacro", {"macro": created_macro})
        self.assert_macros(["First", "Second", "Third"])
        macro = self.moblin.get_macros()[2]
        self.assert_request_ok("updateMacro", {"macro": {**macro, "name": "Updated"}})
        self.assert_request_error("updateMacro", {"macro": {**macro, "id": uuid()}})
        self.assert_equal(self.moblin.get_macros()[2], {**macro, "name": "Updated"})
        macro = self.moblin.get_macros()[0]
        self.assert_request_ok("patchMacro", {"id": MACRO_ID, "patch": {"name": "Patched"}})
        self.assert_request_error("patchMacro", {"id": uuid(), "patch": {"name": "Patched"}})
        self.assert_equal(self.moblin.get_macros()[0], {**macro, "name": "Patched"})
        self.assert_request_ok("setMacrosOrder", {"ids": [CREATED_MACRO_ID, MACRO_ID, OTHER_MACRO_ID]})
        self.assert_request_error("setMacrosOrder", {"ids": [MACRO_ID, OTHER_MACRO_ID]})
        self.assert_macros(["Updated", "Patched", "Second"])
        self.assert_ok("deleteMacro", OTHER_MACRO_ID)
        self.assert_error("deleteMacro", OTHER_MACRO_ID)
        self.assert_macros(["Updated", "Patched"])


def tests(moblin: Moblin):
    return [
        RemoteControlUnknownIds(moblin),
        RemoteControlSetStream(moblin),
        RemoteControlPatch(moblin),
        RemoteControlMacros(moblin),
    ]
