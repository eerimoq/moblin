import logging
import socket
import time
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import UTC
from datetime import datetime
from pathlib import Path
from statistics import mean

from systest import wait_until
from systest_moblin.ffmpeg import FfmpegServer

from ..utils.audio_video_sync import alert_chat_message
from ..utils.audio_video_sync import alert_media_files
from ..utils.audio_video_sync import alerts_media_gallery_settings
from ..utils.audio_video_sync import alerts_widget_settings
from ..utils.audio_video_sync import measure_alert_synchronization
from ..utils.config import SRT_SERVER_PORT
from ..utils.config import SRTLA_SERVER_PORT
from ..utils.config import TESTER_SRT_PORT
from ..utils.config import TESTER_SRT_RELAYED_PORT
from ..utils.config import TESTER_SRTLA_PORT
from ..utils.config import WEB_REMOTE_CONTROL_PORT
from ..utils.config import Capability
from ..utils.config import rist_listener_url
from ..utils.config import srt_listener_url
from ..utils.generate_device_settings import BACK_SCENE_SETTINGS
from ..utils.generate_device_settings import RECORD_STREAM_SETTINGS
from ..utils.generate_device_settings import AudioCodec
from ..utils.generate_device_settings import BitrateRateControl
from ..utils.generate_device_settings import Resolution
from ..utils.generate_device_settings import SceneName
from ..utils.generate_device_settings import SrtlaImplementation
from ..utils.generate_device_settings import VideoCodec
from ..utils.generate_device_settings import VideoStabilizationMode
from ..utils.generate_device_settings import scene_widget_settings
from ..utils.generate_device_settings import uuid
from ..utils.mediamtx import MediaMtx
from ..utils.moblin import Moblin
from ..utils.moblin import Recorder
from ..utils.srt_handshake_relay import SrtHandshakeLossRelay
from ..utils.test_case import TestCase
from ..utils.udp_relay import UdpRelay
from ..utils.utils import FILES_DIR
from ..utils.utils import Range
from ..utils.utils import format_generic_stream_url_stream_name
from ..utils.utils import manual_volume_requirement

LOGGER = logging.getLogger(__name__)
SRTLA_INGEST_ID = uuid()
SRTLA_STREAM_ID = "1"
ALERT_WIDGET_ID = uuid()
ALERT_WIDGET_X = 40.0
ALERT_WIDGET_Y = 40.0
ALERT_DELAY = 5
ALERT_INTERVAL = 7
NUMBER_OF_ALERTS = 3
MAXIMUM_OFFSET_SPREAD = 0.15
MAXIMUM_OFFSET_ERROR = 0.15
VIDEO_STABILIZATION_OFFSETS = {
    VideoStabilizationMode.OFF: 0.0,
    VideoStabilizationMode.STANDARD: 0.1,
    VideoStabilizationMode.CINEMATIC: 0.5,
}


class StreamTestCase(TestCase):
    def import_stream_settings(self, **stream):
        self.moblin.import_settings(
            overrides={
                "streams": [
                    {
                        "enabled": True,
                        "bitrateRateControl": BitrateRateControl.CBR,
                        **stream,
                    }
                ],
            }
        )

    def stream_to_ffmpeg(
        self,
        url: str,
        minimum_bitrate: int,
        maximum_bitrate: int,
        total_bytes: int,
    ) -> Path:
        filename = FILES_DIR / f"{self.name}.ts"
        self.moblin.set_scene(SceneName.FRONT)
        with FfmpegServer(url=url, filename=filename):
            self.moblin.go_live()
            self.moblin.wait_for_bitrate(minimum_bitrate, maximum_bitrate, None, total_bytes)
            self.moblin.end()
        return filename

    @contextmanager
    def stream_to_mediamtx(
        self,
        minimum_bitrate: int,
        maximum_bitrate: int,
        total_bytes: int,
        multi_streaming: str | None = None,
    ):
        self.moblin.set_scene(SceneName.FRONT)
        with MediaMtx() as mediamtx:
            self.moblin.go_live()
            self.moblin.wait_for_bitrate(minimum_bitrate, maximum_bitrate, multi_streaming, total_bytes)
            yield mediamtx
            self.moblin.end()


class StreamRtmpToMediaMtx(StreamTestCase):
    """RTMP stream from Moblin to MediaMTX for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_rtmp_url("test"),
            rtmp={"adaptiveBitrateEnabled": False},
        )

    def run(self):
        with self.stream_to_mediamtx(4_500_000, 5_500_000, 10_000_000) as mediamtx:
            mediamtx.wait_for_rtmp_stream("test", 10_000_000)


class StreamSrtToMediaMtx(StreamTestCase):
    """SRT stream from Moblin to MediaMTX for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test"),
            srt={"adaptiveBitrateEnabled": False},
            bitrate=50_000_000,
        )

    def run(self):
        with self.stream_to_mediamtx(49_000_000, 51_000_000, 100_000_000) as mediamtx:
            mediamtx.wait_for_srt_stream("test", 100_000_000)


class StreamSrtToFfmpeg(StreamTestCase):
    """SRT stream from Moblin to ffmpeg for a few seconds."""

    def __init__(self, moblin: Moblin, resolution: Resolution, fps: int):
        super().__init__(moblin, f"StreamSrtToFfmpeg-{resolution}@{fps}")
        self._resolution = resolution
        self._fps = fps

    def setup(self):
        if self._fps == 60:
            self.skip_if_missing_capability(Capability.PIP)
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test"),
            srt={"adaptiveBitrateEnabled": False},
            bitrate=5_000_000,
            resolution=self._resolution,
            fps=self._fps,
        )

    def run(self):
        filename = self.stream_to_ffmpeg(srt_listener_url(), 4_000_000, 6_000_000, 10_000_000)
        width, height = self._resolution.size()
        self.assert_live_stream(filename, width=width, height=height, fps=self._fps)


class StreamSrtHandshakeLossToFfmpeg(StreamTestCase):
    """SRT stream from Moblin to ffmpeg with lost handshake packets and a late induction reply."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test"),
            srt={"adaptiveBitrateEnabled": False},
            bitrate=5_000_000,
        )

    def run(self):
        with SrtHandshakeLossRelay(
            ("127.0.0.1", TESTER_SRT_RELAYED_PORT),
            ("0.0.0.0", TESTER_SRT_PORT),
        ) as relay:
            filename = self.stream_to_ffmpeg(
                srt_listener_url(port=TESTER_SRT_RELAYED_PORT),
                4_000_000,
                6_000_000,
                10_000_000,
            )
        self.assert_live_stream(filename)
        self.assert_equal(relay.dropped_inductions, 1)
        self.assert_equal(relay.dropped_conclusions, 1)
        self.assert_equal(relay.replayed_inductions, 1)
        self.assert_equal(relay.handshakes_after_data, 0)
        self.assert_equal(len(relay.client_addresses), 1)


class StreamSrtToFfmpegHighBitrate(StreamTestCase):
    """SRT stream from Moblin to ffmpeg at 50 Mbps for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test"),
            srt={"adaptiveBitrateEnabled": False},
            bitrate=50_000_000,
        )

    def run(self):
        filename = self.stream_to_ffmpeg(srt_listener_url(), 49_000_000, 51_000_000, 50_000_000)
        self.assert_live_stream(filename, minimum_length=1, maximum_length=10)


class StreamSrtToFfmpegEncrypted(StreamTestCase):
    """Encrypted SRT stream from Moblin to ffmpeg for a few seconds."""

    PASSPHRASE = "1234567890"

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test", self.PASSPHRASE),
            srt={"adaptiveBitrateEnabled": False, "implementation": "Official"},
            bitrate=5_000_000,
        )

    def run(self):
        filename = self.stream_to_ffmpeg(
            srt_listener_url(passphrase=self.PASSPHRASE),
            4_000_000,
            6_000_000,
            10_000_000,
        )
        self.assert_live_stream(filename)


class StreamSrtToFfmpegTimecodes(StreamTestCase):
    """SRT stream with SEI timecodes from Moblin to ffmpeg for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_srt_publish_url("test"),
            srt={"adaptiveBitrateEnabled": False},
            codec=VideoCodec.H265,
            bitrate=5_000_000,
            timecodesEnabled=True,
            ntpPoolAddress="time.apple.com",
        )

    def run(self):
        started = datetime.now(UTC)
        filename = self.stream_to_ffmpeg(srt_listener_url(), 4_000_000, 6_000_000, 10_000_000)
        self.assert_live_stream(filename)
        self.assert_timecodes(filename, started, datetime.now(UTC))


class StreamSrtToFfmpegVideoRateControl(StreamTestCase):
    """SRT stream from Moblin to ffmpeg for a few seconds using given video rate control."""

    def __init__(self, moblin: Moblin, rate_control: BitrateRateControl):
        super().__init__(moblin, f"StreamSrtToFfmpegVideoRateControl{rate_control.title()}")
        self._rate_control = rate_control

    def setup(self):
        if self._rate_control != BitrateRateControl.CBR:
            self.skip_if_no_moving_picture()
            self.moving_picture_on()
        self.import_stream_settings(
            bitrateRateControl=self._rate_control,
            url=self.moblin.tester_srt_publish_url("test"),
            bitrate=5_000_000,
        )

    def run(self):
        filename = self.stream_to_ffmpeg(srt_listener_url(), 4_000_000, 6_000_000, 5_000_000)
        self.assert_live_stream(filename)


class StreamRistToFfmpeg(StreamTestCase):
    """RIST stream from Moblin to ffmpeg for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_rist_url(),
            rist={"adaptiveBitrateEnabled": False, "bonding": False},
            bitrate=5_000_000,
        )

    def run(self):
        filename = self.stream_to_ffmpeg(rist_listener_url(), 4_000_000, 6_000_000, 10_000_000)
        self.assert_live_stream(filename)


class StreamRistBondingToFfmpeg(StreamTestCase):
    """RIST stream with bonding from Moblin to ffmpeg, checking the bonding bytes per second."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_rist_url(),
            rist={"adaptiveBitrateEnabled": False, "bonding": True},
            bitrate=5_000_000,
        )

    def run(self):
        filename = FILES_DIR / f"{self.name}.ts"
        self.moblin.set_scene(SceneName.FRONT)
        with FfmpegServer(url=rist_listener_url(), filename=filename):
            self.moblin.go_live()
            self.moblin.wait_for_bitrate(4_000_000, 6_000_000, None, 10_000_000)
            self.moblin.wait_for_bitrate_info(Range(4_000_000, 6_000_000), 10_000_000)
            self.moblin.wait_for_bonding_bytes_per_second(Range(500_000, 750_000))
            self.moblin.end()
        self.assert_live_stream(filename)


class StreamSrtlaToSelf(StreamTestCase):
    """SRTLA stream from Moblin to its own SRTLA server ingest, checking the bitrate and bonding info."""

    def setup(self):
        self.moblin.import_settings(
            overrides={
                "streams": [
                    {
                        "enabled": True,
                        "bitrateRateControl": BitrateRateControl.CBR,
                        "url": self.moblin.ingest_srtla_url(SRTLA_STREAM_ID),
                        "srt": {"adaptiveBitrateEnabled": False},
                        "bitrate": 5_000_000,
                    }
                ],
                "srtlaServer": {
                    "enabled": True,
                    "srtPort": SRT_SERVER_PORT,
                    "srtlaPort": SRTLA_SERVER_PORT,
                    "streams": [
                        {
                            "id": SRTLA_INGEST_ID,
                            "name": "Test",
                            "streamId": SRTLA_STREAM_ID,
                        }
                    ],
                },
            }
        )

    def run(self):
        self.moblin.set_scene(SceneName.FRONT)
        self.moblin.go_live()
        self.moblin.wait_for_bitrate(4_000_000, 6_000_000, None, 10_000_000)
        self.moblin.wait_for_bitrate_info(Range(4_000_000, 6_000_000), 10_000_000)
        self.moblin.wait_for_bonding_bytes_per_second(Range(500_000, 750_000))
        self.moblin.wait_for_ingests(
            bitrate=Range(4_000_000, 6_000_000),
            total_bytes=10_000_000,
            number_of_ingests=1,
        )
        self.moblin.end()


class StreamSrtlaBondingTestCase(StreamTestCase):
    def import_bonding_settings(self, implementation: SrtlaImplementation, adaptive_bitrate: bool):
        self.skip_if_no_secondary_ip_address()
        self.moblin.wait_for_tcp_ports(
            WEB_REMOTE_CONTROL_PORT,
            ip_address=self.moblin.secondary_ip_address,
        )
        self.moblin.import_settings(
            overrides={
                "streams": [
                    {
                        "enabled": True,
                        "bitrateRateControl": BitrateRateControl.CBR,
                        "url": self.moblin.tester_srtla_url(SRTLA_STREAM_ID),
                        "srt": {
                            "adaptiveBitrateEnabled": adaptive_bitrate,
                            "srtlaImplementation": implementation,
                        },
                        "bitrate": 5_000_000,
                    }
                ],
                "srtlaServer": {
                    "enabled": True,
                    "srtPort": SRT_SERVER_PORT,
                    "srtlaPort": SRTLA_SERVER_PORT,
                    "streams": [
                        {
                            "id": SRTLA_INGEST_ID,
                            "name": "Test",
                            "streamId": SRTLA_STREAM_ID,
                        }
                    ],
                },
            }
        )

    def resolve_ip_addresses(self) -> tuple[str, str]:
        assert self.moblin.secondary_ip_address is not None
        return (
            socket.gethostbyname(self.moblin.ip_address),
            socket.gethostbyname(self.moblin.secondary_ip_address),
        )

    @contextmanager
    def stream_via_relay(self, destination_ip_address: str):
        self.moblin.set_scene(SceneName.FRONT)
        with UdpRelay((destination_ip_address, SRTLA_SERVER_PORT), ("0.0.0.0", TESTER_SRTLA_PORT)) as relay:
            self.moblin.go_live()
            self.moblin.wait_for_bonding_connections(2)
            self.moblin.wait_for_bitrate(4_000_000, 6_000_000, None, 10_000_000)
            self.moblin.wait_for_ingests(
                bitrate=Range(4_000_000, 6_000_000),
                total_bytes=10_000_000,
                number_of_ingests=1,
            )
            yield relay
            self.moblin.end()


class StreamSrtlaBondingToSelf(StreamSrtlaBondingTestCase):
    """SRTLA stream from Moblin over two network interfaces, via a relay on the tester, to its own ingest."""

    def setup(self):
        self.import_bonding_settings(SrtlaImplementation.CLASSIC, adaptive_bitrate=False)

    def run(self):
        primary_ip_address, secondary_ip_address = self.resolve_ip_addresses()
        with self.stream_via_relay(secondary_ip_address) as relay:
            pass
        self.assert_equal(set(relay.forwarded_bytes), {primary_ip_address, secondary_ip_address})


class StreamSrtlaBondingLossyConnectionToSelf(StreamSrtlaBondingTestCase):
    """SRTLA stream with adaptive bitrate over two connections, where one suddenly loses most packets."""

    def __init__(self, moblin: Moblin, implementation: SrtlaImplementation):
        super().__init__(moblin, f"StreamSrtlaBondingLossyConnectionToSelf{implementation}")
        self._implementation = implementation

    def setup(self):
        self.import_bonding_settings(self._implementation, adaptive_bitrate=True)

    def run(self):
        good, lossy = self.resolve_ip_addresses()
        with self.stream_via_relay(lossy) as relay:
            self._wait_for_both_connections_used(relay, good, lossy)
            bitrates, shares = self._measure(relay, 10)
            baseline = mean(bitrates)
            LOGGER.info("Before loss: Average %d, lowest %d", baseline, min(bitrates))
            self.assert_greater(shares.get(good, 0), 0.1)
            self.assert_greater(shares.get(lossy, 0), 0.1)
            relay.set_loss_percent(lossy, 95)
            bitrates, _ = self._measure(relay, 20)
            self._log_dip(baseline, bitrates)
            bitrates, shares = self._measure(relay, 10)
            LOGGER.info("Settled: Average %d, lowest %d", mean(bitrates), min(bitrates))
            self.assert_greater(mean(bitrates), 0.8 * baseline)
            self.assert_greater(shares.get(good, 0), 0.9)
            self.assert_less(shares.get(lossy, 0), 0.1)
            relay.set_loss_percent(lossy, 0)
            loss_end_time = time.monotonic()
            self._wait_for_both_connections_used(relay, good, lossy)
            LOGGER.info("Both connections used %.0f s after loss ended", time.monotonic() - loss_end_time)

    def _wait_for_both_connections_used(self, relay: UdpRelay, good: str, lossy: str):
        def check() -> bool:
            _, shares = self._measure(relay, 5)
            return shares.get(good, 0) > 0.25 and shares.get(lossy, 0) > 0.25

        wait_until(check, "both connections to have over 25 % of the traffic", timeout=120)

    def _measure(self, relay: UdpRelay, seconds: int) -> tuple[list[float], dict[str, float]]:
        bitrates = []
        start_received = dict(relay.received_bytes)
        forwarded = sum(relay.forwarded_bytes.copy().values())
        sample_time = time.monotonic()
        for _ in range(seconds):
            time.sleep(1)
            previous_forwarded, previous_sample_time = forwarded, sample_time
            forwarded = sum(relay.forwarded_bytes.copy().values())
            sample_time = time.monotonic()
            bitrates.append(8 * (forwarded - previous_forwarded) / (sample_time - previous_sample_time))
            LOGGER.info("Delivered bitrate: %d", bitrates[-1])
            self.assert_equal(self.moblin.get_ingests_status().number_of_ingests, 1)
        received = {
            address: total - start_received.get(address, 0)
            for address, total in relay.received_bytes.copy().items()
        }
        total_received = max(sum(received.values()), 1)
        shares = {address: count / total_received for address, count in received.items()}
        for address, share in shares.items():
            LOGGER.info("Share of traffic sent over %s: %.1f %%", address, 100 * share)
        return bitrates, shares

    def _log_dip(self, baseline: float, bitrates: list[float]):
        lowest = min(bitrates)
        LOGGER.info(
            "Bitrate dip: %.0f %% (from %d to %d), below 80 %% of the bitrate before loss for %d s",
            100 * max(1 - lowest / baseline, 0),
            baseline,
            lowest,
            sum(bitrate < 0.8 * baseline for bitrate in bitrates),
        )


class StreamWhipToMediaMtx(StreamTestCase):
    """WHIP stream from Moblin to MediaMTX for a few seconds."""

    def setup(self):
        self.import_stream_settings(
            url=self.moblin.tester_whip_url("test"),
            codec=VideoCodec.H264,
            audioCodec=AudioCodec.OPUS,
            bitrate=5_000_000,
        )

    def run(self):
        with self.stream_to_mediamtx(4_500_000, 5_500_000, 10_000_000) as mediamtx:
            mediamtx.wait_for_webrtc_stream("test", 5_000_000)


class StreamMultiRtmpToMediaMtx(StreamTestCase):
    """Multiple RTMP streams from Moblin to MediaMTX for a few seconds."""

    def setup(self):
        moblin = self.moblin
        self.import_stream_settings(
            url=moblin.tester_rtmp_url("test1"),
            rtmp={"adaptiveBitrateEnabled": False},
            multiStreaming={
                "destinations": [
                    {
                        "name": "Test 2",
                        "url": moblin.tester_rtmp_url("test2"),
                        "enabled": True,
                    },
                    {
                        "name": "Test 3",
                        "url": moblin.tester_rtmp_url("test3"),
                        "enabled": True,
                    },
                ]
            },
        )

    def run(self):
        with self.stream_to_mediamtx(4_500_000, 5_500_000, 30_000_000, multi_streaming="x3") as mediamtx:
            mediamtx.wait_for_rtmp_stream("test1", 10_000_000)
            mediamtx.wait_for_rtmp_stream("test2", 10_000_000)
            mediamtx.wait_for_rtmp_stream("test3", 10_000_000)


@dataclass
class Offsets:
    recording: float
    stream: float


class StreamSrtToFfmpegVideoStabilizationSync(StreamTestCase):
    """Record and stream over SRT to the test runner computer with the back camera and video
    stabilization off, standard and cinematic, triggering a few alerts in each run. Validate that
    the alert audio is late relative to the alert video by roughly 0, 100 and 500 ms, respectively,
    in both the recording and the stream. The offset with video stabilization off is the reference,
    as it is not zero. Video stabilization delays the camera frames, and the alert is drawn on the
    delayed frame that is current when the alert fires, so the audio captured by the mic at that
    time is late relative to it by the video stabilization latency.

    """

    def __init__(self, moblin: Moblin):
        super().__init__(moblin)
        self._alert_times: list[float] = []

    def run(self):
        manual_volume_requirement(LOGGER)
        offsets = {mode: self._measure_offsets(mode) for mode in VIDEO_STABILIZATION_OFFSETS}
        reference = offsets[VideoStabilizationMode.OFF]
        for mode, measured in offsets.items():
            self._assert_offset(mode, "recording", measured.recording - reference.recording)
            self._assert_offset(mode, "stream", measured.stream - reference.stream)

    def _measure_offsets(self, video_stabilization_mode: VideoStabilizationMode) -> Offsets:
        self._import_settings(video_stabilization_mode)
        self.moblin.set_scene(SceneName.BACK)
        LOGGER.info("Recording and streaming with video stabilization '%s'.", video_stabilization_mode)
        file_name = f"{self.name}-{video_stabilization_mode.name.lower()}"
        stream_file = FILES_DIR / f"{file_name}.ts"
        recorder = Recorder(self.moblin, f"{file_name}.mp4")
        with FfmpegServer(url=srt_listener_url(), filename=stream_file):
            self.moblin.go_live()
            self.moblin.wait_for_bitrate(4_000_000, 6_000_000, None, 2_000_000)
            with recorder:
                self._trigger_alerts()
            self.moblin.end()
        return Offsets(
            recording=self._measure_offset(recorder.recording),
            stream=self._measure_offset(stream_file),
        )

    def _import_settings(self, video_stabilization_mode: VideoStabilizationMode):
        self.moblin.import_settings(
            overrides={
                "streams": [
                    {
                        **RECORD_STREAM_SETTINGS,
                        "bitrateRateControl": BitrateRateControl.CBR,
                        "url": self.moblin.tester_srt_publish_url("test"),
                        "srt": {"adaptiveBitrateEnabled": False},
                        "bitrate": 5_000_000,
                    }
                ],
                "scenes": [
                    {
                        **BACK_SCENE_SETTINGS,
                        "widgets": [
                            scene_widget_settings(
                                ALERT_WIDGET_ID,
                                x=ALERT_WIDGET_X,
                                y=ALERT_WIDGET_Y,
                                size=100,
                            )
                        ],
                    }
                ],
                "widgets": [alerts_widget_settings("Alert", ALERT_WIDGET_ID)],
                "alertsMediaGallery": alerts_media_gallery_settings(),
                "videoStabilizationMode": video_stabilization_mode,
                "chat": {
                    "botEnabled": True,
                    "botCommandPermissions": {"alert": {"moderatorsEnabled": True}, "migrated": True},
                    "timestampColorEnabled": True,
                },
            },
            files=alert_media_files(),
        )

    def _trigger_alerts(self):
        self._alert_times = []
        time.sleep(ALERT_DELAY)
        for _ in range(NUMBER_OF_ALERTS):
            self.moblin.send_chat_message(alert_chat_message())
            self._alert_times.append(time.monotonic())
            time.sleep(ALERT_INTERVAL)

    def _measure_offset(self, path: Path) -> float:
        report = measure_alert_synchronization(path, self._alert_times, ALERT_WIDGET_X, ALERT_WIDGET_Y)
        report.log()
        self.assert_equal(len(report.missing), 0)
        self.assert_less(report.spread(), MAXIMUM_OFFSET_SPREAD)
        offsets = report.offsets()
        return sum(offsets) / len(offsets)

    def _assert_offset(self, video_stabilization_mode: VideoStabilizationMode, kind: str, offset: float):
        LOGGER.debug(
            "Video stabilization '%s': the audio is %.0f ms later in the %s than without video "
            "stabilization.",
            video_stabilization_mode,
            1000 * offset,
            kind,
        )
        expected = VIDEO_STABILIZATION_OFFSETS[video_stabilization_mode]
        self.assert_less(abs(offset - expected), MAXIMUM_OFFSET_ERROR)


class StreamToGenericUrls(StreamTestCase):
    """Stream to each generic URL for a few seconds."""

    def __init__(self, moblin: Moblin, number: int, generic_stream_url: str):
        self._generic_stream = format_generic_stream_url_stream_name(number, generic_stream_url)
        super().__init__(moblin, f"StreamToGenericUrls({self._generic_stream})")
        self._generic_stream_url = generic_stream_url

    def setup(self):
        self.import_stream_settings(
            url=self._generic_stream_url,
            codec=VideoCodec.H264,
            bitrate=5_000_000,
        )

    def run(self):
        self.moblin.set_scene(SceneName.FRONT)
        self.moblin.go_live()
        self.moblin.wait_for_bitrate(4_000_000, 6_000_000, None, 10_000_000)
        self.moblin.end()


def tests(moblin: Moblin):
    return [
        StreamRtmpToMediaMtx(moblin),
        StreamSrtToMediaMtx(moblin),
        StreamSrtToFfmpeg(moblin, resolution=Resolution.FULL_HD, fps=30),
        StreamSrtToFfmpeg(moblin, resolution=Resolution.FULL_HD, fps=60),
        StreamSrtToFfmpeg(moblin, resolution=Resolution.QUAD_HD_4_3, fps=30),
        StreamSrtHandshakeLossToFfmpeg(moblin),
        StreamSrtToFfmpegHighBitrate(moblin),
        StreamSrtToFfmpegEncrypted(moblin),
        StreamSrtToFfmpegTimecodes(moblin),
        StreamSrtToFfmpegVideoRateControl(moblin, BitrateRateControl.ABR),
        StreamSrtToFfmpegVideoRateControl(moblin, BitrateRateControl.CBR),
        StreamSrtToFfmpegVideoRateControl(moblin, BitrateRateControl.VBR),
        StreamRistToFfmpeg(moblin),
        StreamRistBondingToFfmpeg(moblin),
        StreamSrtlaToSelf(moblin),
        StreamSrtlaBondingToSelf(moblin),
        StreamSrtlaBondingLossyConnectionToSelf(moblin, SrtlaImplementation.CLASSIC),
        StreamSrtlaBondingLossyConnectionToSelf(moblin, SrtlaImplementation.EXPERIMENTAL),
        StreamWhipToMediaMtx(moblin),
        StreamMultiRtmpToMediaMtx(moblin),
        StreamSrtToFfmpegVideoStabilizationSync(moblin),
    ] + [
        StreamToGenericUrls(moblin, number, generic_stream_url)
        for number, generic_stream_url in enumerate(moblin.config.generic_stream_urls(), 1)
    ]
