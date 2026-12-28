import argparse
import re
import shutil
import statistics
import subprocess
import tempfile
import time
from pathlib import Path

from .suites.widget_placement import SLOTS
from .suites.widget_placement import STEPS
from .suites.widget_placement import FfmpegColorStream
from .utils.config import RTMP_SERVER_PORT
from .utils.config import Config
from .utils.generate_device_settings import RECORD_STREAM_SETTINGS
from .utils.generate_device_settings import CameraPosition
from .utils.generate_device_settings import GraphicsImplementation
from .utils.generate_device_settings import WidgetType
from .utils.generate_device_settings import scene_widget_settings
from .utils.generate_device_settings import uuid
from .utils.generate_device_settings import video_source_widget_settings
from .utils.gpu_trace import read_gpu_performance_states
from .utils.gpu_trace import read_gpu_usage
from .utils.moblin import Moblin
from .utils.utils import FILES_DIR
from .utils.utils import TEST_DIR
from .utils.utils import Range
from .utils.utils import write_png

SETUP_TIME = 60
SETTLE_TIME = 10
STREAM_COLORS = ["red", "white", "blue"]
RE_BUNDLE_IDENTIFIER = re.compile(r"^BASE_PRODUCT_BUNDLE_IDENTIFIER\s*=\s*(\S+)", re.MULTILINE)
RE_CPU = re.compile(r"([\d.,]+)%")


def bundle_identifier() -> str:
    mo = RE_BUNDLE_IDENTIFIER.search((TEST_DIR.parent / "Config" / "User.xcconfig").read_text())
    if mo is None:
        raise RuntimeError("No bundle identifier in Config/User.xcconfig.")
    return mo.group(1)


def instruments_temporary_files() -> set[Path]:
    return set(Path(tempfile.gettempdir()).glob("instruments*.ktrace"))


def import_settings(
    moblin: Moblin,
    graphics_implementation: GraphicsImplementation,
    image_widgets: int,
    video_source_widgets: int,
) -> list[str]:
    colors = STREAM_COLORS[: 1 + video_source_widgets]
    stream_ids = [uuid() for _ in colors]
    image_widget_ids = [uuid() for _ in range(image_widgets)]
    video_source_widget_ids = [uuid() for _ in stream_ids[1:]]
    image_files = {}
    for number, widget_id in enumerate(image_widget_ids):
        image_file = FILES_DIR / f"gpu_profile_{number}.png"
        write_png(image_file, 960, 540, bytes([255, 255, 255 - number, 255]) * 960 * 540)
        image_files[f"Images/{widget_id}"] = image_file
    moblin.import_settings(
        overrides={
            "graphicsImplementation": graphics_implementation,
            "streams": [RECORD_STREAM_SETTINGS],
            "scenes": [
                {
                    "cameraPosition": CameraPosition.RTMP,
                    "rtmpCameraId": stream_ids[0],
                    "enabled": True,
                    "widgets": [
                        {**scene_widget, "widgetId": widget_id}
                        for scene_widget, widget_id in zip(STEPS[0].scene_widgets(0), image_widget_ids)
                    ]
                    + [
                        scene_widget_settings(widget_id, x=30 + 22 * number, y=37, size=18.7)
                        for number, widget_id in enumerate(video_source_widget_ids)
                    ],
                }
            ],
            "widgets": [
                {"id": widget_id, "name": f"Image {number}", "type": WidgetType.IMAGE}
                for number, widget_id in enumerate(image_widget_ids)
            ]
            + [
                video_source_widget_settings(
                    f"Video source {number}",
                    widget_id,
                    {"cameraPosition": CameraPosition.RTMP, "rtmpCameraId": stream_id},
                )
                for number, (widget_id, stream_id) in enumerate(zip(video_source_widget_ids, stream_ids[1:]))
            ],
            "rtmpServer": {
                "enabled": True,
                "port": RTMP_SERVER_PORT,
                "streams": [
                    {"id": stream_id, "name": color, "streamKey": color}
                    for stream_id, color in zip(stream_ids, colors)
                ],
            },
        },
        files=image_files,
    )
    moblin.wait_for_tcp_ports(RTMP_SERVER_PORT)
    return colors


def measure_cpu(moblin: Moblin, duration: int) -> float:
    samples = []
    for _ in range(duration):
        message = moblin.get_status_top_right().get("systemMonitor", {}).get("message", "")
        values = RE_CPU.findall(message)
        if values:
            samples.append(float(values[0].replace(",", ".")))
        time.sleep(1)
    return statistics.mean(samples) if samples else 0


def main():
    parser = argparse.ArgumentParser(
        description="Measure the GPU time Moblin uses to render a scene with image and video source widgets."
    )
    parser.add_argument("--device", required=True)
    parser.add_argument("--udid", required=True, help="Device UDID, see 'xcrun devicectl list devices'.")
    parser.add_argument(
        "--graphics-implementation",
        choices=[implementation.value for implementation in GraphicsImplementation],
        default=GraphicsImplementation.CORE_IMAGE.value,
    )
    parser.add_argument("--image-widgets", type=int, choices=range(len(SLOTS) + 1), default=len(SLOTS))
    parser.add_argument(
        "--video-source-widgets",
        type=int,
        choices=range(len(STREAM_COLORS)),
        default=len(STREAM_COLORS) - 1,
    )
    parser.add_argument("--duration", type=int, default=15)
    args = parser.parse_args()
    FILES_DIR.mkdir(parents=True, exist_ok=True)
    trace = FILES_DIR / "gpu_profile.trace"
    shutil.rmtree(trace, ignore_errors=True)
    subprocess.run(
        ["xcrun", "devicectl", "device", "info", "lockState", "--device", args.udid],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=60,
        check=True,
    )
    temporary_files = instruments_temporary_files()
    end_time = time.monotonic() + SETUP_TIME + args.duration
    xctrace = subprocess.Popen(
        [
            "xcrun",
            "xctrace",
            "record",
            "--device",
            args.udid,
            "--template",
            "Metal System Trace",
            "--no-prompt",
            "--time-limit",
            f"{SETUP_TIME + args.duration}s",
            "--output",
            str(trace),
            "--launch",
            "--",
            bundle_identifier(),
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    try:
        with Moblin(Config(), args.device) as moblin:
            colors = import_settings(
                moblin,
                GraphicsImplementation(args.graphics_implementation),
                args.image_widgets,
                args.video_source_widgets,
            )
            streams = [FfmpegColorStream(moblin.ingest_rtmp_url(color), color) for color in colors]
            for stream in streams:
                stream.start()
            try:
                moblin.wait_for_ingests(
                    bitrate=Range(0, 100_000_000),
                    total_bytes=0,
                    number_of_ingests=len(streams),
                )
                time.sleep(SETTLE_TIME)
                remaining_time = end_time - time.monotonic() - args.duration
                if remaining_time < 0:
                    raise RuntimeError("The scene was not ready in time.")
                time.sleep(remaining_time)
                cpu = measure_cpu(moblin, args.duration)
                output, _ = xctrace.communicate(timeout=300)
            finally:
                for stream in streams:
                    stream.stop()
    finally:
        if xctrace.poll() is None:
            xctrace.kill()
        subprocess.run(
            [
                "xcrun",
                "devicectl",
                "device",
                "process",
                "launch",
                "--terminate-existing",
                "--device",
                args.udid,
                bundle_identifier(),
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=60,
            check=False,
        )
        for temporary_file in instruments_temporary_files() - temporary_files:
            temporary_file.unlink()
    if not trace.exists():
        raise RuntimeError(f"Instruments recorded no trace: {output.strip().splitlines()[-1:]}")
    states = read_gpu_performance_states(trace, args.duration)
    usages = read_gpu_usage(trace, args.duration)
    shutil.rmtree(trace)
    print(f"Graphics implementation: {args.graphics_implementation}")
    print(f"Widgets: {args.image_widgets} image, {args.video_source_widgets} video source")
    print(f"App CPU: {cpu:.1f} %")
    print("GPU performance states: " + ", ".join(f"{state} {share:.0f} %" for state, share in states.items()))
    for usage in usages:
        print(
            f"GPU {usage.process}: {usage.milliseconds_per_second:.1f} ms per second, "
            f"{usage.encoders_per_second:.0f} encoders per second"
        )


main()
