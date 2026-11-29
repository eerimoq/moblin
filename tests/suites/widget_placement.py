import logging
import math
import time
from dataclasses import dataclass
from enum import StrEnum

from systest_moblin.ffmpeg import FfmpegCommand
from systest_moblin.ffmpeg import FfmpegVideoCodec
from systest_moblin.ffmpeg import Image
from systest_moblin.ffmpeg import read_video_frame
from systest_moblin.ffmpeg import video_encoder_args

from ..utils.config import RTMP_SERVER_PORT
from ..utils.generate_device_settings import RECORD_STREAM_SETTINGS
from ..utils.generate_device_settings import Alignment
from ..utils.generate_device_settings import CameraPosition
from ..utils.generate_device_settings import GraphicsImplementation
from ..utils.generate_device_settings import VideoEffectType
from ..utils.generate_device_settings import WidgetType
from ..utils.generate_device_settings import scene_widget_settings
from ..utils.generate_device_settings import uuid
from ..utils.generate_device_settings import video_source_widget_settings
from ..utils.moblin import Moblin
from ..utils.moblin import Recorder
from ..utils.utils import FILES_DIR
from ..utils.utils import Range
from ..utils.utils import write_png
from .scenes import HEIGHT
from .scenes import WIDTH
from .scenes import GraphicsImplementationTestCase

LOGGER = logging.getLogger(__name__)
MINIMUM_EDGE_COVERAGE = 0.9
MINIMUM_WIDGET_BRIGHTNESS = 60
SIDE_MARGIN = 4
CORNER_SIZE = 28
MIDDLE_SIZE = 25
IMAGE_WIDTH = 960
IMAGE_HEIGHT = 540
MARKER_SIZE = 3
MARKER_Y = 68
GRID_SIDE = 3
GRID_SIZE = 12.3
GRID_X = 30.5
GRID_Y = 27
CROP = (0.25, 0, 0.5, 1)
CROPPED_SIZE = 40
CROPPED_Y = 10
CROPPED_XS = [10, 50]
SEAM_LINES = range(-2, 2)
STEP_INTERVAL = 3
STEP_FRAME_OFFSET = 1.5
STREAM_ID = uuid()
BACKGROUND_STREAM_ID = uuid()
MARKER_WIDGET_ID = uuid()
VIDEO_SOURCE_WIDGET_IDS = [uuid() for _ in range(8)]
IMAGE_WIDGET_IDS = [uuid() for _ in range(8)]
BORDERED_IMAGE_WIDGET_IDS = [uuid() for _ in range(8)]


class Edge(StrEnum):
    LEFT = "left"
    RIGHT = "right"
    TOP = "top"
    BOTTOM = "bottom"


@dataclass(frozen=True)
class Slot:
    name: str
    horizontal: int
    vertical: int
    size: float

    def edges(self) -> list[Edge]:
        edges = []
        if self.horizontal == -1:
            edges.append(Edge.LEFT)
        if self.horizontal == 1:
            edges.append(Edge.RIGHT)
        if self.vertical == -1:
            edges.append(Edge.TOP)
        if self.vertical == 1:
            edges.append(Edge.BOTTOM)
        return edges


@dataclass(frozen=True)
class Rect:
    x: float
    y: float
    width: float
    height: float


@dataclass(frozen=True)
class PlacedWidget:
    name: str
    rect: Rect
    edges: list[Edge]


@dataclass(frozen=True)
class Step:
    name: str
    widget_ids: list[str]
    alignment: Alignment

    def title(self) -> str:
        return f"{self.name} {self.alignment}"

    def failures(self, frame: "Frame") -> list[str]:
        return placement_failures(frame)

    def scene_widgets(self, number: int) -> list[dict]:
        horizontal_anchor, vertical_anchor = ALIGNMENT_ANCHORS[self.alignment]
        return [
            scene_widget_settings(
                widget_id,
                x=layout_offset(horizontal_anchor, slot.horizontal, 100 - slot.size),
                y=layout_offset(vertical_anchor, slot.vertical, 100 - slot.size),
                size=slot.size,
                alignment=self.alignment,
            )
            for widget_id, slot in zip(self.widget_ids, SLOTS)
        ] + [marker_scene_widget(number)]


@dataclass(frozen=True)
class AdjacentStep:
    name: str
    alignments: list[Alignment]

    def title(self) -> str:
        return f"Adjacent {self.name}"

    def failures(self, frame: "Frame") -> list[str]:
        return seam_failures(frame) + inner_side_failures(frame, PlacedWidget("grid", grid_rect(), []))

    def scene_widgets(self, number: int) -> list[dict]:
        scene_widgets = []
        for cell, alignment in enumerate(self.alignments):
            widget_ids = IMAGE_WIDGET_IDS if cell % 2 == 0 else VIDEO_SOURCE_WIDGET_IDS
            rect = grid_cell_rect(cell % GRID_SIDE, cell // GRID_SIDE)
            horizontal_anchor, vertical_anchor = ALIGNMENT_ANCHORS[alignment]
            scene_widgets.append(
                scene_widget_settings(
                    widget_ids[cell // 2],
                    x=editor_layout_offset(horizontal_anchor, rect.x, rect.width, WIDTH),
                    y=editor_layout_offset(vertical_anchor, rect.y, rect.height, HEIGHT),
                    size=GRID_SIZE,
                    alignment=alignment,
                )
            )
        return scene_widgets + [marker_scene_widget(number)]


@dataclass(frozen=True)
class CroppedStep:
    alignment: Alignment

    def title(self) -> str:
        return f"Cropped {self.alignment}"

    def failures(self, frame: "Frame") -> list[str]:
        failures = []
        for name, x in zip(["image", "video source"], CROPPED_XS):
            failures += inner_side_failures(frame, PlacedWidget(f"cropped {name}", cropped_rect(x), []))
        return failures

    def scene_widgets(self, number: int) -> list[dict]:
        horizontal_anchor, vertical_anchor = ALIGNMENT_ANCHORS[self.alignment]
        scene_widgets = []
        for widget_id, x in zip([IMAGE_WIDGET_IDS[0], VIDEO_SOURCE_WIDGET_IDS[0]], CROPPED_XS):
            rect = cropped_rect(x)
            scene_widgets.append(
                scene_widget_settings(
                    widget_id,
                    x=editor_layout_offset(horizontal_anchor, rect.x, rect.width, WIDTH),
                    y=editor_layout_offset(vertical_anchor, rect.y, rect.height, HEIGHT),
                    size=CROPPED_SIZE,
                    alignment=self.alignment,
                    crop=CROP,
                )
            )
        return scene_widgets + [marker_scene_widget(number)]


SLOTS = [
    Slot("top left", -1, -1, CORNER_SIZE),
    Slot("top right", 1, -1, CORNER_SIZE),
    Slot("bottom left", -1, 1, CORNER_SIZE),
    Slot("bottom right", 1, 1, CORNER_SIZE),
    Slot("top middle", 0, -1, MIDDLE_SIZE),
    Slot("bottom middle", 0, 1, MIDDLE_SIZE),
    Slot("left middle", -1, 0, MIDDLE_SIZE),
    Slot("right middle", 1, 0, MIDDLE_SIZE),
]
ALIGNMENT_ANCHORS = {
    Alignment.TOP_LEFT: (-1, -1),
    Alignment.CENTER: (0, 0),
    Alignment.BOTTOM_RIGHT: (1, 1),
}
STEPS: list[Step | AdjacentStep | CroppedStep] = [
    Step(name, widget_ids, alignment)
    for name, widget_ids in [("Video source", VIDEO_SOURCE_WIDGET_IDS), ("Image", IMAGE_WIDGET_IDS)]
    for alignment in ALIGNMENT_ANCHORS
]
STEPS += [Step("Bordered image", BORDERED_IMAGE_WIDGET_IDS, alignment) for alignment in ALIGNMENT_ANCHORS]
STEPS += [AdjacentStep(alignment, [alignment] * GRID_SIDE**2) for alignment in ALIGNMENT_ANCHORS]
STEPS += [CroppedStep(alignment) for alignment in ALIGNMENT_ANCHORS]
STEPS.append(
    AdjacentStep(
        "mixed alignments",
        [
            list(ALIGNMENT_ANCHORS)[(cell % GRID_SIDE + cell // GRID_SIDE) % len(ALIGNMENT_ANCHORS)]
            for cell in range(GRID_SIDE**2)
        ],
    )
)


class Frame:
    def __init__(self, image: Image):
        self.width = image.width
        self.height = image.height
        self._image = image
        self._background = self._luma(WIDTH / 2, 0.66 * HEIGHT)

    def brightness(self, x: float, y: float) -> float:
        return max(0, 255 * (self._luma(x, y) - self._background) / (255 - self._background))

    def _luma(self, x: float, y: float) -> float:
        pixel = self._image.pixel(round(x), round(y))
        return 0.2126 * pixel.red + 0.7152 * pixel.green + 0.0722 * pixel.blue


def marker_x(number: int) -> float:
    return 30 + 4 * number


def marker_scene_widget(number: int) -> dict:
    return scene_widget_settings(MARKER_WIDGET_ID, x=marker_x(number), y=MARKER_Y, size=MARKER_SIZE)


def editor_layout_offset(anchor: int, position: float, size: float, stream_size: float) -> float:
    if anchor == 0:
        return (position + size / 2 - stream_size / 2) * 100 / stream_size
    if anchor == -1:
        return position * 100 / stream_size
    return (stream_size - position - size) * 100 / stream_size


def grid_cell_rect(column: int, row: int) -> Rect:
    width = WIDTH * GRID_SIZE / 100
    height = HEIGHT * GRID_SIZE / 100
    x = WIDTH * GRID_X / 100
    y = HEIGHT * GRID_Y / 100
    for _ in range(column):
        x += width
    for _ in range(row):
        y += height
    return Rect(x, y, width, height)


def grid_rect() -> Rect:
    first = grid_cell_rect(0, 0)
    last = grid_cell_rect(GRID_SIDE - 1, GRID_SIDE - 1)
    return Rect(first.x, first.y, last.x + last.width - first.x, last.y + last.height - first.y)


def cropped_rect(x: float) -> Rect:
    _, _, crop_width, crop_height = CROP
    width = IMAGE_WIDTH * crop_width
    height = IMAGE_HEIGHT * crop_height
    scale = min(WIDTH * CROPPED_SIZE / 100 / width, HEIGHT * CROPPED_SIZE / 100 / height)
    return Rect(WIDTH * x / 100, HEIGHT * CROPPED_Y / 100, width * scale, height * scale)


def is_marker_visible(frame: Frame, number: int) -> bool:
    x = WIDTH * (marker_x(number) + MARKER_SIZE / 2) / 100
    y = HEIGHT * (MARKER_Y + MARKER_SIZE / 2) / 100
    return frame.brightness(x, y) >= MINIMUM_WIDGET_BRIGHTNESS


def layout_offset(anchor: int, placement: int, free: float) -> float:
    if anchor == 0:
        return placement * free / 2
    return abs(placement - anchor) * free / 2


def slot_rect(slot: Slot) -> Rect:
    width = WIDTH * slot.size / 100
    height = HEIGHT * slot.size / 100
    return Rect(
        x=(slot.horizontal + 1) / 2 * (WIDTH - width),
        y=(slot.vertical + 1) / 2 * (HEIGHT - height),
        width=width,
        height=height,
    )


def edge_line_brightness(frame: Frame, rect: Rect, edge: Edge, depth: int) -> float:
    if edge in (Edge.LEFT, Edge.RIGHT):
        x = depth if edge == Edge.LEFT else frame.width - 1 - depth
        start = round(rect.y + rect.height / 4)
        end = round(rect.y + 3 * rect.height / 4)
        values = [frame.brightness(x, y) for y in range(start, end)]
    else:
        y = depth if edge == Edge.TOP else frame.height - 1 - depth
        start = round(rect.x + rect.width / 4)
        end = round(rect.x + 3 * rect.width / 4)
        values = [frame.brightness(x, y) for x in range(start, end)]
    return sum(values) / len(values)


def side_points(rect: Rect, edge: Edge) -> tuple[tuple[float, float], tuple[float, float]]:
    center_x = rect.x + rect.width / 2
    center_y = rect.y + rect.height / 2
    match edge:
        case Edge.LEFT:
            return (rect.x + SIDE_MARGIN, center_y), (rect.x - SIDE_MARGIN, center_y)
        case Edge.RIGHT:
            right = rect.x + rect.width - 1
            return (right - SIDE_MARGIN, center_y), (right + SIDE_MARGIN, center_y)
        case Edge.TOP:
            return (center_x, rect.y + SIDE_MARGIN), (center_x, rect.y - SIDE_MARGIN)
        case Edge.BOTTOM:
            bottom = rect.y + rect.height - 1
            return (center_x, bottom - SIDE_MARGIN), (center_x, bottom + SIDE_MARGIN)


class FfmpegColorStream(FfmpegCommand):
    def __init__(self, url: str, color: str):
        super().__init__(quiet=True)
        self._url = url
        self._color = color

    def args(self) -> list[str]:
        return [
            "-re",
            "-f",
            "lavfi",
            "-i",
            f"color=color={self._color}:size={WIDTH}x{HEIGHT}:rate=30",
            "-f",
            "lavfi",
            "-i",
            "anullsrc=sample_rate=48000:channel_layout=mono",
            *video_encoder_args(2_000_000, FfmpegVideoCodec.H264, True),
            "-pix_fmt",
            "yuv420p",
            "-g",
            "60",
            "-c:a",
            "aac",
            "-b:a",
            "128k",
            "-f",
            "flv",
            self._url,
        ]


def edge_failures(frame: Frame, widget: PlacedWidget) -> list[str]:
    failures = []
    for edge in widget.edges:
        reference = sum(
            edge_line_brightness(frame, widget.rect, edge, depth) for depth in range(4, 12)
        ) / len(range(4, 12))
        if reference < MINIMUM_WIDGET_BRIGHTNESS:
            failures.append(f"{widget.name}: not rendered at the {edge} edge")
            continue
        coverages = [
            round(edge_line_brightness(frame, widget.rect, edge, depth) / reference, 2) for depth in range(3)
        ]
        LOGGER.info(
            "%s: coverage of the 3 outermost pixel lines at the %s edge: %s",
            widget.name,
            edge,
            coverages,
        )
        if coverages[0] < MINIMUM_EDGE_COVERAGE:
            failures.append(
                f"{widget.name}: background visible at the {edge} edge, coverage of "
                f"the 3 outermost pixel lines is {coverages}"
            )
    return failures


def inner_side_failures(frame: Frame, widget: PlacedWidget) -> list[str]:
    failures = []
    for edge in Edge:
        if edge in widget.edges:
            continue
        inside, outside = side_points(widget.rect, edge)
        if frame.brightness(*inside) < MINIMUM_WIDGET_BRIGHTNESS:
            failures.append(f"{widget.name}: {edge} side is further in than expected")
        if frame.brightness(*outside) >= MINIMUM_WIDGET_BRIGHTNESS:
            failures.append(f"{widget.name}: {edge} side is further out than expected")
    return failures


def line_brightness(frame: Frame, vertical: bool, coordinate: int, start: float, end: float) -> float:
    positions = range(round(start), round(end))
    if vertical:
        values = [frame.brightness(coordinate, position) for position in positions]
    else:
        values = [frame.brightness(position, coordinate) for position in positions]
    return sum(values) / len(values)


def seam_failure(
    frame: Frame, name: str, vertical: bool, seam: float, start: float, length: float
) -> list[str]:
    boundary = math.floor(seam + 0.5)
    start += length / 4
    end = start + length / 2
    reference = line_brightness(frame, vertical, boundary - 8, start, end)
    if reference < MINIMUM_WIDGET_BRIGHTNESS:
        return [f"{name}: not rendered"]
    coverages = [
        round(line_brightness(frame, vertical, boundary + line, start, end) / reference, 2)
        for line in SEAM_LINES
    ]
    LOGGER.info("%s: coverage of the pixel lines around the seam: %s", name, coverages)
    if min(coverages) < MINIMUM_EDGE_COVERAGE:
        return [f"{name}: background visible, coverage of the pixel lines around the seam is {coverages}"]
    return []


def seam_failures(frame: Frame) -> list[str]:
    failures = []
    for first in range(GRID_SIDE - 1):
        for second in range(GRID_SIDE):
            rect = grid_cell_rect(first + 1, second)
            failures += seam_failure(
                frame,
                f"seam between columns {first} and {first + 1} in row {second}",
                True,
                rect.x,
                rect.y,
                rect.height,
            )
            rect = grid_cell_rect(second, first + 1)
            failures += seam_failure(
                frame,
                f"seam between rows {first} and {first + 1} in column {second}",
                False,
                rect.y,
                rect.x,
                rect.width,
            )
    return failures


def placement_failures(frame: Frame) -> list[str]:
    failures = []
    for slot in SLOTS:
        widget = PlacedWidget(f"{slot.name} ({slot.size} %)", slot_rect(slot), slot.edges())
        failures += edge_failures(frame, widget)
        failures += inner_side_failures(frame, widget)
    return failures


class WidgetPlacement(GraphicsImplementationTestCase):
    """Video source widgets showing a white RTMP ingest and white image widgets on top of
    a scene with a red RTMP ingest as video source. While recording, configure the scene over remote control
    once per widget type and alignment, each time with one widget in each corner and one
    in the middle of each edge of the canvas. Validate for every configuration that every
    widget is rendered where expected and that no background is visible between the
    widgets and the canvas edges they are positioned at. Do the same with image widgets
    with border and rounded corners, which must fill their size. Then configure a grid of image
    and video source widgets positioned edge to edge, as when snapped to each other in the
    scene editor, once per alignment and once with mixed alignments. Validate that no
    background is visible between the widgets. Finally configure a cropped image widget and a
    cropped video source widget once per alignment and validate that both are rendered with the
    size and at the position of the cropped content.

    """

    def setup(self):
        image_file = FILES_DIR / "white.png"
        write_png(image_file, IMAGE_WIDTH, IMAGE_HEIGHT, bytes([255]) * 4 * IMAGE_WIDTH * IMAGE_HEIGHT)
        image_widget_ids = IMAGE_WIDGET_IDS + [MARKER_WIDGET_ID]
        all_image_widget_ids = image_widget_ids + BORDERED_IMAGE_WIDGET_IDS
        self.moblin.import_settings(
            overrides={
                "graphicsImplementation": self.graphics_implementation,
                "streams": [RECORD_STREAM_SETTINGS],
                "scenes": [
                    {
                        "cameraPosition": CameraPosition.RTMP,
                        "rtmpCameraId": BACKGROUND_STREAM_ID,
                        "enabled": True,
                    }
                ],
                "widgets": [
                    video_source_widget_settings(
                        f"Video source {number}",
                        widget_id,
                        {"cameraPosition": CameraPosition.RTMP, "rtmpCameraId": STREAM_ID},
                    )
                    for number, widget_id in enumerate(VIDEO_SOURCE_WIDGET_IDS)
                ]
                + [
                    {"id": widget_id, "name": f"Image {number}", "type": WidgetType.IMAGE}
                    for number, widget_id in enumerate(image_widget_ids)
                ]
                + [
                    {
                        "id": widget_id,
                        "name": f"Bordered image {number}",
                        "type": WidgetType.IMAGE,
                        "effects": [
                            {
                                "type": VideoEffectType.SHAPE,
                                "enabled": True,
                                "shape": {
                                    "cornerRadius": 0.1,
                                    "borderWidth": 1.0,
                                    "borderColor": {"red": 255, "green": 255, "blue": 255},
                                },
                            }
                        ],
                    }
                    for number, widget_id in enumerate(BORDERED_IMAGE_WIDGET_IDS)
                ],
                "rtmpServer": {
                    "enabled": True,
                    "port": RTMP_SERVER_PORT,
                    "streams": [
                        {"id": STREAM_ID, "name": "White", "streamKey": "white"},
                        {"id": BACKGROUND_STREAM_ID, "name": "Red", "streamKey": "red"},
                    ],
                },
            },
            files={f"Images/{widget_id}": image_file for widget_id in all_image_widget_ids},
        )
        self.moblin.wait_for_tcp_ports(RTMP_SERVER_PORT)

    def run(self):
        scene = self.moblin.get_scenes()[0]
        step_times = []
        with (
            FfmpegColorStream(self.moblin.ingest_rtmp_url("white"), "white"),
            FfmpegColorStream(self.moblin.ingest_rtmp_url("red"), "red"),
        ):
            self.moblin.wait_for_ingests(
                bitrate=Range(0, 100_000_000),
                total_bytes=0,
                number_of_ingests=2,
            )
            scene["widgets"] = STEPS[0].scene_widgets(0)
            self.assert_in("ok", self.moblin.update_scene(scene), "Attach video source")
            time.sleep(STEP_INTERVAL)
            with Recorder(self.moblin, f"{self.name}.mp4") as recorder:
                recording_start = time.monotonic()
                for number, step in enumerate(STEPS):
                    step_times.append(time.monotonic() - recording_start)
                    scene["widgets"] = step.scene_widgets(number)
                    self.assert_in("ok", self.moblin.update_scene(scene), step.title())
                    time.sleep(STEP_INTERVAL)
                time.sleep(1)
        self.assert_video_size(recorder.recording, WIDTH, HEIGHT)
        failures = []
        for number, (step, step_time) in enumerate(zip(STEPS, step_times)):
            name = step.title()
            LOGGER.info("Checking %s", name)
            frame = Frame(read_video_frame(recorder.recording, step_time + STEP_FRAME_OFFSET))
            self.assert_equal(
                [other for other in range(len(STEPS)) if is_marker_visible(frame, other)],
                [number],
                f"Configurations visible in the frame of {name}",
            )
            failures += [f"{name}: {failure}" for failure in step.failures(frame)]
        self.assert_equal(failures, [], "Wrongly placed widgets")


def tests(moblin: Moblin):
    return [
        WidgetPlacement(moblin, graphics_implementation) for graphics_implementation in GraphicsImplementation
    ]
