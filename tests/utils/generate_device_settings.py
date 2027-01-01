import json
import zipfile
from enum import StrEnum
from pathlib import Path
from uuid import uuid7

import requests

from .config import REMOTE_CONTROL_PASSWORD
from .config import WEB_REMOTE_CONTROL_PORT
from .config import Config
from .utils import TEST_DIR

MODELS_BASE_URL = "https://mys-lang.org/moblin-test"
CACHE_DIR = TEST_DIR / "cache"


class SceneName(StrEnum):
    BACK = "Back"
    EMPTY = "Empty"
    FRONT = "Front"
    SCREEN = "Screen"


class CameraPosition(StrEnum):
    BACK = "back"
    FRONT = "front"
    NONE = "none"
    RIST = "rist"
    RTMP = "rtmp"
    RTSP = "rtsp"
    SCREEN_CAPTURE = "screenCapture"
    SRTLA = "srtla"
    SRT_CLIENT = "srtClient"
    WHEP = "whep"
    WHIP = "whip"


class WidgetType(StrEnum):
    ALERTS = "alerts"
    BINGO_CARD = "bingoCard"
    BROWSER = "browser"
    CHAT = "chat"
    CHAT_EMOTE_COMBO = "chatEmoteCombo"
    IMAGE = "image"
    MAP = "map"
    PNG_TUBER = "pngTuber"
    POMODORO_TIMER = "pomodoroTimer"
    QR_CODE = "qrCode"
    SCENE = "scene"
    SCOREBOARD = "scoreboard"
    SLIDESHOW = "slideshow"
    SNAPSHOT = "snapshot"
    TEXT = "text"
    VIDEO_SOURCE = "videoSource"
    V_TUBER = "vTuber"
    WHEEL_OF_LUCK = "wheelOfLuck"


class VTuberType(StrEnum):
    LIVE_2D = "live2D"
    VRM = "vrm"


class Alignment(StrEnum):
    BOTTOM_LEFT = "bottomLeft"
    BOTTOM_RIGHT = "bottomRight"
    CENTER = "center"
    TOP_CENTER = "topCenter"
    TOP_LEFT = "topLeft"
    TOP_RIGHT = "topRight"


class BrowserSource(StrEnum):
    FILES = "files"
    URL = "url"


class BrowserMode(StrEnum):
    AUDIO_AND_VIDEO_ONLY = "audioAndVideoOnly"
    AUDIO_ONLY = "audioOnly"
    PERIODIC_AUDIO_AND_VIDEO = "periodicAudioAndVideo"


class VideoCodec(StrEnum):
    H264 = "h264avc"
    H265 = "h265hevc"


class AudioCodec(StrEnum):
    AAC = "aac"
    OPUS = "opus"


class ColorRange(StrEnum):
    FULL = "full"
    LIMITED = "limited"


class BitrateRateControl(StrEnum):
    ABR = "abr"
    CBR = "cbr"
    VBR = "vbr"


class SrtlaImplementation(StrEnum):
    CLASSIC = "classic"
    EXPERIMENTAL = "experimental"


class VideoEffectType(StrEnum):
    LUT = "lut"
    SHAPE = "shape"


class ColorSpace(StrEnum):
    SRGB = "srgb"
    P3_D65 = "p3D65"
    HLG_BT2020 = "hlgBt2020"
    APPLE_LOG = "appleLog"


class ColorLutType(StrEnum):
    PNG = "disk"
    CUBE = "diskCube"


class GraphicsImplementation(StrEnum):
    CORE_IMAGE = "coreImage"
    METAL_PETAL = "metalPetal"


class VideoStabilizationMode(StrEnum):
    OFF = "off"
    STANDARD = "standard"
    CINEMATIC = "cinematic"
    CINEMATIC_EXTENDED_ENHANCED = "cinematicExtendedEnhanced"


class DjiDeviceUrlType(StrEnum):
    SERVER = "server"
    CUSTOM = "custom"


class DjiDeviceResolution(StrEnum):
    R1080P = "r1080p"
    R720P = "r720p"
    R480P = "r480p"


class MacroActionFunction(StrEnum):
    SCENE = "scene"
    MUTE = "mute"
    DELAY = "delay"
    MACRO = "macro"
    IF = "ifCondition"
    WAIT_FOR_EVENT = "waitForEvent"


class MacroEvent(StrEnum):
    TWITCH_FOLLOW = "twitchFollow"
    TWITCH_SUBSCRIPTION = "twitchSubscription"
    TWITCH_GIFT_SUBSCRIPTION = "twitchGiftSubscription"
    TWITCH_RESUBSCRIPTION = "twitchResubscription"
    TWITCH_REWARD = "twitchReward"
    TWITCH_RAID = "twitchRaid"
    TWITCH_CHEER = "twitchCheer"
    TWITCH_WATCH_STREAK = "twitchWatchStreak"
    KICK_SUBSCRIPTION = "kickSubscription"
    KICK_GIFT_SUBSCRIPTIONS = "kickGiftSubscriptions"
    KICK_REWARD = "kickReward"
    KICK_HOST = "Kick host"
    KICK_KICKS = "kickKicks"
    STREAM_STARTED = "goLive"
    STREAM_STOPPED = "end"
    RECORDING_STARTED = "startRecording"
    RECORDING_STOPPED = "stopRecording"
    SCENE_SWITCHED = "switchScene"


class MacroRepeatMode(StrEnum):
    OFF = "off"
    COUNT = "count"
    FOREVER = "forever"


class MacroIfComparison(StrEnum):
    EQUAL = "equal"
    NOT_EQUAL = "notEqual"
    LESS_THAN = "lessThan"
    LESS_EQUAL = "lessEqual"
    GREATER_THAN = "greaterThan"
    GREATER_EQUAL = "greaterEqual"
    CONTAINS = "contains"


class QuickButtonType(StrEnum):
    CAMERA_PREVIEW = "cameraPreview"


class Resolution(StrEnum):
    FULL_HD = "r1920x1080"
    QUAD_HD_4_3 = "r1920x1440"
    QUAD_HD = "r2560x1440"
    ULTRA_HD = "r3840x2160"

    def dimensions(self) -> str:
        return self.removeprefix("r")

    def size(self) -> tuple[int, int]:
        width, height = self.dimensions().split("x")
        return int(width), int(height)


BACK_SCENE_SETTINGS = {
    "name": SceneName.BACK,
    "cameraPosition": CameraPosition.BACK,
    "enabled": True,
}
EMPTY_SCENE_SETTINGS = {
    "name": SceneName.EMPTY,
    "cameraPosition": CameraPosition.NONE,
    "enabled": True,
}
FRONT_SCENE_SETTINGS = {
    "name": SceneName.FRONT,
    "cameraPosition": CameraPosition.FRONT,
    "enabled": True,
}
SCREEN_SCENE_SETTINGS = {
    "name": SceneName.SCREEN,
    "cameraPosition": CameraPosition.SCREEN_CAPTURE,
    "enabled": True,
}
RECORD_STREAM_SETTINGS = {
    "enabled": True,
    "fps": 30,
    "resolution": Resolution.FULL_HD,
    "recording": {"videoCodec": VideoCodec.H265},
}


def uuid() -> str:
    return str(uuid7()).upper()


def mic_id(stream_id: str) -> str:
    return f"{stream_id} 0"


def mics_settings(mics: list[dict], delay: float):
    return {"all": [mic_settings(mic, delay) for mic in mics]}


def mic_settings(mic: dict, delay: float):
    input_uid, data_source_id = mic["id"].rsplit(" ", 1)
    return {
        "name": mic["name"],
        "inputUid": input_uid,
        "dataSourceID": int(data_source_id) if data_source_id != "0" else None,
        "delay": delay,
    }


def dji_device_settings(rtmp_stream_id: str, dji_camera: dict):
    return {
        "name": "Camera",
        "bluetoothPeripheralName": dji_camera["bluetooth-peripheral-name"],
        "bluetoothPeripheralId": dji_camera["bluetooth-peripheral-id"],
        "wifiSsid": dji_camera["wifi-ssid"],
        "wifiPassword": dji_camera["wifi-password"],
        "model": dji_camera["model"],
        "rtmpUrlType": DjiDeviceUrlType.SERVER,
        "serverRtmpStreamId": rtmp_stream_id,
        "resolution": DjiDeviceResolution.R1080P,
        "fps": 30,
        "bitrate": 6_000_000,
        "videoCodec": VideoCodec.H265,
        "autoRestartStream": True,
        "isStarted": True,
    }


def download_model(name: str) -> Path:
    path = CACHE_DIR / name
    if not path.exists():
        url = f"{MODELS_BASE_URL}/{name}"
        print(f"Downloading '{url}'...")
        response = requests.get(url, timeout=60)
        response.raise_for_status()
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        path.write_bytes(response.content)
    return path


def download_zipped_model(name: str) -> Path:
    directory = CACHE_DIR / Path(name).stem
    if not directory.exists():
        with zipfile.ZipFile(download_model(name)) as archive:
            archive.extractall(directory)
    return directory


def scene_widget_settings(
    widget_id: str,
    x: float,
    y: float,
    size: float,
    alignment: Alignment = Alignment.TOP_LEFT,
    crop: tuple[float, float, float, float] = (0, 0, 1, 1),
):
    crop_x, crop_y, crop_width, crop_height = crop
    return {
        "widgetId": widget_id,
        "alignment": alignment,
        "x": x,
        "y": y,
        "size": size,
        "cropX": crop_x,
        "cropY": crop_y,
        "cropWidth": crop_width,
        "cropHeight": crop_height,
        "migrated": True,
        "migrated2": True,
        "centerOffsetMigrated": True,
    }


def video_source_widget_settings(name: str, widget_id: str, video_source):
    return {
        "id": widget_id,
        "name": name,
        "type": WidgetType.VIDEO_SOURCE,
        "enabled": True,
        "videoSource": video_source,
    }


def text_widget_settings(name: str, widget_id: str, text):
    return {
        "id": widget_id,
        "name": name,
        "type": WidgetType.TEXT,
        "enabled": True,
        "text": text,
    }


def alerts_widget_settings(name: str, widget_id: str, image_id: str, sound_id: str):
    alert = {"imageId": image_id, "soundId": sound_id}
    return {
        "id": widget_id,
        "name": name,
        "type": WidgetType.ALERTS,
        "enabled": True,
        "alerts": {
            "twitch": {
                "follows": alert,
                "subscriptions": alert,
                "raids": alert,
                "cheers": alert,
                "cheerBits": [{"bits": 1, "alert": alert}],
            }
        },
    }


def chat_widget_settings(name: str, widget_id: str, font_size: float, **chat):
    return {
        "id": widget_id,
        "name": name,
        "type": WidgetType.CHAT,
        "enabled": True,
        "chat": {"fontSize": font_size, **chat},
    }


def browser_widget_settings(name: str, widget_id: str, url: str, **browser):
    return {
        "id": widget_id,
        "name": name,
        "type": WidgetType.BROWSER,
        "browser": {"url": url, "width": 1920, "height": 1080, **browser},
    }


def quick_button_settings(button_type: QuickButtonType, is_on: bool):
    return {"type": button_type, "isOn": is_on}


def macro_settings(
    macro_id: str,
    name: str,
    actions: list[dict],
    repeat_mode: MacroRepeatMode = MacroRepeatMode.OFF,
    repeat_count: int = 5,
):
    return {
        "id": macro_id,
        "name": name,
        "actions": actions,
        "repeatMode": repeat_mode,
        "repeatCount": repeat_count,
    }


def macro_scene_action(scene_id: str):
    return {"function": MacroActionFunction.SCENE, "sceneId": scene_id}


def macro_mute_action(mute: bool):
    return {"function": MacroActionFunction.MUTE, "mute": mute}


def macro_delay_action(seconds: float):
    return {"function": MacroActionFunction.DELAY, "delay": seconds}


def macro_run_macro_action(macro_id: str):
    return {"function": MacroActionFunction.MACRO, "macroId": macro_id}


def macro_if_action(value: str, comparison: MacroIfComparison, other_value: str, run_count: int = 1):
    return {
        "function": MacroActionFunction.IF,
        "ifValue": value,
        "ifComparison": comparison,
        "ifOtherValue": other_value,
        "ifRunCount": run_count,
    }


def macro_wait_for_event_action(
    event: MacroEvent,
    minimum_amount: int = 0,
    text: str = "",
    scene_id: str | None = None,
):
    return {
        "function": MacroActionFunction.WAIT_FOR_EVENT,
        "event": event,
        "eventMinimumAmount": minimum_amount,
        "eventText": text,
        "eventSceneId": scene_id,
    }


def base_settings(config: Config, remote_control_port: int):
    return {
        "scenes": [FRONT_SCENE_SETTINGS],
        "remoteControl": {
            "server": {
                "enabled": True,
                "url": f"ws://{config.tester_ip_address()}:{remote_control_port}",
                "reliableChatAndEvents": True,
            },
            "web": {"enabled": True, "port": WEB_REMOTE_CONTROL_PORT},
            "password": REMOTE_CONTROL_PASSWORD,
            "hasMigratedAssistant": True,
        },
        "location": {"enabled": True},
        "verboseStatuses": True,
        "bigAudioLevelMeter": True,
        "debug": {"logLevel": "debug"},
        "show": {"stream": True, "cpu": True, "microphone": True, "cameras": True},
        "chat": {"timestampColorEnabled": True, "animatedEmotes": True},
    }


def create_settings_file(settings, output_file: Path, files: dict[str, Path] | None = None):
    with zipfile.ZipFile(output_file, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("settings.json", json.dumps(settings, indent=4))
        for name, path in (files or {}).items():
            if path.is_dir():
                archive.mkdir(name)
                for directory in sorted(d for d in path.rglob("*") if d.is_dir()):
                    archive.mkdir(f"{name}/{directory.relative_to(path)}")
                for file in sorted(f for f in path.rglob("*") if f.is_file()):
                    archive.write(file, f"{name}/{file.relative_to(path)}")
            else:
                archive.write(path, name)
