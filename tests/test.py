from .suites import browser_widget
from .suites import chat
from .suites import colors
from .suites import dji_camera
from .suites import gimbal
from .suites import http_proxy
from .suites import ingests
from .suites import macros
from .suites import media_player
from .suites import mic
from .suites import music
from .suites import record
from .suites import remote_control
from .suites import remote_control_scene_config
from .suites import scenes
from .suites import settings
from .suites import stream
from .suites import talkback
from .suites import tally
from .suites import web_remote_control
from .suites import widget_placement
from .utils.runner import create_parser
from .utils.runner import run


def create_suites(moblin, _):
    return [
        talkback.tests(moblin),
        ingests.tests(moblin),
        record.tests(moblin),
        remote_control.tests(moblin),
        mic.tests(moblin),
        scenes.tests(moblin),
        remote_control_scene_config.tests(moblin),
        colors.tests(moblin),
        settings.tests(moblin),
        stream.tests(moblin),
        tally.tests(moblin),
        browser_widget.tests(moblin),
        chat.tests(moblin),
        dji_camera.tests(moblin),
        gimbal.tests(moblin),
        http_proxy.tests(moblin),
        macros.tests(moblin),
        music.tests(moblin),
        media_player.tests(moblin),
        web_remote_control.tests(moblin),
        widget_placement.tests(moblin),
    ]


def main():
    parser = create_parser("Run tests.")
    run("test", parser, create_suites)


main()
